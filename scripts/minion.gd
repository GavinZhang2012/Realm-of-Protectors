class_name Minion
extends Unit
## Lane minion: marches along its lane and fights whatever is nearby.

const TYPES := {
	"melee": {"hp": 330.0, "ad": 14.0, "range": 1.6, "as": 0.8, "armor": 4.0, "mr": 0.0, "gold": 34, "xp": 80.0, "ranged": false},
	"caster": {"hp": 210.0, "ad": 22.0, "range": 8.5, "as": 0.7, "armor": 0.0, "mr": 10.0, "gold": 25, "xp": 42.0, "ranged": true},
	"cannon": {"hp": 620.0, "ad": 40.0, "range": 8.5, "as": 0.5, "armor": 10.0, "mr": 10.0, "gold": 80, "xp": 120.0, "ranged": true},
}
const AGGRO := 9.0

var mtype: String = "melee"
var lane: String = ""
var lane_pts: Array = []
var wp_i: int = 1
var retarget_t: float = 0.0
var gold_value: int = 20
var xp_value: float = 50.0
var frozen: bool = false   # Test Mode dummy: never moves (may hit back if the panel allows it)

func init_minion(g, t: int, type_name: String, lane_name: String, minutes: float) -> void:
	setup(g, t)
	kind = "minion"
	mtype = type_name
	lane = lane_name
	lane_pts = MapData.lane_points(lane, t)
	var d: Dictionary = TYPES[mtype]
	var grow := 1.0 + minutes * 0.08
	max_hp = d["hp"] * grow
	hp = max_hp
	ad = d["ad"] * (1.0 + minutes * 0.08)
	attack_range = d["range"]
	base_as = d["as"]
	armor = d["armor"]
	mr = d["mr"]
	ranged = d["ranged"]
	gold_value = d["gold"]
	xp_value = d["xp"]
	# outer lanes are ~40% longer than mid, so their minions walk faster to reach the bases in time
	move_speed = 6.2 if lane == "mid" else 8.2
	radius = 0.85 if mtype == "cannon" else 0.6
	bar_height = 2.6
	display_name = mtype.capitalize() + " Minion"
	proj_color = Global.team_color(t).lightened(0.4)
	model = Models.minion(mtype, t)
	model.scale = Vector3.ONE * 1.2
	add_child(model)

## v0.8: minions in a lane whose enemy base tower is down come out bigger and stronger.
func empower() -> void:
	max_hp *= 1.5
	hp = max_hp
	ad *= 1.5
	gold_value = int(gold_value * 0.8)
	model.scale *= 1.25
	display_name = "Empowered " + display_name

func _pick_target():
	# draw aggro from enemy Protectors that just attacked an allied Protector nearby
	var best = null
	var best_score := 1e9
	for u in game.units:
		if u.dead or u.team == team or u.untargetable or u.team == Global.NEUTRAL:
			continue
		if u.kind == "hero" and not game.sees(team, u):
			continue
		var d := dist_to(u)
		if d > AGGRO + u.radius:
			continue
		var score := d
		match u.kind:
			"minion":
				score += 0.0
			"tower", "core":
				score += 3.0
			"hero":
				score += 7.0
				if game.time - u.hit_hero_t < 2.0:
					score -= 12.0
		if score < best_score:
			best_score = score
			best = u
	return best

func update(delta: float) -> void:
	update_status(delta)
	if not can_act():
		return
	if frozen:
		if game.practice != null and game.practice.fight_back:
			if target == null or not is_instance_valid(target) or target.dead or edge_dist(target) > get_range():
				target = game.nearest_enemy(flat_pos(), team, get_range(), false)
			attack_tick()
		return
	if taunt_t > 0.0 and taunter != null and is_instance_valid(taunter):
		target = taunter
		if not attack_tick():
			move_toward_point(taunter.flat_pos(), delta)
		return
	retarget_t -= delta
	if target != null and (not is_instance_valid(target) or target.dead or dist_to(target) > AGGRO + 4.0):
		target = null
	if retarget_t <= 0.0:
		retarget_t = 0.5
		var nt = _pick_target()
		if nt != null and (target == null or (nt.kind == "hero" and game.time - nt.hit_hero_t < 2.0)):
			target = nt
	if target != null:
		if attack_tick():
			return
		if target != null:   # v1.4: attack_tick drops untargetable targets (Ryn)
			move_toward_point(target.flat_pos(), delta)
		return
	# march down the lane
	if wp_i < lane_pts.size():
		var wp: Vector3 = lane_pts[wp_i]
		if flat_pos().distance_to(wp) < 3.0:
			wp_i += 1
		else:
			move_toward_point(wp, delta)
