class_name RibbonTrail
extends MeshInstance3D
## v1.2: a glowing ribbon that follows a weapon (two markers: tip and base) or a projectile while
## `emitting` is on, and fades out behind it. Drawn in world space every frame with ImmediateMesh.

var tip: Node3D
var base: Node3D
var width: float = 0.0      # > 0: no base marker, the ribbon is this wide around the tip
var color := Color(1, 1, 1)
var emitting := false
var life: float = 0.2
var pts: Array = []         # [tip_pos, base_pos, age]
var im: ImmediateMesh
var mat: StandardMaterial3D

func setup(tip_node: Node3D, base_node: Node3D, c: Color, glow := 2.2, life_s := 0.2) -> RibbonTrail:
	tip = tip_node
	base = base_node
	color = c
	life = life_s
	top_level = true
	im = ImmediateMesh.new()
	mesh = im
	mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(c.r * glow, c.g * glow, c.b * glow, 1.0)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 50.0
	return self

func _process(delta: float) -> void:
	for p in pts:
		p[2] += delta
	while not pts.is_empty() and pts[0][2] >= life:
		pts.pop_front()
	if emitting and is_instance_valid(tip) and tip.is_visible_in_tree():
		var tp: Vector3 = tip.global_position
		var bp: Vector3
		if base != null and is_instance_valid(base):
			bp = base.global_position
		else:
			bp = tp + Vector3(0, -width, 0)
		pts.append([tp, bp, 0.0])
	im.clear_surfaces()
	if pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in pts:
		var a: float = 1.0 - float(p[2]) / life
		im.surface_set_color(Color(1, 1, 1, a * a))
		im.surface_add_vertex(p[0])
		im.surface_set_color(Color(1, 1, 1, 0.0))
		im.surface_add_vertex((p[1] as Vector3).lerp(p[0], 0.15))
	im.surface_end()
