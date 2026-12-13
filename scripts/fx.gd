class_name FX
extends Node3D
## Simple visual effects: rings, blasts, telegraphs, fans, beams. All fade out on their own.

var game
var numbers: Array = []   # floating combat text: {pos, text, color, t, size}

func _fade_and_free(node: Node3D, m: StandardMaterial3D, dur: float, grow: float = 1.0) -> void:
	var tw := node.create_tween()
	tw.set_parallel(true)
	var c := m.albedo_color
	tw.tween_property(m, "albedo_color", Color(c.r, c.g, c.b, 0.0), dur)
	if grow != 1.0:
		tw.tween_property(node, "scale", node.scale * grow, dur)
	tw.chain().tween_callback(node.queue_free)

func _disc(pos: Vector3, r: float, c: Color, h: float = 0.08) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.cyl(r, r, 0.05, 32)
	var m := Models.fx_mat(c)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, h, pos.z)
	add_child(mi)
	return mi

func ring(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.torus(r * 0.88, r)
	var m := Models.fx_mat(Color(c.r, c.g, c.b, 0.9))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.15, pos.z)
	add_child(mi)
	_fade_and_free(mi, m, dur, 1.2)

func blast(pos: Vector3, r: float, c: Color) -> void:
	var mi := _disc(pos, r, Color(c.r, c.g, c.b, 0.55), 0.12)
	_fade_and_free(mi, mi.material_override, 0.45, 1.1)
	burst(pos + Vector3(0, 0.8, 0), c, r * 0.5)

func burst(pos: Vector3, c: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.sphere(size, 10)
	var m := Models.fx_mat(Color(c.r, c.g, c.b, 0.7))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * 0.4
	add_child(mi)
	_fade_and_free(mi, m, 0.35, 3.0)

## Warning circle that fills up until the effect lands.
func telegraph(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var outer := _disc(pos, r, Color(c.r, c.g, c.b, 0.18), 0.07)
	var inner := _disc(pos, r, Color(c.r, c.g, c.b, 0.35), 0.09)
	inner.scale = Vector3(0.05, 1, 0.05)
	var tw := inner.create_tween()
	tw.tween_property(inner, "scale", Vector3.ONE, maxf(0.05, dur))
	tw.tween_callback(inner.queue_free)
	var tw2 := outer.create_tween()
	tw2.tween_interval(maxf(0.05, dur))
	tw2.tween_callback(outer.queue_free)

## Lasting damage zone (e.g. Witchfire Storm).
func zone(pos: Vector3, r: float, c: Color, dur: float) -> void:
	var mi := _disc(pos, r, Color(c.r, c.g, c.b, 0.35), 0.1)
	var tw := mi.create_tween()
	tw.tween_interval(dur)
	tw.tween_callback(mi.queue_free)
	var steps := int(dur / 0.25)
	for i in steps:
		var off := Vector3(randf_range(-r, r) * 0.7, 0, randf_range(-r, r) * 0.7)
		var p := pos + off + Vector3(0, 0.5, 0)
		var t := get_tree().create_timer(i * 0.25, false)
		var cb := func():
			if is_inside_tree():
				burst(p, c, 0.7)
		t.timeout.connect(cb)

## Wedge shape for cone abilities.
func fan(origin: Vector3, dir: Vector3, r: float, angle_deg: float, c: Color, dur: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	var base := atan2(dir.x, dir.z)
	var half := deg_to_rad(angle_deg) * 0.5
	for i in segs:
		var a0 := base - half + (2.0 * half) * i / segs
		var a1 := base - half + (2.0 * half) * (i + 1) / segs
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)) * r)
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)) * r)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := Models.fx_mat(Color(c.r, c.g, c.b, 0.5))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(origin.x, 0.2, origin.z)
	add_child(mi)
	_fade_and_free(mi, m, dur)

func beam(a: Vector3, b: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var blen := a.distance_to(b)
	mi.mesh = Models.cyl(0.25, 0.25, blen, 6)
	var m := Models.fx_mat(Color(c.r, c.g, c.b, 0.85))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = (a + b) * 0.5
	var up := (b - a).normalized()
	var basis_x := up.cross(Vector3(0, 0, 1))
	if basis_x.length() < 0.01:
		basis_x = up.cross(Vector3(1, 0, 0))
	basis_x = basis_x.normalized()
	var basis_z := basis_x.cross(up).normalized()
	mi.basis = Basis(basis_x, up, basis_z)
	_fade_and_free(mi, m, 0.35)

func trail(a: Vector3, b: Vector3, c: Color) -> void:
	for i in 5:
		var p := a.lerp(b, i / 4.0) + Vector3(0, 1.0, 0)
		var t := get_tree().create_timer(i * 0.05, false)
		var cb := func():
			if is_inside_tree():
				burst(p, c, 0.5)
		t.timeout.connect(cb)

func slash(pos: Vector3, c: Color) -> void:
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = Models.box(Vector3(0.15, 0.15, 2.6))
		var m := Models.fx_mat(Color(c.r, c.g, c.b, 0.9))
		mi.material_override = m
		mi.position = pos + Vector3(0, 1.3, 0)
		mi.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
		add_child(mi)
		_fade_and_free(mi, m, 0.3, 1.3)

func click_marker(pos: Vector3, attack: bool) -> void:
	ring(pos, 0.7, Color(1, 0.3, 0.3) if attack else Color(0.3, 1, 0.4), 0.35)

func number(pos: Vector3, text: String, c: Color, size: int = 18) -> void:
	numbers.append({"pos": pos + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), "text": text, "color": c, "t": 0.0, "size": size})

func _process(delta: float) -> void:
	for i in range(numbers.size() - 1, -1, -1):
		numbers[i]["t"] += delta
		numbers[i]["pos"].y += delta * 2.0
		if numbers[i]["t"] > 0.9:
			numbers.remove_at(i)
