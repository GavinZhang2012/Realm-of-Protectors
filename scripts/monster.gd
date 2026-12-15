class_name Monster
extends Unit
## Neutral jungle monster. Fights back when attacked and returns home if pulled too far.

const CAMP_TYPES := {
	"wolves": {"name": "Shadow Wolves", "gold": 80, "xp": 225.0, "respawn": 60.0, "first": 15.0,
		"monsters": [
			{"name": "Alpha Wolf", "shape": "wolf", "hp": 750.0, "ad": 22.0, "size": 1.4, "color": Color(0.35, 0.35, 0.42), "off": Vector3(0, 0, 0)},
			{"name": "Wolf", "shape": "wolf", "hp": 280.0, "ad": 9.0, "size": 0.9, "color": Color(0.45, 0.45, 0.5), "off": Vector3(2.5, 0, 1.5)},
			{"name": "Wolf", "shape": "wolf", "hp": 280.0, "ad": 9.0, "size": 0.9, "color": Color(0.45, 0.45, 0.5), "off": Vector3(-2.5, 0, 1.5)},
		]},
	"raptors": {"name": "Ember Raptors", "gold": 80, "xp": 225.0, "respawn": 60.0, "first": 15.0,
		"monsters": [
			{"name": "Crested Raptor", "shape": "raptor", "hp": 650.0, "ad": 20.0, "size": 1.4, "color": Color(0.75, 0.35, 0.25), "off": Vector3(0, 0, 0)},
			{"name": "Raptor", "shape": "raptor", "hp": 180.0, "ad": 7.0, "size": 0.8, "color": Color(0.8, 0.5, 0.3), "off": Vector3(2.2, 0, 1.2)},
			{"name": "Raptor", "shape": "raptor", "hp": 180.0, "ad": 7.0, "size": 0.8, "color": Color(0.8, 0.5, 0.3), "off": Vector3(-2.2, 0, 1.2)},
			{"name": "Raptor", "shape": "raptor", "hp": 180.0, "ad": 7.0, "size": 0.8, "color": Color(0.8, 0.5, 0.3), "off": Vector3(0, 0, 2.6)},
		]},
	"azure": {"name": "Azure Sentinel", "gold": 98, "xp": 275.0, "respawn": 90.0, "first": 15.0,
		"buff": {"name": "Azure Blessing", "stats": {"cdr": 0.15, "mana_regen": 6.0}, "dur": 120.0,
			"desc": "+15% cooldown reduction and fast mana regen"},
		"monsters": [
			{"name": "Azure Sentinel", "shape": "golem", "hp": 1400.0, "ad": 30.0, "size": 1.3, "color": Color(0.3, 0.45, 0.85), "off": Vector3(0, 0, 0)},
		]},
	"ember": {"name": "Ember Brute", "gold": 98, "xp": 275.0, "respawn": 90.0, "first": 15.0,
		"buff": {"name": "Ember Blessing", "stats": {"burn": 18.0, "hp_regen_b": 0.0}, "dur": 120.0,
			"desc": "Basic attacks burn for bonus damage and slow"},
		"monsters": [
			{"name": "Ember Brute", "shape": "golem", "hp": 1400.0, "ad": 33.0, "size": 1.3, "color": Color(0.85, 0.35, 0.2), "off": Vector3(0, 0, 0)},
		]},
	"drake": {"name": "Storm Drake", "gold": 120, "xp": 250.0, "respawn": 150.0, "first": 90.0, "team_reward": true,
		"monsters": [
			{"name": "Storm Drake", "shape": "drake", "hp": 3800.0, "ad": 85.0, "size": 1.3, "color": Color(0.35, 0.6, 0.75), "off": Vector3(0, 0, 0), "ranged": true},
		]},
	"colossus": {"name": "Ancient Colossus", "gold": 250, "xp": 400.0, "respawn": 180.0, "first": 300.0, "team_reward": true,
		"monsters": [
			{"name": "Ancient Colossus", "shape": "colossus", "hp": 8500.0, "ad": 150.0, "size": 1.4, "color": Color(0.35, 0.3, 0.45), "off": Vector3(0, 0, 0)},
		]},
}

var camp: Dictionary
var home: Vector3
var leash: float = 10.0
var returning: bool = false
var is_boss: bool = false

func init_monster(g, c: Dictionary, md: Dictionary, minutes: float) -> void:
	setup(g, Global.NEUTRAL)
	kind = "monster"
	camp = c
	display_name = md["name"]
	var grow := 1.0 + minutes * 0.1
	max_hp = md["hp"] * grow
	hp = max_hp
	ad = md["ad"] * (1.0 + minutes * 0.08)
	armor = 10.0 + minutes
	mr = 10.0 + minutes
	base_as = 0.7
	ranged = md.get("ranged", false)
	attack_range = 7.0 if ranged else 2.0
	move_speed = 7.0
	var s: float = md["size"]
	radius = 0.6 * s + (0.6 if md["shape"] in ["golem", "drake", "colossus"] else 0.0)
	if md["shape"] == "colossus":
		radius = 2.4
		bar_height = 7.5
		cc_immune = true
		is_boss = true
	elif md["shape"] == "drake":
		radius = 2.0
		bar_height = 5.0
		cc_immune = true
		is_boss = true
	else:
		bar_height = 2.0 + s
	proj_color = md["color"].lightened(0.4)
	model = Models.monster(md["shape"], md["color"], s)
	add_child(model)

func _on_damaged(source, amount: float) -> void:
	if source == null or not is_instance_valid(source) or source.dead or returning:
		return
	if target == null:
		target = source
	for m in camp["alive"]:
		if is_instance_valid(m) and not m.dead and m.target == null and not m.returning:
			m.target = source

func update(delta: float) -> void:
	update_status(delta)
	if returning:
		hp = minf(max_hp, hp + max_hp * 0.25 * delta)
		var to := home - flat_pos()
		if to.length() < 0.6:
			returning = false
			hp = max_hp
			face(Vector3(0, 0, 1))
		else:
			move_dir(to.normalized(), minf(to.length(), 12.0 * delta))
		return
	if target != null and (not is_instance_valid(target) or target.dead or target.untargetable):
		target = null
		if flat_pos().distance_to(home) > 1.0:
			returning = true
		return
	if target == null:
		if hp < max_hp:
			hp = minf(max_hp, hp + max_hp * 0.05 * delta)
		return
	if flat_pos().distance_to(home) > leash or target.flat_pos().distance_to(home) > leash + 6.0:
		target = null
		returning = true
		return
	if not can_act():
		return
	if attack_tick():
		return
	if target != null:
		chase(target, delta)
