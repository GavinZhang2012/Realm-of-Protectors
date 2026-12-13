class_name Projectile
extends Node3D
## Two kinds: homing basic-attack shots, and straight skillshots that hit units in their path.

var game
var source
var team: int = 0
var homing_target = null
var speed: float = 30.0
var dir: Vector3 = Vector3.ZERO
var range_left: float = 0.0
var width: float = 1.0
var pierce: bool = false
var heroes_first: bool = false
var on_hit = null
var hit_set: Dictionary = {}
var done: bool = false

var color := Color.WHITE
var size := 0.3

var spinner: Node3D = null

## Glowing core + soft halo + a short particle trail (no trail on Low quality).
## Skillshots get a shape that fits the Protector: arrow, bullet tracer, or orb with spinning rings.
func make_mesh(c: Color, s: float, style := "", dir := Vector3.ZERO) -> void:
	color = c
	size = s
	var hot := Color(c.r * 2.2 + 0.4, c.g * 2.2 + 0.4, c.b * 2.2 + 0.4, 1.0)
	var holder := Node3D.new()
	add_child(holder)
	if dir.length() > 0.1:
		holder.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	match style:
		"archer":
			_part(holder, Models.box(Vector3(0.12, 0.12, 2.2)), hot, Vector3(0, 0, 0.3))
			_part(holder, Models.cyl(0.0, 0.32, 0.7, 4), hot, Vector3(0, 0, -1.1), Vector3(-90, 0, 0))
			_part(holder, Models.box(Vector3(0.5, 0.5, 4.5)), Color(c.r * 1.2, c.g * 1.2, c.b * 1.2, 0.35), Vector3(0, 0, 1.6), Vector3.ZERO, true)
		"gunner":
			_part(holder, Models.box(Vector3(0.18, 0.18, 1.6)), Color(2.6, 2.1, 1.2), Vector3(0, 0, 0.3))
			_part(holder, Models.box(Vector3(0.45, 0.45, 3.6)), Color(1.6, 1.0, 0.4, 0.35), Vector3(0, 0, 1.4), Vector3.ZERO, true)
		"witch", "mage", "beast":
			_part(holder, Models.sphere(s * 0.75, 10), hot, Vector3.ZERO)
			spinner = Node3D.new()
			holder.add_child(spinner)
			for k in 2:
				var ring := _part(spinner, Models.torus(s * 1.2, s * 1.35), Color(c.r * 1.8, c.g * 1.8, c.b * 1.8, 0.8), Vector3.ZERO, Vector3(60 + k * 60, k * 90, 0), true)
				ring.name = "Ring%d" % k
		_:
			_part(holder, Models.sphere(s * 0.7, 8), hot, Vector3.ZERO)
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(s * 4.5, s * 4.5)
	h.mesh = q
	h.material_override = Props.glow_material(Color(c.r * 1.4, c.g * 1.4, c.b * 1.4, 0.8), true)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(h)
	if Global.quality >= 1:
		var p := CPUParticles3D.new()
		p.amount = 14 if style == "" else 28
		p.lifetime = 0.28 if style == "" else 0.4
		p.local_coords = false
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.8
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.0
		p.mesh = Props.particle_mesh(s * 1.6)
		p.color = Color(c.r * 1.5, c.g * 1.5, c.b * 1.5, 1.0)
		p.color_ramp = Props.fade_ramp()
		add_child(p)

func _part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot := Vector3.ZERO, additive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Props.glow_material(c, false) if not additive else Models.fx_mat(c, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

## Small flash where the shot ends.
func _impact(pos: Vector3) -> void:
	if game and game.fx:
		game.fx.impact(pos, color, size * 1.6)

## Returns false when finished.
func update(delta: float) -> bool:
	if done:
		return false
	if homing_target != null:
		if not is_instance_valid(homing_target) or homing_target.dead:
			return false
		var goal: Vector3 = homing_target.flat_pos() + Vector3(0, 1.2, 0)
		var to := goal - position
		var step := speed * delta
		if to.length() <= step + 0.3:
			if is_instance_valid(source) and not source.dead:
				if source.kind == "hero" or source.structure:
					_impact(goal)
				source.deliver_attack(homing_target)
			return false
		position += to.normalized() * step
		return true
	# skillshot
	if spinner:
		spinner.rotate_z(delta * 9.0)
	var step2 := speed * delta
	var a := Vector3(position.x, 0, position.z)
	position += dir * step2
	range_left -= step2
	var bpos := Vector3(position.x, 0, position.z)
	var candidates: Array = []
	for u in game.units:
		if u.dead or u.team == team or u.untargetable or u.structure or hit_set.has(u):
			continue
		if heroes_first and u.kind != "hero":
			continue
		var p: Vector3 = u.flat_pos()
		var closest := Geometry3D.get_closest_point_to_segment(p, a, bpos)
		if closest.distance_to(p) <= width + u.radius:
			candidates.append(u)
	candidates.sort_custom(func(x, y): return x.flat_pos().distance_to(a) < y.flat_pos().distance_to(a))
	for u in candidates:
		hit_set[u] = true
		_impact(u.flat_pos() + Vector3(0, 1.2, 0))
		if on_hit != null:
			on_hit.call(u)
		if not pierce:
			return false
	return range_left > 0.0
