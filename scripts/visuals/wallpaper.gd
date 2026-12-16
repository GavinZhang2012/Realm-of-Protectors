class_name Wallpaper
## v1.5 debug / marketing: `-- --play --wallpaper=out.png` turns a running match into key art.
## The whole battlefield becomes a floating island above a sea of clouds, ringed by stone peaks,
## with a team fight on mid and a line-up of Protectors on a rock ledge in front of the camera.

const HEROES_FRONT := ["iskra", "morwen", "brakka", "lyra", "vex"]

static var _rng := RandomNumberGenerator.new()

static func build(g) -> void:
	_rng.seed = 7
	var root := Node3D.new()
	root.name = "Wallpaper"
	g.add_child(root)
	if g.hud:
		g.hud.visible = false
	_sky_and_light(g)
	_island(root)
	_peaks(root)
	_cloud_sea(root)
	_cloud_ring(root)
	_teamfight(g)
	var cam := Camera3D.new()
	cam.fov = 52.0
	cam.far = 3000.0
	root.add_child(cam)
	cam.position = Vector3(-150, 108, 205)
	cam.look_at(Vector3(22, -18, -22))
	cam.make_current()
	_ledge(root, cam)
	if "--wallpaper-title" in OS.get_cmdline_user_args():
		_title(root)

# ------------------------------------------------------------------ sky, light, air
static func _sky_and_light(g) -> void:
	var env: Environment = g.world.env
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.45, 0.85)
	sm.sky_horizon_color = Color(0.72, 0.84, 0.96)
	sm.ground_horizon_color = Color(0.83, 0.9, 0.97)
	sm.ground_bottom_color = Color(0.55, 0.68, 0.82)
	sm.sun_angle_max = 20.0
	env.sky.sky_material = sm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.5
	# distance haze: far peaks fade into the sky, the island stays crisp
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.68, 0.79, 0.92)
	env.fog_depth_begin = 420.0
	env.fog_depth_end = 1500.0
	env.fog_depth_curve = 1.0
	env.fog_density = 0.55
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.0
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.08
	var sun: DirectionalLight3D = g.world.sun
	sun.rotation_degrees = Vector3(-38, -58, 0)
	sun.light_energy = 1.45
	sun.light_color = Color(1.0, 0.9, 0.74)
	sun.directional_shadow_max_distance = 520.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2

static func _mat(c: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

# ------------------------------------------------------------------ the floating island
static func _island(root: Node3D) -> void:
	var half := WorldBuilder.HALF
	var rock := _mat(Color(0.43, 0.39, 0.34))
	var rock2 := _mat(Color(0.34, 0.31, 0.28))
	var earth := _mat(Color(0.36, 0.27, 0.18))
	# a thin layer of earth right under the grass, then a big rocky body tapering down
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(half * 2.0 + 1.0, 6.0, half * 2.0 + 1.0)
	top.mesh = bm
	top.material_override = earth
	top.position = Vector3(0, -3.05, 0)
	root.add_child(top)
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.radial_segments = 4
	cm.rings = 1
	cm.top_radius = half * 1.414 + 2.0
	cm.bottom_radius = half * 0.55
	cm.height = 70.0
	body.mesh = cm
	body.material_override = rock
	body.rotation_degrees = Vector3(0, 45, 0)
	body.position = Vector3(0, -6.0 - 35.0, 0)
	root.add_child(body)
	# jagged chunks all along the cliff faces, and stalactite spikes hanging underneath
	for side in 4:
		for k in 26:
			var t := (k + 0.5) / 26.0 * 2.0 - 1.0
			var along := t * half
			var depth := _rng.randf_range(4.0, 46.0)
			var inset := (depth / 70.0) * (half - half * 0.39) + _rng.randf_range(-2.0, 1.0)
			var p := Vector3(along, -6.0 - depth, half - inset)
			p = p.rotated(Vector3.UP, side * PI * 0.5)
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(_rng.randf_range(6, 16), _rng.randf_range(6, 18), _rng.randf_range(5, 10))
			mi.mesh = b
			mi.material_override = rock if _rng.randf() < 0.6 else rock2
			mi.position = p
			mi.rotation = Vector3(_rng.randf_range(-0.4, 0.4), side * PI * 0.5 + _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.5, 0.5))
			root.add_child(mi)
	for k in 40:
		var spike := MeshInstance3D.new()
		var sc := CylinderMesh.new()
		sc.radial_segments = 5
		sc.top_radius = _rng.randf_range(6, 16)
		sc.bottom_radius = 0.0
		sc.height = _rng.randf_range(16, 48)
		spike.mesh = sc
		spike.material_override = rock2 if k % 2 == 0 else rock
		var r := _rng.randf_range(0.0, half * 0.75)
		var a := _rng.randf() * TAU
		spike.position = Vector3(cos(a) * r, -70.0 - sc.height * 0.4 + _rng.randf_range(0, 20), sin(a) * r)
		spike.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
		root.add_child(spike)

# ------------------------------------------------------------------ stone peaks around it
static func _peaks(root: Node3D) -> void:
	var rocks := [_mat(Color(0.24, 0.24, 0.23)), _mat(Color(0.19, 0.2, 0.21)), _mat(Color(0.29, 0.26, 0.22))]
	var greens := [_mat(Color(0.15, 0.24, 0.13)), _mat(Color(0.13, 0.26, 0.12))]
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 400:
		tries += 1
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(175.0, 520.0)
		var base := Vector3(cos(a) * d, -130.0, sin(a) * d)
		# keep the camera's side of the island open
		if base.x < 0.0 and base.z > 0.0 and d < 420.0:
			continue
		placed += 1
		var h := _rng.randf_range(150.0, 250.0)
		var r := _rng.randf_range(16.0, 30.0)
		var y := base.y
		var top := base
		# a craggy column: stacked, offset, slowly narrowing blocks
		var segs := 6
		for s in segs:
			var k := float(s) / segs
			var rr := r * (1.0 - k * 0.7)
			var sh := h / segs
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.radial_segments = 5
			cm.rings = 1
			cm.bottom_radius = rr
			cm.top_radius = rr * _rng.randf_range(0.65, 0.9)
			cm.height = sh * 1.25
			mi.mesh = cm
			mi.material_override = rocks[_rng.randi() % rocks.size()]
			top = Vector3(base.x + _rng.randf_range(-0.12, 0.12) * r, y + sh * 0.6, base.z + _rng.randf_range(-0.12, 0.12) * r)
			mi.position = top
			mi.rotation = Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))
			root.add_child(mi)
			# side ledges
			if s > 0 and _rng.randf() < 0.6:
				var lj := MeshInstance3D.new()
				var lb := BoxMesh.new()
				lb.size = Vector3(rr * 0.9, sh * 0.5, rr * 0.7)
				lj.mesh = lb
				lj.material_override = rocks[_rng.randi() % rocks.size()]
				var la := _rng.randf() * TAU
				lj.position = top + Vector3(cos(la) * rr * 0.7, _rng.randf_range(-0.3, 0.2) * sh, sin(la) * rr * 0.7)
				lj.rotation = Vector3(_rng.randf_range(-0.3, 0.3), la, _rng.randf_range(-0.3, 0.3))
				root.add_child(lj)
			y += sh
		# trees and moss on the summit
		var tr := r * 0.3
		for t in _rng.randi_range(3, 6):
			var tree := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.0
			tc.bottom_radius = _rng.randf_range(2.6, 4.2)
			tc.height = _rng.randf_range(8, 14)
			tc.radial_segments = 7
			tree.mesh = tc
			tree.material_override = greens[t % 2]
			tree.position = Vector3(top.x + _rng.randf_range(-tr, tr), y - 2.0 + tc.height * 0.5, top.z + _rng.randf_range(-tr, tr))
			root.add_child(tree)
# ------------------------------------------------------------------ clouds
static func _cloud_mat(alpha := 0.92, tint := Color(1, 1, 1)) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, depth_draw_never, diffuse_lambert_wrap, specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.9;
void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint.rgb;
	EMISSION = vec3(0.42, 0.48, 0.58) * (0.5 + 0.5 * (1.0 - rim));
	ALPHA = alpha * smoothstep(0.0, 0.55, rim);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("alpha", alpha)
	return m

## One puffy cumulus: a cluster of overlapping flattened spheres.
static func _puff(root: Node3D, at: Vector3, size: float, mat: Material) -> void:
	for k in _rng.randi_range(6, 11):
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := size * _rng.randf_range(0.45, 1.0)
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 20
		sm.rings = 10
		mi.mesh = sm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at + Vector3(_rng.randf_range(-1.4, 1.4) * size, _rng.randf_range(-0.2, 0.45) * size, _rng.randf_range(-1.4, 1.4) * size)
		mi.scale = Vector3(1.0, _rng.randf_range(0.5, 0.75), 1.0)
		root.add_child(mi)

static func _cloud_sea(root: Node3D) -> void:
	# a soft noisy blanket far below, then rows of puffs on top of it
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D noise : repeat_enable;
uniform float scale = 0.0016;
uniform float cut = 0.38;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = texture(noise, wp.xz * scale).r * 0.7 + texture(noise, wp.xz * scale * 3.1 + 0.3).r * 0.3;
	float a = smoothstep(cut, cut + 0.25, n);
	ALBEDO = mix(vec3(0.78, 0.85, 0.94), vec3(1.0), smoothstep(cut, 0.9, n));
	ALPHA = a * 0.95;
}
"""
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 5
	nt.noise = fn
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("noise", nt)
	for layer in 3:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(4000, 4000)
		mi.mesh = pm
		var m2: ShaderMaterial = sm.duplicate()
		m2.set_shader_parameter("cut", 0.3 + layer * 0.08)
		m2.set_shader_parameter("scale", 0.0016 * (1.0 + layer * 0.6))
		mi.material_override = m2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(layer * 37.0, -105.0 + layer * 14.0, layer * 23.0)
		root.add_child(mi)
	var cm := _cloud_mat(0.95)
	for k in 70:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(150.0, 700.0)
		_puff(root, Vector3(cos(a) * d, _rng.randf_range(-85.0, -55.0), sin(a) * d), _rng.randf_range(18.0, 40.0), cm)

## Clouds wrapping the island's edges and drifting past the corners, like in a painting.
static func _cloud_ring(root: Node3D) -> void:
	var half := WorldBuilder.HALF
	var cm := _cloud_mat(0.9)
	var thin := _cloud_mat(0.55)
	for k in 22:
		var t := _rng.randf() * 4.0
		var side := int(t)
		var along := (t - side) * 2.0 - 1.0
		var p := Vector3(along * half * 1.05, 0, half + _rng.randf_range(4.0, 26.0)).rotated(Vector3.UP, side * PI * 0.5)
		p.y = _rng.randf_range(-48.0, -26.0)
		_puff(root, p, _rng.randf_range(9.0, 20.0), cm)

# ------------------------------------------------------------------ Protectors
## The match's own heroes, posed in a clash at the mid-lane bridge, a bit bigger so they read from far away.
static func _teamfight(g) -> void:
	var spots_b := [Vector3(-9, 0, 7), Vector3(-5, 0, 11), Vector3(-12, 0, 2), Vector3(-3, 0, 4)]
	var spots_r := [Vector3(7, 0, -6), Vector3(3, 0, -10), Vector3(10, 0, -2), Vector3(2, 0, -3)]
	var ib := 0
	var ir := 0
	for h in g.heroes:
		var p: Vector3
		if h.team == 0:
			p = spots_b[ib % spots_b.size()]
			ib += 1
		else:
			p = spots_r[ir % spots_r.size()]
			ir += 1
		h.teleport(p)
		h.position = p
		if h.model:
			h.model.scale = Vector3.ONE * 2.2
			var to: Vector3 = -p
			h.model.rotation.y = atan2(to.x, to.z)
	# a burst of magic in the middle of the fight
	var glow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 3.5
	sm.height = 7.0
	glow.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.8, 0.4, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.3)
	m.emission_energy_multiplier = 4.0
	glow.material_override = m
	glow.position = Vector3(0, 2.5, 0)
	g.add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.4)
	light.light_energy = 6.0
	light.omni_range = 26.0
	light.position = Vector3(0, 5, 0)
	g.add_child(light)

## A floating rock in front of the camera with five Protectors standing on it.
static func _ledge(root: Node3D, cam: Camera3D) -> void:
	var fwd := -cam.global_transform.basis.z
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	var right := flat.cross(Vector3.UP).normalized()
	var c := cam.global_position + flat * 19.0 - right * 10.5 + Vector3(0, -11.0, 0)
	var rock := _mat(Color(0.3, 0.27, 0.24))
	var grass := _mat(Color(0.2, 0.33, 0.13))
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.radial_segments = 9
	tm.top_radius = 6.4
	tm.bottom_radius = 6.0
	tm.height = 1.2
	top.mesh = tm
	top.material_override = grass
	top.position = c + Vector3(0, -0.6, 0)
	root.add_child(top)
	var under := MeshInstance3D.new()
	var um := CylinderMesh.new()
	um.radial_segments = 7
	um.top_radius = 6.2
	um.bottom_radius = 0.5
	um.height = 16.0
	under.mesh = um
	under.material_override = rock
	under.position = c + Vector3(0, -9.2, 0)
	root.add_child(under)
	for k in 8:
		var chunk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(_rng.randf_range(1.4, 2.6), _rng.randf_range(1.5, 3.2), _rng.randf_range(1.4, 2.6))
		chunk.mesh = bm
		chunk.material_override = rock
		var a := k * TAU / 8.0 + 0.3
		chunk.position = c + Vector3(cos(a) * 5.6, -2.0, sin(a) * 5.6)
		chunk.rotation = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
		root.add_child(chunk)
	for k in 5:
		var tree := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = 0.0
		tc.bottom_radius = _rng.randf_range(0.9, 1.4)
		tc.height = _rng.randf_range(3.5, 5.5)
		tc.radial_segments = 7
		tree.mesh = tc
		tree.material_override = _mat(Color(0.14, 0.3, 0.13))
		var ta := 0.35 + k * 0.42
		tree.position = c + (right * cos(ta) + flat * sin(ta)) * 5.2 + Vector3(0, tc.height * 0.5, 0)
		root.add_child(tree)
	_puff(root, c + Vector3(0, -12, 0) + right * 4.0, 7.0, _cloud_mat(0.85))
	_puff(root, c + Vector3(0, -10, 0) - right * 6.0, 6.0, _cloud_mat(0.85))
	# the line-up: a shallow arc, the middle one a step forward
	var n := HEROES_FRONT.size()
	for i in n:
		var pid: String = HEROES_FRONT[i]
		var pd: Dictionary = Protectors.LIST[pid]
		Models.no_ring = true
		var m := Models.hero(pd, 0, {})
		Models.no_ring = false
		var off := float(i) - (n - 1) * 0.5
		var p := c + right * off * 2.5 + flat * (1.4 - absf(off) * 0.6)
		m.position = p
		m.scale = Vector3.ONE * 1.75
		var to := cam.global_position - p
		var look := Vector3(-p.x, 0, -p.z)
		# looking out over the realm, turned a little toward us so we see their faces
		m.rotation.y = lerp_angle(atan2(look.x, look.z), atan2(to.x, to.z), 0.72)
		root.add_child(m)
		_pose(m, i)

## Simple heroic poses: raise the weapon arm or spread the arms.
static func _pose(m: Node3D, i: int) -> void:
	var al: Node3D = m.get_node_or_null("ArmL")
	var ar: Node3D = m.get_node_or_null("ArmR")
	match i % 5:
		0:
			if ar: ar.rotation = Vector3(-0.9, 0, 0)
		1:
			if al: al.rotation = Vector3(-1.3, 0, 0)
		2:
			if ar: ar.rotation = Vector3(-2.3, 0, 0.2)
		3:
			if al: al.rotation = Vector3(-1.4, 0, 0)
			if ar: ar.rotation = Vector3(-0.5, 0, 0)
		4:
			if ar: ar.rotation = Vector3(-1.1, 0, -0.3)

## Optional game title in the top-left corner (--wallpaper-title).
static func _title(root: Node3D) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	root.add_child(layer)
	var v := VBoxContainer.new()
	v.position = Vector2(70, 50)
	v.add_theme_constant_override("separation", -6)
	layer.add_child(v)
	var t := UITheme.title("Realm of Protectors", 92, UITheme.GOLD_BRIGHT)
	t.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04))
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	t.add_theme_constant_override("shadow_offset_y", 6)
	v.add_child(t)
	var s := Label.new()
	s.text = "Three lanes. One jungle. One Core to protect."
	s.add_theme_font_size_override("font_size", 30)
	s.add_theme_color_override("font_color", Color(1, 1, 1))
	s.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.15))
	s.add_theme_constant_override("outline_size", 10)
	v.add_child(s)
