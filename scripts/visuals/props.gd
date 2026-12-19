class_name Props
extends RefCounted
## Procedural low-poly props (trees, bushes, rocks, grass, flowers) and shared materials,
## particle helpers and glow textures. Every mesh is built once and cached.

static var _cache: Dictionary = {}

static func _cached(key: String, fn: Callable):
	if not _cache.has(key):
		_cache[key] = fn.call()
	return _cache[key]

# ------------------------------------------------------------------ materials
static func unit_material() -> ShaderMaterial:
	return _cached("mat_unit", func():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/unit.gdshader")
		m.set_shader_parameter("rim_strength", 0.45)   # v1.0: units pop a little more from the ground
		if Global.quality >= 1:
			var ol := ShaderMaterial.new()          # v1.5.3: cartoon outline (Medium and High graphics)
			ol.shader = load("res://shaders/outline.gdshader")
			m.next_pass = ol
		return m)

static func prop_material() -> ShaderMaterial:
	return _cached("mat_prop", func():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/unit.gdshader")
		m.set_shader_parameter("rim_strength", 0.08)
		m.set_shader_parameter("rough", 0.88)
		m.set_shader_parameter("spec", 0.2)
		return m)

static func foliage_material(sway: float, sway_start: float, soft: float, key: String) -> ShaderMaterial:
	return _cached("mat_fol_" + key, func():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foliage.gdshader")
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("sway_start", sway_start)
		m.set_shader_parameter("soft_normal", soft)
		return m)

static func tree_material() -> ShaderMaterial:
	var m: ShaderMaterial = foliage_material(0.025, 1.6, 0.3, "tree")
	# v1.5: shade toward the ground, colour patches across the forest, light through leaves
	m.set_shader_parameter("ao_height", 4.5)
	m.set_shader_parameter("ao_min", 0.5)
	m.set_shader_parameter("variation", 0.7)
	m.set_shader_parameter("translucency", 0.25)
	m.set_shader_parameter("rim_strength", 0.08)
	return m

static func grass_material() -> ShaderMaterial:
	return foliage_material(0.22, 0.0, 0.85, "grass")

static func bush_material() -> ShaderMaterial:
	var m: ShaderMaterial = foliage_material(0.03, 0.4, 0.4, "bush")
	m.set_shader_parameter("ao_height", 0.9)
	m.set_shader_parameter("ao_min", 0.5)
	m.set_shader_parameter("variation", 0.6)
	m.set_shader_parameter("translucency", 0.2)
	return m

## Soft round dot used by every particle and glow sprite.
static func soft_dot() -> Texture2D:
	return _cached("tex_dot", func():
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		return t)

## Additive glowing material (unshaded). `c` may be brighter than 1 for bloom.
static func glow_material(c: Color, textured := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	if textured:
		m.albedo_texture = soft_dot()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m

## Particle quad: soft dot, additive, coloured by the particle colour.
static func particle_mesh(size: float) -> QuadMesh:
	return _cached("pmesh_%.2f" % size, func():
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft_dot()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material = m
		return q)

static func fade_ramp() -> Gradient:
	return _cached("ramp_fade", func():
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.15, Color(1, 1, 1, 1))
		g.add_point(0.6, Color(1, 1, 1, 0.8))
		return g)

## Continuous sparkles (fountains, crystals, ambient motes).
static func sparkles(parent: Node3D, pos: Vector3, c: Color, amount: int, extents: Vector3, speed: float,
		lifetime: float, size: float, gravity := Vector3.ZERO, spread := 30.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = gravity
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.mesh = particle_mesh(size)
	p.color = c
	p.color_ramp = fade_ramp()
	p.local_coords = false
	p.position = pos
	p.preprocess = lifetime
	parent.add_child(p)
	return p

## A soft additive light pool on the ground (fake light without the cost of a real one).
static func light_pool(parent: Node3D, pos: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := glow_material(c)
	m.albedo_texture = soft_dot()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.08, 0)
	parent.add_child(mi)
	return mi

## A soft glowing halo sprite (always faces the camera).
static func halo(parent: Node3D, pos: Vector3, size: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.material_override = glow_material(c, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi

## Loop a node's spin (and optional bob) forever with tweens.
static func spin(node: Node3D, seconds_per_turn: float, bob := 0.0, bob_time := 2.0) -> void:
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "rotation:y", TAU, seconds_per_turn).as_relative()
	if bob > 0.0:
		var y := node.position.y
		var tb := node.create_tween().set_loops()
		tb.tween_property(node, "position:y", y + bob, bob_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tb.tween_property(node, "position:y", y, bob_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# ------------------------------------------------------------------ meshes
static func _sphere(r: float, segs: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	return s

static func _cone(r: float, h: float, segs: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

static func _xf(pos: Vector3, rot_y := 0.0, scale := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(scale), pos)

## v1.5 trees: layered, drooping boughs (dark inside, lighter tips), a root flare and a bent tip.
static func pine() -> ArrayMesh:
	return _cached("pine", func():
		var m := Mesher.new()
		var bark := Color(0.3, 0.2, 0.13)
		m.add(Models.cyl(0.12, 0.24, 2.4, 7), _xf(Vector3(0, 1.2, 0)), bark, true, 0.0, 0.05)
		m.add(Models.cyl(0.24, 0.42, 0.35, 7), _xf(Vector3(0, 0.17, 0)), bark.darkened(0.2), true, 0.0, 0.1)
		# dark core so gaps between boughs read as depth
		m.add(_cone(1.2, 4.2, 7), _xf(Vector3(0, 3.3, 0)), Color(0.05, 0.13, 0.08), true)
		var tiers := [[1.95, 1.5, 1.55], [1.72, 1.45, 2.3], [1.48, 1.35, 3.0], [1.22, 1.25, 3.7], [0.95, 1.1, 4.35], [0.62, 1.0, 4.95]]
		for i in tiers.size():
			var t: Array = tiers[i]
			var k := float(i) / (tiers.size() - 1)
			var lo := Color(0.06, 0.17, 0.11).lerp(Color(0.1, 0.24, 0.13), k)
			var hi := Color(0.22, 0.42, 0.24).lerp(Color(0.36, 0.55, 0.3), k)
			var tilt := Basis(Vector3(cos(i * 2.1), 0, sin(i * 2.1)), 0.06)
			var xf := Transform3D(tilt * Basis(Vector3.UP, i * 0.7), Vector3(0, t[2], 0))
			m.add(_cone(t[0], t[1], 9), xf, lo, true, 0.0, 0.16, hi)
		m.add(_cone(0.22, 0.7, 6), Transform3D(Basis(Vector3(1, 0, 0), 0.12), Vector3(0.03, 5.6, 0)), Color(0.36, 0.55, 0.3), true)
		return m.commit())

## Tall narrow cypress-like tree (v1.5), for skyline variety.
static func poplar() -> ArrayMesh:
	return _cached("poplar", func():
		var m := Mesher.new()
		m.add(Models.cyl(0.1, 0.2, 2.0, 6), _xf(Vector3(0, 1.0, 0)), Color(0.32, 0.23, 0.15), true)
		var lo := Color(0.07, 0.18, 0.08)
		var hi := Color(0.3, 0.47, 0.18)
		var blobs := [[0, 2.4, 0, 1.0, 1.15], [0.15, 3.4, 0.1, 0.95, 1.25], [-0.1, 4.4, -0.05, 0.82, 1.2], [0.05, 5.3, 0.1, 0.62, 1.15], [0, 6.0, 0, 0.38, 1.2]]
		for bl in blobs:
			var k: float = (bl[1] - 2.4) / 3.6
			m.add(_sphere(1.0, 7, 5), Transform3D(Basis(Vector3.UP, bl[1]).scaled(Vector3(bl[3], bl[3] * bl[4], bl[3])), Vector3(bl[0], bl[1], bl[2])),
				lo.lerp(Color(0.12, 0.27, 0.1), k), true, 0.0, 0.2, hi.lerp(Color(0.42, 0.58, 0.24), k))
		return m.commit())

## variant: "green", "gold" (autumn), "blossom" (pink).
## v1.5: a clumpy crown of many leaf clusters on visible branches; lower clusters are darker (shade).
static func round_tree(variant: String) -> ArrayMesh:
	return _cached("round_" + variant, func():
		var lo := Color(0.08, 0.2, 0.08)
		var hi := Color(0.32, 0.5, 0.17)
		var lo_top := Color(0.14, 0.3, 0.1)
		var hi_top := Color(0.48, 0.64, 0.24)
		if variant == "gold":
			lo = Color(0.24, 0.15, 0.06)
			hi = Color(0.56, 0.38, 0.14)
			lo_top = Color(0.34, 0.23, 0.08)
			hi_top = Color(0.74, 0.56, 0.24)
		elif variant == "blossom":
			lo = Color(0.5, 0.26, 0.38)
			hi = Color(0.9, 0.62, 0.74)
			lo_top = Color(0.66, 0.4, 0.52)
			hi_top = Color(1.0, 0.86, 0.92)
		var bark := Color(0.34, 0.24, 0.16)
		var m := Mesher.new()
		m.add(Models.cyl(0.16, 0.3, 2.7, 7), _xf(Vector3(0, 1.35, 0)), bark, true, 0.0, 0.05)
		m.add(Models.cyl(0.3, 0.48, 0.32, 7), _xf(Vector3(0, 0.16, 0)), bark.darkened(0.2), true, 0.0, 0.1)
		for br in [[0.7, 0.0, 2.3], [0.75, 2.2, 2.5], [0.65, 4.2, 2.2]]:
			var b := Basis(Vector3.UP, br[1]) * Basis(Vector3(0, 0, 1), br[0])
			m.add(Models.cyl(0.05, 0.11, 1.4, 5), Transform3D(b, Vector3(0, br[2], 0) + b * Vector3(0, 0.7, 0)), bark, true)
		var blobs := [[0, 3.3, 0, 1.45], [1.15, 2.9, 0.3, 1.0], [-0.95, 3.0, -0.45, 1.05], [0.2, 2.8, 1.05, 0.95],
			[-0.3, 2.75, -1.1, 0.9], [0.75, 3.75, -0.7, 0.95], [-0.8, 3.85, 0.6, 0.9], [0.1, 4.45, 0.1, 1.0],
			[0.95, 4.1, 0.75, 0.7], [-0.6, 4.6, -0.4, 0.7], [0.35, 5.05, -0.2, 0.55]]
		for bl in blobs:
			var k: float = clampf((bl[1] - 2.75) / 2.3, 0.0, 1.0)
			m.add(_sphere(bl[3], 7, 5), _xf(Vector3(bl[0], bl[1], bl[2]), bl[0] * 2.0, Vector3(1.0, 0.85, 1.0)),
				lo.lerp(lo_top, k), true, 0.0, 0.3, hi.lerp(hi_top, k))
		return m.commit())

static func bush() -> ArrayMesh:
	return _cached("bush", func():
		var m := Mesher.new()
		var lo := Color(0.07, 0.19, 0.08)
		var hi := Color(0.3, 0.48, 0.19)
		for bl in [[0, 0.5, 0, 0.75], [0.6, 0.38, 0.2, 0.55], [-0.55, 0.4, -0.15, 0.6], [0.1, 0.35, -0.55, 0.5]]:
			m.add(_sphere(bl[3], 7, 4), _xf(Vector3(bl[0], bl[1], bl[2])), lo, true, 0.0, 0.25, hi)
		return m.commit())

## variant 0..2: grey stones with a hint of moss on top (variant 2 = mossy)
static func rock(variant: int) -> ArrayMesh:
	return _cached("rock_%d" % variant, func():
		var m := Mesher.new()
		var lo := Color(0.33, 0.32, 0.3)
		var hi := Color(0.6, 0.58, 0.54)
		if variant == 2:
			hi = Color(0.38, 0.5, 0.26)
		var segs: int = [7, 8, 6][variant]
		var off := Vector3(variant * 3.1, 0, variant * 1.7)   # different jitter per variant
		var s := _sphere(1.0, segs, 5)
		var xf := Transform3D(Basis(), off)
		var tmp := Mesher.new()
		tmp.add(s, xf, lo, true, 0.0, 0.32, hi)
		# move back to the origin
		for i in tmp.verts.size():
			tmp.verts[i] -= off
		return tmp.commit())

static func grass_tuft() -> ArrayMesh:
	return _cached("tuft", func():
		var m := Mesher.new()
		# v1.5: the base matches the ground colour so tufts blend in (they used to read as dark spikes)
		var base := Color(0.2, 0.36, 0.12)
		var tip := Color(0.52, 0.68, 0.27)
		for i in 11:
			var a := i * 2.4 + randf() * 0.4
			var r := randf_range(0.02, 0.22)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.035
			var h := randf_range(0.26, 0.5)
			var lean := Vector3(cos(a), 0, sin(a)) * randf_range(0.06, 0.16)
			m.add_tri(p - side, p + side, p + lean + Vector3(0, h, 0), base, base, tip)
		return m.commit())

## Tall brush grass you can hide in (v0.6): a dense clump of long blades.
static func tall_grass() -> ArrayMesh:
	return _cached("tallgrass", func():
		var m := Mesher.new()
		var base := Color(0.17, 0.34, 0.1)    # v1.5: lusher, less black at the roots
		var tip := Color(0.62, 0.8, 0.3)
		for i in 20:
			var a := i * 2.4 + randf() * 0.5
			var r := randf_range(0.05, 0.45)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var side := Vector3(-sin(a), 0, cos(a)) * randf_range(0.07, 0.11)
			var h := randf_range(1.5, 2.6)
			var lean := Vector3(cos(a), 0, sin(a)) * randf_range(0.2, 0.55)
			var mid := p + lean * 0.4 + Vector3(0, h * 0.55, 0)
			var midc := base.lerp(tip, 0.55)
			m.add_tri(p - side, p + side, mid + side * 0.6, base, base, midc)
			m.add_tri(p - side, mid + side * 0.6, mid - side * 0.6, base, midc, midc)
			m.add_tri(mid - side * 0.6, mid + side * 0.6, p + lean + Vector3(0, h, 0), midc, midc, tip)
		return m.commit())

## Little five-petal flower; colour comes from the instance tint.
static func flower() -> ArrayMesh:
	return _cached("flower", func():
		var m := Mesher.new()
		var stem := Color(0.2, 0.35, 0.12)
		m.add_tri(Vector3(-0.015, 0, 0), Vector3(0.015, 0, 0), Vector3(0, 0.24, 0), stem, stem, stem)
		var c := Vector3(0, 0.24, 0)
		var white := Color(1, 1, 1)
		var mid := Color(1, 0.92, 0.5)
		for i in 5:
			var a := i * TAU / 5.0
			var p1 := c + Vector3(cos(a - 0.35), 0.01, sin(a - 0.35)) * 0.13
			var p2 := c + Vector3(cos(a + 0.35), 0.01, sin(a + 0.35)) * 0.13
			m.add_tri(c, p1, p2, mid, white, white)
		return m.commit())

static func lily() -> ArrayMesh:
	return _cached("lily", func():
		var m := Mesher.new()
		var g := Color(0.2, 0.45, 0.17)
		var g2 := Color(0.3, 0.56, 0.22)
		var n := 10
		for i in n - 1:   # one wedge missing = the lily notch
			var a0 := i * TAU / n
			var a1 := (i + 1) * TAU / n
			m.add_tri(Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)) * 0.7, Vector3(cos(a0), 0, sin(a0)) * 0.7, g2, g, g)
		return m.commit())

## Multimesh helper that splits instances into spatial chunks so off-screen chunks are culled.
static func scatter(parent: Node3D, mesh: Mesh, mat: Material, xforms: Array, colors: Array = [], shadows := true, chunk := 50.0) -> void:
	if xforms.is_empty():
		return
	var buckets: Dictionary = {}
	for i in xforms.size():
		var o: Vector3 = (xforms[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / chunk), floori(o.z / chunk))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)
	for key in buckets:
		var ids: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for j in ids.size():
			mm.set_instance_transform(j, xforms[ids[j]])
			if mm.use_colors:
				mm.set_instance_color(j, colors[ids[j]])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
