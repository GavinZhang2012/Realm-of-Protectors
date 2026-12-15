class_name WorldBuilder
extends RefCounted
## Builds everything you SEE of the battlefield (not the gameplay): sky and lighting, the painted
## terrain, rocky jungle walls, forests, grass, flowers, the river with its bridge, base plazas and
## fountains, floating motes, and a painted minimap image.
##
## The terrain is driven by a baked "splat" map: for every texel we store how much lane, water,
## stone, sand, outside-forest and shade there is. The terrain shader turns that into detail.

const N := 400                  # splat resolution (texels per side)
const WORLD := 220.0            # world units covered by the splat map
const HALF := WORLD * 0.5
const C := 9                    # channels
enum { LANE, WATER, STONE, OUTSIDE, AO, SAND, BLUE, RED, WALL }

const RIVER_A := MapData.RIVER_A
const RIVER_B := MapData.RIVER_B

var cell := WORLD / N
var data := PackedFloat32Array()
var parent: Node3D
var nav = null
var quality := 2
var noise_tex: ImageTexture
var minimap_tex: ImageTexture
var motes: CPUParticles3D
var env: Environment
var sun: DirectionalLight3D
var _fnoise := FastNoiseLite.new()

func build(p: Node3D, nav_grid, q: int) -> void:
	parent = p
	nav = nav_grid
	quality = q
	_fnoise.seed = 7
	_fnoise.frequency = 0.04
	var t0 := Time.get_ticks_msec()
	_bake()
	_environment()
	_ground()
	_walls_and_forest()
	_river_decor()
	_river_details()   # v1.5: boats, docks, barrels, lantern buoys
	_bridge()
	_bases()
	_plants()
	_brush()
	_ambient()
	_minimap(81.0)
	if OS.is_debug_build() and Global.autotest:
		print("[world] built in %d ms" % (Time.get_ticks_msec() - t0))

# ================================================================== splat baking
func _i(px: int, pz: int, ch: int) -> int:
	return (pz * N + px) * C + ch

func _px(w: float) -> int:
	return clampi(int((w + HALF) / cell), 0, N - 1)

func sample(ch: int, x: float, z: float) -> float:
	return data[_i(_px(x), _px(z), ch)]

## Soft line from a to b: full value within r0, fading to 0 at r1.
func _seg(ch: int, a: Vector3, b: Vector3, r0: float, r1: float, val := 1.0) -> void:
	var x0 := _px(minf(a.x, b.x) - r1)
	var x1 := _px(maxf(a.x, b.x) + r1)
	var z0 := _px(minf(a.z, b.z) - r1)
	var z1 := _px(maxf(a.z, b.z) + r1)
	var abx := b.x - a.x
	var abz := b.z - a.z
	var l2 := maxf(abx * abx + abz * abz, 0.0001)
	for pz in range(z0, z1 + 1):
		var wz := -HALF + (pz + 0.5) * cell
		for px in range(x0, x1 + 1):
			var wx := -HALF + (px + 0.5) * cell
			var t := clampf(((wx - a.x) * abx + (wz - a.z) * abz) / l2, 0.0, 1.0)
			var dx := wx - (a.x + abx * t)
			var dz := wz - (a.z + abz * t)
			var d := sqrt(dx * dx + dz * dz)
			if d < r1:
				var v := val * (1.0 - smoothstep(r0, r1, d))
				var i := (pz * N + px) * C + ch
				if v > data[i]:
					data[i] = v

## Soft rectangle (walls): full inside, fading to 0 at `fade` outside.
func _rect(ch: int, cx: float, cz: float, sx: float, sz: float, fade: float, val := 1.0) -> void:
	var hx := sx * 0.5
	var hz := sz * 0.5
	for pz in range(_px(cz - hz - fade), _px(cz + hz + fade) + 1):
		var wz := -HALF + (pz + 0.5) * cell
		var dz := maxf(absf(wz - cz) - hz, 0.0)
		for px in range(_px(cx - hx - fade), _px(cx + hx + fade) + 1):
			var wx := -HALF + (px + 0.5) * cell
			var dx := maxf(absf(wx - cx) - hx, 0.0)
			var d := sqrt(dx * dx + dz * dz)
			if d < fade:
				var v := val * (1.0 - smoothstep(0.0, fade, d))
				var i := (pz * N + px) * C + ch
				if v > data[i]:
					data[i] = v

## Signed distance to the rounded-square edge of the play area (negative = inside).
static func edge_sdf(x: float, z: float) -> float:
	var r := MapData.CORNER_R
	var qx := absf(x) - (MapData.MAP_LIMIT - r)
	var qz := absf(z) - (MapData.MAP_LIMIT - r)
	return Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length() + minf(maxf(qx, qz), 0.0) - r

func _bake() -> void:
	data.resize(N * N * C)
	data.fill(0.0)
	# outside forest + darkening toward the edge
	for pz in N:
		var wz := -HALF + (pz + 0.5) * cell
		for px in N:
			var wx := -HALF + (px + 0.5) * cell
			var d := edge_sdf(wx, wz)
			if d > -8.0:
				var i := (pz * N + px) * C
				data[i + OUTSIDE] = smoothstep(-1.0, 3.5, d)
				data[i + AO] = smoothstep(-8.0, 2.0, d) * 0.55
	# lanes
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		for i in range(pts.size() - 1):
			_seg(LANE, pts[i], pts[i + 1], 3.4, 6.4)
	# jungle camp clearings and boss pits
	for t in [0, 1]:
		for cd in MapData.CAMPS_B:
			var cp := MapData.for_team(cd["pos"], t)
			_seg(LANE, cp, cp, 2.0, 5.5, 0.55)
	for bp in [MapData.DRAKE_POS, MapData.COLOSSUS_POS]:
		_seg(STONE, bp, bp, 5.0, 7.5, 0.75)
		_seg(AO, bp, bp, 6.5, 9.0, 0.25)
	# river
	_seg(SAND, RIVER_A, RIVER_B, 5.0, 7.6)
	_seg(WATER, RIVER_A, RIVER_B, 3.2, 5.4)
	# bases
	for t in [0, 1]:
		var cp := MapData.core_pos(t)
		var fp := MapData.fountain_pos(t)
		_seg(STONE, cp, cp, 13.0, 16.5)
		_seg(STONE, fp, fp, MapData.FOUNTAIN_RADIUS, MapData.FOUNTAIN_RADIUS + 2.5)
		_seg(BLUE if t == 0 else RED, cp, cp, 12.0, 20.0)
		_seg(BLUE if t == 0 else RED, fp, fp, 8.0, 14.0)
		_seg(AO, cp, cp, 3.5, 7.0, 0.35)
		for td in MapData.TOWERS_B:
			var tp := MapData.for_team(td["pos"], t)
			_seg(STONE, tp, tp, 2.6, 4.2)
			_seg(AO, tp, tp, 1.8, 4.0, 0.4)
	# walls: deep shade under them + minimap mask
	for w in MapData.all_walls():
		_rect(AO, w[0], w[1], w[2], w[3], 3.2, 0.8)
		_rect(WALL, w[0], w[1], w[2] + 0.6, w[3] + 0.6, 0.8)
	# brush: shaded ground under the tall grass
	for b in MapData.all_brush():
		_rect(AO, b[0], b[1], b[2], b[3], 1.5, 0.3)
	_make_textures()

func _make_textures() -> void:
	var b1 := PackedByteArray()
	var b2 := PackedByteArray()
	b1.resize(N * N * 4)
	b2.resize(N * N * 4)
	for k in N * N:
		var i := k * C
		var o := k * 4
		b1[o] = int(data[i + LANE] * 255.0)
		b1[o + 1] = int(data[i + WATER] * 255.0)
		b1[o + 2] = int(data[i + STONE] * 255.0)
		b1[o + 3] = int(data[i + OUTSIDE] * 255.0)
		b2[o] = int(minf(1.0, data[i + AO]) * 255.0)
		b2[o + 1] = int(data[i + SAND] * 255.0)
		b2[o + 2] = int(data[i + BLUE] * 255.0)
		b2[o + 3] = int(data[i + RED] * 255.0)
	_splat1 = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, b1))
	_splat2 = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, b2))
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.02
	fn.fractal_octaves = 4
	var img := fn.get_seamless_image(256, 256)
	img.generate_mipmaps()
	noise_tex = ImageTexture.create_from_image(img)

var _splat1: ImageTexture
var _splat2: ImageTexture

# ================================================================== sky, light, post
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.48, 0.78)
	sm.sky_horizon_color = Color(0.74, 0.8, 0.84)
	sm.ground_horizon_color = Color(0.5, 0.56, 0.48)
	sm.ground_bottom_color = Color(0.12, 0.16, 0.1)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.68, 0.82)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0
	if quality >= 1:
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_strength = 1.0
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.66, 0.74, 0.86)
	env.fog_depth_begin = 46.0
	env.fog_depth_end = 150.0
	env.fog_depth_curve = 1.3
	env.fog_density = 0.6
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08   # v1.5: was 1.14 (greens looked neon)
	if quality >= 2:
		# v1.5: soft contact shadows where trees, rocks, towers and units meet the ground
		env.ssao_enabled = true
		env.ssao_radius = 1.6
		env.ssao_intensity = 1.0
		env.ssao_power = 1.4
		env.ssao_light_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.shadow_enabled = quality >= 1 and Global.shadows
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.72   # v1.0: softer shadows (they were nearly black on rocks and grass)
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 95.0
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 155, 0)
	fill.light_energy = 0.3
	fill.light_color = Color(0.55, 0.68, 1.0)
	fill.shadow_enabled = false
	parent.add_child(fill)

## Screen-space vignette layered between the 3D world and the HUD.
static func add_vignette(node: Node, strength := 0.5) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	node.add_child(layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vignette.gdshader")
	m.set_shader_parameter("strength", strength)
	r.material = m
	layer.add_child(r)

# ================================================================== ground
func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(WORLD, WORLD)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("splat", _splat1)
	m.set_shader_parameter("splat2", _splat2)
	m.set_shader_parameter("noise", noise_tex)
	m.set_shader_parameter("world_size", WORLD)
	m.set_shader_parameter("clouds", 1.0 if quality >= 1 else 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# ================================================================== walls and forests
func _walls_and_forest() -> void:
	var rocks := Mesher.new()
	var pines: Array = []
	var poplars: Array = []   # v1.5
	var tints_pp: Array = []
	var rounds: Array = []
	var golds: Array = []
	var blossoms: Array = []
	var bushes: Array = []
	var tints_p: Array = []
	var tints_r: Array = []
	var tints_g: Array = []
	var tints_b: Array = []
	var tints_bu: Array = []
	var rock_mesh_v := [Props.rock(0), Props.rock(1), Props.rock(2)]
	for w in MapData.all_walls():
		var cx: float = w[0]
		var cz: float = w[1]
		var sx: float = w[2]
		var sz: float = w[3]
		if nav != null:
			nav.block_rect(cx, cz, sx, sz)
		var long_x := sx >= sz
		var length := maxf(sx, sz)
		var thick := minf(sx, sz)
		# boulders along the wall
		var k := maxi(2, int(ceil(length / (thick * 0.75))))
		for j in k:
			var f := (j + 0.5) / k
			var off := -length * 0.5 + length * f
			var pos := Vector3(cx + (off if long_x else 0.0), 0, cz + (0.0 if long_x else off))
			pos += Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
			var r := thick * randf_range(0.48, 0.62)
			var sc := Vector3(r * randf_range(0.9, 1.25), r * randf_range(0.75, 1.1), r * randf_range(0.9, 1.25))
			var xf := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(sc), pos + Vector3(0, sc.y * 0.35, 0))
			rocks.add(rock_mesh_v[j % 3], xf, Color(1, 1, 1), true)
		# trees growing out of the wall
		var nx := maxi(1, int(sx / 2.8))
		var nz := maxi(1, int(sz / 2.8))
		for ix in nx:
			for iz in nz:
				var tx := cx - sx * 0.5 + (ix + 0.5) * sx / nx + randf_range(-0.5, 0.5)
				var tz := cz - sz * 0.5 + (iz + 0.5) * sz / nz + randf_range(-0.5, 0.5)
				var s := randf_range(0.8, 1.1)
				var xf2 := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s), Vector3(tx, 0.4, tz))
				if randf() < 0.55:
					pines.append(xf2)
					tints_p.append(_tint(0.12))
				else:
					rounds.append(xf2)
					tints_r.append(_tint(0.12))
		# bushes hugging the edge of the wall
		var per := 2.0 * (sx + sz)
		var nb := int(per / 2.2)
		for j in nb:
			var e := _rect_edge(cx, cz, sx + 0.6, sz + 0.6, float(j) / nb)
			var s2 := randf_range(0.7, 1.05)
			bushes.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s2, s2 * randf_range(0.8, 1.1), s2)), e))
			tints_bu.append(_tint(0.15))
	if nav != null:
		nav.block_outside()
	var rmi := MeshInstance3D.new()
	rmi.mesh = rocks.commit()
	rmi.material_override = Props.prop_material()
	parent.add_child(rmi)
	# forest around the rounded edge
	var step := 4.6 if quality >= 1 else 6.0
	var x := -HALF + 2.0
	while x <= HALF - 2.0:
		var z := -HALF + 2.0
		while z <= HALF - 2.0:
			var tx := x + randf_range(-1.6, 1.6)
			var tz := z + randf_range(-1.6, 1.6)
			var d := edge_sdf(tx, tz)
			if d > 2.2:
				var s := randf_range(1.0, 1.65) * (1.0 + clampf((d - 10.0) / 40.0, 0.0, 0.4))
				var xf := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s), Vector3(tx, 0, tz))
				var roll := randf()
				if roll < 0.44:
					pines.append(xf)
					tints_p.append(_tint(0.15))
				elif roll < 0.54:
					poplars.append(xf)
					tints_pp.append(_tint(0.15))
				elif roll < 0.9:
					rounds.append(xf)
					tints_r.append(_tint(0.15))
				else:
					golds.append(xf)
					tints_g.append(_tint(0.12))
			elif d > -1.0 and randf() < 0.7:
				var s3 := randf_range(0.8, 1.3)
				bushes.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s3), Vector3(tx, 0, tz)))
				tints_bu.append(_tint(0.15))
			z += step
		x += step
	# a few pink blossom trees beside each fountain, golden trees near the river ends
	for t in [0, 1]:
		var fp := MapData.fountain_pos(t)
		for i in 5:
			var a := randf() * TAU
			var pos := fp + Vector3(cos(a), 0, sin(a)) * randf_range(12.0, 15.0)
			if edge_sdf(pos.x, pos.z) > -4.0 or sample(LANE, pos.x, pos.z) > 0.2 or sample(STONE, pos.x, pos.z) > 0.3:
				continue
			blossoms.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.0)), pos))
			tints_b.append(_tint(0.1))
	var tmat := Props.tree_material()
	Props.scatter(parent, Props.pine(), tmat, pines, tints_p, true)
	Props.scatter(parent, Props.poplar(), tmat, poplars, tints_pp, true)
	Props.scatter(parent, Props.round_tree("green"), tmat, rounds, tints_r, true)
	Props.scatter(parent, Props.round_tree("gold"), tmat, golds, tints_g, true)
	Props.scatter(parent, Props.round_tree("blossom"), tmat, blossoms, tints_b, true)
	Props.scatter(parent, Props.bush(), Props.bush_material(), bushes, tints_bu, quality >= 2)

func _tint(v: float) -> Color:
	var k := randf_range(1.0 - v, 1.0)
	return Color(k * randf_range(0.95, 1.0), k, k * randf_range(0.9, 1.0))

## Point on a rectangle's outline (t in 0..1 around it).
func _rect_edge(cx: float, cz: float, sx: float, sz: float, t: float) -> Vector3:
	var per := 2.0 * (sx + sz)
	var d := t * per
	if d < sx:
		return Vector3(cx - sx * 0.5 + d, 0, cz - sz * 0.5)
	d -= sx
	if d < sz:
		return Vector3(cx + sx * 0.5, 0, cz - sz * 0.5 + d)
	d -= sz
	if d < sx:
		return Vector3(cx + sx * 0.5 - d, 0, cz + sz * 0.5)
	d -= sx
	return Vector3(cx - sx * 0.5, 0, cz + sz * 0.5 - d)

# ================================================================== river
func _river_decor() -> void:
	var along := (RIVER_B - RIVER_A).normalized()
	var perp := Vector3(along.z, 0, -along.x)
	var lilies: Array = []
	var lily_c: Array = []
	for i in 46:
		var p := RIVER_A.lerp(RIVER_B, randf_range(0.04, 0.96)) + perp * randf_range(-3.0, 3.0)
		if MapData.on_bridge(p) or p.distance_to(MapData.DRAKE_POS) < 8.0 or p.distance_to(MapData.COLOSSUS_POS) < 8.0:
			continue   # keep the bridges and boss islands clear
		var s := randf_range(0.6, 1.2)
		lilies.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, 1, s)), p + Vector3(0, 0.05, 0)))
		lily_c.append(_tint(0.15))
	Props.scatter(parent, Props.lily(), Props.foliage_material(0.0, 0.0, 0.8, "lily"), lilies, lily_c, false)
	# lotus flowers on some pads
	var lotus: Array = []
	var lotus_c: Array = []
	for i in mini(14, lilies.size()):
		var xf: Transform3D = lilies[i * 3 % lilies.size()]
		lotus.append(Transform3D(Basis().scaled(Vector3.ONE * 1.4), xf.origin + Vector3(0.1, -0.1, 0.1)))
		lotus_c.append(Color(1.0, 0.7, 0.85))
	Props.scatter(parent, Props.flower(), Props.foliage_material(0.0, 0.0, 0.8, "lotus"), lotus, lotus_c, false)
	# bank stones and reeds
	var stones := Mesher.new()
	for i in 44:
		var side := 1.0 if randf() < 0.5 else -1.0
		var p := RIVER_A.lerp(RIVER_B, randf()) + perp * side * randf_range(5.0, 6.6)
		if MapData.on_bridge(p):
			continue
		var s := randf_range(0.25, 0.7)
		stones.add(Props.rock(i % 3), Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s * 0.6, s)), p), Color(1, 1, 1), true)
	var smi := MeshInstance3D.new()
	smi.mesh = stones.commit()
	smi.material_override = Props.prop_material()
	parent.add_child(smi)
	if quality >= 1:
		var reeds: Array = []
		var reed_c: Array = []
		for i in (420 if quality >= 2 else 180):
			var side := 1.0 if randf() < 0.5 else -1.0
			var p := RIVER_A.lerp(RIVER_B, randf()) + perp * side * randf_range(4.0, 5.6)
			if MapData.on_bridge(p):
				continue
			reeds.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(1.0, randf_range(1.8, 2.8), 1.0)), p))
			reed_c.append(Color(randf_range(0.8, 0.95), randf_range(0.85, 1.0), randf_range(0.55, 0.7)))
		Props.scatter(parent, Props.grass_tuft(), Props.grass_material(), reeds, reed_c, false)

## v0.6: three bridges: the big one on mid, and a smaller one between mid and each outer lane
## (the river water hurts, so these are the safe crossings).
func _bridge() -> void:
	for along in MapData.BRIDGES:
		_one_bridge(MapData.bridge_center(along), 16.0 if along == 0.0 else 13.0, 9.0 if along == 0.0 else 8.2, along != 0.0)

func _one_bridge(center: Vector3, length: float, width: float, stone: bool) -> void:
	var m := Mesher.new()
	var basis := Basis(Vector3.UP, deg_to_rad(135.0))
	var wood := Color(0.45, 0.31, 0.19) if not stone else Color(0.55, 0.52, 0.48)
	var wood2 := Color(0.52, 0.37, 0.23) if not stone else Color(0.62, 0.6, 0.55)
	var n := int(length / 0.95)
	for i in n:
		var z := -length * 0.5 + (i + 0.5) * length / n
		var c := wood if i % 2 == 0 else wood2
		var xf := Transform3D(basis * Basis(Vector3.UP, randf_range(-0.03, 0.03)), basis * Vector3(randf_range(-0.1, 0.1), 0.03, z))
		m.add(Models.box(Vector3(width, 0.12, 0.85)), xf, c.darkened(randf() * 0.15), true)
	for side in [-1.0, 1.0]:
		m.add(Models.box(Vector3(0.35, 0.3, length + 0.6)), Transform3D(basis, basis * Vector3(side * width * 0.5, 0.12, 0)), Color(0.36, 0.24, 0.15), true)
		var posts := 7
		for i in posts:
			var z := -length * 0.5 + i * length / (posts - 1)
			m.add(Models.box(Vector3(0.3, 1.3, 0.3)), Transform3D(basis, basis * Vector3(side * width * 0.5, 0.65, z)), Color(0.34, 0.23, 0.14), true)
			m.add(Models.box(Vector3(0.38, 0.12, 0.38)), Transform3D(basis, basis * Vector3(side * width * 0.5, 1.33, z)), Color(0.7, 0.58, 0.35), true)
		m.add(Models.box(Vector3(0.18, 0.18, length)), Transform3D(basis, basis * Vector3(side * width * 0.5, 1.15, 0)), wood2, true)
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	mi.material_override = Props.prop_material()
	mi.position = center
	parent.add_child(mi)

# ================================================================== bases and fountains
func _bases() -> void:
	for t in [0, 1]:
		var tc := Global.team_color(t)
		var fp := MapData.fountain_pos(t)
		var cp := MapData.core_pos(t)
		var m := Mesher.new()
		var stone := Color(0.6, 0.58, 0.56)
		var R := MapData.FOUNTAIN_RADIUS
		# glowing rune circle around the healing area
		m.add(Models.torus(R - 0.45, R), Transform3D(Basis(), fp + Vector3(0, 0.05, 0)), tc, false, 1.0)
		for i in 12:
			var a := i * TAU / 12.0
			var rp := fp + Vector3(cos(a), 0, sin(a)) * (R - 0.2)
			m.add(Models.box(Vector3(0.5, 0.35, 0.5)), Transform3D(Basis(Vector3.UP, a), rp + Vector3(0, 0.17, 0)), stone.darkened(0.15), true)
		# fountain basin with glowing water and a spire
		m.add(Models.cyl(3.4, 3.8, 0.7, 16), Transform3D(Basis(), fp + Vector3(0, 0.35, 0)), stone, true)
		m.add(Models.torus(3.15, 3.6), Transform3D(Basis(), fp + Vector3(0, 0.72, 0)), stone.lightened(0.15), true)
		m.add(Models.cyl(3.05, 3.05, 0.05, 24), Transform3D(Basis(), fp + Vector3(0, 0.66, 0)), tc.lightened(0.2), false, 0.9)
		m.add(Models.cyl(0.35, 0.7, 2.8, 8), Transform3D(Basis(), fp + Vector3(0, 1.9, 0)), stone.lightened(0.1), true)
		m.add(Models.cyl(0.9, 0.45, 0.4, 8), Transform3D(Basis(), fp + Vector3(0, 3.4, 0)), Color(0.78, 0.64, 0.36), true)
		# banners around the base plaza (away from the lanes)
		var placed := 0
		for i in 16:
			if placed >= 6:
				break
			var a := i * TAU / 16.0 + 0.2
			var bp := cp + Vector3(cos(a), 0, sin(a)) * 15.5
			if sample(LANE, bp.x, bp.z) > 0.15 or edge_sdf(bp.x, bp.z) > -2.0:
				continue
			placed += 1
			var face := Basis(Vector3.UP, -a + PI * 0.5)
			m.add(Models.cyl(0.12, 0.16, 4.2, 6), Transform3D(Basis(), bp + Vector3(0, 2.1, 0)), Color(0.3, 0.22, 0.15), true)
			m.add(Models.sphere(0.22, 8), Transform3D(Basis(), bp + Vector3(0, 4.3, 0)), Color(0.85, 0.7, 0.35), false, 0.8)
			m.add(Models.box(Vector3(1.0, 1.9, 0.06)), Transform3D(face, bp + face * Vector3(0.55, 3.0, 0)), tc.darkened(0.15), true)
			m.add(Models.box(Vector3(1.0, 0.14, 0.08)), Transform3D(face, bp + face * Vector3(0.55, 2.05, 0)), Color(0.85, 0.7, 0.35), true)
		var mi := MeshInstance3D.new()
		mi.mesh = m.commit()
		mi.material_override = Props.unit_material()
		parent.add_child(mi)
		# floating crystal over the fountain
		var crystal := Node3D.new()
		crystal.position = fp + Vector3(0, 4.6, 0)
		parent.add_child(crystal)
		var cm := Mesher.new()
		cm.add(Props._sphere(0.6, 4, 2), Transform3D(Basis().scaled(Vector3(1, 1.7, 1)), Vector3.ZERO), tc.lightened(0.1), true, 1.8)
		var cmi := MeshInstance3D.new()
		cmi.mesh = cm.commit()
		cmi.material_override = Props.unit_material()
		crystal.add_child(cmi)
		Props.halo(crystal, Vector3.ZERO, 3.2, Color(tc.r, tc.g, tc.b, 0.35))
		Props.spin(crystal, 5.0, 0.35, 1.6)
		Props.light_pool(parent, fp, 10.0, Color(tc.r, tc.g, tc.b, 0.22))
		if quality >= 1:
			Props.sparkles(parent, fp + Vector3(0, 1.0, 0), tc.lightened(0.5), 36, Vector3(R * 0.7, 0.3, R * 0.7), 1.6, 3.0, 0.22, Vector3(0, 0.25, 0), 20.0)

# ================================================================== grass and flowers
## v0.6: tall grass patches (brush). Always built, even on Low quality, because they matter for play.
func _brush() -> void:
	var xf: Array = []
	var cols: Array = []
	var step := 0.62 if quality >= 1 else 0.8
	for b in MapData.all_brush():
		var nx := int(b[2] / step)
		var nz := int(b[3] / step)
		for ix in nx + 1:
			for iz in nz + 1:
				var x: float = b[0] - b[2] * 0.5 + ix * step + randf_range(-0.2, 0.2)
				var z: float = b[1] - b[3] * 0.5 + iz * step + randf_range(-0.2, 0.2)
				var s := randf_range(0.85, 1.2)
				xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s * randf_range(0.85, 1.15), s)), Vector3(x, 0, z)))
				var k := randf_range(0.8, 1.0)
				cols.append(Color(k * 0.95, k, k * 0.8))
	Props.scatter(parent, Props.tall_grass(), Props.grass_material(), xf, cols, false)

func _plants() -> void:
	if quality == 0:
		return
	var tufts: Array = []
	var tuft_c: Array = []
	var flowers: Array = []
	var flower_c: Array = []
	var target := 10000 if quality >= 2 else 4500   # v1.5: fewer, in patches
	var ftarget := 1400 if quality >= 2 else 500
	var palette := [Color(1, 1, 0.95), Color(1, 0.86, 0.3), Color(1, 0.62, 0.78), Color(0.75, 0.68, 1.0), Color(1, 0.45, 0.35)]
	var tries := 0
	var lim := MapData.MAP_LIMIT
	while (tufts.size() < target or flowers.size() < ftarget) and tries < target * 6:
		tries += 1
		var x := randf_range(-lim, lim)
		var z := randf_range(-lim, lim)
		if edge_sdf(x, z) > 1.5:
			continue
		var i := _i(_px(x), _px(z), 0)
		if data[i + LANE] > 0.3 or data[i + WATER] > 0.05 or data[i + SAND] > 0.45 or data[i + STONE] > 0.3 or data[i + WALL] > 0.2:
			continue
		var cl := _fnoise.get_noise_2d(x, z)
		if tufts.size() < target and randf() < 0.05 + 0.95 * smoothstep(-0.1, 0.45, cl):
			var s := randf_range(0.8, 1.35)
			tufts.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s * randf_range(0.75, 1.3), s)), Vector3(x, 0, z)))
			var k := randf_range(0.82, 1.0)
			tuft_c.append(Color(k, k, k * randf_range(0.85, 1.0)))
		elif flowers.size() < ftarget and cl > 0.15 and randf() < 0.5:
			var fc: Color = palette[int(absf(_fnoise.get_noise_2d(x * 0.3 + 100.0, z * 0.3)) * 10.0) % palette.size()]
			var s2 := randf_range(0.8, 1.25)
			flowers.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s2), Vector3(x, 0, z)))
			flower_c.append(fc)
	Props.scatter(parent, Props.grass_tuft(), Props.grass_material(), tufts, tuft_c, false, 40.0)
	Props.scatter(parent, Props.flower(), Props.foliage_material(0.12, 0.0, 0.8, "flower"), flowers, flower_c, false, 40.0)

# ================================================================== ambience
func _ambient() -> void:
	if quality == 0:
		return
	# warm floating motes that follow the camera (game moves `motes`)
	motes = Props.sparkles(parent, Vector3.ZERO, Color(1.0, 0.9, 0.55), 60 if quality >= 2 else 30,
		Vector3(30, 2.5, 24), 0.4, 7.0, 0.16, Vector3(0, 0.05, 0), 180.0)

# ================================================================== minimap
## Paints a minimap image covering +-extent world units.
## v0.6 redesign: a clean, stylised map (like a MOBA minimap) instead of a shrunken photo:
## flat readable colours, bright lanes, a clear blue river with its three bridges, raised
## dark walls with lit edges, brush patches, team-tinted bases and rounded corners.
func _minimap(extent: float) -> void:
	var res := 384
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var jungle := Color(0.16, 0.27, 0.17)
	var jungle2 := Color(0.13, 0.23, 0.15)
	var lane_c := Color(0.74, 0.66, 0.5)
	var water_c := Color(0.22, 0.55, 0.78)
	var water_deep := Color(0.15, 0.42, 0.66)
	var stone_c := Color(0.5, 0.52, 0.56)
	var wall_c := Color(0.06, 0.1, 0.08)
	var brush_c := Color(0.2, 0.42, 0.16)
	var bridge_c := Color(0.62, 0.5, 0.36)
	var wall := PackedByteArray()
	wall.resize(res * res)
	var step := extent * 2.0 / res
	for py in res:
		var z := -extent + (py + 0.5) * step
		for px in res:
			var x := -extent + (px + 0.5) * step
			var p := Vector3(x, 0, z)
			var ed := edge_sdf(x, z)
			if ed > 0.6:
				img.set_pixel(px, py, Color(0, 0, 0, 0))
				continue
			var i := _i(_px(x), _px(z), 0)
			var c := jungle.lerp(jungle2, clampf(_fnoise.get_noise_2d(x * 0.6, z * 0.6) * 1.5 + 0.5, 0.0, 1.0))
			c = c.lerp(lane_c, smoothstep(0.42, 0.58, data[i + LANE]))
			c = c.lerp(stone_c, smoothstep(0.45, 0.6, data[i + STONE]))
			var wv := smoothstep(0.3, 0.55, data[i + WATER])
			if wv > 0.0:
				c = c.lerp(water_deep if MapData.in_river(p) else water_c, wv)
			if MapData.brush_at(p) != -1:
				c = c.lerp(brush_c, 0.85)
			if MapData.on_bridge(p) and absf(MapData.river_coords(p).y) < 8.0:
				c = bridge_c
			c = c.lerp(Color(0.3, 0.5, 0.95), data[i + BLUE] * 0.35)
			c = c.lerp(Color(0.95, 0.35, 0.32), data[i + RED] * 0.35)
			if data[i + WALL] > 0.5 or data[i + OUTSIDE] > 0.5:
				c = wall_c
				wall[py * res + px] = 1
			# soft dark rim near the map edge
			c = c.darkened(smoothstep(-3.0, 0.6, ed) * 0.5)
			c.a = 1.0 - smoothstep(-0.2, 0.6, ed)
			img.set_pixel(px, py, c)
	# lit edges on walls (top-left light) so the jungle reads like raised terrain
	for py in range(1, res - 1):
		for px in range(1, res - 1):
			var k := py * res + px
			if wall[k] == 1 and (wall[k + 1] == 0 or wall[k + res] == 0):
				var c2 := img.get_pixel(px, py)
				if c2.a > 0.5:
					img.set_pixel(px, py, Color(0.3, 0.42, 0.3, c2.a))
			elif wall[k] == 0 and (wall[k - 1] == 1 or wall[k - res] == 1):
				var c3 := img.get_pixel(px, py)
				img.set_pixel(px, py, c3.darkened(0.35))
	minimap_tex = ImageTexture.create_from_image(img)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minimap-png="):
			img.save_png(arg.substr(14))   # debug: save the minimap picture
# ================================================================== v1.5: life on the river
## Rowboats (one tied up at each dock), small wooden docks, floating barrels, lantern buoys and
## driftwood. Pure decoration: none of it blocks movement. Kept off the bridges and boss pits.
func _river_details() -> void:
	var along := (RIVER_B - RIVER_A).normalized()
	var perp := Vector3(along.z, 0, -along.x)
	var mid := (RIVER_A + RIVER_B) * 0.5
	var at := func(a: float, side: float) -> Vector3:
		return mid + along * a + perp * side
	var yaw_along := atan2(along.x, along.z)
	# rowboats drifting between the bridges
	for b in [[-12.0, 1.4, 0.3], [12.0, -1.6, -0.4], [-35.0, -1.0, 2.6], [35.0, 1.2, -2.5]]:
		_boat(at.call(b[0], b[1]), yaw_along + b[2], true)
	# docks on the banks, each with a boat tied up
	for d in [[-16.0, 1.0], [16.0, -1.0]]:
		var base: Vector3 = at.call(d[0], d[1] * 6.2)
		var dock := Node3D.new()
		dock.position = base
		dock.rotation.y = atan2(-perp.x * d[1], -perp.z * d[1])
		parent.add_child(dock)
		for k in 6:
			Models.part(dock, Models.box(Vector3(1.9, 0.12, 0.5)), Models.WOOD.lightened(0.05 * (k % 2)), Vector3(0, 0.42, k * 0.55))
		for px in [-0.85, 0.85]:
			for pz in [0.0, 1.6, 3.0]:
				Models.part(dock, Models.cyl(0.09, 0.11, 1.1, 6), Models.WOOD.darkened(0.25), Vector3(px, 0.2, pz))
		Models.part(dock, Models.cyl(0.18, 0.18, 0.5, 8), Color(0.45, 0.3, 0.2), Vector3(0.55, 0.73, 2.6))     # a barrel on the dock
		Models.part(dock, Models.torus(0.12, 0.22), Color(0.75, 0.7, 0.55), Vector3(-0.5, 0.52, 2.2), Vector3(90, 0, 0))   # coiled rope
		_boat(base + Vector3(dock.basis.z.x, 0, dock.basis.z.z) * 3.0 + Vector3(dock.basis.x.x, 0, dock.basis.x.z) * 1.6, yaw_along, false)
	# floating barrels and driftwood
	for k in 7:
		var p: Vector3 = at.call(randf_range(-55.0, 55.0), randf_range(-2.6, 2.6))
		if MapData.on_bridge(p) or p.distance_to(MapData.DRAKE_POS) < 9.0 or p.distance_to(MapData.COLOSSUS_POS) < 9.0:
			continue
		var n := Node3D.new()
		n.position = p + Vector3(0, 0.05, 0)
		parent.add_child(n)
		if k % 3 == 2:
			Models.part(n, Models.cyl(0.16, 0.2, 2.2, 7), Color(0.4, 0.3, 0.2), Vector3.ZERO, Vector3(90, randf() * 180.0, 0))   # driftwood log
		else:
			Models.part(n, Models.cyl(0.26, 0.26, 0.6, 9), Color(0.5, 0.33, 0.2), Vector3(0, 0.05, 0), Vector3(80, 0, randf() * 90.0))
			Models.part(n, Models.torus(0.25, 0.29), Color(0.3, 0.3, 0.32), Vector3(0, 0.05, 0), Vector3(-10, 0, randf() * 90.0))
		_bob(n, 0.08, randf_range(1.6, 2.4))
	# lantern buoys that glow at the river bends
	for a in [-44.0, -28.0, 28.0, 44.0]:
		var p2: Vector3 = at.call(a, 2.3 if int(a) % 2 == 0 else -2.3)
		var buoy := Node3D.new()
		buoy.position = p2
		parent.add_child(buoy)
		Models.part(buoy, Models.cyl(0.25, 0.35, 0.5, 8), Color(0.85, 0.25, 0.2), Vector3(0, 0.15, 0))
		Models.part(buoy, Models.cyl(0.05, 0.05, 0.6, 6), Color(0.3, 0.3, 0.3), Vector3(0, 0.7, 0))
		Models.part(buoy, Models.sphere(0.14, 8), Color(1.0, 0.8, 0.4), Vector3(0, 1.05, 0), Vector3.ZERO, 5.0)
		if quality >= 1:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.8, 0.45)
			l.light_energy = 1.2
			l.omni_range = 4.0
			l.position = Vector3(0, 1.1, 0)
			buoy.add_child(l)
		_bob(buoy, 0.1, randf_range(1.8, 2.6))

## A small rowboat with seats and oars. `drift` boats also rock gently.
func _boat(p: Vector3, yaw: float, drift: bool) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, 0.12, 0)
	n.rotation.y = yaw
	parent.add_child(n)
	var hull := Color(0.5, 0.32, 0.18)
	var paint := Color(0.25, 0.45, 0.6) if randf() < 0.5 else Color(0.7, 0.25, 0.2)
	Models.part(n, Models.box(Vector3(1.2, 0.4, 2.2)), hull, Vector3(0, 0.1, 0))
	Models.part(n, Models.box(Vector3(0.85, 0.42, 0.85)), hull, Vector3(0, 0.1, 1.25), Vector3(0, 45, 0), 0.0, Vector3(1, 1, 1))   # pointed bow
	Models.part(n, Models.box(Vector3(1.25, 0.08, 2.25)), paint, Vector3(0, 0.3, 0))      # painted rim
	Models.part(n, Models.box(Vector3(1.0, 0.06, 2.0)), hull.darkened(0.35), Vector3(0, 0.27, 0))   # inside
	for z in [-0.45, 0.45]:
		Models.part(n, Models.box(Vector3(1.1, 0.07, 0.28)), hull.lightened(0.15), Vector3(0, 0.36, z))   # seats
	for sx in [-1.0, 1.0]:
		Models.part(n, Models.box(Vector3(0.06, 0.06, 1.8)), Models.WOOD.lightened(0.1), Vector3(sx * 0.85, 0.32, 0.1), Vector3(0, sx * 25.0, sx * -12.0))   # oars
	if drift:
		_bob(n, 0.07, randf_range(2.0, 2.8))

## Gentle bob on the water.
func _bob(n: Node3D, h: float, t: float) -> void:
	var y := n.position.y
	var tb := n.create_tween().set_loops()
	tb.tween_property(n, "position:y", y + h, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tb.tween_property(n, "position:y", y - h * 0.5, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var tr := n.create_tween().set_loops()
	tr.tween_property(n, "rotation:z", 0.05, t * 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tr.tween_property(n, "rotation:z", -0.05, t * 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
