class_name Hero
extends Unit
## A Protector. Controlled by the player (PlayerInput) or a BotAI.

const MAX_LEVEL := 15
const SPELLS := {
	"flash": {"name": "Flash", "cd": 60.0, "desc": "Teleport a short distance toward the cursor."},
	"heal": {"name": "Heal", "cd": 40.0, "desc": "Restore health and gain a burst of speed."},
	"smite": {"name": "Smite", "cd": 40.0, "desc": "Deal true damage to a monster or minion near the cursor."},
	"teleport": {"name": "Teleport", "cd": 75.0, "desc": "Vanguards only. Channel for 3.5 seconds, then teleport to the allied tower, minion or Protector nearest the cursor (works on the minimap too). Crowd control interrupts it."},
	# v1.5 loadout spells
	"barrier": {"name": "Barrier", "cd": 60.0, "desc": "Gain a shield for 2.5 seconds that grows with your level."},
	"purify": {"name": "Purify", "cd": 75.0, "desc": "Works even while stunned: removes every crowd control on you and makes you immune to it for 1 second."},
	"sprint": {"name": "Sprint", "cd": 70.0, "desc": "Removes slows and makes you much faster for 4 seconds."},
	"scorch": {"name": "Scorch", "cd": 70.0, "desc": "Set the enemy Protector nearest the cursor on fire: true damage over 5 seconds (grows with your level)."},
	"frostbite": {"name": "Frostbite", "cd": 75.0, "desc": "Chill the enemy Protector nearest the cursor: slowed by 50% for 2.5 seconds and deals 30% less damage."},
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
	"vanguard": {"dmg": [1.08, 1.08, 0.92, 0.82, 0.72, 0.68], "hp": [1.05, 1.1, 1.28, 1.38, 1.45, 1.5],
		"def": [0.9, 0.9, 0.86, 0.84, 0.85, 0.86], "tower": [1.0, 1.0, 1.0, 1.0, 0.9, 0.9],
		"wave": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "ms": [0.3, 0.3, 0.3, 0.4, 0.5, 0.5]},
	"arcanist": {"dmg": [1.25, 1.2, 1.05, 1.0, 1.05, 1.05], "hp": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"def": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "tower": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
		"wave": [1.2, 1.2, 1.3, 1.4, 1.6, 1.6], "ms": [0.6, 0.6, 0.3, 0.0, 0.0, 0.0]},
	"stalker": {"dmg": [0.72, 0.78, 1.15, 1.15, 0.85, 0.8], "hp": [0.85, 0.9, 1.05, 1.05, 0.95, 0.95],
		"def": [1.0, 1.0, 0.95, 0.95, 1.0, 1.0], "tower": [0.8, 0.9, 1.3, 1.4, 1.6, 1.6],
		"wave": [1.0, 1.0, 1.2, 1.3, 1.6, 1.6], "ms": [0.0, 0.0, 0.4, 0.5, 1.2, 1.2]},
	# v1.5.2 (user): Rangers (ADCs) hit ~10% harder at every stage (dmg was 0.75 .. 1.5)
	"ranger": {"dmg": [0.85, 0.88, 1.0, 1.27, 1.52, 1.62], "hp": [0.9, 0.9, 0.95, 0.95, 0.9, 0.9],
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
var is_player: bool = false   # the Protector THIS game controls (camera, HUD, sounds)
var is_human: bool = false    # v1.6: played by a person (you, or another player online): game rules use this
var auto_lvl: bool = false    # v1.6: this human levels abilities automatically (their own setting)
var owner_name := ""          # v1.6: the player's name online ("" = a bot or you offline)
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
# v1.3 HoK-style items
var item_passives: Dictionary = {}   # unique passive ids of carried items
var jungle_stacks: int = 0             # jungle item evolution stacks (0..Items.MAX_STACKS)
var charged_t: float = -100.0          # Charged Edge: empowered attack ready until this time
var charged_cd: float = -100.0
var venom_count: int = 0
var guard_cd: float = 0.0              # Guardian / Soul Ward cooldown
var soul_cd: float = 0.0
var rebirth_cd: float = 0.0
var reviving: bool = false
var gold_mult: float = 1.0
var attack_move: bool = false
var attack_move_dest: Vector3
var acquire_t: float = 0.0
var streak: int = 0              # kills since last death (raises this Protector's bounty)
var multi_n: int = 0             # v1.5: kills in the current multi-kill (each within 10 s of the last)
var multi_t: float = -100.0
var best_multi: int = 0          # v1.5 records: best multi-kill and streak this match, first blood
var best_streak: int = 0
var got_first_blood := false
var total_gold: float = 0.0      # all gold earned (for comeback maths)
var damage_log: Dictionary = {}   # enemy hero -> last time they hit us
var base_stats: Dictionary
# --- passive state (v0.7). What each counter means depends on the Protector (see passive_*).
var p_count: int = 0          # attack counter / charges / stacks
# v1.4 advanced kits (see kits.gd)
var form: int = 0                 # stance / form (Ysolde, Faen): abilities with "alt" swap
var recast_left: Array = [0, 0, 0, 0]   # casts left before the cooldown starts
var recast_t: Array = [0.0, 0.0, 0.0, 0.0]
var recast_stage: Array = [0, 0, 0, 0]
var cd_scale: Array = [1.0, 1.0, 1.0, 1.0]  # cooldown refunds waiting for the cooldown to start
var casting: int = -1
var kit: Dictionary = {}
var refund_serial: Dictionary = {}
var cast_serial: int = 0
var guided: bool = false       # v1.1: driven by a Hero Guide (no idle auto-attack)
var attacks_landed: int = 0    # v1.1: counts basic attacks that hit (Hero Guides)
var p_t: float = 0.0          # passive cooldown or stack timer
var p_amp_t: float = -100.0   # Solis: abilities cast until this time deal +30%
var curve_t: float = 0.0          # refresh role-curve stats every few seconds
var last_hurt_t: float = -100.0
var st_hero: float = 0.0        # v1.0 match stats: damage to Protectors, to towers, damage taken
var st_struct: float = 0.0
var st_taken: float = 0.0
var wasd_dir: Vector3 = Vector3.ZERO     # v1.0: keyboard movement (player, WASD mode)
var in_jungle: bool = false             # v1.0 Stalker "Jungle Stride": faster off the lanes
var jungle_t: float = 0.0
var pending_slot: int = -1               # v1.0: target ability waiting until we walk into range
var pending_tgt = null   # last time we took damage (out-of-combat regen, v0.8)
var dummy: bool = false       # Test Mode target: never moves, respawns where it stands
var home: Vector3
var fountain: Vector3

func init_hero(g, t: int, protector_id: String, assigned_lane: String, skin_id := "", as_role := "") -> void:
	if Global.sfx:
		Global.sfx.ensure_hero(protector_id)   # v1.5: their own attack + ability sounds
	setup(g, t)
	kind = "hero"
	pid = protector_id
	pdata = Protectors.LIST[pid]
	role = pdata["role"]
	# v1.5: flex Protectors can play another role (stats, spells, lane and power curve of that role)
	if as_role != "" and as_role in Protectors.roles_of(protector_id):
		role = as_role
	lane = assigned_lane
	display_name = pdata["name"]
	abilities = pdata["abilities"]
	base_stats = Protectors.BASE[pdata["role"]]   # v1.5: a flex pick keeps its own stats (range, health); role sets spells, lane and curve
	ranged = base_stats["ranged"]
	skin = Skins.by_id(skin_id) if Skins.for_hero(protector_id).get("id", "") == skin_id else {}
	proj_color = fx_col()
	radius = 0.9 * float(pdata.get("size", 1.0))
	bar_height = 4.7
	if role == "stalker":
		spells = ["flash", "smite"]
	elif role == "vanguard":
		spells = ["flash", "teleport"]
	fountain = MapData.fountain_pos(t)
	_build_model()
	recalc(true)
	hp = max_hp
	mana = max_mana
	Kits.init(self)

# ------------------------------------------------------------------ stats
## Sum of a stat over carried items, plus jungle-item stacks and evolution (v1.3).
func item_stat(k: String) -> float:
	var s := 0.0
	for id in items:
		var it: Dictionary = Items.LIST[id]
		s += float(it["stats"].get(k, 0.0))
		if it.has("stack"):
			s += float(it["stack"].get(k, 0.0)) * jungle_stacks
			if jungle_stacks >= Items.MAX_STACKS:
				s += float(it["evolved"].get(k, 0.0))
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
	item_passives.clear()
	for id in items:
		if Items.LIST[id].has("passive"):
			item_passives[Items.LIST[id]["passive"]["id"]] = true
	if item_passives.has("overflow"):
		ap *= 1.25
	armor = bs["armor"] + bs["armor_l"] * lv + float(mods.get("armor", 0.0)) + item_stat("armor")
	mr = bs["mr"] + bs["mr_l"] * lv + float(mods.get("mr", 0.0)) + item_stat("mr")
	base_as = bs["as"] + float(mods.get("as", 0.0))
	as_bonus = bs["as_l"] * lv + item_stat("as")
	attack_range = bs["range"]
	move_speed = bs["ms"] + float(mods.get("ms", 0.0)) + item_stat("ms") + role_curve("ms")
	crit = minf(1.0, item_stat("crit"))
	lifesteal = item_stat("lifesteal")
	magic_pen = minf(0.6, item_stat("mpen"))
	armor_pen = minf(0.6, item_stat("apen"))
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
		if controller != null or auto_lvl:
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

# ------------------------------------------------------------------ items (v1.3: HoK-style recipes)
## v0.2: equipment can be bought anywhere on the map (like Honor of Kings).
func in_shop_range() -> bool:
	return true

func _inv_counts() -> Dictionary:
	var c := {}
	for id in items:
		c[id] = int(c.get(id, 0)) + 1
	return c

## Which carried items buying `id` would use up (recursively through its recipe), and their value.
## `avail` is a count of carried items and is consumed as components are matched.
func _recipe_plan(id: String, avail: Dictionary, out: Array) -> int:
	var disc := 0
	for c in Items.LIST[id].get("from", []):
		if int(avail.get(c, 0)) > 0:
			avail[c] = int(avail[c]) - 1
			out.append(c)
			disc += int(Items.LIST[c]["cost"])
		else:
			disc += _recipe_plan(c, avail, out)
	return disc

## Price after subtracting the components you already carry.
func price_of(id: String) -> int:
	var used: Array = []
	return int(Items.LIST[id]["cost"]) - _recipe_plan(id, _inv_counts(), used)

func components_used(id: String) -> Array:
	var used: Array = []
	_recipe_plan(id, _inv_counts(), used)
	return used

func _owns_cat(cat: String, ignore: Array = []) -> bool:
	var skip := ignore.duplicate()
	for o in items:
		if o in skip:
			skip.erase(o)
			continue
		if Items.LIST[o]["cat"] == cat:
			return true
	return false

func can_buy(id: String) -> String:
	var it: Dictionary = Items.LIST[id]
	if not in_shop_range():
		return "Go back to your base to shop."
	if Items.tier(id) >= 3 and id in items:
		return "You already own this."
	if it["cat"] in ["boots", "jungle"] and id in items:
		return "You already own this."
	var used := components_used(id)
	if it["cat"] == "boots" and _owns_cat("boots", used):
		return "You can only carry one pair of boots."
	if it["cat"] == "jungle":
		if not "smite" in spells:
			return "Jungle items need Smite (Stalkers only)."
		if _owns_cat("jungle", used):
			return "You can only carry one jungle item."
	if gold < price_of(id):
		return "Not enough gold."
	if items.size() - used.size() + 1 > Items.MAX_SLOTS:
		return "Inventory full. Sell something first."
	return ""

func buy(id: String) -> bool:
	if can_buy(id) != "":
		return false
	var cost := price_of(id)
	var used := components_used(id)
	gold -= cost
	var slot := -1
	for c in used:
		var i := items.find(c)
		if slot == -1 or i < slot:
			slot = i
		items.remove_at(i)
	if slot >= 0 and slot <= items.size():
		items.insert(slot, id)
	else:
		items.append(id)
	recalc()
	if is_player:
		Global.sound("coin", null, 0.0, 0.03)
		var tc := Color(1, 0.85, 0.3) if Items.tier(id) < 3 else Color(1, 0.65, 0.25)
		game.fx.sparks(flat_pos() + Vector3(0, 2.0, 0), tc, 14 if Items.tier(id) < 3 else 30, 4.0, 0.6, 0.2)
		if Items.tier(id) >= 3:
			game.fx.ring(flat_pos(), 2.2, tc, 0.5)
	return true

func sell(index: int) -> bool:
	if not in_shop_range() or index < 0 or index >= items.size():
		return false
	var id: String = items[index]
	gold += int(Items.LIST[id]["cost"] * Items.SELL_RATE)
	items.remove_at(index)
	if Items.LIST[id]["cat"] == "jungle":
		jungle_stacks = 0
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

## This Protector's recommended 6-item build.
var custom_build: Array = []   # v1.5: your loadout's build (set by the game for the player)

func build() -> Array:
	return custom_build if not custom_build.is_empty() else Items.build_for(pid, role)

## HoK quick buy: the next thing to buy for the build - the whole item if you can afford it,
## otherwise its next missing component. Basic boots are picked up right after the first purchase.
func next_buy(b: Array = []) -> String:
	if b.is_empty():
		b = build()
	for fid in b:
		if fid in items:
			continue
		if Items.LIST[fid]["cat"] == "boots" and _owns_cat("boots"):
			if not (Items.LIST[fid].get("from", []) as Array).is_empty() and "swift_boots" in items:
				return fid
			continue
		if Items.LIST[fid]["cat"] == "jungle" and not "smite" in spells:
			continue
		# basic boots early (once you have anything else)
		if not _owns_cat("boots") and not items.is_empty() and Items.LIST[fid]["cat"] != "boots":
			for bid in b:
				if Items.LIST[bid]["cat"] == "boots":
					return "swift_boots"
		if price_of(fid) <= gold or items.size() >= Items.MAX_SLOTS:
			return fid
		var step := _next_component(fid, _inv_counts())
		return step if step != "" else fid
	return ""

func _next_component(id: String, avail: Dictionary) -> String:
	for c in Items.LIST[id].get("from", []):
		if int(avail.get(c, 0)) > 0:
			avail[c] = int(avail[c]) - 1
			continue
		if price_of(c) <= gold or (Items.LIST[c].get("from", []) as Array).is_empty():
			return c
		var deeper := _next_component(c, avail)
		return deeper if deeper != "" else c
	return ""

## Unique passives of the items carried (each counts once).
func has_item_passive(pid_: String) -> bool:
	return item_passives.has(pid_)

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
				heal(bonus_k * 0.3)   # v1.5.2: was 40%
				game.fx.slash(t.flat_pos(), Color(1.0, 0.7, 0.5))
		"grit":
			p_count += 1
			if p_count >= 5:
				p_count = 0
				extra += 35.0 + 8.0 * level + 0.6 * get_ad()
				game.fx.impact(t.flat_pos() + Vector3(0, 1.3, 0), Color(1, 0.6, 0.2), 1.4)
				Global.sound("gun", t.flat_pos(), 0.0, 0.05)
	extra += Kits.attack_bonus(self, t)
	if item_passives.has("charged") and game.time < charged_t:
		# Charged Edge (Stormbreaker Blade)
		charged_t = -100.0
		charged_cd = game.time + 2.0
		extra += get_ad() * 0.6
		game.fx.impact(t.flat_pos() + Vector3(0, 1.2, 0), Color(0.6, 0.85, 1.0), 1.3)
	if empower_t > 0.0 and empower_dmg > 0.0:
		extra += empower_dmg
		empower_dmg = 0.0
		empower_t = 0.0
		game.fx.burst(t.flat_pos() + Vector3(0, 1.2, 0), fx_col(), 1.2)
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
	_in_damage = true
	var got := _take_damage_inner(amount, dtype, source, show_number)
	_in_damage = false
	if is_player and got > 0.0 and source != null and is_instance_valid(source):
		_log_recap(source, dtype, got)
	if _recap_pending:
		_recap_pending = false
		recap = _build_recap(_recap_killer)   # after logging, so the killing blow is in it
		_recap_killer = null
	# Brakka: Bedrock
	if pid == "brakka" and not dead and p_t <= 0.0 and hp < max_hp * 0.35:
		p_t = 30.0
		add_shield(max_hp * 0.15, 4.0)
		game.fx.bubble(self, Color(0.85, 0.78, 0.6), 4.0)
		game.fx.ring(flat_pos(), 2.0, Color(0.85, 0.78, 0.6), 0.5)
		Global.sound("shield", flat_pos(), 0.0, 0.0)
	_item_on_hurt()
	return got

## v1.5 death recap: who hurt you in the last 15 seconds, by damage type.
var recap_log: Array = []     # [time, name, pid, team, dtype, amount]
var recap: Dictionary = {}
var _in_damage := false
var _recap_pending := false
var _recap_killer = null

func _log_recap(src, dtype: String, amt: float) -> void:
	var nm: String = str(src.display_name) if str(src.display_name) != "" else str(src.kind).capitalize()
	if src.kind == "minion":
		nm = "Minions"
	elif src.kind == "tower":
		nm = "Tower"
	var spid: String = str(src.pid) if src.kind == "hero" else ""
	recap_log.append([game.time, nm, spid, int(src.team), dtype, amt])
	while not recap_log.is_empty() and game.time - float(recap_log[0][0]) > 15.0:
		recap_log.pop_front()

func _build_recap(killer) -> Dictionary:
	var by: Dictionary = {}
	var total := 0.0
	for e in recap_log:
		if game.time - float(e[0]) > 15.0:
			continue
		if not by.has(e[1]):
			by[e[1]] = {"name": e[1], "pid": e[2], "team": e[3], "phys": 0.0, "magic": 0.0, "true": 0.0, "total": 0.0}
		var k: String = e[4] if e[4] in ["phys", "magic", "true"] else "true"
		by[e[1]][k] += float(e[5])
		by[e[1]]["total"] += float(e[5])
		total += float(e[5])
	var rows: Array = by.values()
	rows.sort_custom(func(a, b): return a["total"] > b["total"])
	recap_log.clear()
	var kn := "the enemy"
	if killer != null and is_instance_valid(killer):
		kn = "Minions" if killer.kind == "minion" else ("a Tower" if killer.kind == "tower" else str(killer.display_name))
	return {"killer": kn, "rows": rows.slice(0, 5), "total": total}

## v1.5 Iskra (Wallwing): Wall Climb and Wall Flight cling to the wall when they land.
func end_dash() -> void:
	var d: Vector3 = facing
	super.end_dash()
	if pid == "iskra" and kit.has("perch_on_land"):
		kit.erase("perch_on_land")
		Kits.try_perch(self, d)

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
	# Rhogar: Unyielding
	if pid == "rhogar":
		m *= 1.0 - minf(0.3, (1.0 - hp_ratio()) * 0.4)
	if role == "arcanist":
		var mins := phase_minutes()
		if mins >= 3.0 and mins < 7.0 and _near_allied_tower():
			m *= 0.85
	return m

## Ability damage multiplier (Solis: Astral Charge).
func ability_amp() -> float:
	return 1.25 if game.time < p_amp_t else 1.0

## Number shown on the passive icon (stacks / charges / attack count), -1 = none.
func passive_stacks() -> int:
	match pid:
		"kaida": return p_count
		"grit": return p_count
		"solis": return p_count
		"lyra": return p_count
		"azhar", "kaelen": return p_count
		"brakka": return int(ceil(p_t)) if p_t > 0.0 else -1
	return -1

## Called by Abilities.hit when one of our abilities hits `u`.
func on_ability_hit(u) -> void:
	_item_on_ability_hit(u)
	if pid == "morwen" and not u.dead and not u.structure:
		u.set_meta("hex_t", game.time + 4.0)

## Called when we get a kill or an assist on an enemy Protector.
func on_takedown() -> void:
	if pid == "vex":
		ability_cd[0] = 0.0
		game.fx.ring(flat_pos(), 1.5, Color(1.0, 0.35, 0.4), 0.4)

func _on_attack_landed(t, dealt: float, is_crit: bool) -> void:
	attacks_landed += 1
	if t == null or not is_instance_valid(t):
		return
	_item_on_hit(t)
	Kits.on_attack(self, t, dealt)
	if is_instance_valid(t):
		Themes.attack_fx(self, t)
	match pid:
		"morwen":
			if not t.dead and t.has_meta("hex_t") and game.time < float(t.get_meta("hex_t")):
				t.remove_meta("hex_t")
				t.take_damage(45.0 + 10.0 * level + 0.45 * get_ap(), "magic", self)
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

## v1.0: off the lanes and outside the bases (the jungle and the river).
func _is_jungle(p: Vector3) -> bool:
	for t in [0, 1]:
		if p.distance_to(MapData.fountain_pos(t)) < 30.0:
			return false
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b2: Vector3 = pts[i + 1]
			var q := Geometry3D.get_closest_point_to_segment(p, a, b2)
			if Vector2(q.x - p.x, q.z - p.z).length() < 8.0:
				return false
	return true

## Stalker "Jungle Stride": +0.9 move speed in the jungle and river.
func get_ms() -> float:
	var m := super.get_ms()
	if in_jungle and m > 0.0:
		m += 0.9
	return m

func _passive_tick(delta: float) -> void:
	_item_tick(delta)
	Kits.tick(self, delta)
	if role == "stalker":
		jungle_t -= delta
		if jungle_t <= 0.0:
			jungle_t = 0.5
			in_jungle = _is_jungle(flat_pos())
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
	if _try_rebirth():
		return
	dead = true
	if is_player:
		if _in_damage:
			_recap_pending = true
			_recap_killer = killer
		else:
			recap = _build_recap(killer)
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
	game.fx.death_fall(self)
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
		teleport(fountain + Vector3(game.rng.randf_range(-3, 3), 0, game.rng.randf_range(-3, 3)))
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
	pending_slot = -1
	set_destination(p)

## v1.0: the player's clicks go where they asked. If the only dry path is a long detour over a
## bridge (more than 1.6x the straight line), walk straight through the river instead.
func set_destination(dest: Vector3) -> void:
	super.set_destination(dest)
	if not is_human or controller != null or path.size() < 2:   # humans only, not the autotest autopilot
		return
	var straight := flat_pos().distance_to(dest)
	var plen := 0.0
	var prev := flat_pos()
	for q in path:
		plen += prev.distance_to(q)
		prev = q
	if plen > straight * 1.6 + 4.0 and not game.nav.is_solid(dest) and game.nav.los(flat_pos(), dest):
		path = PackedVector3Array([Vector3(dest.x, 0, dest.z)])
		path_i = 0

## v1.0: a target ability cast on an enemy out of range: walk to them and cast when in range.
func queue_cast(slot: int, u) -> void:
	cancel_recall()
	pending_slot = slot
	pending_tgt = u
	target = null
	attack_move = false

func cmd_attack(u) -> void:
	if dead or u == null or not is_instance_valid(u) or u.dead or u.team == team:
		return
	cancel_recall()
	attack_move = false
	pending_slot = -1
	if target != u:
		target = u
		repath_t = 0.0

func cmd_attack_move(p: Vector3) -> void:
	if dead:
		return
	cancel_recall()
	target = null
	pending_slot = -1
	attack_move = true
	attack_move_dest = p
	set_destination(p)

func cmd_stop() -> void:
	cancel_recall()
	pending_slot = -1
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
	var a: Dictionary = abilities[slot]
	if form == 1 and a.has("alt"):
		a = a["alt"]
	if recast_left[slot] > 0 and a.has("stages"):
		var st: Array = a["stages"]
		a = st[clampi(recast_stage[slot] - 1, 0, st.size() - 1)]
	return a

## v1.4: the ability that sets the cooldown (the stance version, not a recast stage).
func base_ability(slot: int) -> Dictionary:
	var a: Dictionary = abilities[slot]
	if form == 1 and a.has("alt"):
		a = a["alt"]
	return a

## v1.4: a recast window is open (the next cast is free and the cooldown has not started).
func in_recast(slot: int) -> bool:
	return recast_left[slot] > 0

## v1.4: close a recast window and start the cooldown.
func end_recast(slot: int) -> void:
	recast_left[slot] = 0
	recast_stage[slot] = 0
	ability_cd[slot] = ability_cooldown(slot, maxi(1, ability_ranks[slot])) * cd_scale[slot]
	cd_scale[slot] = 1.0

## v1.4: cut the cooldown of the ability `a` by `frac` (once per cast when `once`).
func refund_cd_for(a: Dictionary, frac: float, once := false) -> void:
	for s in 4:
		if ability(s)["name"] != a["name"] and base_ability(s)["name"] != a["name"]:
			continue
		if once:
			if int(refund_serial.get(s, -1)) == cast_serial:
				return
			refund_serial[s] = cast_serial
		if casting == s or recast_left[s] > 0:
			cd_scale[s] *= 1.0 - frac
		elif ability_cd[s] > 0.0:
			ability_cd[s] *= 1.0 - frac
		return

func ability_mana(slot: int) -> float:
	if recast_left[slot] > 0:
		return 0.0
	var r: int = maxi(1, ability_ranks[slot])
	return float(Abilities.val(base_ability(slot), "mana", r, 0.0))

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
	var recasting: bool = recast_left[slot] > 0
	var a_now: Dictionary = ability(slot)
	if not recasting:
		cd_scale[slot] = 1.0
	casting = slot
	cast_serial += 1
	var ok: bool = Abilities.cast(self, slot, aim, tgt)
	casting = -1
	if not ok:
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
	# v1.4 recasts: the cooldown starts after the last cast (or when the window runs out)
	if recasting:
		recast_left[slot] -= 1
		recast_stage[slot] += 1
		if recast_left[slot] <= 0:
			end_recast(slot)
	elif a_now.has("recast"):
		recast_left[slot] = int(a_now["recast"])
		recast_stage[slot] = 1
		recast_t[slot] = float(a_now.get("recast_window", 3.0))
	else:
		ability_cd[slot] = ability_cooldown(slot, ability_ranks[slot]) * cd_scale[slot]
		cd_scale[slot] = 1.0
	on_cast(slot)
	Kits.on_cast(self, slot)
	return true

## Cooldown after cooldown reduction. v0.3: basic skills 20% shorter, ultimates 45% shorter.
func ability_cooldown(slot: int, rank: int) -> float:
	var base := float(Abilities.val(base_ability(slot), "cd", rank, 5.0))
	return base * (1.0 - get_cdr()) * (0.55 if slot == 3 else 0.8)

func cmd_spell(i: int, aim: Vector3) -> bool:
	if dead or spell_cd[i] > 0.0:
		return false
	var sp: String = spells[i]
	if not can_act() and sp != "purify":   # v1.5: Purify works while stunned
		return false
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
		"barrier":
			add_shield(100.0 + 24.0 * level, 2.5)
			game.fx.ring(p, 2.2, Color(1.0, 0.9, 0.5), 0.6)
			game.fx.aura(self, Color(1.0, 0.85, 0.45), 2.5)
			Global.sound("shield", p)
		"purify":
			cleanse(true)
			knock_t = 0.0
			taunt_t = 0.0
			cc_shield_t = maxf(cc_shield_t, 1.0)
			game.fx.burst(p + Vector3(0, 1.2, 0), Color(0.7, 0.95, 1.0), 1.6)
			game.fx.aura(self, Color(0.7, 0.95, 1.0), 1.0)
			Global.sound("shield", p)
		"sprint":
			cleanse()
			add_buff("Sprint", {"ms": 3.5}, 4.0)
			game.fx.ring(p, 1.8, Color(0.6, 1.0, 0.85), 0.5)
			game.fx.aura(self, Color(0.6, 1.0, 0.85), 4.0)
			Global.sound("blink", p)
		"scorch", "frostbite":
			var foe = _spell_target(aim)
			if foe == null:
				if is_player:
					game.hud.announce("%s needs an enemy Protector near the cursor" % SPELLS[sp]["name"], Color(1, 0.7, 0.4), 1.4)
					Global.sound("error", null, -6.0, 0.0, 250)
				return false
			if sp == "scorch":
				var me := self
				var per: float = (60.0 + 22.0 * level) / 5.0
				game.fx.beam(p + Vector3(0, 1.5, 0), foe.flat_pos() + Vector3(0, 1.2, 0), Color(1.0, 0.5, 0.2))
				game.fx.aura(foe, Color(1.0, 0.45, 0.15), 5.0)
				for k in 5:
					game.schedule(1.0 * (k + 1), func():
						if is_instance_valid(foe) and not foe.dead and is_instance_valid(me):
							foe.take_damage(per, "true", me, k == 4)
							game.fx.impact(foe.flat_pos() + Vector3(0, 1.4, 0), Color(1.0, 0.5, 0.2), 0.8))
				Global.sound("hit", p)
			else:
				foe.apply_slow(0.5, 2.5)
				foe.add_buff("Frostbite", {"dmg_out": -0.3}, 2.5)
				game.fx.beam(p + Vector3(0, 1.5, 0), foe.flat_pos() + Vector3(0, 1.2, 0), Color(0.6, 0.85, 1.0))
				game.fx.aura(foe, Color(0.6, 0.85, 1.0), 2.5)
				Global.sound("hit", p)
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

## v1.5: the enemy Protector nearest the cursor in range (Scorch, Frostbite).
func _spell_target(aim: Vector3):
	var best = null
	var bd := 99.0
	for h in game.units:
		if h.kind != "hero" or h.dead or h.team == team or not game.vis(team, h):
			continue
		var d: float = h.flat_pos().distance_to(aim)
		if dist_to(h) <= 8.0 + h.radius and d < 6.0 and d < bd:
			bd = d
			best = h
	if best == null:
		for h in game.units:
			if h.kind == "hero" and not h.dead and h.team != team and dist_to(h) <= 8.0 + h.radius and game.vis(team, h):
				if best == null or dist_to(h) < dist_to(best):
					best = h
	return best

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
			teleport(fountain + Vector3(game.rng.randf_range(-2, 2), 0, game.rng.randf_range(-2, 2)))
			if is_player:
				game.camera_rig.snap_to(flat_pos())
		return
	if not can_act():
		return
	if taunt_t > 0.0 and taunter != null and is_instance_valid(taunter):
		target = taunter
		attack_move = false
		pending_slot = -1
		wasd_dir = Vector3.ZERO
	# v1.0 keyboard movement: WASD overrides click orders while held
	if wasd_dir != Vector3.ZERO:
		target = null
		attack_move = false
		pending_slot = -1
		clear_path()
		if root_t <= 0.0:
			move_dir(wasd_dir, get_ms() * delta)
		return
	# v1.0: walk into range of a queued target ability, then cast it
	if pending_slot != -1:
		var pt = pending_tgt
		if pt == null or not is_instance_valid(pt) or pt.dead or pt.untargetable or not game.sees(team, pt) or ability_cd[pending_slot] > 0.0:
			pending_slot = -1
		elif edge_dist(pt) <= float(ability(pending_slot).get("range", 0.0)):
			var ps := pending_slot
			pending_slot = -1
			clear_path()
			cmd_cast(ps, pt.flat_pos(), pt)
			return
		else:
			if root_t <= 0.0:
				chase(pt, delta)
			return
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
		if e != null and (controller != null or game.vis(team, e)):
			target = e
			return
		if not step_path(delta):
			attack_move = false
		return
	# v1.5: the player no longer auto-attacks just because an enemy is near (user request).
	# They attack only when they click an enemy, attack-move, or left-click near one.
	step_path(delta)

# ------------------------------------------------------------------ skins and animation (v1.2)
var skin: Dictionary = {}       # entry from Skins.LIST, or {} for the default look
var parts: Dictionary = {}      # rig pivots: "ArmL", "ArmR", "LegL", "LegR", "Spin"
var rig_meshes: Array = []      # every mesh of the rig (hit flash, afterimages)
var pose: String = ""           # current action pose (see play_pose)
var pose_t: float = 0.0
var pose_dur: float = 0.0
var trails: Array = []          # RibbonTrail on each weapon tip
var aura_fx: CPUParticles3D = null
var rig_flash_t: float = 0.0
var spin_t: float = 0.0

func skin_id_now() -> String:
	return str(skin.get("id", ""))

## Colour of this Protector's ability effects (the skin's colour when it has one).
func fx_col() -> Color:
	if skin.has("fx"):
		return skin["fx"]
	# v1.5: every Protector has its own vivid effect colour (one per stance for Ysolde)
	if pdata.has("stance_fx"):
		return pdata["stance_fx"][form]
	return pdata.get("fx", pdata["accent"])

## Swap to another skin (Test Mode / admin skin switcher).
func set_skin(id: String) -> void:
	skin = Skins.by_id(id) if Skins.for_hero(pid).get("id", "") == id else {}
	proj_color = fx_col()
	_build_model()

func _build_model() -> void:
	if model != null:
		remove_child(model)
		model.queue_free()
	for tr in trails:
		if is_instance_valid(tr):
			tr.queue_free()
	trails.clear()
	model = Models.hero(pdata, team, skin)
	model.scale = Vector3.ONE * 1.5 * float(pdata.get("size", 1.0))   # v1.0: bigger, easier to read (v1.5: giants are bigger)
	add_child(model)
	_body_checked = false
	parts.clear()
	for n in ["ArmL", "ArmR", "LegL", "LegR", "Spin"]:
		var p := model.get_node_or_null(n)
		if p != null:
			parts[n] = p
	rig_meshes = model.find_children("*", "MeshInstance3D", true, false)
	# glowing ribbons that follow the weapon during swings
	for tn in ["Tip", "TipL"]:
		var tip: Node3D = model.find_child(tn, true, false)
		if tip != null:
			var base: Node3D = tip.get_parent().get_node_or_null(tn + "Base")
			var tr := RibbonTrail.new().setup(tip, base, fx_col().lightened(0.25), 2.4, 0.18)
			game.fx.add_child(tr)
			trails.append(tr)
	# skins: a soft cloud of sparks floating up around the feet
	aura_fx = null
	if not skin.is_empty() and Global.quality >= 1:
		var ac: Color = skin["aura"]
		var p := CPUParticles3D.new()
		p.amount = 14
		p.lifetime = 1.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = 0.75
		p.emission_ring_inner_radius = 0.4
		p.emission_ring_height = 0.1
		p.direction = Vector3.UP
		p.spread = 12.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.1
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.0
		p.mesh = Props.particle_mesh(0.13)
		p.color = Color(ac.r * 2.0, ac.g * 2.0, ac.b * 2.0, 1.0)
		p.color_ramp = Props.fade_ramp()
		p.position = Vector3(0, 0.15, 0)
		model.add_child(p)
		aura_fx = p

func _exit_tree() -> void:
	for tr in trails:
		if is_instance_valid(tr):
			tr.queue_free()

## Start an action pose. Poses: swing, swing2 (both blades), slam, bash, staff, bow, gun,
## cast_up, cast_fwd, cast_side, leap.
func play_pose(p: String, dur: float) -> void:
	pose = p
	pose_dur = maxf(0.12, dur)
	pose_t = pose_dur

## Basic attack: the swing/shot pose that fits the weapon.
func perform_attack(t) -> void:
	super.perform_attack(t)
	var dur := clampf(0.85 / get_as(), 0.28, 0.5)
	match str(pdata["style"]):
		"fighter", "beast": play_pose("swing", dur)
		"assassin": play_pose("swing2", dur)
		"tank": play_pose("bash", dur)
		"witch", "mage": play_pose("staff", dur)
		"archer": play_pose("bow", dur)
		"gunner": play_pose("gun", dur)

## Ability cast: called by Abilities.cast with the ability type.
func anim_cast(t: String) -> void:
	var st := str(pdata["style"])
	var melee := st in ["fighter", "beast", "tank", "assassin"]
	if bool(pdata.get("light", false)):
		# v1.5 light heroes: quick cuts and short hops instead of slams and big wind-ups
		var cut := "swing2" if st == "assassin" else "swing"
		match t:
			"projectile":
				play_pose("bow" if st == "archer" else cut, 0.3)
			"leap":
				play_pose("leap", 0.5)
			"aoe_target", "blink", "buff":
				play_pose("cast_fwd" if st == "archer" else cut, 0.28)
			_:
				play_pose(cut, 0.3)
		return
	match t:
		"projectile":
			play_pose("gun" if st == "gunner" else ("bow" if st == "archer" else "cast_fwd"), 0.45)
		"aoe_target":
			play_pose("cast_up", 0.6)
		"aoe_self":
			play_pose("slam" if melee else "cast_up", 0.55)
		"cone":
			play_pose("gun" if st == "gunner" else ("swing" if melee else "cast_side"), 0.42)
		"dash", "target_dash":
			play_pose("swing2" if st == "assassin" else "swing", 0.5)
		"leap":
			play_pose("leap", 0.9)
		"target":
			play_pose("slam" if melee else "cast_fwd", 0.5)
		"blink", "buff":
			play_pose("cast_up", 0.45)

static func _ease3(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(b, smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)))

## v1.5 Iskra: on the wall a step that would leave the wall is turned into a slide along it,
## or refused BEFORE he moves (no move-then-snap-back, which made him shake).
func move_dir(dir: Vector3, step: float) -> void:
	if pid == "iskra" and kit.has("perch") and not kit.has("flying") and not dashing and controller == null and is_human:
		if Kits.wall_dir_at(self, flat_pos() + dir * step) == Vector3.ZERO:
			var wd: Vector3 = kit["perch"]["wall"]
			var tan := Vector3(-wd.z, 0, wd.x)
			var t := dir.dot(tan)
			if absf(t) < 0.3 or Kits.wall_dir_at(self, flat_pos() + tan * signf(t) * step) == Vector3.ZERO:
				clear_path()
				if game.hud != null and game.time - float(kit["perch"].get("hint_t", -10.0)) > 2.0:
					kit["perch"]["hint_t"] = game.time
					game.hud.announce("End of the wall - press 3 (Wall Drop) or 4 to get down", Color(1.0, 0.8, 0.45), 1.2)
				return
			dir = tan * signf(t)
		super.move_dir(dir, step)
		face(dir)
		return
	super.move_dir(dir, step)

var _lift_applied := 0.0
func _animate(delta: float) -> void:
	# v1.5: take last frame's wall lift off first, so it can't pile up frame after frame
	if model != null and _lift_applied != 0.0:
		model.position.y -= _lift_applied
		_lift_applied = 0.0
	super._animate(delta)
	if is_player:
		_update_attack_ring(delta)
	if kit.has("lift") and float(kit["lift"]) > 0.0 and model != null:
		model.position.y += float(kit["lift"])   # v1.5 Iskra: perched up on the wall
		_lift_applied = float(kit["lift"])
		if kit.has("perch"):
			# sit ON the rock itself: past the walk border (0.8 m) and onto the boulders, eased so it never jitters
			var wd: Vector3 = kit["perch"]["wall"]
			var k: float = float(kit["lift"]) / 3.4
			var into: float = (float(kit["perch"].get("dist", 1.0)) + 1.8) * k
			model.position.x = lerpf(model.position.x, wd.x * into, 0.12)
			model.position.z = lerpf(model.position.z, wd.z * into, 0.12)
		model.rotation.x = lerpf(model.rotation.x, 0.18, 0.2)
	if pid == "iskra" and model != null and not kit.has("perch") and absf(model.position.x) + absf(model.position.z) > 0.01 and anim_t <= 0.0:
		# back off the wall face once he is down
		model.position.x = lerpf(model.position.x, 0.0, 0.3)
		model.position.z = lerpf(model.position.z, 0.0, 0.3)
	if parts.is_empty() or not visible:
		return
	var spd := Vector2(vel.x, vel.z).length()
	var walking := spd > 0.8 and not dashing
	var sw := sin(walk_phase) if walking else 0.0
	var leg_l := sw * 0.7
	var leg_r := -sw * 0.7
	var arm_l := Vector3(-sw * 0.55, 0, 0)
	var arm_r := Vector3(sw * 0.55, 0, 0)
	if not walking:
		var br := sin(idle_phase * 2.4)
		arm_l = Vector3(0.06 * br, 0, -0.06 - 0.04 * br)
		arm_r = Vector3(0.06 * br, 0, 0.06 + 0.04 * br)
	if dashing:
		arm_l = Vector3(1.0, 0, -0.35)
		arm_r = Vector3(1.0, 0, 0.35)
		leg_l = -0.6
		leg_r = 0.5
	if stun_t > 0.0 or knock_t > 0.0:
		var w := sin(game.time * 14.0) * 0.25
		arm_l = Vector3(-0.4 + w, 0, -0.9)
		arm_r = Vector3(-0.4 - w, 0, 0.9)
	var trail_on := false
	if pose_t > 0.0:
		pose_t -= delta
		var p := 1.0 - pose_t / pose_dur
		var up := Vector3(-2.5, 0, 0)
		match pose:
			"swing":
				# raise the weapon back over the shoulder, then cut down and across
				if p < 0.3:
					arm_r = _ease3(arm_r, Vector3(-2.4, 0.3, 0.35), p / 0.3)
				elif p < 0.55:
					arm_r = _ease3(Vector3(-2.4, 0.3, 0.35), Vector3(0.6, -0.4, -0.3), (p - 0.3) / 0.25)
				else:
					arm_r = _ease3(Vector3(0.6, -0.4, -0.3), arm_r, (p - 0.55) / 0.45)
				arm_l = Vector3(-0.6, 0, -0.3)
				trail_on = p > 0.25 and p < 0.62
			"swing2":
				var pr := clampf(p * 1.3, 0.0, 1.0)
				var pl := clampf(p * 1.3 - 0.3, 0.0, 1.0)
				arm_r = Vector3(-2.0, 0, 0.4).lerp(Vector3(0.4, 0, -0.5), smoothstep(0.2, 0.55, pr)) if pr < 0.8 else Vector3(0.4, 0, -0.5).lerp(arm_r, (pr - 0.8) / 0.2)
				arm_l = Vector3(-2.0, 0, -0.4).lerp(Vector3(0.4, 0, 0.5), smoothstep(0.2, 0.55, pl)) if pl < 0.8 else Vector3(0.4, 0, 0.5).lerp(arm_l, (pl - 0.8) / 0.2)
				trail_on = p > 0.1 and p < 0.75
			"slam":
				if p < 0.4:
					arm_l = _ease3(arm_l, Vector3(-2.8, 0, -0.25), p / 0.4)
					arm_r = _ease3(arm_r, Vector3(-2.8, 0, 0.25), p / 0.4)
				else:
					arm_l = _ease3(Vector3(-2.8, 0, -0.25), Vector3(-0.5, 0, -0.2), (p - 0.4) / 0.2)
					arm_r = _ease3(Vector3(-2.8, 0, 0.25), Vector3(-0.5, 0, 0.2), (p - 0.4) / 0.2)
				trail_on = p > 0.35 and p < 0.7
			"bash":
				var k := sin(clampf(p / 0.6, 0.0, 1.0) * PI)
				arm_l = Vector3(-1.5 * k, 0, -0.1)
				arm_r = Vector3(-0.4 * k, 0, 0.3)
				trail_on = p > 0.15 and p < 0.5
			"staff":
				var k2 := sin(clampf(p / 0.7, 0.0, 1.0) * PI)
				arm_r = Vector3(-1.6 * k2, 0, -0.15 * k2)
				arm_l = Vector3(-0.4 * k2, 0, -0.2)
				trail_on = p > 0.1 and p < 0.5
			"bow":
				# left arm holds the bow out, right arm draws the string and lets go
				var hold := 1.0 - smoothstep(0.75, 1.0, p)
				arm_l = Vector3(-1.57 * hold, 0, -0.05)
				arm_r = Vector3(-1.4 * hold, 0, 0.6 * hold) if p < 0.55 else Vector3(-1.1 * hold, 0, 1.0 * hold)
			"gun":
				var hold2 := 1.0 - smoothstep(0.7, 1.0, p)
				var kick := 0.45 * (1.0 - smoothstep(0.1, 0.4, p)) if p > 0.08 else 0.0
				arm_r = Vector3((-1.57 - kick) * hold2, 0, 0)
				arm_l = Vector3(-1.2 * hold2, 0, 0.45 * hold2)
			"cast_up":
				var k3 := smoothstep(0.0, 0.3, p) * (1.0 - smoothstep(0.7, 1.0, p))
				arm_l = arm_l.lerp(Vector3(-2.7, 0, -0.4), k3)
				arm_r = arm_r.lerp(Vector3(-2.7, 0, 0.4), k3)
				trail_on = p > 0.05 and p < 0.4
			"cast_fwd":
				var k4 := smoothstep(0.0, 0.25, p) * (1.0 - smoothstep(0.6, 1.0, p))
				arm_r = arm_r.lerp(Vector3(-1.6, 0, -0.1), k4)
				arm_l = arm_l.lerp(Vector3(-1.4, 0, 0.15), k4 * 0.8)
				trail_on = p > 0.05 and p < 0.35
			"cast_side":
				var k5 := 1.0 - smoothstep(0.7, 1.0, p)
				arm_r = Vector3(-1.6, 0, lerpf(1.1, -0.9, smoothstep(0.1, 0.5, p))) * Vector3(k5, 1, k5)
				trail_on = p > 0.1 and p < 0.55
			"leap":
				var k6 := sin(clampf(p, 0.0, 1.0) * PI)
				arm_l = up.lerp(arm_l, 1.0 - k6) * Vector3(1, 1, 1) + Vector3(0, 0, -0.3 * k6)
				arm_r = up.lerp(arm_r, 1.0 - k6) + Vector3(0, 0, 0.3 * k6)
				leg_l = -0.8 * k6
				leg_r = 0.3 * k6
				trail_on = p > 0.4 and p < 0.9
		if pose_t <= 0.0:
			pose = ""
	for tr in trails:
		if is_instance_valid(tr):
			tr.emitting = trail_on
	var kk := minf(1.0, delta * (28.0 if pose != "" else 12.0))
	var al: Node3D = parts.get("ArmL")
	var ar: Node3D = parts.get("ArmR")
	if al != null:
		al.rotation = al.rotation.lerp(arm_l, kk)
	if ar != null:
		ar.rotation = ar.rotation.lerp(arm_r, kk)
	if parts.has("LegL"):
		parts["LegL"].rotation.x = lerpf(parts["LegL"].rotation.x, leg_l, kk)
		parts["LegR"].rotation.x = lerpf(parts["LegR"].rotation.x, leg_r, kk)
	# skin parts that move on their own
	if parts.has("Spin"):
		spin_t += delta
		var sp: Node3D = parts["Spin"]
		var sp_mode := "wings" if str(pdata.get("look", "")) == "wallwing" else str(model.get_meta("extra", ""))
		match sp_mode:
			"wings":
				sp.rotation.x = sin(spin_t * 2.6) * 0.1
				sp.scale = Vector3(1.0 + sin(spin_t * 2.6) * 0.08, 1, 1)
			_:
				sp.rotation.y = spin_t * 1.5
	if rig_flash_t > 0.0:
		rig_flash_t -= delta
		if rig_flash_t <= 0.0:
			for m in rig_meshes:
				if is_instance_valid(m):
					m.material_overlay = null

func hit_flash() -> void:
	if Global.quality == 0 or rig_meshes.is_empty():
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_mat.albedo_color = Color(1, 0.95, 0.9, 0.55)
	for m in rig_meshes:
		if is_instance_valid(m):
			m.material_overlay = _flash_mat
	rig_flash_t = 0.08

# ------------------------------------------------------------------ item passives (v1.3)
## Jungle item evolution: +1 stack per monster (+2 for big ones), evolves at Items.MAX_STACKS.
func on_monster_kill(big: bool) -> void:
	if not _has_stacking_jungle():
		return
	if jungle_stacks >= Items.MAX_STACKS:
		return
	jungle_stacks = mini(Items.MAX_STACKS, jungle_stacks + (2 if big else 1))
	recalc()
	if jungle_stacks >= Items.MAX_STACKS:
		game.fx.pillar(flat_pos(), 1.2, Color(0.5, 1.0, 0.45), 7.0, 0.6)
		game.fx.ring(flat_pos(), 2.6, Color(0.5, 1.0, 0.45), 0.6)
		if is_player:
			game.hud.announce("Your jungle item EVOLVED!", Color(0.5, 1.0, 0.5), 2.0)
			Global.sound("levelup", null, 0.0, 0.0)

func _has_stacking_jungle() -> bool:
	for id in items:
		if Items.LIST[id].has("stack"):
			return true
	return false

## Called after an ability is cast (cmd_cast).
func on_cast(slot: int) -> void:
	if item_passives.has("charged") and game.time >= charged_cd:
		charged_t = game.time + 4.0
	if slot == 3 and item_passives.has("moonrise"):
		for s in 3:
			ability_cd[s] *= 0.8
		game.fx.ring(flat_pos(), 1.6, Color(0.8, 0.8, 1.0), 0.4)

func crit_mult() -> float:
	return 2.25 if item_passives.has("sunfire") else 1.75

func get_lifesteal() -> float:
	var ls := super.get_lifesteal()
	if item_passives.has("bloodthirst") and hp < max_hp * 0.4:
		ls *= 2.0
	return ls

func _on_attacked_by(attacker) -> void:
	if item_passives.has("frostbite") and attacker != null and is_instance_valid(attacker) and not attacker.structure:
		attacker.add_buff("Frostbite", {"as": -0.25}, 2.0)

## Item effects on our basic attack hits (called from _on_attack_landed).
func _item_on_hit(t) -> void:
	if t == null or not is_instance_valid(t):
		return
	if item_passives.has("rend") and t.kind == "hero" and not t.dead:
		var st: Array = t.get_meta("shred") if t.has_meta("shred") else [0, 0.0]
		var stacks: int = int(st[0]) if game.time <= float(st[1]) else 0
		t.set_meta("shred", [mini(5, stacks + 1), game.time + 3.0])
	if item_passives.has("venom"):
		venom_count += 1
		if venom_count >= 3:
			venom_count = 0
			var from: Vector3 = t.flat_pos() + Vector3(0, 1.2, 0)
			var hit := 0
			var dmg := 70.0 + 0.3 * get_ad()
			for u in game.enemies_in_radius(t.flat_pos(), 7.0, team):
				if hit >= 3:
					break
				if u.structure:
					continue
				var to: Vector3 = u.flat_pos() + Vector3(0, 1.2, 0)
				game.fx.beam(from, to, Color(0.55, 1.0, 0.5))
				u.take_damage(dmg * dmg_mult, "magic", self, false)
				from = to
				hit += 1
			Global.sound("zap", t.flat_pos(), -4.0)

## Item effects when one of our abilities hits `u` (called from on_ability_hit).
func _item_on_ability_hit(u) -> void:
	if u.dead or u.structure:
		return
	if item_passives.has("chill"):
		u.apply_slow(0.25, 1.0)
	if item_passives.has("witchfire") and u.kind == "hero" and game.time >= float(u.get_meta("burn_until", -1.0)):
		u.set_meta("burn_until", game.time + 3.0)
		var me := self
		var tgt = u
		for k in 3:
			game.schedule(1.0 * (k + 1), func():
				if is_instance_valid(tgt) and not tgt.dead and is_instance_valid(me):
					tgt.take_damage(tgt.max_hp * 0.012 + me.get_ap() * 0.1, "magic", me, false)
					game.fx.impact(tgt.flat_pos() + Vector3(0, 1.4, 0), Color(1.0, 0.5, 0.2), 0.8))

## Low-health item shields (Guardian, Soul Ward), called after taking damage.
func _item_on_hurt() -> void:
	if dead or reviving:
		return
	if item_passives.has("guardian") and guard_cd <= 0.0 and hp < max_hp * 0.3:
		guard_cd = 40.0
		add_shield(250.0 + max_hp * 0.1, 4.0)
		game.fx.bubble(self, Color(1.0, 0.85, 0.45), 4.0)
		Global.sound("shield", flat_pos(), 0.0, 0.0)
	if item_passives.has("soul") and soul_cd <= 0.0 and hp < max_hp * 0.3:
		soul_cd = 45.0
		add_shield(120.0 + get_ap() * 0.4, 3.0)
		game.fx.bubble(self, Color(0.45, 1.0, 0.9), 3.0)
		Global.sound("shield", flat_pos(), 0.0, 0.0)

func _item_tick(delta: float) -> void:
	guard_cd = maxf(0.0, guard_cd - delta)
	soul_cd = maxf(0.0, soul_cd - delta)
	rebirth_cd = maxf(0.0, rebirth_cd - delta)
	if item_passives.has("stoneheart") and not dead and hp < max_hp * 0.5:
		heal(max_hp * 0.01 * delta)

## Rebirth (Phoenix Plume): instead of dying, fall for 2 s and rise with 40% health.
func _try_rebirth() -> bool:
	if not item_passives.has("rebirth") or rebirth_cd > 0.0 or reviving:
		return false
	rebirth_cd = 150.0
	reviving = true
	hp = 1.0
	invulnerable = true
	untargetable = true
	target = null
	clear_path()
	stun_t = maxf(stun_t, 2.0)
	game.fx.pillar(flat_pos(), 1.4, Color(1.0, 0.55, 0.2), 8.0, 2.0)
	game.fx.rune(flat_pos(), 2.6, Color(1.0, 0.55, 0.2), 2.0)
	game.fx.aura(self, Color(1.0, 0.6, 0.25), 2.0)
	Global.sound("recall", flat_pos(), 0.0, 0.0)
	if is_player:
		game.hud.announce("Rebirth! Rising from the ashes...", Color(1.0, 0.65, 0.3), 2.0)
	var me := self
	game.schedule(2.0, func():
		if not is_instance_valid(me) or me.dead:
			return
		me.reviving = false
		me.invulnerable = false
		me.untargetable = false
		me.hp = me.max_hp * 0.4
		me.game.fx.blast(me.flat_pos(), 4.0, Color(1.0, 0.55, 0.2))
		me.game.fx.flare(me.flat_pos() + Vector3(0, 1.5, 0), Color(1.0, 0.6, 0.25), 8.0, 0.4))
	return true

# ------------------------------------------------------------------ v1.5: your basic attack range
## A ring on the ground around the player: faint all the time, bright when an enemy is in reach
## (or while you are attacking). It follows range changes (items, buffs, Iskra on a wall).
var attack_ring: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null
var _ring_a: float = 0.0

func _update_attack_ring(delta: float) -> void:
	var want := 0.0
	var reach := get_range() + radius + 0.5
	if Global.show_range and not dead:
		want = 0.3
		var e = game.nearest_enemy(flat_pos(), team, reach + 2.0, true)
		if (e != null and e.visible) or (target != null and is_instance_valid(target) and not target.dead):
			want = 0.7
	_ring_a = move_toward(_ring_a, want, delta * 3.0)
	if _ring_a <= 0.01:
		if attack_ring:
			attack_ring.visible = false
		return
	if attack_ring == null:
		if Structure._ring_mesh == null:
			Structure._ring_mesh = Structure._make_ring_mesh()
		attack_ring = MeshInstance3D.new()
		attack_ring.mesh = Structure._ring_mesh
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.vertex_color_use_as_albedo = true
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		attack_ring.material_override = _ring_mat
		attack_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(attack_ring)
	attack_ring.visible = true
	attack_ring.position = Vector3(0, 0.12 - position.y, 0)   # stays on the ground during leaps
	attack_ring.scale = Vector3(reach, 1, reach)
	var c := Color(0.55, 0.95, 0.6)
	c.a = _ring_a
	_ring_mat.albedo_color = c

