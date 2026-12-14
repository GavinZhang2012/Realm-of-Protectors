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
	_check(V[2][0] < 0.85 and V[2][1] > V[0][1] * 1.5, "late game: Vanguard is a high-health, low-damage wall")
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
	print("[passivetest] done, %d failure(s)" % fails.size())
	get_tree().quit()
