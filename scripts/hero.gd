class_name Hero
extends Unit
## A Protector. Controlled by the player (PlayerInput) or a BotAI.

const MAX_LEVEL := 15
const SPELLS := {
	"flash": {"name": "Flash", "cd": 100.0, "desc": "Teleport a short distance toward the cursor."},
	"heal": {"name": "Heal", "cd": 80.0, "desc": "Restore health and gain a burst of speed."},
	"smite": {"name": "Smite", "cd": 40.0, "desc": "Deal true damage to a monster or minion near the cursor."},
}

var pid: String = ""
var pdata: Dictionary
var role: String = ""
var lane: String = ""
var abilities: Array = []
var level: int = 1
var xp: float = 0.0
var gold: float = 500.0
var items: Array = []
var ability_ranks: Array = [0, 0, 0, 0]
var ability_cd: Array = [0.0, 0.0, 0.0, 0.0]
var skill_points: int = 1
var spells: Array = ["flash", "heal"]
var spell_cd: Array = [0.0, 0.0]
var is_player: bool = false
var controller = null
var kills: int = 0
var deaths: int = 0
var assists: int = 0
var cs: int = 0
var respawn_t: float = 0.0
var recall_t: float = 0.0
var empower_dmg: float = 0.0
var empower_t: float = 0.0
var cdr: float = 0.0
var monster_bonus: float = 0.0
var gold_mult: float = 1.0
var attack_move: bool = false
var attack_move_dest: Vector3
var acquire_t: float = 0.0
var streak: int = 0              # kills since last death (raises this Protector's bounty)
var total_gold: float = 0.0      # all gold earned (for comeback maths)
var damage_log: Dictionary = {}   # enemy hero -> last time they hit us
var base_stats: Dictionary
var fountain: Vector3

func init_hero(g, t: int, protector_id: String, assigned_lane: String) -> void:
	setup(g, t)
	kind = "hero"
	pid = protector_id
	pdata = Protectors.LIST[pid]
	role = pdata["role"]
	lane = assigned_lane
	display_name = pdata["name"]
	abilities = pdata["abilities"]
	base_stats = Protectors.BASE[role]
	ranged = base_stats["ranged"]
	proj_color = pdata["accent"]
	radius = 0.9
	bar_height = 4.3
	if role == "stalker":
		spells = ["flash", "smite"]
	fountain = MapData.fountain_pos(t)
	model = Models.hero(pdata, t)
	model.scale = Vector3.ONE * 1.35
	add_child(model)
	recalc(true)
	hp = max_hp
	mana = max_mana

# ------------------------------------------------------------------ stats
func item_stat(k: String) -> float:
	var s := 0.0
	for id in items:
		s += float(Items.LIST[id]["stats"].get(k, 0.0))
	return s

func recalc(first := false) -> void:
	var bs := base_stats
	var lv := float(level - 1)
	var mods: Dictionary = pdata["mods"]
	var old_max := max_hp
	var old_mana := max_mana
	max_hp = bs["hp"] + bs["hp_l"] * lv + float(mods.get("hp", 0.0)) + item_stat("hp")
	max_mana = bs["mana"] + bs["mana_l"] * lv + item_stat("mana")
	ad = bs["ad"] + bs["ad_l"] * lv + float(mods.get("ad", 0.0)) + item_stat("ad")
	ap = float(mods.get("ap", 0.0)) + item_stat("ap")
	armor = bs["armor"] + bs["armor_l"] * lv + float(mods.get("armor", 0.0)) + item_stat("armor")
	mr = bs["mr"] + bs["mr_l"] * lv + item_stat("mr")
	base_as = bs["as"]
	as_bonus = bs["as_l"] * lv + item_stat("as")
	attack_range = bs["range"]
	move_speed = bs["ms"] + item_stat("ms")
	crit = minf(1.0, item_stat("crit"))
	lifesteal = item_stat("lifesteal")
	magic_pen = minf(0.6, item_stat("mpen"))
	thorns = item_stat("thorns")
	on_hit_magic = item_stat("onhit")
	monster_bonus = item_stat("monster")
	cdr = item_stat("cdr")
	hp_regen = bs["hp_regen"] * (1.0 + lv * 0.1) + item_stat("hp_regen")
	mana_regen = bs["mana_regen"] * (1.0 + lv * 0.08) + item_stat("mana_regen")
	if not first:
		hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))
		mana = minf(max_mana, mana + maxf(0.0, max_mana - old_mana))

func get_cdr() -> float:
	return minf(0.45, cdr + b("cdr"))

func xp_needed() -> float:
	return 80.0 + 50.0 * (level - 1)

func gain_xp(amount: float) -> void:
	if level >= MAX_LEVEL:
		return
	# comeback: Protectors below the enemy team's average level learn faster
	var behind: float = game.avg_level(1 - team) - level
	if behind > 0.0:
		amount *= 1.0 + minf(0.6, behind * 0.2)
	xp += amount
	while level < MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		skill_points += 1
		recalc()
		if not dead:
			game.fx.level_up(flat_pos())
		if is_player:
			game.hud.announce("Level %d!" % level, Color(1, 0.9, 0.4), 1.2)
		if controller != null or Global.auto_level:
			auto_level()
	if level >= MAX_LEVEL:
		xp = 0.0

func add_gold(amount: float) -> void:
	var g: float = amount * gold_mult * game.comeback_mult(team)
	gold += g
	total_gold += g

func max_rank(slot: int) -> int:
	return 3 if slot == 3 else 4

func can_level(slot: int) -> bool:
	if skill_points <= 0:
		return false
	var r: int = ability_ranks[slot]
	if r >= max_rank(slot):
		return false
	if slot == 3:
		return level >= 4 * (r + 1)
	return r < int((level + 1) / 2)

func level_ability(slot: int) -> bool:
	if not can_level(slot):
		return false
	ability_ranks[slot] += 1
	skill_points -= 1
	return true

func auto_level() -> void:
	var order := [3, 0, 2, 1]
	var guard := 0
	while skill_points > 0 and guard < 20:
		guard += 1
		var done := false
		if can_level(3):
			done = level_ability(3)
		else:
			# keep Q ahead, then E, then W, but put a point in each early
			var best := -1
			for s in [0, 2, 1]:
				if ability_ranks[s] == 0 and can_level(s):
					best = s
					break
			if best == -1:
				for s in [0, 2, 1]:
					if can_level(s):
						best = s
						break
			if best != -1:
				done = level_ability(best)
		if not done:
			break

# ------------------------------------------------------------------ items
## v0.2: equipment can be bought anywhere on the map (like Honor of Kings).
func in_shop_range() -> bool:
	return true

func price_of(id: String) -> int:
	var it: Dictionary = Items.LIST[id]
	var cost: int = it["cost"]
	if it.has("from") and it["from"] in items:
		cost -= int(Items.LIST[it["from"]]["cost"])
	return cost

func can_buy(id: String) -> String:
	var it: Dictionary = Items.LIST[id]
	if not in_shop_range():
		return "Go back to your base to shop."
	if id in items:
		return "You already own this."
	if gold < price_of(id):
		return "Not enough gold."
	var upgrading: bool = it.has("from") and it["from"] in items
	if it["cat"] == "boots" and not upgrading:
		for o in items:
			if Items.LIST[o]["cat"] == "boots":
				return "You can only carry one pair of boots."
	if items.size() >= 6 and not upgrading:
		return "Inventory full. Sell something first."
	return ""

func buy(id: String) -> bool:
	if can_buy(id) != "":
		return false
	var it: Dictionary = Items.LIST[id]
	gold -= price_of(id)
	if it.has("from") and it["from"] in items:
		items[items.find(it["from"])] = id
	else:
		items.append(id)
	recalc()
	if is_player:
		Global.sound("coin", null, 0.0, 0.03)
		game.fx.sparks(flat_pos() + Vector3(0, 2.0, 0), Color(1, 0.85, 0.3), 14, 4.0, 0.6, 0.2)
	return true

func sell(index: int) -> bool:
	if not in_shop_range() or index < 0 or index >= items.size():
		return false
	var id: String = items[index]
	gold += int(Items.LIST[id]["cost"] * 0.7)
	items.remove_at(index)
	recalc()
	if is_player:
		Global.sound("coin", null, -4.0, 0.03)
	hp = minf(hp, max_hp)
	mana = minf(mana, max_mana)
	return true

func items_value() -> int:
	var v := 0
	for id in items:
		v += int(Items.LIST[id]["cost"])
	return v

# ------------------------------------------------------------------ combat hooks
func attack_bonus(t) -> float:
	var extra := 0.0
	if empower_t > 0.0 and empower_dmg > 0.0:
		extra += empower_dmg
		empower_dmg = 0.0
		empower_t = 0.0
		game.fx.burst(t.flat_pos() + Vector3(0, 1.2, 0), pdata["accent"], 1.2)
	if t.kind == "monster":
		extra += get_ad() * monster_bonus
		if role == "stalker":
			extra += 20.0 + level * 4.0
	var burn := b("burn")
	if burn > 0.0 and t.kind in ["hero", "monster", "minion"]:
		extra += burn
		t.apply_slow(0.15, 1.0)
	return extra

func take_damage(amount: float, dtype: String, source, show_number := true) -> float:
	if recall_t > 0.0 and amount > 0.0 and not invulnerable:
		cancel_recall()
	if source != null and is_instance_valid(source) and source.kind == "hero" and source.team != team:
		damage_log[source] = game.time
	return super.take_damage(amount, dtype, source, show_number)

func _on_cc() -> void:
	cancel_recall()

func die(killer) -> void:
	if dead:
		return
	dead = true
	target = null
	attack_move = false
	dashing = false
	position.y = 0.0
	cancel_recall()
	clear_path()
	slows.clear()
	shields.clear()
	buffs.clear()
	_rebuild_bonus()
	deaths += 1
	respawn_t = 4.0 + level * 1.6 + minf(8.0, game.time / 60.0)
	visible = false
	game.fx.sparks(flat_pos() + Vector3(0, 1.2, 0), pdata["color"].lightened(0.3), 26, 8.0, 0.8, 0.3)
	game.fx.shockwave(flat_pos(), 3.0, Global.team_color(team), 0.5)
	Global.sound("death", flat_pos(), 0.0 if is_player else -3.0)
	game.on_unit_killed(self, killer)

func respawn() -> void:
	dead = false
	hp = max_hp
	mana = max_mana
	teleport(fountain + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
	visible = true
	game.fx.level_up(flat_pos())
	stun_t = 0.0
	root_t = 0.0
	damage_log.clear()
	if is_player:
		game.camera_rig.snap_to(flat_pos())

func assist_heroes(window := 12.0) -> Array:
	var out: Array = []
	for h in damage_log:
		if is_instance_valid(h) and game.time - float(damage_log[h]) <= window:
			out.append(h)
	return out

# ------------------------------------------------------------------ commands
func cancel_recall() -> void:
	if recall_t > 0.0:
		recall_t = 0.0
		if is_player:
			game.hud.announce("Recall cancelled", Color(1, 0.6, 0.6), 0.8)

func cmd_move(p: Vector3) -> void:
	if dead:
		return
	cancel_recall()
	target = null
	attack_move = false
	set_destination(p)

func cmd_attack(u) -> void:
	if dead or u == null or not is_instance_valid(u) or u.dead or u.team == team:
		return
	cancel_recall()
	attack_move = false
	if target != u:
		target = u
		repath_t = 0.0

func cmd_attack_move(p: Vector3) -> void:
	if dead:
		return
	cancel_recall()
	target = null
	attack_move = true
	attack_move_dest = p
	set_destination(p)

func cmd_stop() -> void:
	cancel_recall()
	target = null
	attack_move = false
	clear_path()

func cmd_recall() -> void:
	if dead or recall_t > 0.0 or dashing:
		return
	target = null
	attack_move = false
	clear_path()
	recall_t = 6.0
	game.fx.ring(flat_pos(), 1.6, Color(0.5, 0.8, 1.0), 6.0)
	game.fx.aura(self, Color(0.5, 0.8, 1.0), 6.0, func(): return recall_t > 0.0)
	Global.sound("recall", flat_pos(), -2.0)

func ability(slot: int) -> Dictionary:
	return abilities[slot]

func ability_mana(slot: int) -> float:
	var r: int = maxi(1, ability_ranks[slot])
	return float(Abilities.val(abilities[slot], "mana", r, 0.0))

func can_cast(slot: int) -> bool:
	return not dead and can_act() and not dashing and ability_ranks[slot] > 0 and ability_cd[slot] <= 0.0 and mana >= ability_mana(slot)

func cmd_cast(slot: int, aim: Vector3, tgt = null) -> bool:
	if not can_cast(slot):
		if is_player and not dead:
			Global.sound("error", null, -6.0, 0.0, 250)
		return false
	var cost := ability_mana(slot)
	if not Abilities.cast(self, slot, aim, tgt):
		return false
	cancel_recall()
	mana -= cost
	ability_cd[slot] = ability_cooldown(slot, ability_ranks[slot])
	return true

## Cooldown after cooldown reduction. v0.3: basic skills 20% shorter, ultimates 45% shorter.
func ability_cooldown(slot: int, rank: int) -> float:
	var base := float(Abilities.val(abilities[slot], "cd", rank, 5.0))
	return base * (1.0 - get_cdr()) * (0.55 if slot == 3 else 0.8)

func cmd_spell(i: int, aim: Vector3) -> bool:
	if dead or not can_act() or spell_cd[i] > 0.0:
		return false
	var sp: String = spells[i]
	var p := flat_pos()
	match sp:
		"flash":
			var to := aim - p
			to.y = 0
			if to.length() < 0.1:
				to = facing
			var dest: Vector3 = game.nav.blink_target(p, p + to.normalized() * minf(to.length(), 7.5))
			game.fx.burst(p + Vector3(0, 1, 0), Color(1, 0.95, 0.5), 1.4)
			game.fx.pillar(p, 1.0, Color(1, 0.95, 0.5), 5.0, 0.35)
			Global.sound("blink", p)
			teleport(dest)
			if dashing:
				dashing = false
			game.fx.burst(dest + Vector3(0, 1, 0), Color(1, 0.95, 0.5), 1.4)
		"heal":
			heal(90.0 + 18.0 * level)
			add_buff("Heal", {"ms": 2.5}, 1.5)
			game.fx.ring(p, 2.0, Color(0.4, 1.0, 0.5), 0.6)
			game.fx.aura(self, Color(0.4, 1.0, 0.5), 1.5)
			Global.sound("shield", p)
		"smite":
			var best = null
			var bd := 7.0
			for u in game.units:
				if u.dead or u.team == team or not (u.kind == "monster" or u.kind == "minion"):
					continue
				var d: float = u.flat_pos().distance_to(aim)
				if d < 6.0 and dist_to(u) <= 7.0 + u.radius and d < bd:
					bd = d
					best = u
			if best == null:
				return false
			game.fx.beam(p + Vector3(0, 3, 0), best.flat_pos() + Vector3(0, 1, 0), Color(1, 0.8, 0.3))
			game.fx.blast(best.flat_pos(), 2.5, Color(1, 0.7, 0.3))
			best.take_damage(smite_damage(), "true", self)
	cancel_recall()
	spell_cd[i] = SPELLS[sp]["cd"]
	return true

func smite_damage() -> float:
	return 450.0 + 35.0 * level

# ------------------------------------------------------------------ per-frame
func update(delta: float) -> void:
	if dead:
		respawn_t -= delta
		if respawn_t <= 0.0:
			respawn()
		return
	update_status(delta)
	for i in 4:
		if ability_cd[i] > 0.0:
			ability_cd[i] -= delta
	for i in 2:
		if spell_cd[i] > 0.0:
			spell_cd[i] -= delta
	if empower_t > 0.0:
		empower_t -= delta
	if controller != null:
		controller.update(delta)
	if dashing:
		dash_tick(delta)
		return
	if recall_t > 0.0:
		recall_t -= delta
		if recall_t <= 0.0:
			recall_t = 0.0
			teleport(fountain + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
			if is_player:
				game.camera_rig.snap_to(flat_pos())
		return
	if not can_act():
		return
	if target != null:
		if not is_instance_valid(target) or target.dead or target.untargetable:
			target = null
		elif attack_tick():
			clear_path()
			return
		else:
			if root_t <= 0.0:
				chase(target, delta)
			return
	if attack_move:
		var e = game.nearest_enemy(flat_pos(), team, get_range() + 6.0, true)
		if e != null:
			target = e
			return
		if not step_path(delta):
			attack_move = false
		return
	if not step_path(delta) and controller == null:
		# idle (human player only): auto-lock onto an enemy that walks into attack range
		acquire_t -= delta
		if acquire_t <= 0.0:
			acquire_t = 0.2
			var e = game.auto_target(self, get_range() + 1.0, flat_pos())
			if e != null:
				target = e
