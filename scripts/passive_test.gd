extends Node
## Scripted check of every Protector passive (run with:  -- --passivetest). Runs in Test Mode.
## Each passive is triggered directly and its effect measured on a tough target dummy.

var game
var t: float = 0.0
var done: bool = false
var fails: Array = []
var spot := Vector3(-40, 0, -4)

func _check(ok: bool, what: String) -> void:
	print("[passivetest] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails.append(what)

func _make(pid: String, team: int, pos: Vector3) -> Hero:
	var h := Hero.new()
	h.init_hero(game, team, pid, "mid")
	h.dummy = true
	h.home = pos
	h.position = pos
	game.add_unit(h)
	return h

func _target() -> Hero:
	var d := _make("lyra", 1, spot + Vector3(1.5, 0, 0))
	d.max_hp = 100000.0
	d.hp = d.max_hp
	d.armor = 0.0
	d.mr = 0.0
	d.curve_t = 1.0e9   # v1.4: keep the test health (no role-curve refresh)
	d.hp_regen = 0.0
	return d

func _hit(h, d) -> float:
	var before: float = d.hp
	h.deliver_attack(d)
	return before - d.hp

func _remove(list: Array) -> void:
	for u in list:
		game.units.erase(u)
		u.queue_free()

func _process(delta: float) -> void:
	t += delta
	if done or t < 1.5:
		return
	done = true
	# Kaida: every 3rd attack hits harder
	var d := _target()
	var h := _make("kaida", 0, spot)
	var a1 := _hit(h, d)
	_hit(h, d)
	var a3 := _hit(h, d)
	_check(a3 > a1 * 1.3, "Kaida Third Strike: 3rd attack %d vs 1st %d" % [int(a3), int(a1)])
	_remove([h, d])
	# Grit: every 5th attack is a Headshot
	d = _target()
	h = _make("grit", 0, spot)
	a1 = _hit(h, d)
	for k in 3:
		_hit(h, d)
	var a5 := _hit(h, d)
	_check(a5 > a1 * 1.3, "Grit Headshot: 5th attack %d vs 1st %d" % [int(a5), int(a1)])
	_remove([h, d])
	# Morwen: an ability marks, the next attack pops it
	d = _target()
	h = _make("morwen", 0, spot)
	a1 = _hit(h, d)
	h.on_ability_hit(d)
	var a2 := _hit(h, d)
	_check(a2 > a1 * 1.3 and not d.has_meta("hex_t"), "Morwen Witch's Mark: marked attack %d vs normal %d" % [int(a2), int(a1)])
	_remove([h, d])
	# Vex: +15% to low Protectors, takedown resets Pounce
	d = _target()
	h = _make("vex", 0, spot)
	a1 = _hit(h, d)
	d.hp = d.max_hp * 0.4
	a2 = _hit(h, d)
	_check(a2 > a1 * 1.1, "Vex Predator: low-health hit %d vs %d" % [int(a2), int(a1)])
	h.ability_cd[0] = 5.0
	h.on_takedown()
	_check(h.ability_cd[0] == 0.0, "Vex Predator: takedown resets Pounce")
	_remove([h, d])
	# Solis: 3 charges empower the next ability
	d = _target()
	h = _make("solis", 0, spot)
	h.ability_ranks = [1, 1, 1, 0]
	h.mana = h.max_mana
	h.cmd_cast(0, d.flat_pos(), d)
	_check(h.p_count == 1 and h.ability_amp() == 1.0, "Solis Astral Charge: a cast stores a charge")
	h.p_count = 3
	h.ability_cd[0] = 0.0
	h.mana = h.max_mana
	h.cmd_cast(0, d.flat_pos(), d)
	_check(h.p_count == 0 and h.ability_amp() > 1.2, "Solis Astral Charge: 3 charges empower the next ability")
	_remove([h, d])
	# Thorne: heals in brush
	h = _make("thorne", 0, spot)
	h.hp = h.max_hp * 0.5
	h.brush = 0
	var before: float = h.hp
	h._passive_tick(1.0)
	_check(h.hp - before > h.max_hp * 0.01, "Thorne Oakheart: heals in brush (+%d)" % int(h.hp - before))
	_remove([h])
	# Lyra: attacks stack Tailwind
	d = _target()
	h = _make("lyra", 0, spot)
	for k in 3:
		_hit(h, d)
	_check(h.p_count == 3 and absf(h.b("ms") - 1.5) < 0.01, "Lyra Tailwind: 3 stacks give +1.5 move speed (%.2f)" % h.b("ms"))
	_remove([h, d])
	# Brakka: shield when low
	h = _make("brakka", 0, spot)
	h.take_damage(h.max_hp * 0.7, "true", null)
	_check(h.shield_total() > 0.0 and h.p_t > 0.0, "Brakka Bedrock: shield below 35%% health (%d)" % int(h.shield_total()))
	_remove([h])
	# v0.9 role curves: compare each role early (2:00), mid (5:00) and late (9:00)
	var pr = game.practice
	var curve := {}
	for pid in ["brakka", "solis", "vex", "lyra"]:
		h = _make(pid, 0, spot)
		var row := []
		for mins in [2.0, 5.0, 9.0]:
			pr.phase_min = mins
			h.recalc(true)
			row.append([h.role_curve("dmg"), h.max_hp, h.role_curve("tower")])
		curve[h.role] = row
		_remove([h])
	pr.phase_min = -1.0
	var V: Array = curve["vanguard"]
	var A: Array = curve["arcanist"]
	var S: Array = curve["stalker"]
	var G: Array = curve["ranger"]
	_check(A[0][0] > S[0][0] and A[0][0] > G[0][0] and V[0][0] > S[0][0], "early game: Arcanist and Vanguard out-damage Stalker and Ranger")
	_check(S[1][0] >= A[1][0] and S[1][0] > G[1][0], "mid game: Stalker is the strongest damage dealer")
	_check(V[1][1] > A[1][1] * 1.4 and V[1][1] > G[1][1] * 1.4, "mid game: Vanguard has much more health (%d vs %d / %d)" % [int(V[1][1]), int(A[1][1]), int(G[1][1])])
	_check(G[2][0] > V[2][0] * 1.6 and G[2][0] > S[2][0] and G[2][2] >= 1.8, "late game: Ranger deals by far the most damage and tower damage")
	_check(V[2][0] < 0.85 and V[2][1] > V[0][1] * 1.3, "late game: Vanguard is a high-health, low-damage wall")
	_check(S[2][0] < S[1][0], "late game: Stalker falls off in fights")
	# v0.9 taunt: a taunted enemy cannot cast and attacks the taunter
	var tank := _make("brakka", 0, spot)
	var foe := _make("solis", 1, spot + Vector3(2.0, 0, 0))
	foe.ability_ranks = [1, 1, 1, 0]
	foe.apply_taunt(tank, 1.0)
	_check(foe.taunt_t > 0.0 and foe.target == tank and not foe.can_cast(0), "taunt forces the target onto the Vanguard and blocks casting")
	_remove([tank, foe])
	# Test Mode itself: dummies exist, cannot move
	_check(pr != null and pr.dummies.size() == 4, "Test Mode spawns 4 dummy Protectors")
	var moved := false
	for u in pr.dummies:
		if u.flat_pos().distance_to(u.home) > 0.5:
			moved = true
	_check(not moved, "dummies stay where they were placed")
	# v1.0: a target ability on an enemy out of range walks into range, then casts
	var vex := Hero.new()
	vex.init_hero(game, 0, "vex", "jungle")
	vex.position = spot + Vector3(0, 0, -16)
	game.add_unit(vex)
	game.heroes.append(vex)
	vex.ability_ranks = [1, 0, 0, 0]
	vex.mana = vex.max_mana
	var far := _target()
	far.position = spot + Vector3(0, 0, 2)
	await get_tree().create_timer(0.5).timeout   # let vision see the target
	vex.queue_cast(0, far)
	var z0: float = vex.position.z
	await get_tree().create_timer(3.0).timeout
	_check(vex.pending_slot == -1 and vex.ability_cd[0] > 0.0 and vex.position.z > z0 + 5.0, "out-of-range Pounce walks into range and casts")
	game.heroes.erase(vex)
	_remove([vex, far])
	# v1.0 jungler mobility: Shadow Leap blinks, Wild Leap jumps, Jungle Stride is faster off-lane
	var vx := _make("vex", 0, spot)
	vx.dummy = false
	vx.ability_ranks = [0, 0, 1, 0]
	vx.mana = vx.max_mana
	var v0: Vector3 = vx.flat_pos()
	vx.cmd_cast(2, v0 + Vector3(20, 0, 0), null)
	_check(vx.flat_pos().distance_to(v0) > 6.0, "Vex Shadow Leap blinks %.1f m" % vx.flat_pos().distance_to(v0))
	var ms_lane: float = vx.get_ms()
	vx.in_jungle = true
	_check(vx.get_ms() > ms_lane + 0.5, "Stalker Jungle Stride: faster in the jungle (%.1f vs %.1f)" % [vx.get_ms(), ms_lane])
	_check(vx._is_jungle(Vector3(-30, 0, -8)) and not vx._is_jungle(Vector3(-62, 0, 0)), "jungle area detection (jungle yes, top lane no)")
	_remove([vx])
	var th := _make("thorne", 0, spot)
	th.dummy = false
	th.ability_ranks = [0, 0, 1, 0]
	th.mana = th.max_mana
	th.cmd_cast(2, spot + Vector3(10, 0, 0), null)
	_check(th.dashing, "Thorne Wild Leap starts a leap")
	_remove([th])
	# v1.0 bots sidestep skillshots
	var bot := _make("grit", 1, spot + Vector3(0, 0, 10))
	bot.dummy = false
	bot.controller = game.BotAIScript.new(bot, game)
	bot.controller.dodge_skill = 1.0
	bot.controller.think_t = 99.0
	var shooter := _make("morwen", 0, spot + Vector3(0, 0, -6))
	var b0: Vector3 = bot.flat_pos()
	game.spawn_skillshot(shooter, shooter.flat_pos(), Vector3(0, 0, 1), 30.0, 25.0, 1.2, false, Color(1, 1, 1), func(_u): pass)
	await get_tree().create_timer(0.6).timeout
	_check(bot.flat_pos().distance_to(b0) > 1.0, "a bot sidesteps an incoming skillshot (moved %.1f m)" % bot.flat_pos().distance_to(b0))
	_remove([bot, shooter])
	# v1.1 Hero Guides: data for every Protector, the guide plays a combo, and you can take over
	var data_ok := true
	for id in Protectors.LIST:
		var gdat: Dictionary = Guides.LIST.get(id, {})
		if gdat.is_empty() or (gdat["tips"] as Array).size() != 4 or (gdat["combos"] as Array).is_empty():
			data_ok = false
			print("[passivetest] guide data missing for ", id)
	_check(data_ok, "every Protector has a Hero Guide (4 tips, combos)")
	pr.start_guide()
	var gnode = pr.guide
	await get_tree().create_timer(0.5).timeout
	var combo_i := -1
	for i in gnode.chapters.size():
		if gnode.chapters[i]["kind"] == "combo":
			combo_i = i
			break
	gnode._jump(combo_i)
	var casted := false
	for k in 60:
		await get_tree().create_timer(0.1).timeout
		for s in 4:
			if game.player.ability_cd[s] > 0.0:
				casted = true
		if casted:
			break
	_check(gnode.chapters.size() >= 9 and game.player.guided and casted, "Hero Guide plays a combo on the dummies (%d chapters)" % gnode.chapters.size())
	gnode.take_over()
	await get_tree().process_frame
	_check(pr.guide == null and not game.player.guided and pr.panel.visible, "Try it yourself hands control back to the player")
	await _v12_checks()
	await _v13_checks()
	await _v14_checks()
	await _v15_checks()
	await _v15b_checks()
	_music_checks()
	_fortified_checks()
	await _announcer_checks()
	_records_checks()
	await _loadout_checks()
	_extras_checks()
	await _iskra_checks()
	await _hero_sound_checks()
	_wall_gap_checks()
	print("[passivetest] done, %d failure(s)" % fails.size())
	get_tree().quit()

# ------------------------------------------------------------------ v1.2 checks
func _v12_checks() -> void:
	# every Protector has a skin, and its rig has moving arms and legs
	var rig_ok := true
	for id in Protectors.LIST:
		var sk: Dictionary = Skins.for_hero(id)
		if sk.is_empty():
			rig_ok = false
			print("[passivetest] no skin for ", id)
			continue
		for look in [{}, sk]:
			var m: Node3D = Models.hero(Protectors.LIST[id], 0, look)
			for n in ["Body", "ArmL", "ArmR", "LegL", "LegR"]:
				if m.get_node_or_null(n) == null:
					rig_ok = false
					print("[passivetest] %s rig is missing %s" % [id, n])
			m.free()
	_check(rig_ok, "every Protector has a skin, and every model has a body, 2 arms and 2 legs")
	# skins recolour the effects; a basic attack plays a pose
	var k := _make("kaida", 0, spot + Vector3(0, 0, 5))
	var base_col: Color = k.fx_col()
	k.set_skin("kaida_celestial")
	_check(k.fx_col() != base_col and k.parts.has("Spin") and not k.trails.is_empty(), "a skin changes the effect colour and adds its parts (wings, weapon trail)")
	var d := _target()
	d.position = k.position + Vector3(2.0, 0, 0)
	k.perform_attack(d)
	_check(k.pose == "swing", "a basic attack plays the sword swing pose")
	var arm_rot := 0.0
	for f in 15:
		await get_tree().process_frame
		arm_rot = maxf(arm_rot, absf((k.parts["ArmR"] as Node3D).rotation.x))
	_check(arm_rot > 0.3, "the sword arm moves during the swing (%.2f rad)" % arm_rot)
	_remove([k, d])
	# every ultimate fires its signature effect without errors
	var ult_ok := true
	for id in Protectors.LIST:
		var c := _make(id, 0, spot + Vector3(0, 0, 4))
		var tg := _target()
		tg.position = c.position + Vector3(3.0, 0, 0)
		c.level = 9
		c.ability_ranks = [1, 1, 1, 1]
		c.mana = 9999.0
		var fx_before: int = game.fx.get_child_count()
		var okc: bool = c.cmd_cast(3, tg.flat_pos(), tg)
		var fx_after: int = game.fx.get_child_count()
		await get_tree().create_timer(1.3).timeout
		if not okc or fx_after < fx_before + 4:
			ult_ok = false
			print("[passivetest] ultimate of %s did not fire (cast %s)" % [id, okc])
		_remove([c, tg])
	_check(ult_ok, "all 8 ultimates cast with their signature effects")
	# coins: only real wins pay, buying spends coins, the admin copy has infinite coins
	var save := [Global.coins, Global.owned_skins.duplicate(), Global.equipped_skins.duplicate(), Global.admin, Global.practice, Global.difficulty]
	Global.admin = false
	Global.coins = 0
	Global.owned_skins = []
	Global.difficulty = 1
	Global.practice = true
	var r_practice := Global.reward_match(true)
	Global.practice = false
	var r_loss := Global.reward_match(false)
	var r_win := Global.reward_match(true)
	_check(r_practice == 0 and r_loss == 0 and r_win == 120 and Global.coins == 120, "coins: a Normal win pays 120, losses and Test Mode pay nothing")
	var poor := Global.buy_skin("vex_neon")
	Global.coins = 650
	var rich := Global.buy_skin("vex_neon")
	_check(not poor and rich and Global.coins == 150 and Global.owns_skin("vex_neon"), "buying a skin needs enough coins and spends them")
	Global.admin = true
	var c0 := Global.coins
	Global.reward_match(true)
	_check(Global.owns_skin("solis_eclipse") and Global.coins_text() == "Infinite" and Global.coins == c0 and Global.profile_path().ends_with("profile_admin.cfg"),
		"admin copy: infinite coins, owns every skin, separate save file")
	Global.coins = save[0]
	Global.owned_skins = save[1]
	Global.equipped_skins = save[2]
	Global.admin = save[3]
	Global.practice = save[4]
	Global.difficulty = save[5]
	# late game: towers hit Protectors much harder
	var tower = null
	for u in game.units:
		if u.structure and u.kind == "tower":
			tower = u
			break
	if tower != null:
		var hv := _make("brakka", 1 - tower.team, spot + Vector3(0, 0, -8))
		var tm: float = game.time
		game.time = 180.0
		tower.streak_target = null
		var early: float = tower.attack_bonus(hv)
		game.time = 720.0
		tower.streak_target = null
		var late: float = tower.attack_bonus(hv)
		game.time = tm
		_check(late > early * 3.0, "towers hit Protectors much harder late (bonus %d at 3:00, %d at 12:00)" % [early, late])
		_remove([hv])

# ------------------------------------------------------------------ v1.3 checks (HoK-style items)
func _v13_checks() -> void:
	# every recipe is valid and costs more than its parts; every Protector has a 6-item build
	var data_ok := true
	for id in Items.LIST:
		var it: Dictionary = Items.LIST[id]
		var parts := 0
		for c in it.get("from", []):
			if not Items.LIST.has(c):
				data_ok = false
				print("[passivetest] %s: unknown part %s" % [id, c])
				continue
			parts += int(Items.LIST[c]["cost"])
		if parts >= int(it["cost"]) or not Icons.ITEM.has(id):
			data_ok = false
			print("[passivetest] %s: parts %d vs cost %d, icon %s" % [id, parts, it["cost"], Icons.ITEM.has(id)])
	for pid in Protectors.LIST:
		var b: Array = Items.build_for(pid, Protectors.LIST[pid]["role"])
		if b.size() != 6:
			data_ok = false
			print("[passivetest] %s build has %d items" % [pid, b.size()])
	_check(data_ok, "item data: every recipe is valid and costs more than its parts, every Protector has a 6-item build")
	# parts merge into the finished item and their cost is subtracted
	var k := _make("kaida", 0, spot + Vector3(0, 0, 5))
	k.gold = 10000.0
	k.buy("iron_fang")
	k.buy("iron_fang")
	var full: int = Items.LIST["serrated_blade"]["cost"]
	var disc: int = k.price_of("serrated_blade")
	var g0: float = k.gold
	k.buy("serrated_blade")
	_check(disc == full - 700 and k.items == ["serrated_blade"] and absf(g0 - k.gold - disc) < 0.5,
		"two Iron Fangs merge into a Serrated Blade for %dg instead of %dg" % [disc, full])
	k.buy("storm_blade")   # uses the Serrated Blade, buys the missing Iron Fang inside the price
	_check(k.items == ["storm_blade"] and k.has_item_passive("charged"), "Stormbreaker Blade completes from the Serrated Blade and gives its unique passive")
	# HoK rules: one pair of boots, jungle items need Smite, 6 slots
	k.buy("swift_boots")
	_check(k.can_buy("mystic_steps") == "" and k.can_buy("swift_boots") != "", "boots upgrade from Swift Boots, and only one pair")
	_check(k.can_buy("hunters_talon").begins_with("Jungle items need Smite"), "jungle items are only for Protectors with Smite")
	_remove([k])
	# quick buy follows the build one part at a time
	var l := _make("lyra", 0, spot + Vector3(0, 0, 5))
	l.gold = 350.0
	var first: String = l.next_buy()
	l.gold = 0.0
	var q2: String = l.next_buy()
	_check(first != "" and Items.tier(first) == 1, "quick buy suggests an affordable part first (%s, then aims for %s)" % [first, q2])
	_remove([l])
	# jungle item evolves with monster kills
	var v := _make("vex", 0, spot + Vector3(0, 0, 5))
	v.gold = 2000.0
	v.buy("hunters_talon")
	v.buy("bloodfang_talon")
	var ad0: float = v.get_ad()
	for i in 12:
		v.on_monster_kill(false)
	_check(v.jungle_stacks == Items.MAX_STACKS and v.get_ad() > ad0 + 20.0, "Bloodfang Talon evolves at 12 monster kills (AD %d -> %d)" % [ad0, v.get_ad()])
	_remove([v])
	# unique passives
	var g := _make("grit", 0, spot + Vector3(0, 0, 5))
	g.gold = 99999.0
	var cm0: float = g.crit_mult()
	g.buy("sunforged")
	_check(cm0 == 1.75 and g.crit_mult() == 2.25, "Sunfire Edge: crits deal 225%")
	g.buy("doombringer")
	_check(absf(g.armor_pen - 0.35) < 0.01 + 0.08, "Doombringer gives armor penetration (%d%%)" % int(g.armor_pen * 100))
	var d := _target()
	d.armor = 100.0
	d.position = g.position + Vector3(2, 0, 0)
	g.buy("warlord_axe")
	g.deliver_attack(d)
	g.deliver_attack(d)
	_check(absf(d.armor_shred() - 0.12) < 0.001, "Rend strips 6%% armor per hit (now %d%%)" % int(d.armor_shred() * 100))
	_remove([d])
	var b := _make("brakka", 1, spot + Vector3(0, 0, 8))
	b.gold = 99999.0
	b.buy("phoenix_plume")
	b.buy("glacial_plate")
	b.take_damage(b.max_hp * 5.0, "true", g)
	_check(not b.dead and b.reviving, "Rebirth: a deadly hit makes you rise again instead of dying")
	await get_tree().create_timer(2.3).timeout
	_check(not b.dead and not b.reviving and b.hp > b.max_hp * 0.3, "Rebirth: back up with 40%% health after 2 s (%d%%)" % int(b.hp_ratio() * 100))
	var as0: float = g.get_as()
	b.invulnerable = false
	g.position = b.position + Vector3(2, 0, 0)
	g.deliver_attack(b)
	_check(g.get_as() < as0 * 0.85, "Frostbite slows the attack speed of whoever hits Glacial Plate (%.2f -> %.2f)" % [as0, g.get_as()])
	_remove([g, b])
	# selling refunds 60%
	var s := _make("solis", 0, spot + Vector3(0, 0, 5))
	s.gold = 400.0
	s.buy("ember_shard")
	s.sell(0)
	_check(absf(s.gold - 240.0) < 0.5 and s.items.is_empty(), "selling refunds 60%")
	_remove([s])

# ------------------------------------------------------------------ v1.4 checks (advanced Protectors)
func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready_hero(id: String, pos: Vector3) -> Hero:
	var h := _make(id, 0, pos)
	h.level = 12
	h.ability_ranks = [4, 4, 4, 3]
	h.recalc(true)
	h.mana = 9999.0
	return h

## A free spot with a wall `gap` metres away along the returned direction.
func _spot_near_wall(gap: float) -> Array:
	for r in range(4, 60, 2):
		for k in 16:
			var p := spot + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * float(r)
			if game.nav.is_solid(p):
				continue
			for j in 8:
				var d := Vector3(cos(j * TAU / 8.0), 0, sin(j * TAU / 8.0))
				var ok := true
				for s in range(0, 7):
					if game.nav.is_solid(p - d * float(s)):
						ok = false
				if ok and game.nav.is_solid(p + d * gap) and not game.nav.is_solid(p + d * (gap - 1.0)):
					return [p, d]
	return []

func _v14_checks() -> void:
	# data: 20 Protectors, 5 per role, difficulty + ratings, the 8 originals are 1-3 stars and the new ones 3-5
	var data_ok: bool = Protectors.LIST.size() == 21   # v1.5: + Iskra (a 6th Stalker)
	var originals := ["brakka", "kaida", "morwen", "solis", "vex", "thorne", "lyra", "grit"]
	for role in Global.ROLES:
		if Protectors.for_role_sorted(role, true).size() != (6 if role == "stalker" else 5):
			data_ok = false
	for id in Protectors.LIST:
		var pd: Dictionary = Protectors.LIST[id]
		var d: int = int(pd.get("difficulty", 0))
		var r: Dictionary = pd.get("rating", {})
		if d < 1 or d > 5 or r.size() != 4 or (id in originals and d > 3) or (not id in originals and d < 3):
			data_ok = false
			print("[passivetest] bad difficulty/rating: ", id)
		if Items.build_for(id, pd["role"]).size() != 6 or Skins.for_hero(id).is_empty():
			data_ok = false
			print("[passivetest] missing build or skin: ", id)
		var names: Array = [pd["passive"]["name"]]
		for a in pd["abilities"]:
			names.append(a["name"])
			if a.has("alt"):
				names.append(a["alt"]["name"])
			for st in a.get("stages", []):
				names.append(st["name"])
		for n in names:
			if not Icons.has_icon("ab:" + str(n)):
				data_ok = false
				print("[passivetest] missing icon: ", n)
	_check(data_ok, "20 Protectors (5 per role) with difficulty, ratings, builds, skins and icons")

	# recast: Lirael's Dance Step dashes 3 times, then the cooldown starts
	var li := _ready_hero("lirael", spot)
	li.cmd_cast(1, li.flat_pos() + Vector3(6, 0, 0))
	var open1: bool = li.in_recast(1) and li.ability_cd[1] <= 0.0
	var casts := 1
	for k in 2:
		await _wait(0.5)
		if li.cmd_cast(1, li.flat_pos() + Vector3(0, 0, 6 if k == 0 else -6)):
			casts += 1
	_check(open1 and casts == 3 and not li.in_recast(1) and li.ability_cd[1] > 0.0, "recast: Dance Step dashes 3 times before its cooldown starts")
	await _wait(0.4)
	# a recast window that runs out starts the cooldown
	li.ability_cd[1] = 0.0
	li.cmd_cast(1, li.flat_pos() + Vector3(5, 0, 0))
	await _wait(4.4)
	_check(not li.in_recast(1) and li.ability_cd[1] > 0.0, "an unused recast window closes and starts the cooldown")
	_remove([li])

	# stance: Ysolde's Q/E/R change, a shield on switching; Faen's Blade Form is melee
	var ys := _ready_hero("ysolde", spot)
	var q0: String = ys.ability(0)["name"]
	ys.cmd_cast(1, ys.flat_pos())
	_check(q0 == "Gale Slash" and ys.ability(0)["name"] == "Sundering Blow" and ys.ability(3)["name"] == "Earthsplitter" and ys.shield_total() > 0.0 and ys.get_armor() > ys.armor + 15.0, "stance: Ysolde switches to Iron Stance (new skills, shield, armor)")
	_remove([ys])
	var fa := _ready_hero("faen", spot)
	var bow_rng: float = fa.get_range()
	fa.cmd_cast(1, fa.flat_pos())
	_check(bow_rng > 9.0 and fa.get_range() < 4.0 and not fa.ranged and fa.ability(0)["type"] == "dash", "stance: Faen's Blade Form is melee with new skills")
	_remove([fa])

	# knockback and wall stun: Rhogar's Hurl
	var rh := _ready_hero("rhogar", spot)
	var t1 := _target()
	t1.position = rh.position + Vector3(2.0, 0, 0)
	var p0: Vector3 = t1.flat_pos()
	rh.cmd_cast(2, t1.flat_pos())
	await _wait(1.1)   # v1.5: 0.45 s wind-up, then the throw
	_check(t1.flat_pos().distance_to(p0) > 3.5, "knockback: Hurl throws the enemy %.1f m" % t1.flat_pos().distance_to(p0))
	var w: Array = _spot_near_wall(3.0)
	if w.is_empty():
		_check(false, "found a wall for the wall-stun test")
	else:
		t1.stun_t = 0.0
		t1.cc_shield_t = 0.0
		t1.teleport(w[0])
		rh.teleport(w[0] - w[1] * 2.0)
		rh.ability_cd[2] = 0.0
		rh.cmd_cast(2, w[0])
		await _wait(1.0)   # v1.5: Hurl winds up for 0.45 s first
		_check(t1.stun_t > 0.3, "wall stun: an enemy thrown into a wall is stunned")
	_remove([rh, t1])

	# Selka: Eclipse Rush on a marked enemy is ready again at once
	var se := _ready_hero("selka", spot)
	var t2 := _target()
	t2.position = se.position + Vector3(3.0, 0, 0)
	se.cmd_cast(0, t2.flat_pos())
	await _wait(0.4)   # v1.5: Moon Disc is a projectile now
	var marked: bool = t2.has_meta("moon_t")
	se.cmd_cast(3, t2.flat_pos(), t2)
	await _wait(0.7)
	var reset_ok: bool = se.ability_cd[3] <= 0.01
	se.cmd_cast(3, t2.flat_pos(), t2)
	await _wait(0.7)
	_check(marked and reset_ok and se.ability_cd[3] > 1.0, "Selka: Eclipse Rush resets on a Moon Mark, and not without one")
	_remove([se, t2])
	# v1.5: every one of her skills marks, so each can refresh Eclipse Rush
	for sl in [0, 1, 2]:
		var se2 := _ready_hero("selka", spot)
		var t4 := _target()
		t4.position = se2.position + Vector3(3.0, 0, 0)
		se2.cmd_cast(sl, t4.flat_pos() + Vector3(2.0, 0, 0) if sl == 2 else t4.flat_pos(), t4)
		await _wait(0.6)
		se2.deliver_attack(t4)   # attacking first (as you would in a fight) must not use up the mark
		var mk: bool = t4.has_meta("moon_t")
		se2.ability_cd[3] = 0.0
		se2.cmd_cast(3, t4.flat_pos(), t4)
		await _wait(0.7)
		_check(mk and se2.ability_cd[3] <= 0.01, "Selka: skill %d marks and refreshes Eclipse Rush (marked %s, ult cd %.1f)" % [sl + 1, mk, se2.ability_cd[3]])
		_remove([se2, t4])

	# Veyl: a rune trap goes off under an enemy; 3 Rune Marks root
	var ve := _ready_hero("veyl", spot)
	var t3 := _target()
	t3.position = ve.position + Vector3(8.0, 0, 0)
	var hp3: float = t3.hp
	ve.cmd_cast(0, t3.flat_pos())
	await _wait(0.8)
	var trap_ok: bool = t3.hp < hp3 and ve.kit["traps"].is_empty()
	ve.ability_cd[2] = 0.0
	ve.cmd_cast(2, t3.flat_pos())
	await _wait(0.5)
	t3.root_t = 0.0
	t3.cc_shield_t = 0.0
	ve.ability_cd[0] = 0.0
	ve.cmd_cast(0, t3.flat_pos())
	await _wait(0.8)
	_check(trap_ok and t3.root_t > 0.0, "Veyl: Rune Trap explodes under an enemy and the 3rd Rune Mark roots")
	# Grand Board: an enemy that leaves is thrown back in and stunned
	t3.stun_t = 0.0
	t3.root_t = 0.0
	t3.cc_shield_t = 0.0
	ve.cmd_cast(3, t3.flat_pos())
	var centre: Vector3 = ve.kit["cage"]["pos"] if ve.kit.has("cage") else t3.flat_pos()
	await _wait(0.2)
	t3.teleport(game.nav.nearest_free(centre + Vector3(9.5, 0, 0)))
	t3.position = centre + Vector3(7.8, 0, 0)
	await _wait(0.3)
	_check(ve.kit.has("cage") and t3.flat_pos().distance_to(centre) < 7.6 and t3.stun_t > 0.0, "Veyl: the Grand Board throws an escaping enemy back and stuns them")
	_remove([ve, t3])

	# Corsa: Tidal Voyage carries the enemy and stuns them at the end
	var co := _ready_hero("corsa", spot)
	var t4 := _target()
	var dirc := Vector3(1, 0, 0)
	for j in 8:
		var dd := Vector3(cos(j * TAU / 8.0), 0, sin(j * TAU / 8.0))
		if game.nav.last_free_along(spot, spot + dd * 20.0).distance_to(spot) > 18.0:
			dirc = dd
			break
	t4.position = co.position + dirc * 3.0
	var p4: Vector3 = t4.flat_pos()
	co.cmd_cast(3, co.flat_pos() + dirc * 20.0)
	await _wait(1.4)
	_check(t4.flat_pos().distance_to(p4) > 8.0 and t4.stun_t > 0.0, "Corsa: Tidal Voyage sweeps the enemy along (%.1f m) and stuns them" % t4.flat_pos().distance_to(p4))
	_remove([co, t4])

	# Ryn: Thousand Cuts makes Ryn untargetable and slashes the target
	var ry := _ready_hero("ryn", spot)
	var t5 := _target()
	t5.position = ry.position + Vector3(4.0, 0, 0)
	var hp5: float = t5.hp
	ry.cmd_cast(3, t5.flat_pos(), t5)
	await _wait(0.3)
	var untarg: bool = ry.untargetable
	await _wait(1.2)
	_check(untarg and not ry.untargetable and t5.hp < hp5, "Ryn: Thousand Cuts is untargetable and hits the target")
	_remove([ry, t5])

	# Kestrel: Far Sight - a far hit deals more than a close one
	var ke := _ready_hero("kestrel", spot)
	var t6 := _target()
	var a0: Dictionary = ke.ability(0)
	t6.position = ke.position + Vector3(3.0, 0, 0)
	var hp6: float = t6.hp
	Abilities.hit(ke, a0, 4, t6)
	var near_dmg: float = hp6 - t6.hp
	t6.position = ke.position + Vector3(20.0, 0, 0)
	hp6 = t6.hp
	Abilities.hit(ke, a0, 4, t6)
	var far_dmg: float = hp6 - t6.hp
	_check(far_dmg > near_dmg * 1.25, "Kestrel: Far Sight hits harder from far away (%d vs %d)" % [far_dmg, near_dmg])
	_remove([ke, t6])

	# Azhar: Ascend grows the dragon, adds range and splash
	var az := _ready_hero("azhar", spot)
	await _wait(0.2)
	var rng0: float = az.get_range()
	var sc0: Vector3 = az._base_scale
	az.cmd_cast(3, az.flat_pos() + Vector3(6, 0, 0))
	await _wait(0.2)
	_check(az.get_range() > rng0 + 1.5 and az._base_scale.x > sc0.x * 1.2 and az.b("splash") > 0.0 and az.ability_cd[3] > 1.0, "Azhar: Dragon Ascent flies off as a bigger dragon with range and splash")
	_remove([az])

	# Lirael: Petal Fan comes back and hits again
	var l2 := _ready_hero("lirael", spot)
	var t7 := _target()
	t7.position = l2.position + Vector3(6.0, 0, 0)
	var hp7: float = t7.hp
	l2.cmd_cast(0, l2.flat_pos() + Vector3(10, 0, 0))
	await _wait(0.4)
	var one: float = hp7 - t7.hp
	await _wait(1.0)
	_check(one > 0.0 and hp7 - t7.hp > one * 1.6, "Lirael: Petal Fan hits on the way out and on the way back")
	_remove([l2, t7])

	# Kaelen: light and fast, four movement skills (vault, dash x2, lunge, and the ultimate's thrust)
	var ka := _ready_hero("kaelen", spot)
	var kt: Array = []
	for s in 3:
		kt.append(str(ka.ability(s)["type"]))
	var k0: Vector3 = ka.flat_pos()
	ka.cmd_cast(1, k0 + Vector3(6, 0, 0))
	await _wait(0.4)
	var k1: Vector3 = ka.flat_pos()
	ka.cmd_cast(1, k1 + Vector3(6, 0, 0))
	await _wait(0.4)
	_check(kt == ["leap", "dash", "target_dash"] and str(ka.ability(3)["stages"][0]["type"]) == "dash" and k1.distance_to(k0) > 4.0 and ka.flat_pos().distance_to(k1) > 4.0,
		"Kaelen: four movement skills, Wind Step dashes twice")
	_remove([ka])

## v1.5: heavy clash Protectors, flex roles, per-Protector effect colours.
func _v15_checks() -> void:
	var spot: Vector3 = game.nav.nearest_free(Vector3(-30, 0, -4))
	# Rhogar is a slow, tough giant that cannot be knocked back
	var rh := _ready_hero("rhogar", spot)
	var br := _ready_hero("brakka", spot + Vector3(0, 0, 6))
	_check(rh.model.scale.x > br.model.scale.x * 1.2 and rh.move_speed < br.move_speed and rh.armor > br.armor - 30.0 and rh.max_hp > br.max_hp - 400.0,
		"Rhogar is a big, slow giant (size %.2f vs %.2f, speed %.1f vs %.1f)" % [rh.model.scale.x, br.model.scale.x, rh.move_speed, br.move_speed])
	var p0: Vector3 = rh.flat_pos()
	Kits.knockback(br, rh, Vector3(1, 0, 0), 5.0, 1.0)
	await _wait(0.5)
	_check(rh.flat_pos().distance_to(p0) < 0.5, "Rhogar is too heavy to be knocked back")
	_remove([rh, br])
	# flex roles: Corsa can jungle (Smite, jungle build), Kaida can jungle, Thorne and Kaelen can play Clash
	var flex_ok := "corsa" in Protectors.for_role("stalker") and "kaida" in Protectors.for_role("stalker") \
		and "thorne" in Protectors.for_role("vanguard") and not "kaelen" in Protectors.for_role("vanguard") \
		and not "corsa" in Protectors.for_role_sorted("stalker", true)
	var co := Hero.new()
	co.init_hero(game, 0, "corsa", "jungle", "", "stalker")
	flex_ok = flex_ok and co.role == "stalker" and "smite" in co.spells and Items.build_for("corsa", "stalker")[0] == "ironbark_talon"
	co.free()
	_check(flex_ok, "flex roles: Corsa jungles with Smite and a jungle build")
	# Corsa's Tidal Voyage carries her much further (gank another lane)
	var tv: Dictionary = Protectors.LIST["corsa"]["abilities"][3]
	_check(float(tv.get("dist", 0.0)) >= 30.0, "Tidal Voyage rides %.0f m" % float(tv.get("dist", 0.0)))
	# every Protector has its own effect colour; Ysolde's changes with her stance
	var cols := {}
	for id in ["kaida", "brakka", "rhogar", "corsa"]:
		var h := _make(id, 0, spot)
		cols[str(h.fx_col())] = true
		_remove([h])
	var ys := _ready_hero("ysolde", spot)
	var c0: Color = ys.fx_col()
	ys.cmd_cast(1, ys.flat_pos())
	_check(cols.size() == 4 and ys.fx_col() != c0, "effect colours: each clash Protector has its own, Ysolde's follows her stance")
	# themed effects actually spawn something (Rhogar Overrun, Corsa wave, Ysolde petals)
	var before: int = game.fx.get_child_count()
	var r2 := _ready_hero("rhogar", spot)
	r2.cmd_cast(0, r2.flat_pos() + Vector3(6, 0, 0))
	await _wait(0.3)
	_check(game.fx.get_child_count() > before + 10, "Overrun leaves cracks, dust and rocks (%d effects)" % (game.fx.get_child_count() - before))
	_remove([ys, r2])

## v1.5b: reworked kits (ammo, backward hop, refunds, flex picks).
func _v15b_checks() -> void:
	var spot: Vector3 = game.nav.nearest_free(Vector3(-30, 0, -4))
	# Azhar: ammo loads 3 shots that add damage to basic attacks; types stack on one attack
	var az := _ready_hero("azhar", spot)
	var t1 := _target()
	t1.position = az.position + Vector3(4.0, 0, 0)
	var plain: float = Kits._use_ammo(az, t1)
	az.cmd_cast(0, t1.flat_pos())
	az.cmd_cast(1, t1.flat_pos())
	var both: float = Kits._use_ammo(az, t1)
	var left: int = int(az.kit["ammo"]["Fire Rounds"]["left"])
	Kits._use_ammo(az, t1)
	Kits._use_ammo(az, t1)
	_check(plain == 0.0 and both > 0.0 and left == 2 and az.kit["ammo"].is_empty() and not t1.slows.is_empty(), "Azhar: ammo adds damage to 3 attacks, Fire and Ash rounds stack")
	_remove([az, t1])
	# Kestrel: Recoil Hop goes AWAY from the aim
	var ks := _ready_hero("kestrel", spot)
	var p0: Vector3 = ks.flat_pos()
	ks.cmd_cast(1, p0 + Vector3(6, 0, 0))
	await _wait(0.5)
	_check(ks.flat_pos().x < p0.x - 3.0, "Kestrel: Recoil Hop hops backward")
	_remove([ks])
	# Ryn: Phase Cut refunds on any enemy; Rift Step dashes twice
	var ry := _ready_hero("ryn", spot)
	var t2 := _target()
	t2.position = ry.position + Vector3(3.0, 0, 0)
	var full: float = ry.ability_cooldown(0, 4)
	ry.cmd_cast(0, t2.flat_pos())
	await _wait(0.4)
	_check(ry.ability_cd[0] < full * 0.5 and int(ry.ability(1).get("recast", 0)) == 1, "Ryn: Phase Cut refunds 60%% on a hit, Rift Step has 2 dashes (cd %.1f of %.1f)" % [ry.ability_cd[0], full])
	_remove([ry, t2])
	# Veyl's Checkline stuns; Selka's ultimate is a dash
	_check(Protectors.LIST["veyl"]["abilities"][2].has("stun") and str(Protectors.LIST["selka"]["abilities"][3]["type"]) == "dash" and str(Protectors.LIST["selka"]["abilities"][0]["type"]) == "projectile",
		"Veyl's Checkline stuns, Selka has a ranged Q and a dash ultimate")
	# flex: Faen can jungle (keeps his bow), Kestrel can play Gold Lane; Kaelen stays a Stalker
	var fa := Hero.new()
	fa.init_hero(game, 0, "faen", "jungle", "", "stalker")
	var faen_ok: bool = fa.role == "stalker" and "smite" in fa.spells and fa.ranged and fa.attack_range > 8.0
	fa.free()
	_check(faen_ok and "kestrel" in Protectors.for_role("ranger") and not "kaelen" in Protectors.for_role("vanguard"), "flex: Faen jungles with his bow, Kestrel can play Gold Lane, Kaelen is Stalker only")
	# Gold Lane Protectors hit harder with basic attacks than before
	_check(float(Protectors.LIST["lyra"]["mods"].get("ad", 0.0)) > 0.0 and float(Protectors.LIST["azhar"]["mods"]["ad"]) >= 7.0, "Gold Lane: more attack damage, less skill damage")

## v1.5: background music loads from the music folder (if a file is there) and a missing track is no error.
func _music_checks() -> void:
	var none = Music.load_track("no_such_track")
	var has_file := false
	for ext in Music.EXTS:
		if FileAccess.file_exists(ProjectSettings.globalize_path(Music.FOLDER + "menu." + ext)):
			has_file = true
	var menu = Music.load_track("menu")
	_check(none == null and (not has_file or (menu != null and menu.get_length() > 0.5)) and Global.music != null,
		"music: the menu track loads when present (%s), a missing track is ignored" % ("found" if has_file else "no file"))
	# v1.5: the original themes composed in code (brave menu theme, calm shop theme)
	for tr in [["menu", 16 * 4 * 60.0 / 72.0], ["training", 16 * 4 * 60.0 / 108.0], ["shop", 48.0]]:
		var t0 := Time.get_ticks_msec()
		var w := Music.compose(tr[0])
		var ms := Time.get_ticks_msec() - t0
		var loud := 0
		for i in range(0, w.data.size() - 1, 200):
			if absi(w.data.decode_s16(i)) > 2000:
				loud += 1
		_check(absf(w.get_length() - float(tr[1])) < 0.1 and w.loop_mode == AudioStreamWAV.LOOP_FORWARD and loud > 400,
			"music: the %s theme is %.1f s, loops and is not silent (composed in %d ms)" % [tr[0], w.get_length(), ms])

## v1.5: towers are Fortified - Protectors deal 30% damage to them without their own minions nearby.
func _fortified_checks() -> void:
	var tw = game.outer_tower(1, "mid")
	var was_inv: bool = tw.invulnerable
	tw.invulnerable = false
	var h := _make("kaida", 0, game.nav.nearest_free(tw.flat_pos() + Vector3(0, 0, 6)))
	# clear any real minions around it first
	for u in game.units:
		if u.kind == "minion" and u.flat_pos().distance_to(tw.flat_pos()) < 20.0:
			u.dead = true
	var hp0: float = tw.hp
	tw.take_damage(500.0, "true", h, false)
	var alone: float = hp0 - tw.hp
	var m := Minion.new()
	m.init_minion(game, 0, "melee", "mid", 0.0)
	m.position = game.nav.nearest_free(tw.flat_pos() + Vector3(3, 0, 0))
	game.add_unit(m)
	var hp1: float = tw.hp
	tw.take_damage(500.0, "true", h, false)
	var covered: float = hp1 - tw.hp
	_check(alone > 0.0 and absf(alone / covered - Unit.FORTIFIED_MULT) < 0.02,
		"towers: Fortified without minions (%.0f vs %.0f damage)" % [alone, covered])
	tw.hp = tw.max_hp
	tw.invulnerable = was_inv
	m.dead = true
	_remove([h])

## v1.5 announcer: first blood, then multi-kills within 10 s, and the fanfares exist.
func _announcer_checks() -> void:
	var k := _make("kaida", 0, spot)
	var vs: Array = []
	for i in 3:
		var v := _make("lyra", 1, spot + Vector3(2.0 + i, 0, 0))
		vs.append(v)
	game.first_blood = false
	var keys: Array = []
	for v in vs:
		v.die(k)
		keys.append(game.last_announce)
	var sounds_ok := true
	for s in ["ann_first_blood", "ann_double", "ann_triple", "ann_quadra", "ann_ace", "ann_spree", "ann_shutdown", "ann_enemy"]:
		if not Global.sfx.streams.has(s):
			sounds_ok = false
	_check(keys[0] == "first_blood" and keys[1] == "double" and keys[2] in ["triple", "ace"] and sounds_ok,
		"announcer: %s, all fanfares built" % ", ".join(keys))
	_remove([k] + vs)

## v1.5: the match summary (result screen, history) and honors.
func _records_checks() -> void:
	game.winner = game.player.team
	var m: Dictionary = Records.summarize(game)
	game.winner = -1
	var shares_ok := true
	for r in m["rows"]:
		if not (r.has("score") and r["score"] >= 1.0 and r.has("dmg") and r.has("gold")):
			shares_ok = false
	var line := Protectors.pick_lineup("kaida", "vanguard")
	var lineup_ok: bool = line.size() == 8 and line[0]["pid"] == "kaida" and line[0]["player"]
	_check(shares_ok and m["me"].get("player", false) and lineup_ok and Records.HONORS.size() == 20 and Records.mastery_tier("no_such") == 0,
		"records: match summary with scores for %d players, line-up of 8 picked on the menu, 20 honors" % m["rows"].size())

## v1.5: loadouts - the rules, and every new battle spell does its job.
func _loadout_checks() -> void:
	var saved: Dictionary = Global.loadouts.duplicate(true)
	# rules: Teleport is for Vanguards, Smite for Stalkers (always slot 2), one boots / jungle item
	var rules_ok: bool = Loadout.spell_block_reason("teleport", "ranger") != "" and Loadout.spell_block_reason("smite", "arcanist") != "" \
		and Loadout.spell_block_reason("scorch", "ranger") == "" and Loadout.locked_slot("stalker") == 1 \
		and Loadout.build_problem(["warrior_treads", "arcane_slippers"], ["flash", "heal"]) != "" \
		and Loadout.build_problem(["bloodfang_talon"], ["flash", "heal"]) != "" \
		and Loadout.build_problem(["bloodfang_talon", "warrior_treads"], ["flash", "smite"]) == ""
	Global.loadouts = {"lyra@ranger": {"spells": ["scorch", "teleport"]}, "morwen@arcanist": {"spells": ["barrier", "purify"], "build": ["frost_orb", "grimoire"]}}
	var bad_falls_back: bool = Loadout.spells_for("lyra", "ranger") == ["flash", "heal"]
	var custom_ok: bool = Loadout.spells_for("morwen", "arcanist") == ["barrier", "purify"] and Loadout.build_for("morwen", "arcanist") == ["frost_orb", "grimoire"]
	Global.loadouts = saved
	var h := _make("morwen", 0, spot)
	var foe := _make("lyra", 1, spot + Vector3(4, 0, 0))
	h.custom_build = ["frost_orb", "grimoire"]
	var build_ok: bool = h.build() == ["frost_orb", "grimoire"]
	h.spells = ["barrier", "purify"]
	h.spell_cd = [0.0, 0.0]
	h.cmd_spell(0, spot)
	var barrier_ok := h.shield_total() > 100.0
	h.apply_stun(2.0)
	var purify_ok: bool = h.cmd_spell(1, spot) and h.stun_t <= 0.0 and h.is_cc_immune()
	h.spells = ["sprint", "frostbite"]
	h.spell_cd = [0.0, 0.0]
	var ms0 := h.get_ms()
	h.cmd_spell(0, spot)
	var sprint_ok := h.get_ms() > ms0 + 2.0
	await _wait(0.4)   # let vision see the new target
	foe.hp_regen = 0.0
	h.cmd_spell(1, foe.flat_pos())
	var frost_ok := foe.slow_amount() >= 0.5 and foe.b("dmg_out") < -0.2
	h.spells = ["scorch", "flash"]
	h.spell_cd = [0.0, 0.0]
	var hp0: float = foe.hp
	var cast: bool = h.cmd_spell(0, foe.flat_pos())
	await _wait(5.6)
	var scorch_ok: bool = cast and hp0 - foe.hp > 50.0
	_check(rules_ok and bad_falls_back and custom_ok and build_ok, "loadout: spell/build rules, a broken save falls back to the recommended loadout, custom build used")
	_check(barrier_ok and purify_ok and sprint_ok and frost_ok and scorch_ok,
		"loadout spells: Barrier %s, Purify (while stunned) %s, Sprint %s, Frostbite %s, Scorch %d dmg" % [barrier_ok, purify_ok, sprint_ok, frost_ok, int(hp0 - foe.hp)])
	_remove([h, foe])

## v1.5 MOBA extras: signals, death recap, surrender score, ranked stars, daily missions.
func _extras_checks() -> void:
	# signals: an allied bot answers an Attack ping and walks over
	var ally := _make("brakka", game.player.team, spot)
	var foe := _make("lyra", 1 - game.player.team, spot + Vector3(30, 0, 0))
	var bot = game.BotAIScript.new(ally, game)
	var came: bool = bot.answer_call("attack", foe.flat_pos(), foe) and bot.roam_target == foe
	var n0: int = game.pings.size()
	game.ping_ready = 0.0
	game.ping("gather", MapData.DRAKE_POS, game.player)
	var pinged: bool = game.pings.size() == n0 + 1 and str(game.pings[-1]["text"]).contains("Drake")
	_check(came and pinged, "signals: Gather ping at the Drake ('%s'), an allied bot answers an Attack ping" % (game.pings[-1]["text"] if pinged else "-"))
	# death recap
	var p: Hero = game.player
	p.recap_log.clear()
	p._log_recap(foe, "phys", 300.0)
	p._log_recap(foe, "magic", 100.0)
	p._log_recap(ally, "true", 50.0)
	var rc: Dictionary = p._build_recap(foe)
	_check(rc["killer"] == foe.display_name and int(rc["total"]) == 450 and rc["rows"][0]["name"] == foe.display_name and int(rc["rows"][0]["phys"]) == 300,
		"death recap: killer, 15 s damage total %d, split by source and type" % int(rc["total"]))
	_remove([ally, foe])
	# surrender score
	var k0: Array = game.team_kills.duplicate()
	var base: int = game.behind_score(p.team)
	game.team_kills[1 - p.team] += 6
	var behind: int = game.behind_score(p.team) - base
	game.team_kills = k0
	# ranked stars and missions (in memory only - tests never save)
	var saved: Dictionary = Records.data.duplicate(true)
	Records.data["stats"]["rank_stars"] = 4
	var m := {"win": true, "me": {"mvp": true, "svp": false, "k": 9, "a": 3, "dmg": 16000, "gold": 9000, "cs": 60}, "towers": [3, 0], "team": 0, "ranked": true}
	var r1: Dictionary = Records._ranked_result(m)
	m["win"] = false
	m["me"]["mvp"] = false
	m["me"]["svp"] = true
	var r2: Dictionary = Records._ranked_result(m)
	var rank_ok: bool = r1["after"] == 6 and r1["promo"].begins_with("Promoted") and r2["delta"] == 0 and Records.rank_text(6).begins_with("Silver")
	Records.data["daily"] = {"date": Time.get_date_string_from_system(), "ids": ["kills8", "dmg15k", "play2"], "prog": {}, "done": []}
	var done: Array = Records._progress_missions(m)
	var lst: Array = Records.daily_list()
	Records.data = saved
	_check(behind == 6 and rank_ok and done.size() == 2 and lst.size() == 3,
		"ranked: 4 stars + MVP win = Silver, SVP loss keeps stars; daily missions %d/3 done in one match; surrender score %d" % [done.size(), behind])

## v1.5 Iskra (rework): short-range on the ground; Wall Climb perches (long range, wall skills);
## Wall Flight is knocked down by a stun; moving off drops to the ground and the next attack Swoops.
func _iskra_checks() -> void:
	var wall_p := Vector3.ZERO
	var stand := Vector3.ZERO
	for r in range(4, 40, 2):
		for k in 16:
			var d := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
			var p: Vector3 = spot + d * float(r)
			if game.nav.is_solid(p) and not game.nav.is_solid(p - d * 5.0) and not game.nav.is_solid(p - d * 1.5) and wall_p == Vector3.ZERO:
				wall_p = p
				stand = p - d * 5.0
		if wall_p != Vector3.ZERO:
			break
	var h := _make("iskra", 0, stand)
	for s in 4:
		h.ability_ranks[s] = 1
	h.mana = h.max_mana
	var ground_r: float = h.get_range()
	var ground_ok: bool = ground_r < 4.0 and not h.ranged and h.ability(1)["name"] == "Wall Climb"
	var climbed: bool = h.cmd_cast(1, wall_p)
	await _wait(0.8)
	var perched: bool = climbed and h.kit.has("perch") and h.form == 1 and h.ranged and h.get_range() > ground_r + 6.0 and float(h.kit.get("lift", 0.0)) > 1.5
	var wall_skills: bool = h.ability(0)["name"] == "Sky Dive" and h.ability(1)["name"] == "Wall Flight" and h.ability(2)["name"] == "Wall Drop" and h.ability_cd[1] <= 0.31 and h.ability_cooldown(1, 1) <= 0.31
	# flying between walls: a stun knocks him down
	h.kit["perch_on_land"] = true
	h.kit["flying"] = true
	h.kit["fly_atk_t"] = 0.1
	h.start_dash(h.flat_pos() + (stand - wall_p).normalized() * 6.0, 11.0, 0.0, null, 0.0, false, null)
	await _wait(0.1)
	h.apply_stun(0.3)
	await _wait(0.2)
	var fell: bool = not h.kit.has("flying") and not h.kit.has("perch") and h.form == 0 and not h.dashing
	await _wait(0.8)
	# climb again, then walk off: back on the ground with a Swoop ready
	h.ability_cd[1] = 0.0
	h.cmd_cast(1, wall_p)
	await _wait(0.8)
	var again: bool = h.kit.has("perch")
	# a human player can't walk off the wall, and a stun doesn't knock him off it either
	h.is_player = true
	h.is_human = true
	var was_dummy: bool = h.dummy
	h.dummy = false
	var p0: Vector3 = h.flat_pos()
	h.cmd_move(h.flat_pos() + (stand - wall_p).normalized() * 6.0)
	await _wait(0.4)
	h.apply_stun(0.2)
	await _wait(0.4)
	var stays: bool = h.kit.has("perch") and Kits.wall_dir_at(h, h.flat_pos()) != Vector3.ZERO
	# ...but he can walk along the wall
	var wd0: Vector3 = h.kit["perch"]["wall"] if h.kit.has("perch") else Vector3.ZERO
	var side_p: Vector3 = h.flat_pos()
	var best_moved := 0.0
	for sgn in [1.0, -1.0]:
		if not h.kit.has("perch"):
			break
		var start: Vector3 = h.flat_pos()
		h.cmd_move(start + Vector3(-wd0.z, 0, wd0.x) * 3.0 * sgn)
		await _wait(0.6)
		best_moved = maxf(best_moved, h.flat_pos().distance_to(start))
	h.dummy = was_dummy
	h.clear_path()
	var slides: bool = h.kit.has("perch") and best_moved > 0.5
	print("[passivetest] info: Iskra slid %.1f m along the wall" % best_moved)
	h.is_player = false
	h.is_human = false
	# Wall Drop (skill 3) onto an empty spot: back on the ground, Swoop ready
	h.ability_cd[2] = 0.0
	var cast_ok: bool = h.cmd_cast(2, h.flat_pos() + (stand - wall_p).normalized() * 6.0)
	await _wait(0.8)
	var dropped: bool = cast_ok and stays and slides and not h.kit.has("perch") and h.form == 0 and float(h.kit.get("swoop_t", -1.0)) > game.time
	var data_ok: bool = Protectors.LIST["iskra"]["role"] == "stalker" and "arcanist" in Protectors.roles_of("iskra") and int(Protectors.LIST["iskra"]["difficulty"]) == 5 and Items.build_for("iskra", "arcanist")[0] == "swiftstrike_greaves" and Guides.LIST.has("iskra") and Icons.has_icon("ab:Wall Flight")
	_check(wall_p != Vector3.ZERO and ground_ok and perched and wall_skills and fell and again and dropped and data_ok,
		"Iskra: ground %.1f m -> Wall Climb perches (range %.1f m, wall skills), a stun knocks him out of Wall Flight, he stays up when walking or stunned, Wall Drop takes him down + Swoop; Jungle + Mid, 5 stars (g%s p%s w%s f%s a%s d%s data%s)" % [ground_r, h.get_range() if h.kit.has("perch") else 0.0, ground_ok, perched, wall_skills, fell, again, dropped, data_ok])
	_remove([h])

## v1.5: every Protector has their own attack + 4 ability sounds, all different from each other.
func _hero_sound_checks() -> void:
	Global.sfx.wait_heroes()
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	var seen := {}
	var ok := true
	for pid in Protectors.LIST:
		Global.sfx.ensure_hero(pid)
		for nm in ["atk_" + pid, "ab_%s_0" % pid, "ab_%s_1" % pid, "ab_%s_2" % pid, "ab_%s_3" % pid]:
			if not Global.sfx.streams.has(nm):
				ok = false
				continue
			var key: int = hash(Global.sfx.streams[nm].data.slice(0, 4000))
			if seen.has(key):
				ok = false
			seen[key] = true
	var ms := Time.get_ticks_msec() - t0
	_check(ok and Sfx.VOICES_BY_HERO.size() == Protectors.LIST.size(), "every Protector has 5 sounds of their own, none shared (%d sounds, built in %d ms)" % [seen.size(), ms])
	# Lyra v1.5 early buff
	var ly: Dictionary = Protectors.LIST["lyra"]
	_check(float(ly["mods"]["ad"]) >= 11.0 and int(ly["abilities"][0]["dmg"][0]) >= 55, "Lyra early-game buff in place")

## v1.5: every gap between two nearby walls is wide enough to walk through (the path grid agrees).
func _wall_gap_checks() -> void:
	var walls: Array = MapData.all_walls()
	var blocked: Array = []
	var pairs := 0
	for i in walls.size():
		for j in range(i + 1, walls.size()):
			var a: Array = walls[i]
			var b: Array = walls[j]
			var gx: float = maxf(0.0, absf(a[0] - b[0]) - (a[2] + b[2]) * 0.5)
			var gz: float = maxf(0.0, absf(a[1] - b[1]) - (a[3] + b[3]) * 0.5)
			var g := sqrt(gx * gx + gz * gz)
			if g <= 0.0 or g > 9.0:
				continue
			pairs += 1
			# the closest points of the two rectangles, and the middle of the gap between them
			var pa := Vector3(clampf(b[0], a[0] - a[2] * 0.5, a[0] + a[2] * 0.5), 0, clampf(b[1], a[1] - a[3] * 0.5, a[1] + a[3] * 0.5))
			var pb := Vector3(clampf(pa.x, b[0] - b[2] * 0.5, b[0] + b[2] * 0.5), 0, clampf(pa.z, b[1] - b[3] * 0.5, b[1] + b[3] * 0.5))
			var mid := (pa + pb) * 0.5
			if game.nav.is_solid(mid):
				blocked.append("%s|%s (%.1f m)" % [str(a), str(b), g])
	_check(blocked.is_empty(), "walls: all %d close wall pairs leave a walkable gap %s" % [pairs, "" if blocked.is_empty() else str(blocked)])
