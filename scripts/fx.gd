class_name FX
extends Node3D
## Visual effects. Most use additive "light" blending so they glow (and bloom on Medium/High).
## Every effect cleans itself up.

var game
var numbers: Array = []   # floating combat text: {pos, text, color, t, size}

static func _hdr(c: Color, k: float, a: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, a)

func _fade_and_free(node: Node3D, m: StandardMaterial3D, dur: float, grow: float = 1.0) -> void:
	var tw := node.create_tween()
	tw.set_parallel(true)
	var c := m.albedo_color
	tw.tween_property(m, "albedo_color", Color(c.r, c.g, c.b, 0.0), dur).set_ease(Tween.EASE_IN)
	if grow != 1.0:
		tw.tween_property(node, "scale", node.scale * grow, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(node.queue_free)

func _mesh(mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi

func _disc(pos: Vector3, r: float, c: Color, h: float = 0.08, additive := false, soft := false) -> MeshInstance3D:
	var mesh: Mesh
	var m := Models.fx_mat(c, additive)
	if soft:
		var q := QuadMesh.new()
		q.size = Vector2(r * 2.0, r * 2.0)
		q.orientation = PlaneMesh.FACE_Y
		mesh = q
		m.albedo_texture = Props.soft_dot()
	else:
		mesh = Models.cyl(r, r, 0.04, 40)
	return _mesh(mesh, m, Vector3(pos.x, h, pos.z))

## One-shot burst of glowing sparks.
func sparks(pos: Vector3, c: Color, amount := 14, speed := 7.0, life := 0.5, size := 0.22, up := true) -> void:
	if Global.quality == 0:
		amount = maxi(4, amount / 3)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP if up else Vector3(0, 0.3, 0)
	p.spread = 65.0 if up else 180.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.0
	p.mesh = Props.particle_mesh(size)
	p.color = _hdr(c, 1.6, 1.0)
	p.color_ramp = Props.fade_ramp()
	p.local_coords = false
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3, false).timeout.connect(p.queue_free)

func ring(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var m := Models.fx_mat(_hdr(c, 1.5, 0.95), true)
	var mi := _mesh(Models.torus(r * 0.86, r), m, Vector3(pos.x, 0.15, pos.z))
	_fade_and_free(mi, m, dur, 1.25)
	var g := _disc(pos, r * 1.2, _hdr(c, 1.0, 0.35), 0.1, true, true)
	_fade_and_free(g, g.material_override, dur * 0.8, 1.1)

## Expanding shockwave ring on the ground.
func shockwave(pos: Vector3, r: float, c: Color, dur := 0.5) -> void:
	var m := Models.fx_mat(_hdr(c, 1.6, 0.9), true)
	var mi := _mesh(Models.torus(0.8, 1.0), m, Vector3(pos.x, 0.2, pos.z))
	mi.scale = Vector3.ONE * r * 0.25
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r, 1.0, r), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

func blast(pos: Vector3, r: float, c: Color, snd := true) -> void:
	if snd:
		Global.sound("explode", pos, -6.0 + minf(5.0, r))
	var mi := _disc(pos, r * 1.1, _hdr(c, 1.3, 0.6), 0.12, true, true)
	_fade_and_free(mi, mi.material_override, 0.5, 1.15)
	shockwave(pos, r, c, 0.45)
	burst(pos + Vector3(0, 0.9, 0), c, r * 0.45)
	sparks(pos + Vector3(0, 0.6, 0), c, int(clampf(r * 6.0, 10.0, 40.0)), 6.0 + r, 0.6, 0.28)
	flare(pos + Vector3(0, 1.0, 0), c, r * 2.6, 0.4)
	light_flash(pos, c, 2.5 + r * 0.4, r * 2.5 + 4.0, 0.35)
	if r >= 2.5:
		scorch(pos, r * 0.8, 2.5)

func burst(pos: Vector3, c: Color, size: float) -> void:
	var m := Models.fx_mat(_hdr(c, 1.8, 0.75), true)
	var mi := _mesh(Models.sphere(size, 14), m, pos)
	mi.scale = Vector3.ONE * 0.35
	_fade_and_free(mi, m, 0.35, 3.2)
	var h := _mesh(QuadMesh.new(), Props.glow_material(_hdr(c, 1.2, 0.6), true), pos)
	(h.mesh as QuadMesh).size = Vector2(size * 4.0, size * 4.0)
	_fade_and_free(h, h.material_override, 0.4, 1.4)

## Small flash where a basic attack lands.
func impact(pos: Vector3, c: Color, size := 0.5) -> void:
	var h := _mesh(QuadMesh.new(), Props.glow_material(_hdr(c, 1.6, 0.9), true), pos)
	(h.mesh as QuadMesh).size = Vector2(size * 2.5, size * 2.5)
	h.scale = Vector3.ONE * 0.5
	_fade_and_free(h, h.material_override, 0.18, 2.0)
	sparks(pos, c, 6, 5.0, 0.3, 0.16, false)
	flare(pos, c, size * 3.2, 0.2)

## Warning circle that fills up until the effect lands.
func telegraph(pos: Vector3, r: float, c: Color, dur: float) -> void:
	rune(pos, r, c, maxf(0.3, dur) + 0.15, 0.8, 0.1)
	var outer := _disc(pos, r, Color(c.r, c.g, c.b, 0.14), 0.07)
	var edge := _mesh(Models.torus(r * 0.95, r), Models.fx_mat(_hdr(c, 1.3, 0.85), true), Vector3(pos.x, 0.09, pos.z))
	var inner := _disc(pos, r, Color(c.r, c.g, c.b, 0.3), 0.09)
	inner.scale = Vector3(0.05, 1, 0.05)
	var tw := inner.create_tween()
	tw.tween_property(inner, "scale", Vector3.ONE, maxf(0.05, dur)).set_ease(Tween.EASE_IN)
	tw.tween_callback(inner.queue_free)
	for n in [outer, edge]:
		var tw2 := (n as Node).create_tween()
		tw2.tween_interval(maxf(0.05, dur))
		tw2.tween_callback(n.queue_free)

## Lasting damage zone (e.g. Witchfire Storm).
func zone(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var mi := _disc(pos, r, Color(c.r, c.g, c.b, 0.28), 0.1)
	var edge := _mesh(Models.torus(r * 0.94, r), Models.fx_mat(_hdr(c, 1.5, 0.8), true), Vector3(pos.x, 0.12, pos.z))
	var glow := _disc(pos, r * 1.2, _hdr(c, 1.0, 0.3), 0.11, true, true)
	var spin_tw := edge.create_tween().set_loops()
	spin_tw.tween_property(edge, "rotation:y", TAU, 2.0).as_relative()
	for n in [mi, edge, glow]:
		var tw := (n as Node).create_tween()
		tw.tween_interval(dur)
		tw.tween_callback(n.queue_free)
	var steps := int(dur / 0.25)
	for i in steps:
		var off := Vector3(randf_range(-r, r) * 0.7, 0, randf_range(-r, r) * 0.7)
		var p := pos + off + Vector3(0, 0.5, 0)
		var t := get_tree().create_timer(i * 0.25, false)
		var cb := func():
			if is_inside_tree():
				burst(p, c, 0.6)
		t.timeout.connect(cb)
	var pp := CPUParticles3D.new()
	pp.amount = 30
	pp.lifetime = 0.9
	pp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	pp.emission_sphere_radius = r * 0.8
	pp.direction = Vector3.UP
	pp.spread = 15.0
	pp.initial_velocity_min = 2.0
	pp.initial_velocity_max = 4.0
	pp.gravity = Vector3.ZERO
	pp.mesh = Props.particle_mesh(0.3)
	pp.color = _hdr(c, 1.5, 1.0)
	pp.color_ramp = Props.fade_ramp()
	pp.position = Vector3(pos.x, 0.3, pos.z)
	pp.scale = Vector3(1, 0.1, 1)
	add_child(pp)
	var tp := pp.create_tween()
	tp.tween_interval(dur)
	tp.tween_callback(func(): pp.emitting = false)
	tp.tween_interval(1.0)
	tp.tween_callback(pp.queue_free)

## Wedge shape for cone abilities.
func fan(origin: Vector3, dir: Vector3, r: float, angle_deg: float, c: Color, dur: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var base := atan2(dir.x, dir.z)
	var half := deg_to_rad(angle_deg) * 0.5
	for i in segs:
		var a0 := base - half + (2.0 * half) * i / segs
		var a1 := base - half + (2.0 * half) * (i + 1) / segs
		st.set_color(Color(1, 1, 1, 0.15))
		st.add_vertex(Vector3.ZERO)
		st.set_color(Color(1, 1, 1, 1))
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * r)
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * r)
	var m := Models.fx_mat(_hdr(c, 1.4, 0.6), true)
	m.vertex_color_use_as_albedo = true
	var mi := _mesh(st.commit(), m, Vector3(origin.x, 0.2, origin.z))
	mi.scale = Vector3(0.6, 1, 0.6)
	_fade_and_free(mi, m, dur, 1.6)

func beam(a: Vector3, b: Vector3, c: Color) -> void:
	var blen := a.distance_to(b)
	var up := (b - a).normalized()
	var basis_x := up.cross(Vector3(0, 0, 1))
	if basis_x.length() < 0.01:
		basis_x = up.cross(Vector3(1, 0, 0))
	basis_x = basis_x.normalized()
	var basis_z := basis_x.cross(up).normalized()
	for layer in [[0.12, 2.0, 1.0], [0.4, 1.2, 0.45]]:
		var m := Models.fx_mat(_hdr(c, layer[1], layer[2]), true)
		var mi := _mesh(Models.cyl(layer[0], layer[0], blen, 8), m, (a + b) * 0.5)
		mi.basis = Basis(basis_x, up, basis_z)
		_fade_and_free(mi, m, 0.35)
	sparks(b, c, 10, 5.0, 0.35, 0.2)

func trail(a: Vector3, b: Vector3, c: Color) -> void:
	for i in 6:
		var p := a.lerp(b, i / 5.0) + Vector3(0, 1.0, 0)
		var t := get_tree().create_timer(i * 0.04, false)
		var cb := func():
			if is_inside_tree():
				burst(p, c, 0.45)
		t.timeout.connect(cb)

## Crossing blade arcs on a target (single-target strikes).
func slash(pos: Vector3, c: Color) -> void:
	Global.sound("slash", pos)
	var base := randf() * TAU
	for i in 2:
		var d := Vector3(sin(base + i * 1.6), 0, cos(base + i * 1.6))
		swoosh(pos + Vector3(0, 1.3, 0), d, 1.9, c.lightened(0.3), 200.0, 0.24, 55.0 if i == 0 else -55.0, 0.55)
	impact(pos + Vector3(0, 1.3, 0), c.lightened(0.4), 1.2)
	flare(pos + Vector3(0, 1.3, 0), c, 4.0, 0.3)
	light_flash(pos, c, 2.5, 7.0, 0.25)
	sparks(pos + Vector3(0, 1.2, 0), c, 14, 7.0, 0.4, 0.2, false)

# ================================================================== new effects (v0.5)
static var _crescents: Dictionary = {}

## Crescent ribbon mesh: bright at the leading edge, fading toward the tail and the inner rim.
static func _crescent(arc_deg: float, width: float) -> ArrayMesh:
	var key := "%d_%.2f" % [int(arc_deg), width]
	if _crescents.has(key):
		return _crescents[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	var half := deg_to_rad(arc_deg) * 0.5
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var a0 := -half + 2.0 * half * t0
		var a1 := -half + 2.0 * half * t1
		var w0 := width * (0.25 + 0.75 * sin(t0 * PI * 0.5 + 0.0001))
		var w1 := width * (0.25 + 0.75 * sin(t1 * PI * 0.5 + 0.0001))
		var o0 := Vector3(sin(a0), 0, cos(a0))
		var o1 := Vector3(sin(a1), 0, cos(a1))
		var co0 := Color(1, 1, 1, t0 * t0)
		var co1 := Color(1, 1, 1, t1 * t1)
		var ci0 := Color(1, 1, 1, 0)
		var ci1 := Color(1, 1, 1, 0)
		# outer edge at radius 1, inner edge at 1 - w
		st.set_color(co0); st.add_vertex(o0)
		st.set_color(co1); st.add_vertex(o1)
		st.set_color(ci0); st.add_vertex(o0 * (1.0 - w0))
		st.set_color(co1); st.add_vertex(o1)
		st.set_color(ci1); st.add_vertex(o1 * (1.0 - w1))
		st.set_color(ci0); st.add_vertex(o0 * (1.0 - w0))
	var m := st.commit()
	_crescents[key] = m
	return m

## Sweeping blade arc (sword swings, cleaves, claw strikes). `tilt` rolls it off the horizontal.
func swoosh(pos: Vector3, dir: Vector3, radius: float, c: Color, arc_deg := 150.0, dur := 0.22, tilt := 0.0, width := 0.45) -> void:
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	var m := Models.fx_mat(_hdr(c, 2.0, 1.0), true)
	m.vertex_color_use_as_albedo = true
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	pivot.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3(0, 0, 1), deg_to_rad(tilt))
	var mi := MeshInstance3D.new()
	mi.mesh = _crescent(arc_deg, width)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * radius
	pivot.add_child(mi)
	var sweep := deg_to_rad(arc_deg) * 0.6
	mi.rotation.y = -sweep
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "rotation:y", sweep * 0.4, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, dur * 1.3).set_ease(Tween.EASE_IN)
	tw.tween_property(mi, "scale", Vector3.ONE * radius * 1.12, dur * 1.3)
	tw.chain().tween_callback(pivot.queue_free)

## Fading see-through copies of a unit along a dash.
func afterimages(u, c: Color, count := 5, interval := 0.045) -> void:
	if u == null or not is_instance_valid(u) or u.model == null:
		return
	# v1.2: copy every part of the rig (body, arms, legs, weapon) in its current pose
	var meshes: Array = u.model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	for i in count:
		var cb := func():
			if not is_instance_valid(u) or u.dead:
				return
			var m := Models.fx_mat(_hdr(c, 1.2, 0.45), true)
			var holder := Node3D.new()
			add_child(holder)
			for src in meshes:
				if not is_instance_valid(src):
					continue
				var g := MeshInstance3D.new()
				g.mesh = (src as MeshInstance3D).mesh
				g.material_override = m
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(g)
				g.global_transform = (src as MeshInstance3D).global_transform
			_fade_and_free(holder, m, 0.35)
		get_tree().create_timer(i * interval, false).timeout.connect(cb)

## Vertical column of light (blinks, Supernova, respawn).
func pillar(pos: Vector3, r: float, c: Color, h := 8.0, dur := 0.5) -> void:
	energy_pillar(pos, r * 1.1, h, c, dur + 0.15)
	var m := Models.fx_mat(_hdr(c, 1.6, 0.7), true)
	var mi := _mesh(Models.cyl(r, r * 1.3, h, 16), m, Vector3(pos.x, h * 0.5, pos.z))
	mi.scale = Vector3(0.3, 1, 0.3)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.2, 1, 1.2), dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	var g := _disc(pos, r * 2.5, _hdr(c, 1.0, 0.5), 0.12, true, true)
	_fade_and_free(g, g.material_override, dur, 1.3)

## Glowing rock that falls from the sky and lands at `pos` after `dur` seconds.
func meteor(pos: Vector3, c: Color, dur: float, size := 0.9) -> void:
	Global.sound("meteor", pos, -4.0)
	var holder := Node3D.new()
	add_child(holder)
	var start := pos + Vector3(-7.0, 24.0, 7.0)
	holder.position = start
	var core := MeshInstance3D.new()
	core.mesh = Models.sphere(size, 10)
	core.material_override = Props.glow_material(_hdr(c, 2.4, 1.0) + Color(0.3, 0.3, 0.3, 0), false)
	holder.add_child(core)
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size * 6.0, size * 6.0)
	h.mesh = q
	h.material_override = Props.glow_material(_hdr(c, 1.4, 0.8), true)
	holder.add_child(h)
	if Global.quality >= 1:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 0.45
		p.local_coords = false
		p.spread = 180.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 2.0
		p.gravity = Vector3.ZERO
		p.mesh = Props.particle_mesh(size * 1.4)
		p.color = _hdr(c, 1.6, 1.0)
		p.color_ramp = Props.fade_ramp()
		holder.add_child(p)
	var tw := holder.create_tween()
	tw.tween_property(holder, "position", pos + Vector3(0, 0.5, 0), maxf(0.1, dur)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(holder.queue_free)

## Thorny spikes erupt from the ground (roots / snares).
func spikes(pos: Vector3, r: float, c: Color) -> void:
	Global.sound("roots", pos)
	var n := 9 if Global.quality >= 1 else 5
	var col := c.darkened(0.35)
	for i in n:
		var a := TAU * i / n + randf() * 0.4
		var d := r * (0.35 + 0.6 * randf()) if i > 0 else 0.0
		var sp := MeshInstance3D.new()
		var hgt := randf_range(1.6, 2.6)
		sp.mesh = Models.cyl(0.0, randf_range(0.25, 0.4), hgt, 6)
		sp.material_override = Models.mat(col.lerp(Color(0.35, 0.25, 0.15), randf() * 0.5), 0.4)
		sp.position = pos + Vector3(cos(a) * d, -hgt * 0.5, sin(a) * d)
		sp.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		add_child(sp)
		var tw := sp.create_tween()
		tw.tween_interval(i * 0.02)
		tw.tween_property(sp, "position:y", hgt * 0.45, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(1.1)
		tw.tween_property(sp, "position:y", -hgt * 0.6, 0.4).set_ease(Tween.EASE_IN)
		tw.tween_callback(sp.queue_free)
	dust(pos, r, Color(0.45, 0.38, 0.28))
	var ring_c := _disc(pos, r, Color(c.r, c.g, c.b, 0.35), 0.08)
	_fade_and_free(ring_c, ring_c.material_override, 1.4)

static var _dust_mat: StandardMaterial3D
static var _dust_mesh: QuadMesh

## Puff of dust/smoke (normal blending, not glowing).
func dust(pos: Vector3, r: float, c := Color(0.55, 0.48, 0.38), amount := 24) -> void:
	if Global.quality == 0:
		amount = amount / 3
	if _dust_mesh == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.vertex_color_use_as_albedo = true
		_dust_mat.albedo_texture = Props.soft_dot()
		_dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(1.6, 1.6)
		_dust_mesh.material = _dust_mat
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(4, amount)
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r * 0.7
	p.emission_ring_inner_radius = r * 0.2
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -2, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curve
	p.mesh = _dust_mesh
	p.color = Color(c.r, c.g, c.b, 0.55)
	p.color_ramp = Props.fade_ramp()
	p.local_coords = false
	p.position = pos + Vector3(0, 0.4, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.3, false).timeout.connect(p.queue_free)

## Dark cracks spreading over the ground (slams and landings).
func cracks(pos: Vector3, r: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arms := 9
	for i in arms:
		var a := TAU * i / arms + randf_range(-0.2, 0.2)
		var p0 := Vector3.ZERO
		var w := 0.28
		var segs := 4
		for s in segs:
			var seg_len := r / segs * randf_range(0.7, 1.2)
			a += randf_range(-0.45, 0.45)
			var p1 := p0 + Vector3(cos(a), 0, sin(a)) * seg_len
			var side := Vector3(-sin(a), 0, cos(a)) * w * 0.5
			var w1 := w * 0.6
			var side1 := Vector3(-sin(a), 0, cos(a)) * w1 * 0.5
			for v in [p0 - side, p0 + side, p1 + side1, p0 - side, p1 + side1, p1 - side1]:
				st.add_vertex(v)
			p0 = p1
			w = w1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.08, 0.05, 0.03, 0.8)
	var mi := _mesh(st.commit(), m, Vector3(pos.x, 0.07, pos.z))
	var tw := mi.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.8)
	tw.tween_callback(mi.queue_free)

## Rising sparkles and a spinning ring around a unit while a buff lasts.
## `alive` (optional Callable returning bool) ends it early, e.g. when a recall is cancelled.
func aura(u, c: Color, dur: float, alive = null) -> void:
	if u == null or not is_instance_valid(u):
		return
	var holder := Node3D.new()
	u.add_child(holder)
	var ring_m := Models.fx_mat(_hdr(c, 1.5, 0.8), true)
	var ring := MeshInstance3D.new()
	ring.mesh = Models.torus(1.25, 1.4)
	ring.material_override = ring_m
	ring.position = Vector3(0, 0.12, 0)
	holder.add_child(ring)
	var p := CPUParticles3D.new()
	p.amount = 22 if Global.quality >= 1 else 8
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 1.1
	p.emission_ring_inner_radius = 0.6
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3.ZERO
	p.mesh = Props.particle_mesh(0.22)
	p.color = _hdr(c, 1.6, 1.0)
	p.color_ramp = Props.fade_ramp()
	p.local_coords = false
	holder.add_child(p)
	var state := {"t": 0.0, "done": false}
	var tw := holder.create_tween().set_loops(int(ceil(dur / 0.1)) + 1)
	tw.tween_callback(func():
		if state["done"]:
			return
		state["t"] += 0.1
		ring.rotation.y += 0.5
		var stop: bool = state["t"] >= dur or not is_instance_valid(u) or u.dead
		if not stop and alive != null:
			stop = not alive.call()
		if stop:
			state["done"] = true
			p.emitting = false
			var tf := holder.create_tween()
			tf.tween_property(ring_m, "albedo_color:a", 0.0, 0.3)
			tf.tween_interval(0.7)
			tf.tween_callback(holder.queue_free)
			tw.kill()
	).set_delay(0.1)

static var _bubble_shader: Shader

## See-through shield bubble with a glowing rim, following the unit.
func bubble(u, c: Color, dur: float) -> void:
	if u == null or not is_instance_valid(u):
		return
	if _bubble_shader == null:
		_bubble_shader = Shader.new()
		_bubble_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float fade = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float bands = 0.5 + 0.5 * sin(UV.y * 60.0 + TIME * 4.0);
	ALBEDO = tint.rgb * (rim * 1.8 + 0.08 + bands * rim * 0.4);
	ALPHA = clamp(rim + 0.12, 0.0, 1.0) * fade;
}"""
	var m := ShaderMaterial.new()
	m.shader = _bubble_shader
	m.set_shader_parameter("tint", Color(c.r * 1.3, c.g * 1.3, c.b * 1.3))
	var mi := MeshInstance3D.new()
	mi.mesh = Models.sphere(1.7, 20)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 1.4, 0)
	mi.scale = Vector3.ONE * 0.3
	u.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(maxf(0.1, dur - 0.5))
	tw.tween_method(func(v): m.set_shader_parameter("fade", v), 1.0, 0.0, 0.3)
	tw.tween_callback(mi.queue_free)

## Flash at a weapon's muzzle / casting hand.
func muzzle(pos: Vector3, dir: Vector3, c: Color) -> void:
	impact(pos, c, 0.9)
	flare(pos, c, 3.0, 0.15)
	if Global.quality == 0:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 12
	p.lifetime = 0.25
	p.direction = dir
	p.spread = 18.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 16.0
	p.gravity = Vector3.ZERO
	p.damping_min = 20.0
	p.damping_max = 30.0
	p.mesh = Props.particle_mesh(0.22)
	p.color = _hdr(c, 1.8, 1.0)
	p.color_ramp = Props.fade_ramp()
	p.local_coords = false
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.6, false).timeout.connect(p.queue_free)

## Glowing streaks falling from the sky over an area (Arrow Storm).
func rain(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 46 if Global.quality >= 1 else 16
	p.lifetime = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r * 0.75, 0.5, r * 0.75)
	p.direction = Vector3.DOWN
	p.spread = 3.0
	p.initial_velocity_min = 38.0
	p.initial_velocity_max = 46.0
	p.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 1.8, 0.09)
	bm.material = Models.fx_mat(_hdr(c, 2.0, 0.9), true)
	(bm.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	p.mesh = bm
	p.color = Color(1, 1, 1, 1)
	p.local_coords = false
	p.position = Vector3(pos.x, 13.0, pos.z)
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(dur)
	tw.tween_callback(func(): p.emitting = false)
	tw.tween_interval(0.6)
	tw.tween_callback(p.queue_free)

## Golden column and sparkles when a Protector levels up.
func level_up(pos: Vector3) -> void:
	var c := Color(1.0, 0.85, 0.35)
	Global.sound("levelup", pos, -3.0, 0.0)
	ring(pos, 2.2, c, 0.8)
	var m := Models.fx_mat(_hdr(c, 1.4, 0.55), true)
	var mi := _mesh(Models.cyl(0.9, 1.3, 5.0, 16), m, Vector3(pos.x, 2.5, pos.z))
	mi.scale = Vector3(0.6, 0.2, 0.6)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 1.0, 1.0), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 26
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.0
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3.ZERO
	p.mesh = Props.particle_mesh(0.3)
	p.color = _hdr(c, 1.7, 1.0)
	p.color_ramp = Props.fade_ramp()
	p.local_coords = false
	p.position = pos + Vector3(0, 0.3, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5, false).timeout.connect(p.queue_free)

func click_marker(pos: Vector3, attack: bool) -> void:
	var c := Color(1, 0.3, 0.3) if attack else Color(0.35, 1, 0.5)
	var m := Models.fx_mat(_hdr(c, 1.5, 0.95), true)
	var mi := _mesh(Models.torus(0.55, 0.75), m, Vector3(pos.x, 0.15, pos.z))
	mi.scale = Vector3.ONE * 1.6
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.4, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.queue_free)

func number(pos: Vector3, text: String, c: Color, size: int = 18) -> void:
	numbers.append({"pos": pos + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), "text": text, "color": c, "t": 0.0, "size": size})

func _process(delta: float) -> void:
	for i in range(numbers.size() - 1, -1, -1):
		numbers[i]["t"] += delta
		numbers[i]["pos"].y += delta * 2.0
		if numbers[i]["t"] > 0.9:
			numbers.remove_at(i)

# ================================================================== v1.2: HoK-style effect kit
static var _energy_shader: Shader
var _lights: int = 0

func _energy_mat(c: Color, intensity := 2.2, scroll := Vector2(0, -1.2), edge := 0.25) -> ShaderMaterial:
	if _energy_shader == null:
		_energy_shader = load("res://shaders/energy.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _energy_shader
	m.set_shader_parameter("tint", Color(c.r, c.g, c.b, 1.0))
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("noise_tex", VfxTex.noise())
	m.set_shader_parameter("scroll", scroll)
	m.set_shader_parameter("edge_soft", edge)
	return m

func _fade_shader(node: Node3D, m: ShaderMaterial, dur: float, delay := 0.0) -> void:
	var tw := node.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(func(v): m.set_shader_parameter("fade", v), 1.0, 0.0, maxf(0.05, dur))
	tw.tween_callback(node.queue_free)

## Magic circle on the ground: pops in, turns, fades out. Used under every cast and ultimate.
func rune(pos: Vector3, r: float, c: Color, dur: float, spin := 1.0, y := 0.12) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = VfxTex.rune()
	m.albedo_color = _hdr(c, 2.2, 1.0)
	var mi := _mesh(q, m, Vector3(pos.x, y, pos.z))
	mi.scale = Vector3.ONE * 0.35
	mi.rotation.y = randf() * TAU
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(mi, "rotation:y", mi.rotation.y + spin * dur, dur)
	tw.tween_property(m, "albedo_color:a", 0.0, minf(0.35, dur * 0.5)).set_delay(dur - minf(0.35, dur * 0.5))
	tw.chain().tween_callback(mi.queue_free)
	return mi

## Star-shaped flare that always faces the camera (impacts, explosions, muzzle flashes).
func flare(pos: Vector3, c: Color, size: float, dur := 0.32) -> void:
	if Global.quality == 0 and size < 3.0:
		return
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.albedo_texture = VfxTex.flare()
	m.albedo_color = _hdr(c.lerp(Color.WHITE, 0.35), 2.4, 1.0)
	var mi := _mesh(q, m, pos)
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.15, dur * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## A short burst of real light (big hits and ultimates). Capped so fights stay fast.
func light_flash(pos: Vector3, c: Color, energy := 4.0, rng := 9.0, dur := 0.35) -> void:
	if Global.quality == 0 or _lights >= 6:
		return
	var l := OmniLight3D.new()
	l.light_color = c.lerp(Color.WHITE, 0.2)
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	l.position = pos + Vector3(0, 1.6, 0)
	add_child(l)
	_lights += 1
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_lights -= 1
		l.queue_free())

## Column of flowing energy (blinks, Supernova, landings).
func energy_pillar(pos: Vector3, r: float, h: float, c: Color, dur := 0.6, scroll := Vector2(0.3, -1.6)) -> void:
	var m := _energy_mat(c, 2.4, scroll, 0.3)
	var mi := _mesh(Models.cyl(r, r * 1.2, h, 24), m, Vector3(pos.x, h * 0.5, pos.z))
	mi.scale = Vector3(0.25, 0.6, 0.25)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, dur * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_shader(mi, m, dur * 0.6, dur * 0.4)

## Spinning funnel of energy over an area (Witchfire Storm and other lasting zones).
func vortex(pos: Vector3, r: float, h: float, c: Color, dur: float) -> void:
	var m := _energy_mat(c, 2.0, Vector2(0.9, -0.5), 0.35)
	var mi := _mesh(Models.cyl(r * 1.25, r * 0.45, h, 28), m, Vector3(pos.x, h * 0.5, pos.z))
	var spin := mi.create_tween().set_loops()
	spin.tween_property(mi, "rotation:y", TAU, 1.4).as_relative()
	mi.scale = Vector3(0.3, 0.2, 0.3)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_fade_shader(mi, m, 0.4, maxf(0.1, dur - 0.4))

## Burnt mark on the ground that fades slowly.
func scorch(pos: Vector3, r: float, dur := 3.0) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.0, r * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = Props.soft_dot()
	m.albedo_color = Color(0.05, 0.03, 0.02, 0.55)
	var mi := _mesh(q, m, Vector3(pos.x, 0.065, pos.z))
	var tw := mi.create_tween()
	tw.tween_interval(dur * 0.6)
	tw.tween_property(m, "albedo_color:a", 0.0, dur * 0.4)
	tw.tween_callback(mi.queue_free)

## Rays of light bursting out of a point (big explosions).
func rays(pos: Vector3, c: Color, length: float, count := 10, dur := 0.45) -> void:
	if Global.quality == 0:
		count = count / 2
	for i in count:
		var a := TAU * i / count + randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), randf_range(0.05, 0.45), sin(a)).normalized()
		var ln := length * randf_range(0.6, 1.0)
		var m := Models.fx_mat(_hdr(c.lerp(Color.WHITE, 0.3), 2.4, 0.9), true)
		var pivot := Node3D.new()
		pivot.position = pos
		add_child(pivot)
		pivot.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD)
		var mi := MeshInstance3D.new()
		mi.mesh = Models.box(Vector3(0.14, 0.14, ln))
		mi.material_override = m
		mi.position = Vector3(0, 0, -ln * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		pivot.scale = Vector3(1, 1, 0.1)
		var tw := pivot.create_tween().set_parallel(true)
		tw.tween_property(pivot, "scale", Vector3(1, 1, 1), dur * 0.3).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(pivot.queue_free)

## Two crossing slash marks facing the camera (finishers, big single-target hits).
func x_slash(pos: Vector3, c: Color, size := 3.0) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = pos + Vector3(0, 1.4, 0)
	if game and game.camera_rig:
		pivot.look_at(game.camera_rig.cam.global_position, Vector3.UP, true)
	for k in 2:
		var m := Models.fx_mat(_hdr(c.lerp(Color.WHITE, 0.4), 2.6, 1.0), true)
		var mi := MeshInstance3D.new()
		mi.mesh = Models.box(Vector3(size * 2.0, 0.16, 0.02))
		mi.material_override = m
		mi.rotation.z = deg_to_rad(45.0 if k == 0 else -45.0)
		mi.scale = Vector3(0.05, 1, 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_interval(k * 0.07)
		tw.tween_property(mi, "scale", Vector3(1, 1.4, 1), 0.08).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	var tf := pivot.create_tween()
	tf.tween_interval(0.6)
	tf.tween_callback(pivot.queue_free)
	flare(pos + Vector3(0, 1.4, 0), c, size * 2.2, 0.35)

## A giant blade of light that drops from the sky onto a spot (Kaida's Executioner).
func sky_blade(pos: Vector3, c: Color, drop := 0.14) -> void:
	var m := _energy_mat(c.lerp(Color.WHITE, 0.3), 3.0, Vector2(0, -3.0), 0.1)
	var mi := _mesh(Models.box(Vector3(0.5, 9.0, 1.6)), m, pos + Vector3(0, 16.0, 0))
	var tw := mi.create_tween()
	tw.tween_property(mi, "position:y", 4.5, drop).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_fade_shader(mi, m, 0.3, drop + 0.08)

## The game freezes for a split second on a heavy hit (only for the player's own big moments).
func hit_stop(dur := 0.07) -> void:
	if Global.autotest or Global.uitest or Global.passivetest or Engine.time_scale < 0.99:
		return
	Engine.time_scale = 0.1
	get_tree().create_timer(dur, true, false, true).timeout.connect(func():
		if Engine.time_scale < 0.2:
			Engine.time_scale = 1.0)

## Is this spot on (or near) the screen? Screen-wide effects only fire for what you can see.
func near_view(pos: Vector3, r := 28.0) -> bool:
	return game != null and game.camera_rig != null and game.camera_rig.focus.distance_to(pos) < r

## The fallen Protector topples over and sinks into the ground.
func death_fall(u) -> void:
	if u == null or u.model == null or Global.quality == 0:
		return
	var copy: Node3D = u.model.duplicate()
	add_child(copy)
	copy.global_transform = u.model.global_transform
	for p in copy.find_children("*", "CPUParticles3D", true, false):
		(p as CPUParticles3D).emitting = false
	var tw := copy.create_tween()
	tw.tween_property(copy, "rotation:x", -1.45, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.9)
	tw.tween_property(copy, "position:y", copy.position.y - 3.0, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_callback(copy.queue_free)

# ================================================================== v1.5: themed effects
## Chunks of rock thrown up out of the ground (giants, slams). `c` tints the glowing cracks.
func boulders(pos: Vector3, r: float, c: Color, count := 8) -> void:
	if Global.quality == 0:
		count = count / 2
	var rock := Models.mat(Color(0.36, 0.3, 0.26), 0.0, 0.9)
	for i in count:
		var a := TAU * i / count + randf_range(-0.3, 0.3)
		var d := randf_range(0.3, 1.0) * r
		var s := randf_range(0.35, 0.8)
		var mi := _mesh(Models.box(Vector3(s, s * 0.8, s * 1.1)), rock, Vector3(pos.x, 0.2, pos.z))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var end := pos + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var top := (pos + end) * 0.5 + Vector3(0, randf_range(2.0, 4.0), 0)
		var dur := randf_range(0.45, 0.7)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position", top, dur * 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(mi, "rotation", mi.rotation + Vector3(3, 2, 1), dur)
		tw.tween_property(mi, "position", Vector3(end.x, 0.2, end.z), dur * 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_interval(0.5)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.3)
		tw.tween_callback(mi.queue_free)
	# molten glow in the cracks
	var g := _disc(pos, r * 0.9, _hdr(c, 1.6, 0.7), 0.09, true, true)
	_fade_and_free(g, g.material_override, 1.0, 1.1)
	cracks(pos, r)
	dust(pos, r, Color(0.5, 0.42, 0.34), 30)

## A line of glowing cracks along a path (heavy charges).
func fissure(a: Vector3, b: Vector3, c: Color) -> void:
	var n := int(clampf(a.distance_to(b) / 1.6, 2.0, 24.0))
	for i in n:
		var p := a.lerp(b, float(i) / float(n - 1))
		var t := get_tree().create_timer(i * 0.035, false)
		t.timeout.connect(func():
			if not is_inside_tree():
				return
			cracks(p, 1.6)
			var g := _disc(p, 1.0, _hdr(c, 1.5, 0.55), 0.09, true, true)
			_fade_and_free(g, g.material_override, 0.9, 1.2)
			if i % 2 == 0:
				dust(p, 1.4, Color(0.5, 0.42, 0.34), 8))

## Spray of water drops and a foam ring.
func splash(pos: Vector3, r: float, c := Color(0.35, 0.8, 1.0)) -> void:
	sparks(pos + Vector3(0, 0.4, 0), Color(0.85, 0.97, 1.0), int(clampf(r * 8.0, 10.0, 40.0)), 5.0 + r, 0.7, 0.24, true)
	sparks(pos + Vector3(0, 0.3, 0), c, int(clampf(r * 5.0, 6.0, 26.0)), 3.5 + r, 0.6, 0.3, true)
	shockwave(pos, r, Color(0.85, 0.97, 1.0), 0.55)
	shockwave(pos, r * 0.7, c, 0.45)
	var g := _disc(pos, r, _hdr(c, 1.2, 0.5), 0.1, true, true)
	_fade_and_free(g, g.material_override, 0.7, 1.2)

## A wall of water that travels with `u` while it dashes (Corsa's Tidal Voyage).
func wave_ride(u, c: Color, dur: float) -> void:
	if u == null or not is_instance_valid(u):
		return
	var holder := Node3D.new()
	u.add_child(holder)
	var wu: WeakRef = weakref(u)
	var wh: WeakRef = weakref(holder)
	var m := _energy_mat(c, 2.0, Vector2(0.0, -2.2), 0.35)
	var wall := MeshInstance3D.new()
	wall.mesh = Models.cyl(2.6, 3.4, 3.2, 20)
	wall.material_override = m
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.position = Vector3(0, 1.4, -0.6)
	wall.scale = Vector3(1.3, 0.2, 0.55)
	holder.add_child(wall)
	var crest := MeshInstance3D.new()
	crest.mesh = Models.torus(2.4, 2.9)
	crest.material_override = Models.fx_mat(_hdr(Color(0.85, 0.97, 1.0), 1.8, 0.8), true)
	crest.position = Vector3(0, 2.9, 0.4)
	crest.rotation_degrees = Vector3(75, 0, 0)
	crest.scale = Vector3(1.0, 1.0, 0.45)
	holder.add_child(crest)
	var tw := wall.create_tween()
	tw.tween_property(wall, "scale", Vector3(1.3, 1.0, 0.55), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var steps := int(dur / 0.12)
	for k in steps:
		get_tree().create_timer(k * 0.12, false).timeout.connect(func():
			var uu = wu.get_ref()
			if uu != null and is_inside_tree():
				var p: Vector3 = uu.flat_pos()
				sparks(p + Vector3(0, 0.5, 0), Color(0.85, 0.97, 1.0), 10, 6.0, 0.5, 0.26, true)
				var g := _disc(p, 2.4, _hdr(c, 1.2, 0.45), 0.1, true, true)
				_fade_and_free(g, g.material_override, 0.9, 1.4))
	get_tree().create_timer(dur, false).timeout.connect(func():
		var hd = wh.get_ref()
		if hd != null:
			var t2: Tween = hd.create_tween()
			t2.tween_property(hd, "scale", Vector3(1.3, 0.05, 1.3), 0.3)
			t2.tween_callback(hd.queue_free))

## Drifting petals (pink by default).
func petals(pos: Vector3, c: Color, amount := 18, spread := 2.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount if Global.quality > 0 else amount / 2
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread * 0.5
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -2.2, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.16)
	p.mesh = q
	var m := Models.fx_mat(_hdr(c, 1.5, 0.95), true)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = Props.soft_dot()
	p.material_override = m
	p.color_ramp = Props.fade_ramp()
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5, false).timeout.connect(p.queue_free)

## Rising embers and a hot flash (fire blades).
func embers(pos: Vector3, c: Color, amount := 16, r := 1.2) -> void:
	sparks(pos, c.lerp(Color(1.0, 0.85, 0.4), 0.4), amount, 3.0 + r, 0.9, 0.2, true)
	sparks(pos, c, amount / 2, 6.0 + r, 0.4, 0.28, false)
	light_flash(pos, c, 2.2, 6.0 + r * 2.0, 0.3)

## A burning crescent swing: the blade arc plus a darker inner arc and embers.
func fire_swing(pos: Vector3, dir: Vector3, radius: float, c: Color, arc := 170.0) -> void:
	swoosh(pos, dir, radius, c.lerp(Color(1.0, 0.9, 0.5), 0.35), arc, 0.26, 0.0, 0.7)
	swoosh(pos + Vector3(0, 0.15, 0), dir, radius * 0.8, c, arc - 20.0, 0.32, 10.0, 0.5)
	for k in 5:
		var d: Vector3 = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-0.5, 0.5) * arc))
		embers(pos + d * radius * randf_range(0.5, 0.95) - Vector3(0, 0.6, 0), c, 6, 0.6)

## A glowing flower that blooms on the ground (Lirael's Petal Storm). With `u` it travels with that unit.
func flower(pos: Vector3, r: float, c: Color, dur: float, u = null) -> void:
	var holder := Node3D.new()
	if u != null and is_instance_valid(u):
		u.add_child(holder)
		holder.position = Vector3(0, 0.14, 0)
	else:
		add_child(holder)
		holder.position = Vector3(pos.x, 0.14, pos.z)
	var mats: Array = []
	for ring in 2:
		var n := 8
		var pr := r * (0.55 if ring == 0 else 0.32)
		var m := Models.fx_mat(_hdr(c.lerp(Color.WHITE, 0.15 * ring), 0.9, 0.28 if ring == 0 else 0.36), true)
		mats.append(m)
		for i in n:
			var ang := TAU * i / n + ring * PI / n
			var petal := MeshInstance3D.new()
			petal.mesh = Models.sphere(1.0, 12)
			petal.material_override = m
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			petal.position = Vector3(sin(ang), 0.02 * ring, cos(ang)) * pr
			petal.rotation.y = ang
			petal.scale = Vector3(r * 0.16, 0.03, pr * 0.95)
			holder.add_child(petal)
	var core := MeshInstance3D.new()
	core.mesh = Models.sphere(1.0, 12)
	var cm := Models.fx_mat(_hdr(Color(1.0, 0.85, 0.45), 1.2, 0.6), true)
	mats.append(cm)
	core.material_override = cm
	core.scale = Vector3(r * 0.14, 0.05, r * 0.14)
	core.position.y = 0.05
	holder.add_child(core)
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(r * 2.4, r * 2.4)
	q.orientation = PlaneMesh.FACE_Y
	glow.mesh = q
	var gm := Models.fx_mat(_hdr(c, 0.7, 0.16), true)
	gm.albedo_texture = Props.soft_dot()
	mats.append(gm)
	glow.material_override = gm
	glow.position.y = -0.04
	holder.add_child(glow)
	holder.scale = Vector3.ONE * 0.05
	var tw := holder.create_tween()
	tw.tween_property(holder, "scale", Vector3.ONE, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var spin := holder.create_tween().set_loops(int(dur / 4.0) + 1)
	spin.tween_property(holder, "rotation:y", TAU, 4.0).as_relative()
	var wh: WeakRef = weakref(holder)
	get_tree().create_timer(maxf(0.1, dur - 0.5), false).timeout.connect(func():
		var hd = wh.get_ref()
		if hd == null:
			return
		var t2: Tween = hd.create_tween().set_parallel(true)
		for m in mats:
			t2.tween_property(m, "albedo_color:a", 0.0, 0.5)
		t2.tween_property(hd, "scale", Vector3.ONE * 1.25, 0.5)
		t2.chain().tween_callback(hd.queue_free))

## Thin streaks of wind along a path (light, fast dashes).
func streaks(a: Vector3, b: Vector3, c: Color, n := 5) -> void:
	var d := b - a
	d.y = 0.0
	var ln := d.length()
	if ln < 0.3:
		return
	var dn := d / ln
	var side := Vector3(-dn.z, 0, dn.x)
	for i in n:
		var off := side * randf_range(-0.9, 0.9) + Vector3(0, randf_range(0.5, 2.0), 0)
		var m := Models.fx_mat(_hdr(c.lerp(Color.WHITE, 0.4), 2.2, 0.8), true)
		var mi := _mesh(Models.box(Vector3(0.05, 0.05, ln * randf_range(0.5, 0.9))), m, (a + b) * 0.5 + off)
		mi.basis = Basis.looking_at(dn, Vector3.UP)
		_fade_and_free(mi, m, randf_range(0.25, 0.4))
