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
