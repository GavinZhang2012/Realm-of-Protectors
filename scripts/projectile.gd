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

func make_mesh(c: Color, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.sphere(size, 8)
	mi.material_override = Models.mat(c, 3.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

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
				source.deliver_attack(homing_target)
			return false
		position += to.normalized() * step
		return true
	# skillshot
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
		if on_hit != null:
			on_hit.call(u)
		if not pierce:
			return false
	return range_left > 0.0
