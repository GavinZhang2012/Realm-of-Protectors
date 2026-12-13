class_name Structure
extends Unit
## Towers shoot enemies in range. The Core is the objective: destroy it to win.
## A structure is invulnerable while any structure in `requires` is still standing.

var lane: String = ""
var tier: int = 1
var requires: Array = []
var requires_any: Array = []   # locked until at least one of these is destroyed
var crystal: Node3D
var streak_target = null
var streak: int = 0
var retarget_t: float = 0.0

func init_structure(g, t: int, kind_name: String, lane_name: String, tier_n: int, minutes_scale := true) -> void:
	setup(g, t)
	kind = kind_name
	structure = true
	lane = lane_name
	tier = tier_n
	cc_immune = true
	if kind == "core":
		max_hp = 3500.0
		armor = 50.0
		mr = 50.0
		radius = 4.0
		bar_height = 9.0
		display_name = "Core"
		model = Models.core(t)
	else:
		max_hp = [0.0, 1900.0, 2300.0, 2700.0][tier]
		armor = 40.0
		mr = 40.0
		ad = 150.0 + 15.0 * tier
		attack_range = 11.5
		base_as = 0.85
		ranged = true
		radius = 2.0
		bar_height = 9.2
		display_name = ["", "Outer Tower", "Inner Tower", "Base Tower"][tier]
		proj_color = Global.team_color(t).lightened(0.3)
		model = Models.tower(t)
	hp = max_hp
	add_child(model)
	crystal = model.get_node_or_null("Crystal")
	var tc := Global.team_color(t)
	var lp := Props.light_pool(self, Vector3.ZERO, 7.0 if kind == "core" else 3.8, Color(tc.r, tc.g, tc.b, 0.18))
	lp.name = "LightPool"

func attack_bonus(t) -> float:
	if t.kind == "minion":
		# towers shred minions: about 3 shots for a melee minion
		return t.max_hp * (0.45 if t.mtype != "cannon" else 0.16) - get_ad()
	if t.kind == "hero":
		if streak_target == t:
			streak = mini(streak + 1, 4)
		else:
			streak_target = t
			streak = 0
		return get_ad() * 0.25 * streak + game.time / 60.0 * 12.0
	return 0.0

func update(delta: float) -> void:
	update_status(delta)
	var locked := false
	for r in requires:
		if is_instance_valid(r) and not r.dead:
			locked = true
	if not requires_any.is_empty():
		var all_up := true
		for r in requires_any:
			if r.dead:
				all_up = false
		if all_up:
			locked = true
	invulnerable = locked
	if crystal:
		crystal.rotation.y += delta * (0.6 if kind == "core" else 1.2)
		var base_y := 5.6 if kind == "core" else 8.1
		crystal.position.y = base_y + sin(game.time * 1.7 + position.x * 0.1) * 0.25
		# a locked (Protected) structure's crystal glows dimmer
		crystal.scale = crystal.scale.lerp(Vector3.ONE * (0.85 if invulnerable else 1.0), minf(1.0, delta * 4.0))
	if kind == "core":
		return
	retarget_t -= delta
	if target != null and (not is_instance_valid(target) or target.dead or edge_dist(target) > get_range()):
		target = null
	if target == null or retarget_t <= 0.0:
		retarget_t = 0.4
		var call = _hero_attacking_ally()
		if call != null:
			target = call
		elif target == null:
			target = _nearest_target()
	attack_tick()

func _hero_attacking_ally():
	for h in game.heroes:
		if h.dead or h.team == team or h.untargetable:
			continue
		if edge_dist(h) <= get_range() and game.time - h.hit_hero_t < 1.5:
			# did they hit one of our Protectors?
			for a in game.heroes:
				if a.team == team and not a.dead and a.damage_log.has(h) and game.time - float(a.damage_log[h]) < 1.5:
					return h
	return null

func _nearest_target():
	var best = null
	var bd := 1e9
	for u in game.units:
		if u.dead or u.team == team or u.team == Global.NEUTRAL or u.untargetable or u.structure:
			continue
		var d := edge_dist(u)
		if d > get_range():
			continue
		if u.kind == "hero":
			d += 50.0  # minions first
		if d < bd:
			bd = d
			best = u
	return best
