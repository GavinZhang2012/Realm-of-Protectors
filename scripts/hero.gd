class_name Hero
extends Unit
## A Protector. Controlled by the player (PlayerInput) or a BotAI.

const MAX_LEVEL := 15
const SPELLS := {
	"flash": {"name": "Flash", "cd": 60.0, "desc": "Teleport a short distance toward the cursor."},
	"heal": {"name": "Heal", "cd": 40.0, "desc": "Restore health and gain a burst of speed."},
	"smite": {"name": "Smite", "cd": 40.0, "desc": "Deal true damage to a monster or minion near the cursor."},
	"teleport": {"name": "Teleport", "cd": 75.0, "desc": "Vanguards only. Channel for 3.5 seconds, then teleport to the allied tower, minion or Protector nearest the cursor (works on the minimap too). Crowd control interrupts it."},
}
const TELEPORT_CHANNEL := 3.5

## v0.9 role power curves. Each role peaks at a different time of the match:
##   early 0-3 min: Arcanist and Vanguard strong, Stalker and Ranger weak
##   mid   3-7 min: Stalker strongest (ganks, towers), Vanguard gets very tanky, Ranger ramps up fast
##   late  7+  min: Ranger huge damage (and tower damage) but fragile, Vanguard a huge wall with low
##                  damage, Arcanist best wave clear, Stalker weak in fights but a fast split-pusher.
## Values are multipliers at these minutes, linearly blended in between.
const CURVE_MIN := [0.0, 3.0, 5.0, 7.0, 8.5, 10.0]
const ROLE_CURVE := {
	"vanguard": {"dmg": [1.15, 1.15, 0.95, 0.85, 0.75, 0.7], "hp": [1.1, 1.15, 1.35, 1.5, 1.7, 1.8],
		"def": [0.85, 0.85, 0.8, 0.75, 0.7, 0.7], "tower": [1.0, 1.0, 1.0, 1.0, 0.9, 0.9],
		"wave": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "ms": [0.3, 0.3, 0.3, 0.4, 0.5, 0.5]},
	"arcanist": {"dmg": [1.25, 1.2, 1.05, 1.0, 1.05, 1.05], "hp": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"def": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "tower": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"wave": [1.2, 1.2, 1.3, 1.4, 1.6, 1.6], "ms": [0.6, 0.6, 0.3, 0.0, 0.0, 0.0]},
	"stalker": {"dmg": [0.72, 0.78, 1.15, 1.15, 0.85, 0.8], "hp": [0.85, 0.9, 1.05, 1.05, 0.95, 0.95],
		"def": [1.0, 1.0, 0.95, 0.95, 1.0, 1.0], "tower": [0.8, 0.9, 1.3, 1.4, 1.6, 1.6],
		"wave": [1.0, 1.0, 1.2, 1.3, 1.6, 1.6], "ms": [0.0, 0.0, 0.4, 0.5, 1.2, 1.2]},
	"ranger": {"dmg": [0.75, 0.78, 0.9, 1.15, 1.4, 1.5], "hp": [0.9, 0.9, 0.95, 0.95, 0.9, 0.9],
		"def": [1.05, 1.05, 1.05, 1.05, 1.1, 1.1], "tower": [1.0, 1.0, 1.2, 1.5, 1.9, 2.0],
		"wave": [1.0, 1.0, 1.1, 1.2, 1.3, 1.4], "ms": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]},
}
const PHASE_NAMES := ["Early game", "Mid game", "Late game"]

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
var tp_t: float = 0.0            # Teleport channel time left
var tp_target = null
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
# --- passive state (v0.7). What each counter means depends on the Protector (see passive_*).
var p_count: int = 0          # attack counter / charges / stacks
var p_t: float = 0.0          # passive cooldown or stack timer
var p_amp_t: float = -100.0   # Solis: abilities cast until this time deal +30%
var curve_t: float = 0.0          # refresh role-curve stats every few seconds
var last_hurt_t: float = -100.0   # last time we took damage (out-of-combat regen, v0.8)
var dummy: bool = false       # Test Mode target: never moves, respawns where it stands
var home: Vector3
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
	elif role == "vanguard":
		spells = ["flash", "teleport"]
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
	max_hp = (bs["hp"] + bs["hp_l"] * lv + float(mods.get("hp", 0.0)) + item_stat("hp")) * role_curve("hp")
	max_mana = bs["mana"] + bs["mana_l"] * lv + item_stat("mana")
	ad = bs["ad"] + bs["ad_l"] * lv + float(mods.get("ad", 0.0)) + item_stat("ad")
	ap = float(mods.get("ap", 0.0)) + item_stat("ap")
	armor = bs["armor"] + bs["armor_l"] * lv + float(mods.get("armor", 0.0)) + item_stat("armor")
	mr = bs["mr"] + bs["mr_l"] * lv + item_stat("mr")
	base_as = bs["as"]
	as_bonus = bs["as_l"] * lv + item_stat("as")
	attack_range = bs["range"]
	move_speed = bs["ms"] + item_stat("ms") + role_curve("ms")
	crit = minf(1.0, item_stat("crit"))
	lifesteal = item_stat("lifesteal")
	magic_pen = minf(0.6, item_stat("mpen"))
	thorns = item_stat("thorns")
	on_hit_magic = item_stat("onhit")
	monster_bonus = item_stat("monster")
	cdr = item_stat("cdr")
	tenacity = item_stat("ten") + (0.15 if role == "vanguard" else 0.0)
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
	match pid:
		"kaida":
			p_count += 1
			if p_count >= 3:
				p_count = 0
				var bonus_k: float = 30.0 + 5.0 * level + 0.25 * get_ad()
				extra += bonus_k
				heal(bonus_k * 0.4)
				game.fx.slash(t.flat_pos(), Color(1.0, 0.7, 0.5))
		"grit":
			p_count += 1
			if p_count >= 5:
				p_count = 0
				extra += 20.0 + 6.0 * level + 0.5 * get_ad()
				game.fx.impact(t.flat_pos() + Vector3(0, 1.3, 0), Color(1, 0.6, 0.2), 1.4)
				Global.sound("gun", t.flat_pos(), 0.0, 0.05)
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
	if pid == "thorne" and source != null and is_instance_valid(source) and source.kind == "monster":
		amount *= 0.9
	var got := _take_damage_inner(amount, dtype, source, show_number)
	# Brakka: Bedrock
	if pid == "brakka" and not dead and p_t <= 0.0 and hp < max_hp * 0.35:
		p_t = 30.0
		add_shield(max_hp * 0.15, 4.0)
		game.fx.bubble(self, Color(0.85, 0.78, 0.6), 4.0)
		game.fx.ring(flat_pos(), 2.0, Color(0.85, 0.78, 0.6), 0.5)
		Global.sound("shield", flat_pos(), 0.0, 0.0)
	return got

func _take_damage_inner(amount: float, dtype: String, source, show_number: bool) -> float:
	if amount > 0.0 and not invulnerable:
		last_hurt_t = game.time
	if recall_t > 0.0 and amount > 0.0 and not invulnerable:
		recall_t = 0.0
		if is_player:
			game.hud.announce("Recall cancelled", Color(1, 0.6, 0.6), 0.8)
	if source != null and is_instance_valid(source) and source.kind == "hero" and source.team != team:
		damage_log[source] = game.time
	return super.take_damage(amount, dtype, source, show_number)

func _on_cc() -> void:
	cancel_recall()

# ------------------------------------------------------------------ passives (v0.7)
func passive() -> Dictionary:
	return pdata.get("passive", {})

## Extra damage multiplier this Protector deals to `t` (all sources: attacks and abilities).
## Match time in minutes used for the role curves (Test Mode can pin a phase).
func phase_minutes() -> float:
	if game == null:
		return 0.0
	if game.practice != null and game.practice.phase_min >= 0.0:
		return game.practice.phase_min
	return game.time / 60.0

static func phase_of(minutes: float) -> int:
	return 0 if minutes < 3.0 else (1 if minutes < 7.0 else 2)

## Role curve value for `stat` right now.
func role_curve(stat: String) -> float:
	var vals: Array = ROLE_CURVE[role][stat]
	var m := phase_minutes()
	if m <= CURVE_MIN[0]:
		return vals[0]
	for i in range(1, CURVE_MIN.size()):
		if m <= CURVE_MIN[i]:
			var k: float = (m - CURVE_MIN[i - 1]) / (CURVE_MIN[i] - CURVE_MIN[i - 1])
			return lerpf(vals[i - 1], vals[i], k)
	return vals[vals.size() - 1]

func _near_allied_tower(r := 16.0) -> bool:
	for st in game.structures:
		if st.team == team and not st.dead and st.kind == "tower" and st.flat_pos().distance_to(flat_pos()) < r:
			return true
	return false

## Extra multiplier on all damage this Protector deals to `t` (role curve, role bonuses, passives).
func passive_mult(t) -> float:
	var m := 1.0
	if pid == "vex" and t.kind == "hero" and t.hp_ratio() < 0.5:
		m *= 1.15
	var mins := phase_minutes()
	match t.kind:
		"hero":
			m *= role_curve("dmg")
			# Arcanist "Ganker" (0-5 min): +20% on a Protector an ally hit in the last 3 s
			if role == "arcanist" and mins < 5.0:
				for a in t.damage_log:
					if a != self and is_instance_valid(a) and a.team == team and game.time - float(t.damage_log[a]) < 3.0:
						m *= 1.2
						break
			# Arcanist "Warden" (3-7 min): +15% near your own towers
			if role == "arcanist" and mins >= 3.0 and mins < 7.0 and _near_allied_tower():
				m *= 1.15
			# Stalker "Ambusher" (7+ min): +30% on a Protector with no allies within 10 m
			if role == "stalker" and mins >= 7.0 and game.heroes_near(t.flat_pos(), 10.0, t.team).size() <= 1:
				m *= 1.3
		"tower", "core":
			m *= role_curve("tower")
		"minion", "monster":
			m *= role_curve("wave")
	return m

## Multiplier on damage this Protector takes (role curve "def", Arcanist Warden).
func defense_mult() -> float:
	var m := role_curve("def")
	if role == "arcanist":
		var mins := phase_minutes()
		if mins >= 3.0 and mins < 7.0 and _near_allied_tower():
			m *= 0.85
	return m

## Ability damage multiplier (Solis: Astral Charge).
func ability_amp() -> float:
	return 1.3 if game.time < p_amp_t else 1.0

## Number shown on the passive icon (stacks / charges / attack count), -1 = none.
func passive_stacks() -> int:
	match pid:
		"kaida": return p_count
		"grit": return p_count
		"solis": return p_count
		"lyra": return p_count
		"brakka": return int(ceil(p_t)) if p_t > 0.0 else -1
	return -1

## Called by Abilities.hit when one of our abilities hits `u`.
func on_ability_hit(u) -> void:
	if pid == "morwen" and not u.dead and not u.structure:
		u.set_meta("hex_t", game.time + 4.0)

## Called when we get a kill or an assist on an enemy Protector.
func on_takedown() -> void:
	if pid == "vex":
		ability_cd[0] = 0.0
		game.fx.ring(flat_pos(), 1.5, Color(1.0, 0.35, 0.4), 0.4)

func _on_attack_landed(t, dealt: float, is_crit: bool) -> void:
	if t == null or not is_instance_valid(t):
		return
	match pid:
		"morwen":
			if not t.dead and t.has_meta("hex_t") and game.time < float(t.get_meta("hex_t")):
				t.remove_meta("hex_t")
				t.take_damage(30.0 + 8.0 * level + 0.35 * get_ap(), "magic", self)
				game.fx.burst(t.flat_pos() + Vector3(0, 1.2, 0), Color(0.5, 1.0, 0.45), 1.3)
		"lyra":
			p_count = mini(4, p_count + 1)
			p_t = 3.0
			add_buff("Tailwind", {"ms": 0.5 * p_count, "as": 0.05 * p_count}, 3.0)

## Test Mode dummy: stands still; only hits back (in range) when the panel says so.
func _dummy_update(delta: float) -> void:
	if dead:
		respawn_t -= delta
		if respawn_t <= 0.0:
			respawn()
		return
	update_status(delta)
	_passive_tick(delta)
	_curve_tick(delta)
	if dashing:
		dash_tick(delta)
		return
	if not can_act():
		return
	if game.practice != null and game.practice.fight_back:
		if target == null or not is_instance_valid(target) or target.dead or edge_dist(target) > get_range():
			target = game.nearest_enemy(flat_pos(), team, get_range(), false)
		attack_tick()
	else:
		target = null

func _curve_tick(delta: float) -> void:
	curve_t -= delta
	if curve_t <= 0.0:
		curve_t = 2.0
		var ratio := hp_ratio()
		recalc(true)
		hp = max_hp * ratio

func _passive_tick(delta: float) -> void:
	match pid:
		"brakka":
			p_t = maxf(0.0, p_t - delta)
		"lyra":
			if p_t > 0.0:
				p_t -= delta
				if p_t <= 0.0:
					p_count = 0
		"thorne":
			var home := brush != -1
			if not home:
				for c in game.camps:
					if c["pos"].distance_to(flat_pos()) < 12.0:
						home = true
						break
			if home and hp < max_hp:
				heal(max_hp * 0.015 * delta)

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
	if dummy:
		respawn_t = 3.0
	visible = false
	game.fx.sparks(flat_pos() + Vector3(0, 1.2, 0), pdata["color"].lightened(0.3), 26, 8.0, 0.8, 0.3)
	game.fx.shockwave(flat_pos(), 3.0, Global.team_color(team), 0.5)
	Global.sound("death", flat_pos(), 0.0 if is_player else -3.0)
	game.on_unit_killed(self, killer)

func respawn() -> void:
	dead = false
	hp = max_hp
	mana = max_mana
	if dummy:
		teleport(home)
	else:
		teleport(fountain + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)))
	visible = true
	game.fx.level_up(flat_pos())
	stun_t = 0.0
	root_t = 0.0
	knock_t = 0.0
	silence_t = 0.0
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
	if tp_t > 0.0:
		tp_t = 0.0
		tp_target = null
		if is_player:
			game.hud.announce("Teleport cancelled", Color(1, 0.6, 0.6), 0.8)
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
	return not dead and can_act() and silence_t <= 0.0 and taunt_t <= 0.0 and not dashing and ability_ranks[slot] > 0 and ability_cd[slot] <= 0.0 and mana >= ability_mana(slot)

func cmd_cast(slot: int, aim: Vector3, tgt = null) -> bool:
	if not can_cast(slot):
		if is_player and not dead:
			Global.sound("error", null, -6.0, 0.0, 250)
		return false
	var cost := ability_mana(slot)
	# Solis: Astral Charge - with 3 charges this cast is empowered
	var old_amp := p_amp_t
	if pid == "solis" and p_count >= 3:
		p_amp_t = game.time + 3.2
	if not Abilities.cast(self, slot, aim, tgt):
		p_amp_t = old_amp
		return false
	if pid == "solis":
		if p_amp_t > old_amp:
			p_count = 0
			game.fx.ring(flat_pos(), 1.8, Color(0.6, 0.85, 1.0), 0.5)
		else:
			p_count = mini(3, p_count + 1)
	cancel_recall()
	reveal_t = game.time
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
		"teleport":
			var dest = teleport_target_near(aim)
			if dest == null:
				if is_player:
					game.hud.announce("Teleport needs an allied tower, minion or Protector at the cursor", Color(1, 0.7, 0.4), 1.4)
					Global.sound("error", null, -6.0, 0.0, 250)
				return false
			cancel_recall()
			target = null
			attack_move = false
			clear_path()
			tp_t = TELEPORT_CHANNEL
			tp_target = dest
			var tc := Color(0.7, 0.55, 1.0)
			game.fx.ring(p, 1.8, tc, TELEPORT_CHANNEL)
			game.fx.aura(self, tc, TELEPORT_CHANNEL, func(): return tp_t > 0.0)
			game.fx.ring(dest.flat_pos(), 2.4, tc, TELEPORT_CHANNEL)
			game.fx.telegraph(dest.flat_pos(), 2.4, tc, TELEPORT_CHANNEL)
			Global.sound("recall", p, -1.0, 0.0)
			if dest.kind == "hero" and dest.is_player and not is_player:
				game.hud.feed("%s is teleporting to you!" % display_name, Global.team_color(team).lightened(0.3))
			spell_cd[i] = SPELLS[sp]["cd"]
			return true
	cancel_recall()
	spell_cd[i] = SPELLS[sp]["cd"]
	return true

## Best allied unit to Teleport to near a point (towers, minions, Protectors; not yourself).
func teleport_target_near(aim: Vector3, r := 9.0):
	var best = null
	var bs := 1e9
	for u in game.units:
		if u.dead or u.team != team or u == self or u.kind == "core" or u.kind == "monster":
			continue
		if u.kind == "tower" and u.invulnerable and u.hp <= 0.0:
			continue
		var d: float = u.flat_pos().distance_to(aim)
		if d > r + u.radius:
			continue
		var score := d - (2.0 if u.kind == "tower" else 0.0)
		if score < bs:
			bs = score
			best = u
	return best

func _finish_teleport() -> void:
	var dest = tp_target
	tp_target = null
	if dest == null or not is_instance_valid(dest) or dest.dead:
		spell_cd[spells.find("teleport")] *= 0.5
		if is_player:
			game.hud.announce("Teleport target lost", Color(1, 0.7, 0.4), 1.0)
		return
	var from := flat_pos()
	var off: Vector3 = (MapData.fountain_pos(team) - dest.flat_pos())
	off.y = 0.0
	off = off.normalized() * (dest.radius + 1.6) if off.length() > 0.1 else Vector3(2, 0, 0)
	var to: Vector3 = game.nav.nearest_free(dest.flat_pos() + off)
	game.fx.pillar(from, 1.2, Color(0.7, 0.55, 1.0), 6.0, 0.4)
	teleport(to)
	game.fx.pillar(to, 1.4, Color(0.7, 0.55, 1.0), 6.0, 0.5)
	game.fx.shockwave(to, 3.5, Color(0.7, 0.55, 1.0), 0.45)
	Global.sound("blink", to, 0.0, 0.0)
	if is_player:
		game.camera_rig.snap_to(to)

func smite_damage() -> float:
	return 450.0 + 35.0 * level

# ------------------------------------------------------------------ per-frame
func update(delta: float) -> void:
	if dummy:
		_dummy_update(delta)
		return
	if dead:
		# v0.7: while dead your abilities refresh, and summoner spells keep cooling down
		for i in 4:
			ability_cd[i] = 0.0
		for i in 2:
			if spell_cd[i] > 0.0:
				spell_cd[i] -= delta
		respawn_t -= delta
		if respawn_t <= 0.0:
			respawn()
		return
	update_status(delta)
	_passive_tick(delta)
	_curve_tick(delta)
	# v0.8: out of combat (no damage taken for 5 s) you recover 1.2% health and 1.5% mana per second
	if game.time - last_hurt_t > 5.0:
		if hp < max_hp:
			hp = minf(max_hp, hp + max_hp * 0.012 * delta)
		if mana < max_mana:
			mana = minf(max_mana, mana + max_mana * 0.015 * delta)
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
	if tp_t > 0.0:
		tp_t -= delta
		if tp_target == null or not is_instance_valid(tp_target) or tp_target.dead or tp_t <= 0.0:
			tp_t = 0.0
			_finish_teleport()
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
	if taunt_t > 0.0 and taunter != null and is_instance_valid(taunter):
		target = taunter
		attack_move = false
	if target != null:
		if not is_instance_valid(target) or target.dead or target.untargetable or (target.kind == "hero" and not game.sees(team, target)):
			target = null
		elif attack_tick():
			clear_path()
			return
		else:
			if root_t <= 0.0:
				chase(target, delta)
			return
	if attack_move:
		var e = game.nearest_enemy(flat_pos(), team, get_range() + 3.0, true)
		if e != null and (controller != null or e.visible):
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
