extends RefCounted
## Bot brain for one Protector: laning, jungling, fighting, retreating, shopping.

var h
var game
var think_t: float = 0.0
var think_rate: float = 0.28
var aggression: float = 1.0
var accuracy: float = 0.8
var retreat_hp: float = 0.28
var retreating: bool = false
var build: Array = []
var build_i: int = 0
var last_goal: Vector3 = Vector3(9999, 0, 9999)

func _init(hero, g) -> void:
	h = hero
	game = g
	build = Items.BUILDS[h.role]
	var diff: int = Global.difficulty if h.team == 1 else 1
	think_rate = [0.45, 0.28, 0.16][diff]
	accuracy = [0.45, 0.8, 1.0][diff]
	aggression = [0.8, 1.0, 1.2][diff]
	retreat_hp = [0.2, 0.28, 0.3][diff]

func update(delta: float) -> void:
	if h.dead:
		retreating = false
		return
	think_t -= delta
	if think_t > 0.0:
		return
	think_t = think_rate * randf_range(0.8, 1.2)
	_think()

# ------------------------------------------------------------------ helpers
func _enemy_heroes(r: float) -> Array:
	var out: Array = []
	for e in game.heroes:
		if not e.dead and e.team != h.team and not e.untargetable and h.dist_to(e) <= r:
			out.append(e)
	return out

func _enemy_minions_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	for u in game.units:
		if u.kind == "minion" and not u.dead and u.team != h.team and u.flat_pos().distance_to(p) <= r:
			out.append(u)
	return out

func _allied_minions_near(p: Vector3, r: float) -> int:
	var n := 0
	for u in game.units:
		if u.kind == "minion" and not u.dead and u.team == h.team and u.flat_pos().distance_to(p) <= r:
			n += 1
	return n

func _closest_enemy_structure(p: Vector3):
	var best = null
	var bd := 1e9
	for s in game.structures:
		if s.dead or s.team == h.team:
			continue
		var d: float = s.flat_pos().distance_to(p)
		if d < bd:
			bd = d
			best = s
	return best

func _enemy_tower_covering(p: Vector3, pad: float = 1.5):
	for s in game.structures:
		if s.dead or s.team == h.team or s.kind != "tower":
			continue
		if s.flat_pos().distance_to(p) <= s.get_range() + s.radius + pad:
			return s
	return null

func _move(goal: Vector3) -> void:
	if h.target != null or not h.has_path() or goal.distance_to(last_goal) > 2.0:
		last_goal = goal
		h.cmd_move(goal)

func _power(list: Array) -> float:
	var p := 0.0
	for x in list:
		p += x.hp * (1.0 + x.level * 0.08) * (x.get_ad() + x.get_ap() * 0.8 + 30.0)
	return p

func _current_lane() -> String:
	if game.time > 5.0 * 60.0:
		return "mid"
	if h.lane == "jungle":
		return "jungle"
	# lane finished? help push mid
	var any_left := false
	for s in game.structures:
		if not s.dead and s.team != h.team and s.lane == h.lane:
			any_left = true
	return h.lane if any_left else "mid"

# ------------------------------------------------------------------ main brain
func _think() -> void:
	if h.skill_points > 0:
		h.auto_level()
	var hp_r: float = h.hp_ratio()
	_shop()
	if game.in_fountain(h):
		if retreating:
			if hp_r > 0.92 and h.mana >= h.max_mana * 0.8:
				retreating = false
			else:
				if h.has_path() or h.target != null:
					h.cmd_stop()
				return
	if h.recall_t > 0.0:
		if not _enemy_heroes(9.0).is_empty():
			h.cancel_recall()
		else:
			return
	var enemies := _enemy_heroes(18.0)
	if not retreating:
		if hp_r < retreat_hp:
			retreating = true
		elif h.mana < h.max_mana * 0.12 and hp_r < 0.6 and enemies.is_empty():
			retreating = true
	if retreating:
		_retreat(enemies)
		return
	var tgt = _choose_fight(enemies)
	if tgt != null:
		_fight(tgt)
		return
	var lane := _current_lane()
	if lane == "jungle":
		_jungle()
	else:
		_lane(lane)

func _busy_with_boss() -> bool:
	return h.target != null and is_instance_valid(h.target) and h.target.kind == "monster" and h.target.is_boss

# ------------------------------------------------------------------ fighting
func _choose_fight(enemies: Array):
	if enemies.is_empty():
		return null
	var best = null
	var bscore := 1e9
	for e in enemies:
		var s: float = e.hp_ratio() * 100.0 + h.dist_to(e) * 2.0
		if s < bscore:
			bscore = s
			best = e
	var allies: Array = game.heroes_near(h.flat_pos(), 20.0, h.team)
	var foes := _enemy_heroes(20.0)
	var adv: float = _power(allies) * aggression / maxf(1.0, _power(foes))
	var easy_kill: bool = best.hp_ratio() < 0.25 and h.hp_ratio() > 0.45
	var tower = _enemy_tower_covering(best.flat_pos(), 1.0)
	if tower != null and not tower.invulnerable:
		var tanked := _allied_minions_near(tower.flat_pos(), tower.get_range() + 1.0) >= 2
		if not (easy_kill and adv > 1.3) and not (tanked and adv > 2.0):
			return null
	var hit_me: bool = h.last_hero_attacker != null and game.time - h.last_hero_attacker_t < 1.5
	if adv >= 0.95 or easy_kill or (hit_me and adv > 0.7):
		return best
	return null

func _fight(t) -> void:
	_use_abilities_on(t)
	if not h.dashing:
		h.cmd_attack(t)
	if h.hp_ratio() < 0.3:
		_use_spell("heal", h.flat_pos())

func _use_spell(sname: String, aim: Vector3) -> bool:
	for i in 2:
		if h.spells[i] == sname and h.spell_cd[i] <= 0.0:
			return h.cmd_spell(i, aim)
	return false

func _predict(t, a: Dictionary) -> Vector3:
	var p: Vector3 = t.flat_pos()
	var tt := float(a.get("delay", 0.0))
	var speed := float(a.get("speed", 0.0))
	if speed > 0.0:
		tt += h.dist_to(t) / speed
	var v: Vector3 = t.vel
	v.y = 0.0
	var err := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (1.0 - accuracy) * 3.0
	return p + v * tt * accuracy + err

func _use_abilities_on(t) -> void:
	var d: float = h.dist_to(t)
	for slot in [3, 0, 2, 1]:
		if not h.can_cast(slot):
			continue
		var a: Dictionary = h.ability(slot)
		if slot == 3 and t.hp_ratio() > 0.7 and _enemy_heroes(14.0).size() < 2 and h.hp_ratio() > 0.45:
			continue
		var ok := false
		match a["type"]:
			"projectile":
				ok = d <= float(a["range"]) * 0.92
			"aoe_target":
				ok = d <= float(a["range"]) + float(a["radius"]) * 0.4
			"cone":
				ok = d <= float(a["range"]) * 0.9
			"aoe_self":
				ok = d <= float(a["radius"]) * 0.8
			"leap":
				ok = d <= float(a["range"])
			"target", "target_dash":
				ok = h.edge_dist(t) <= float(a["range"])
				if a.has("missing_hp") and t.hp_ratio() > 0.55:
					ok = false
			"dash":
				if a.has("dmg"):
					ok = d < float(a["dist"]) + 1.0 and d > 2.0
				else:
					ok = h.hp_ratio() < 0.5 and d < 6.0   # mobility dash: kite back
			"buff":
				ok = d <= maxf(h.get_range() + 3.0, 8.0)
			"blink":
				ok = false
		if not ok:
			continue
		var aim := _predict(t, a)
		if a["type"] == "dash" and not a.has("dmg"):
			aim = h.flat_pos() + (h.flat_pos() - t.flat_pos()).normalized() * 6.0
		if h.cmd_cast(slot, aim, t):
			return

# ------------------------------------------------------------------ retreat & shop
func _retreat(enemies: Array) -> void:
	var me: Vector3 = h.flat_pos()
	if game.in_fountain(h):
		h.cmd_stop()
		return
	var danger := _enemy_heroes(13.0)
	var minion_threat := not _enemy_minions_near(me, 7.0).is_empty()
	if danger.is_empty() and not minion_threat and _enemy_tower_covering(me, 2.0) == null:
		if h.recall_t <= 0.0:
			h.cmd_recall()
		return
	_move(h.fountain)
	if not danger.is_empty():
		if h.hp_ratio() < 0.3:
			_use_spell("heal", me)
		var away: Vector3 = (h.fountain - me).normalized()
		for slot in 4:
			var a: Dictionary = h.ability(slot)
			if a["type"] in ["dash", "blink"] and h.can_cast(slot):
				if h.cmd_cast(slot, me + away * 8.0, null):
					last_goal = Vector3(9999, 0, 9999)
					return
			if a["type"] == "buff" and (a.has("shield") or a.get("buff", {}).has("ms")) and h.can_cast(slot):
				h.cmd_cast(slot, me, null)
		var closest: float = 99.0
		for e in danger:
			closest = minf(closest, h.dist_to(e))
		if h.hp_ratio() < 0.15 and closest < 6.0:
			if _use_spell("flash", me + away * 8.0):
				last_goal = Vector3(9999, 0, 9999)

func _next_item_cost() -> int:
	if build_i >= build.size():
		return 999999
	return h.price_of(build[build_i])

func _shop() -> void:
	var guard := 0
	while build_i < build.size() and guard < 12:
		guard += 1
		var id: String = build[build_i]
		if id in h.items:
			build_i += 1
			continue
		var reason: String = h.can_buy(id)
		if reason == "":
			h.buy(id)
			build_i += 1
			continue
		if reason.begins_with("Inventory full"):
			var cheapest := -1
			var cc := 999999
			for i in h.items.size():
				var it: Dictionary = Items.LIST[h.items[i]]
				if it["cat"] != "boots" and int(it["cost"]) < cc and int(it["cost"]) < 1500:
					cc = int(it["cost"])
					cheapest = i
			if cheapest == -1:
				build_i += 1
				continue
			if h.gold + cc * 0.7 >= h.price_of(id):
				h.sell(cheapest)
				continue
			break
		if reason.begins_with("You can only carry") or reason.begins_with("You already"):
			build_i += 1
			continue
		break

# ------------------------------------------------------------------ laning
func _lane(lane: String) -> void:
	var me: Vector3 = h.flat_pos()
	var et = _closest_enemy_structure(me)
	if et != null and et.kind == "tower":
		var dist_t: float = h.dist_to(et) - et.radius
		if dist_t < et.get_range() + h.radius + 1.5:
			var tanked := _allied_minions_near(et.flat_pos(), et.get_range() + 1.0) > 0
			if et.target == h or not tanked:
				var prog: float = game.lane_progress(lane, me, h.team)
				_move(game.lane_point(lane, h.team, prog - 9.0))
				return
	# farm
	var em := _enemy_minions_near(me, h.get_range() + 7.0)
	var best = null
	var bhp := 1e9
	for m in em:
		var tw = _enemy_tower_covering(m.flat_pos(), 0.5)
		if tw != null and _allied_minions_near(tw.flat_pos(), tw.get_range() + 1.0) == 0:
			continue
		if m.hp < bhp:
			bhp = m.hp
			best = m
	if best != null:
		h.cmd_attack(best)
		if h.mana > h.max_mana * 0.55 and em.size() >= 3:
			_wave_clear(em)
		return
	# siege structures when our minions are there
	if et != null and not et.invulnerable and h.dist_to(et) < 25.0:
		if et.kind == "core" or _allied_minions_near(et.flat_pos(), et.get_range() + 1.0) > 0:
			h.cmd_attack(et)
			return
	# stand behind the front minion of our wave
	var front = game.lane_front(h.team, lane)
	var goal: Vector3
	if front != null:
		var p: float = game.lane_progress(lane, front.flat_pos(), h.team)
		goal = game.lane_point(lane, h.team, p - (4.0 if h.ranged else 1.5))
	else:
		var tw2 = game.outer_tower(h.team, lane)
		var p2: float = game.lane_progress(lane, tw2.flat_pos(), h.team)
		goal = game.lane_point(lane, h.team, p2 + 2.0)
	var side := Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	if me.distance_to(goal) > 3.0:
		_move(goal + side)

func _wave_clear(em: Array) -> void:
	var c := Vector3.ZERO
	for m in em:
		c += m.flat_pos()
	c /= em.size()
	for slot in [0, 2, 1]:
		if not h.can_cast(slot):
			continue
		var a: Dictionary = h.ability(slot)
		if a["type"] in ["projectile", "aoe_target", "cone", "aoe_self"] and a.has("dmg"):
			if a["type"] == "aoe_self" and h.flat_pos().distance_to(c) > float(a["radius"]):
				continue
			if h.cmd_cast(slot, c, null):
				return

# ------------------------------------------------------------------ jungling
func _jungle() -> void:
	var me: Vector3 = h.flat_pos()
	# keep fighting the current monster
	if h.target != null and is_instance_valid(h.target) and not h.target.dead and h.target.kind == "monster":
		_monster_tick(h.target)
		return
	# gank: help allies who are fighting, or hunt weak enemies nearby
	if h.level >= 3:
		for e in game.heroes:
			if e.dead or e.team == h.team or h.dist_to(e) > 32.0:
				continue
			if _enemy_tower_covering(e.flat_pos(), 0.0) != null:
				continue
			var ally_fighting := false
			for a in game.heroes_near(e.flat_pos(), 12.0, h.team):
				if a != h and game.time - a.hit_hero_t < 2.5:
					ally_fighting = true
			if e.hp_ratio() < 0.45 or ally_fighting:
				h.cmd_attack(e)
				return
	# objectives
	for camp in game.camps:
		if camp["alive"].is_empty():
			continue
		if camp["type"] == "drake" and h.level >= 6 and h.hp_ratio() > 0.75:
			_go_fight_camp(camp)
			return
		if camp["type"] == "colossus" and h.level >= 11 and h.hp_ratio() > 0.8 and game.heroes_near(camp["pos"], 22.0, h.team).size() >= 2:
			_go_fight_camp(camp)
			return
	var camp = _best_camp()
	if camp != null:
		_go_fight_camp(camp)
		return
	_lane("mid")

func _best_camp():
	var best = null
	var bd := 1e9
	for camp in game.camps:
		if camp["type"] in ["drake", "colossus"]:
			continue
		if camp["side"] != h.team and h.level < 7:
			continue
		var ready: bool = not camp["alive"].is_empty() or (camp["respawn_at"] >= 0.0 and camp["respawn_at"] - game.time < 12.0)
		if not ready:
			continue
		var d: float = h.flat_pos().distance_to(camp["pos"])
		if camp["side"] != h.team:
			d += 40.0
			if not _enemy_heroes(25.0).is_empty():
				continue
		if d < bd:
			bd = d
			best = camp
	return best

func _go_fight_camp(camp: Dictionary) -> void:
	var me: Vector3 = h.flat_pos()
	if camp["alive"].is_empty() or me.distance_to(camp["pos"]) > 9.0:
		_move(camp["pos"] + (me - camp["pos"]).normalized() * 3.0)
		return
	var best = null
	var bd := 1e9
	for m in camp["alive"]:
		if m.dead:
			continue
		var d: float = h.dist_to(m) - m.max_hp * 0.002
		if d < bd:
			bd = d
			best = m
	if best != null:
		h.cmd_attack(best)
		_monster_tick(best)

func _monster_tick(m) -> void:
	# smite big monsters when they are low
	var big: bool = m.is_boss or m.camp.get("type", "") in ["azure", "ember"] or m.max_hp > 1000.0
	if big and m.hp <= h.smite_damage() and h.dist_to(m) <= 7.0 + m.radius:
		_use_spell("smite", m.flat_pos())
	if h.mana > h.max_mana * 0.35:
		for slot in [0, 2, 1]:
			if not h.can_cast(slot):
				continue
			var a: Dictionary = h.ability(slot)
			var t: String = a["type"]
			if t in ["projectile", "aoe_target", "cone", "target_dash", "target", "buff"] or (t == "aoe_self" and h.dist_to(m) < float(a["radius"])):
				if t in ["target", "target_dash"] and a.get("heroes_only", false):
					continue
				if h.cmd_cast(slot, m.flat_pos(), m):
					return
	if h.hp_ratio() < 0.35:
		_use_spell("heal", h.flat_pos())
