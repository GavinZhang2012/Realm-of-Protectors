class_name Kits
extends RefCounted
## v1.4: mechanics for the advanced Protectors. Covers recasts, stances, knockbacks and wall stuns,
## pulls, carries, marks and resets, traps, the cage, sigils, the flurry and the dragon form.
## Hero code calls in here through small hooks so hero.gd stays readable.

# ================================================================== setup
static func init(h) -> void:
	h.kit = {"traps": [], "carry": []}
	h.form = 0
	_apply_stance(h)

# ================================================================== casting (new ability types)
## Runs the v1.4 ability types. Returns false when the cast is not possible (no cost is paid).
static func cast(h, a: Dictionary, rank: int, slot: int, origin: Vector3, point: Vector3, dir: Vector3, aim: Vector3, tgt, col: Color) -> bool:
	var g = h.game
	match str(a["type"]):
		"stance":
			swap_stance(h)
		"ammo":
			load_ammo(h, a, rank, col)
		"trap":
			_place_trap(h, a, rank, g.nav.nearest_free(point), col)
		"rune_swap":
			var traps: Array = h.kit["traps"]
			g.fx.burst(origin + Vector3(0, 1, 0), col, 1.2)
			if traps.size() > 0:
				var tr: Dictionary = traps[traps.size() - 1]
				h.teleport(g.nav.nearest_free(tr["pos"]))
				_detonate(h, tr)
				traps.erase(tr)
			else:
				var to = aim - origin
				to.y = 0.0
				var dest: Vector3 = g.nav.blink_target(origin, origin + dir * clampf(to.length(), 2.0, float(a.get("dist", 6.0))))
				h.teleport(dest)
			g.fx.pillar(h.flat_pos(), 1.0, col, 6.0, 0.4)
			g.fx.rune(h.flat_pos(), 2.2, col, 0.6, 4.0)
			Global.sound("blink", origin)
		"cage":
			var r = float(a["radius"])
			var inside: Array = []
			for e in g.enemies_in_radius(point, r, h.team):
				if e.kind == "hero":
					inside.append(e)
				Abilities.hit(h, a, rank, e, 0.5)
			var dur = float(a.get("duration", 5.0))
			h.kit["cage"] = {"pos": point, "r": r, "t": g.time + dur, "a": a, "rank": rank, "inside": inside, "hit_t": {}}
			g.fx.rune(point, r, col, dur, 0.4)
			g.fx.rune(point, r * 0.6, col.lightened(0.3), dur, -0.8)
			g.fx.zone(point, r, col, dur)
			for k in 8:
				var ang = TAU * k / 8.0
				g.fx.energy_pillar(point + Vector3(cos(ang), 0, sin(ang)) * r, 0.35, 5.0, col, dur, Vector2(0, -1.0))
			Global.sound("cast", point)
		"return_mark":
			if not h.kit.has("sigil"):
				return false
			var sp: Vector3 = h.kit["sigil"]
			h.kit.erase("sigil")
			g.fx.burst(origin + Vector3(0, 1, 0), col, 1.2)
			h.teleport(g.nav.nearest_free(sp))
			g.fx.pillar(sp, 0.9, col, 6.0, 0.4)
			g.fx.sparks(sp + Vector3(0, 1, 0), col, 16, 5.0, 0.5, 0.2, false)
			Global.sound("blink", sp)
		"flurry":
			var victim = null
			var rng = float(a.get("range", 8.0))
			if tgt != null and is_instance_valid(tgt) and tgt.is_valid_target_for(h.team) and tgt.kind == "hero" and h.edge_dist(tgt) <= rng:
				victim = tgt
			else:
				victim = g.pick_enemy_near(aim, h.team, 1.6 if h.is_human else 4.0, true, h, rng)
			if victim == null:
				return false
			_flurry(h, a, rank, victim, col)
		"bird_dive", "climb", "wall_flight", "wall_drop":
			return _iskra_cast(h, a, rank, origin, point, dir, aim, col)
		"transform":
			Abilities.aoe(h, a, rank, origin, col)
			start_transform(h, a, col)
			g.fx.energy_pillar(origin, 1.6, 9.0, col, 0.7)
			g.fx.rays(origin + Vector3(0, 1.4, 0), col, 7.0, 14)
			Global.sound("roar", origin)
	return true

# ------------------------------------------------------------------ stances (Ysolde, Faen)
static func swap_stance(h) -> void:
	for s in 4:
		if h.recast_left[s] > 0:
			h.end_recast(s)
	h.form = 1 - h.form
	_apply_stance(h)
	var g = h.game
	var col: Color = h.fx_col()
	var names: Array = h.pdata.get("stances", ["", ""])
	g.fx.ring(h.flat_pos(), 1.8, col, 0.4)
	g.fx.sparks(h.flat_pos() + Vector3(0, 1.2, 0), col, 14, 5.0, 0.4, 0.2, false)
	Global.sound("buff", h.flat_pos())
	if h.is_player and g.hud != null:
		g.hud.announce(str(names[h.form]), col.lightened(0.3), 0.8)
	match h.pid:
		"ysolde":
			h.add_shield(40.0 + 12.0 * h.level + 0.04 * h.max_hp, 2.0)
			h.empower_dmg = h.get_ad() * 0.6
			h.empower_t = 4.0
			g.fx.bubble(h, col, 2.0)
		"faen":
			h.empower_dmg = h.get_ad() * 0.5
			h.empower_t = 4.0
			h.add_buff("Twin Craft", {"as": 0.3}, 3.0)

static func _apply_stance(h) -> void:
	var sb: Array = h.pdata.get("stance_buff", [])
	if sb.is_empty():
		return
	h.add_buff("Stance", sb[h.form], 1.0e6)
	if h.pid == "faen":
		h.ranged = h.form == 0
	if h.pid == "iskra":
		h.ranged = h.form == 1   # v1.5: long-range bolts only from the wall

# ================================================================== hits
## Extra damage multiplier on an ability hit (Kestrel: Far Sight).
static func hit_mult(h, a: Dictionary, u) -> float:
	if h.pid == "kestrel" and a.has("range") and h.dist_to(u) >= float(a["range"]) * 0.65:
		h.game.fx.flare(u.flat_pos() + Vector3(0, 1.3, 0), Color(1.0, 0.9, 0.4), 3.0, 0.3)
		h.refund_cd_for(a, 0.3, true)
		return 1.35
	return 1.0

## Called by Abilities.hit after damage and crowd control, while `u` is still alive.
static func on_hit(h, a: Dictionary, rank: int, u) -> void:
	var g = h.game
	# Selka: Eclipse Rush on a marked enemy resets itself; every other ability marks
	if a.get("reset_marked", false):
		if u.has_meta("moon_t") and g.time < float(u.get_meta("moon_t")):
			u.remove_meta("moon_t")
			h.refund_cd_for(a, 1.0)
			g.fx.flare(u.flat_pos() + Vector3(0, 1.6, 0), Color(0.75, 0.85, 1.0), 4.5, 0.35)
			g.fx.ring(h.flat_pos(), 1.6, Color(0.75, 0.85, 1.0), 0.4)
			if h.is_player and g.hud != null:
				g.hud.announce("Eclipse Rush ready!", Color(0.75, 0.85, 1.0), 0.6)
	elif h.pid == "selka" and not u.structure:
		u.set_meta("moon_t", g.time + 5.0)
		g.fx.rune(u.flat_pos(), 1.1, Color(0.75, 0.85, 1.0), 0.6, 3.0)
	if a.has("hero_cd") and u.kind == "hero":
		h.refund_cd_for(a, float(a["hero_cd"]), true)
	if a.has("any_cd") and not u.structure:
		h.refund_cd_for(a, float(a["any_cd"]), true)   # v1.5: Ryn refunds on minions and monsters too
	# displacement
	if a.has("knockback"):
		var from: Vector3 = h.flat_pos()
		var kdir: Vector3 = u.flat_pos() - from
		match str(a.get("kb_mode", "caster")):
			"dir":
				kdir = a.get("_dir", kdir)
			"center":
				kdir = u.flat_pos() - a.get("_center", from)
		knockback(h, u, kdir, float(a["knockback"]), float(a.get("wall_stun", 0.0)))
	if a.get("pull", false):
		pull(h, u, a.get("_center", h.flat_pos()))
	if a.get("carry", false) and h.dashing and u.kind in ["hero", "minion"] and not u.is_cc_immune() and not u.dead:
		if not h.kit["carry"].has(u):
			h.kit["carry"].append(u)
	# passives that care about ability hits
	match h.pid:
		"veyl":
			_rune_mark(h, u)
		"lirael":
			if u.kind == "hero" and g.time >= float(h.kit.get("bloom_t", 0.0)):
				h.kit["bloom_t"] = g.time + 0.4
				h.heal(h.max_hp * 0.02 + h.get_ap() * 0.08)
				h.ability_cd[1] = maxf(0.0, h.ability_cd[1] - 1.0)
				g.fx.sparks(h.flat_pos() + Vector3(0, 1.4, 0), Color(1.0, 0.6, 0.75), 8, 3.0, 0.5, 0.2, true)
		"ryn":
			_rift(h, u)
		"azhar":
			pass   # v1.5: Fury from ammo is added in _use_ammo

## Push `u` along `dir` by `dist` metres. Thrown into a wall: stunned for `wall_stun` seconds.
static func knockback(h, u, dir: Vector3, dist: float, wall_stun: float) -> void:
	if u == null or not is_instance_valid(u) or u.dead or u.structure or u.kind == "monster" or u.is_cc_immune():
		return
	if u.kind == "hero" and u.pid == "rhogar":
		return   # v1.5: the giant cannot be moved
	var g = h.game
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = h.facing
	dir = dir.normalized()
	var p: Vector3 = u.flat_pos()
	var want = p + dir * dist
	var dest: Vector3 = g.nav.last_free_along(p, want)
	var walled = wall_stun > 0.0 and dest.distance_to(p) < dist * 0.75
	var uu = u
	var land = func():
		if walled and is_instance_valid(uu) and not uu.dead:
			uu.apply_stun(wall_stun)
			g.fx.impact(uu.flat_pos() + Vector3(0, 1.2, 0), Color(1.0, 0.9, 0.6), 1.6)
			g.fx.cracks(uu.flat_pos(), 2.0)
			g.fx.dust(uu.flat_pos(), 2.0)
			Global.sound("quake", uu.flat_pos(), -2.0)
			if g.camera_rig and g.camera_rig.focus.distance_to(uu.flat_pos()) < 30.0:
				g.camera_rig.shake(0.35, 0.25)
	if u.kind == "hero":
		u.cancel_recall()
		u.start_dash(dest, 24.0, 0.8, null, 0.0, false, land)
	else:
		u.teleport(dest)
		land.call()
	g.fx.trail(p, dest, Color(0.9, 0.95, 1.0))

static func pull(h, u, center: Vector3) -> void:
	if u == null or not is_instance_valid(u) or u.dead or u.structure or u.kind == "monster" or u.is_cc_immune():
		return
	if u.kind == "hero" and u.pid == "rhogar":
		return
	var g = h.game
	var p: Vector3 = u.flat_pos()
	var to = center - p
	to.y = 0.0
	if to.length() < 0.6:
		return
	var dest: Vector3 = g.nav.last_free_along(p, center - to.normalized() * 0.6)
	if u.kind == "hero":
		u.cancel_recall()
		u.start_dash(dest, 22.0, 0.3, null, 0.0, false, null)
	else:
		u.teleport(dest)
	g.fx.trail(p, dest, h.fx_col())

# ------------------------------------------------------------------ marks and stacks
static func _rune_mark(h, u) -> void:
	if u.structure:
		return
	var g = h.game
	var n = 0
	if u.has_meta("rune_t") and g.time < float(u.get_meta("rune_t")):
		n = int(u.get_meta("rune_n"))
	n += 1
	if n >= 3:
		u.remove_meta("rune_t")
		u.set_meta("rune_n", 0)
		u.take_damage(50.0 + 14.0 * h.level + 0.4 * h.get_ap(), "magic", h)
		if not u.dead:
			u.apply_root(0.75)
		g.fx.rune(u.flat_pos(), 1.8, Color(0.4, 0.95, 1.0), 0.8, 6.0)
		g.fx.energy_pillar(u.flat_pos(), 0.6, 5.0, Color(0.4, 0.95, 1.0), 0.4)
		Global.sound("zap", u.flat_pos(), -2.0)
	else:
		u.set_meta("rune_t", g.time + 5.0)
		u.set_meta("rune_n", n)
		g.fx.ring(u.flat_pos(), 0.9 + n * 0.2, Color(0.4, 0.95, 1.0), 0.35)

static func _rift(h, u) -> void:
	if u.kind != "hero" or u.dead:
		return
	var g = h.game
	var n = 0
	if u.has_meta("rift_t") and g.time < float(u.get_meta("rift_t")):
		n = int(u.get_meta("rift_n"))
	n += 1
	if n >= 3:
		u.remove_meta("rift_t")
		u.set_meta("rift_n", 0)
		u.take_damage(u.max_hp * 0.06, "phys", h)
		g.fx.x_slash(u.flat_pos(), Color(0.62, 0.35, 1.0), 2.0)
		Global.sound("hit_heavy", u.flat_pos(), -2.0)
	else:
		u.set_meta("rift_t", g.time + 4.0)
		u.set_meta("rift_n", n)

# ================================================================== basic attacks
static func attack_bonus(h, t) -> float:
	var g = h.game
	var extra = 0.0
	extra += _use_ammo(h, t)
	match h.pid:
		"corsa":
			if h.kit.get("wave", false):
				h.kit["wave"] = false
				extra += 22.0 + 5.0 * h.level + 0.25 * h.get_ad()   # v1.5.2: was 30 + 6/lvl + 30% AD
				var dmg: float = extra * h.dmg_mult
				for e in g.enemies_in_radius(t.flat_pos(), 3.0, h.team):
					if e != t:
						e.take_damage(dmg, "phys", h)
					if not e.dead:
						e.apply_slow(0.3, 1.5)
				g.fx.shockwave(t.flat_pos(), 3.0, Color(0.5, 0.85, 1.0), 0.4)
				g.fx.sparks(t.flat_pos() + Vector3(0, 0.6, 0), Color(0.6, 0.9, 1.0), 14, 5.0, 0.5, 0.2, true)
		"kaelen":
			h.p_count += 1
			if h.p_count >= 4 or h.kit.get("vault", false):
				h.p_count = 0
				h.kit["vault"] = false
				extra += 20.0 + 5.0 * h.level + 0.35 * h.get_ad()
				if t.kind in ["hero", "minion"]:
					t.apply_knockup(0.4)
				g.fx.sky_blade(t.flat_pos(), Color(0.95, 0.4, 0.3))
		"azhar":
			if h.p_count < 5:
				h.p_count += 1
			else:
				h.p_count = 0
				var fire: float = 50.0 + 10.0 * h.level + 0.6 * h.get_ad()
				extra += fire
				for e in g.enemies_in_radius(t.flat_pos(), 3.5, h.team):
					if e != t:
						e.take_damage(fire * h.dmg_mult, "phys", h)
				g.fx.blast(t.flat_pos(), 3.5, Color(1.0, 0.5, 0.15), false)
				g.fx.flare(t.flat_pos() + Vector3(0, 1.2, 0), Color(1.0, 0.6, 0.2), 4.0, 0.3)
		"tamsin":
			if g.time < float(h.kit.get("loaded", -1.0)):
				h.kit["loaded"] = -1.0
				extra += 30.0 + 5.0 * h.level + 0.5 * h.get_ad()
				h.add_buff("Loaded Round", {}, 0.01)
				g.fx.impact(t.flat_pos() + Vector3(0, 1.3, 0), Color(1.0, 0.6, 0.25), 1.6)
				Global.sound("gun", t.flat_pos(), 0.0, 0.05)
		"iskra":
			# v1.5 Swoop: the first attack after leaving a wall
			if g.time < float(h.kit.get("swoop_t", -1.0)):
				h.kit["swoop_t"] = -1.0
				extra += 40.0 + 8.0 * h.level + 0.5 * h.get_ad()
				if not t.structure:
					t.apply_slow(0.3, 1.5)
				g.fx.swoosh(t.flat_pos() + Vector3(0, 1.0, 0), h.facing, 2.2, Color(1.0, 0.75, 0.35), 300.0, 0.16, 0.0, 0.3)
				g.fx.impact(t.flat_pos() + Vector3(0, 1.3, 0), Color(1.0, 0.8, 0.4), 1.5)
		"selka":
			# v1.5: the attack pops the bonus once, but the mark stays for Eclipse Rush to use,
			# so marks from Moon Veil and Lunar Step (where you are already attacking) still refresh it
			if t.has_meta("moon_t") and g.time < float(t.get_meta("moon_t")) and float(t.get_meta("moon_popped", -1.0)) != float(t.get_meta("moon_t")):
				t.set_meta("moon_popped", float(t.get_meta("moon_t")))
				t.take_damage(40.0 + 12.0 * h.level + 0.5 * h.get_ap(), "magic", h)
				h.mana = minf(h.max_mana, h.mana + h.max_mana * 0.04)
				g.fx.burst(t.flat_pos() + Vector3(0, 1.2, 0), Color(0.75, 0.85, 1.0), 1.3)
	return extra

static func on_attack(h, t, dealt: float) -> void:
	var g = h.game
	if t == null or not is_instance_valid(t):
		return
	var sp: float = h.b("splash")
	if sp > 0.0:
		for e in g.enemies_in_radius(t.flat_pos(), 3.0, h.team):
			if e != t:
				e.take_damage(dealt * sp, "phys", h, false)
		g.fx.blast(t.flat_pos(), 2.2, Color(1.0, 0.5, 0.15), false)
	match h.pid:
		"ryn":
			_rift(h, t)
		"tamsin":
			h.ability_cd[0] = maxf(0.0, h.ability_cd[0] - 0.6)

## After any ability is cast.
static func on_cast(h, slot: int) -> void:
	var g = h.game
	match h.pid:
		"corsa":
			h.kit["wave"] = true
		"tamsin":
			h.kit["loaded"] = g.time + 4.0
			h.add_buff("Loaded Round", {"range": 4.0}, 4.0)
		"kaelen":
			if slot == 0:
				h.kit["vault"] = true
		"iskra":
			# v1.5: the ultimate (and Wall Drop, via its dash) puts him back on the ground
			if slot == 3 and h.kit.has("perch"):
				_end_perch(h)

# ================================================================== per-frame upkeep
static func tick(h, delta: float) -> void:
	if h.kit.is_empty():
		return
	var g = h.game
	# recast windows run out: the cooldown starts
	for s in 4:
		if h.recast_left[s] > 0:
			h.recast_t[s] -= delta
			if h.recast_t[s] <= 0.0:
				h.end_recast(s)
	if h.pid == "iskra":
		_perch_tick(h, delta)
	if h.dead:
		h.kit["carry"].clear()
		return
	# the stance buff is lost on death: put it back
	if h.pdata.has("stance_buff") and not h.has_buff("Stance"):
		_apply_stance(h)
	# faster cooldowns (Lirael: Petal Storm, Veyl: inside the Grand Board)
	var rate: float = h.b("cd_rate")
	if h.kit.has("cage"):
		var cg: Dictionary = h.kit["cage"]
		if h.flat_pos().distance_to(cg["pos"]) <= cg["r"]:
			rate += 1.0
		_cage_tick(h, cg)
	if rate > 0.0:
		for s in 3:
			h.ability_cd[s] = maxf(0.0, h.ability_cd[s] - delta * rate)
	# carried enemies ride the wave
	var carry: Array = h.kit["carry"]
	if carry.size() > 0:
		if h.dashing:
			var i = 0
			for u in carry:
				if is_instance_valid(u) and not u.dead:
					var side = h.facing.cross(Vector3.UP) * (float(i % 3) - 1.0) * 1.2
					u.position.x = h.position.x + h.facing.x * 2.0 + side.x
					u.position.z = h.position.z + h.facing.z * 2.0 + side.z
					u.stun_t = maxf(u.stun_t, 0.15)
				i += 1
		else:
			var a: Dictionary = h.ability(3)
			var st = float(a.get("end_stun", 1.0))
			if h.kit.get("carry_walled", false):
				st += float(a.get("wall_stun", 0.0))
			for u in carry:
				if is_instance_valid(u) and not u.dead:
					var fp: Vector3 = g.nav.nearest_free(u.flat_pos())
					u.position.x = fp.x
					u.position.z = fp.z
					u.apply_stun(st)
			g.fx.shockwave(h.flat_pos(), 4.0, Color(0.6, 0.9, 1.0), 0.5)
			g.fx.sparks(h.flat_pos() + Vector3(0, 0.5, 0), Color(0.7, 0.95, 1.0), 26, 8.0, 0.6, 0.25, true)
			Global.sound("quake", h.flat_pos())
			carry.clear()
	# traps
	var traps: Array = h.kit["traps"]
	for i in range(traps.size() - 1, -1, -1):
		var tr: Dictionary = traps[i]
		if g.time >= tr["end"]:
			_detonate(h, tr)
			traps.remove_at(i)
		elif g.time >= tr["arm"] and g.enemies_in_radius(tr["pos"], float(tr["a"]["radius"]) * 0.8, h.team).size() > 0:
			_detonate(h, tr)
			traps.remove_at(i)
	# dragon form ends
	if h.kit.has("transform_t") and g.time >= float(h.kit["transform_t"]):
		h.kit.erase("transform_t")
		h._base_scale = h.kit["base_scale"]

static func _place_trap(h, a: Dictionary, rank: int, pos: Vector3, col: Color) -> void:
	var g = h.game
	var traps: Array = h.kit["traps"]
	if traps.size() >= 3:
		var old: Dictionary = traps[0]
		traps.remove_at(0)
		_detonate(h, old)
	var life = float(a.get("trap_time", 6.0))
	var node = g.fx.rune(pos, float(a["radius"]) * 0.75, col, life, 0.8)
	traps.append({"pos": pos, "end": g.time + life, "arm": g.time + float(a.get("arm", 0.4)), "a": a, "rank": rank, "node": node})
	g.fx.flare(pos + Vector3(0, 0.6, 0), col, 2.5, 0.25)
	Global.sound("cast", pos, -3.0)

static func _detonate(h, tr: Dictionary) -> void:
	var g = h.game
	var a: Dictionary = tr["a"]
	var pos: Vector3 = tr["pos"]
	var col: Color = h.fx_col()
	for e in g.enemies_in_radius(pos, float(a["radius"]), h.team):
		Abilities.hit(h, a, int(tr["rank"]), e)
	if tr["node"] != null and is_instance_valid(tr["node"]):
		tr["node"].queue_free()
	g.fx.blast(pos, float(a["radius"]), col)
	g.fx.energy_pillar(pos, 0.7, 5.0, col, 0.35)

static func _cage_tick(h, cg: Dictionary) -> void:
	var g = h.game
	var a: Dictionary = cg["a"]
	var pos: Vector3 = cg["pos"]
	var r: float = cg["r"]
	if g.time >= cg["t"]:
		h.kit.erase("cage")
		for e in g.enemies_in_radius(pos, r, h.team):
			Abilities.hit(h, a, int(cg["rank"]), e, 0.5)
		g.fx.blast(pos, r, h.fx_col())
		g.fx.shockwave(pos, r, h.fx_col(), 0.5)
		Global.sound("quake", pos)
		return
	for e in cg["inside"]:
		if not is_instance_valid(e) or e.dead or e.dashing:
			continue
		var d: float = e.flat_pos().distance_to(pos)
		if d > r - 0.7:
			var last = float(cg["hit_t"].get(e, -10.0))
			var back: Vector3 = (pos - e.flat_pos()).normalized()
			var dest: Vector3 = g.nav.nearest_free(e.flat_pos() + back * 2.5)
			e.start_dash(dest, 20.0, 0.5, null, 0.0, false, null)
			if g.time - last > 1.0:
				cg["hit_t"][e] = g.time
				e.apply_stun(float(a.get("cage_stun", 0.6)))
				g.fx.impact(e.flat_pos() + Vector3(0, 1.2, 0), h.fx_col(), 1.4)
				Global.sound("zap", e.flat_pos(), -2.0)

static func _flurry(h, a: Dictionary, rank: int, victim, col: Color) -> void:
	var g = h.game
	var n = int(a.get("hits", 5))
	var iv = float(a.get("interval", 0.22))
	h.untargetable = true
	h.invulnerable = true
	h.kit["flurry_t"] = g.time + n * iv + 0.2
	g.fx.burst(h.flat_pos() + Vector3(0, 1, 0), col, 1.4)
	for k in n:
		var kk = k
		g.schedule(k * iv + 0.05, func():
			if not is_instance_valid(h) or h.dead or not is_instance_valid(victim) or victim.dead:
				return
			var ang = TAU * float(kk) / float(n) + g.rng.randf() * 0.5
			var off = Vector3(cos(ang), 0, sin(ang)) * 2.0
			h.teleport(g.nav.nearest_free(victim.flat_pos() + off))
			h.face(victim.flat_pos() - h.flat_pos())
			h.play_pose("swing2", 0.2)
			Abilities.hit(h, a, rank, victim, 1.0 / n)
			if a.get("aerial", false):
				# v1.5 Iskra: each strike swoops down from the air with a trail of feathers
				h.kit["lift"] = 2.6
				g.fx.swoosh(victim.flat_pos() + Vector3(0, 1.6, 0), (victim.flat_pos() - h.flat_pos()).normalized(), 2.6, col, 260.0, 0.2, 35.0, 0.5)
				g.fx.sparks(h.flat_pos() + Vector3(0, 2.6, 0), col.lightened(0.3), 8, 5.0, 0.4, 0.15, false)
			g.fx.slash(victim.flat_pos(), col)
			g.fx.afterimages(h, col, 2, 0.03)
			Global.sound("slash", victim.flat_pos(), -2.0))
	g.schedule(n * iv + 0.15, func():
		if not is_instance_valid(h):
			return
		h.untargetable = false
		h.invulnerable = false
		h.kit.erase("flurry_t")
		if is_instance_valid(victim) and not victim.dead:
			g.fx.x_slash(victim.flat_pos(), col, 3.0)
			if a.get("aerial", false):
				h.kit["lift"] = 0.0
				g.fx.sky_blade(victim.flat_pos(), col)
				g.fx.shockwave(victim.flat_pos(), 4.0, col, 0.5)
				g.fx.dust(victim.flat_pos(), 3.0)
			Abilities.ult_impact(h, victim.flat_pos(), 2.5, col)
			h.target = victim)

# ================================================================== bots
## Should a bot use this v1.4 ability on target `t` (distance `d`) right now?
static func bot_ok(h, a: Dictionary, t, d: float) -> bool:
	match str(a["type"]):
		"stance":
			match h.pid:
				"ysolde":
					return (h.form == 0 and h.hp_ratio() < 0.5) or (h.form == 1 and h.hp_ratio() > 0.65 and d > 5.0)
				"faen":
					return (h.form == 0 and (d < 4.0 or (t.hp_ratio() < 0.3 and d < 7.0) or h.hp_ratio() < 0.35 and d < 4.0)) or (h.form == 1 and d > 7.0 and t.hp_ratio() > 0.3)
		"trap":
			return d <= float(a["range"])
		"cage":
			return t.kind == "hero" and d <= float(a["range"]) + 2.0
		"flurry":
			return t.kind == "hero" and h.edge_dist(t) <= float(a["range"])
		"bird_dive":
			return d <= float(a["range"]) + float(a["radius"]) * 0.5
		"climb":
			return t.kind == "hero" and d < 11.0 and h.hp_ratio() > 0.35 and find_wall(h, h.flat_pos(), t.flat_pos(), float(a["range"])) != Vector3.INF
		"wall_flight":
			return false
		"wall_drop":
			return d <= float(a["range"])
		"transform":
			return d <= h.get_range() + 3.0
		"ammo":
			return d <= h.get_range() + 1.0
		"return_mark":
			return h.hp_ratio() < 0.5
		"rune_swap":
			return h.kit["traps"].size() > 0 and t.flat_pos().distance_to(h.kit["traps"][h.kit["traps"].size() - 1]["pos"]) < 4.0 and h.hp_ratio() > 0.5
	return false

# ------------------------------------------------------------------ v1.5: transforms and ammo
## Grow bigger for the buff's duration (Azhar's dragon form). Ends in `tick`.
static func start_transform(h, a: Dictionary, col: Color) -> void:
	var g = h.game
	var dur := float(a.get("duration", 8.0))
	if not h.kit.has("base_scale"):
		h.kit["base_scale"] = h._base_scale if h._base_scale != Vector3.ZERO else h.model.scale
	h._base_scale = h.kit["base_scale"] * 1.3
	h.kit["transform_t"] = g.time + dur
	g.fx.aura(h, col, dur)

## Load special shots into the next basic attacks. Different ammo types stack: one attack
## uses one shot of every loaded type, so Azhar can fire a burning, slowing, piercing shot.
static func load_ammo(h, a: Dictionary, rank: int, col: Color) -> void:
	var g = h.game
	if not h.kit.has("ammo"):
		h.kit["ammo"] = {}
	h.kit["ammo"][a["name"]] = {"a": a, "rank": rank, "left": int(a.get("shots", 3)),
		"until": g.time + float(a.get("window", 6.0)), "col": col}
	_ammo_label(h, a["name"])
	var p: Vector3 = h.flat_pos()
	g.fx.ring(p, 1.4, col, 0.4)
	g.fx.sparks(p + Vector3(0, 1.3, 0), col, 14, 4.0, 0.4, 0.2, true)
	g.fx.flare(p + Vector3(0, 1.4, 0), col, 3.0, 0.3)
	Global.sound("buff", p, -2.0)
	# the next attack can come right away
	h.attack_cd = minf(h.attack_cd, 0.1)

static func _ammo_label(h, aname: String) -> void:
	var am: Dictionary = h.kit["ammo"][aname]
	var old: String = str(am.get("label", ""))
	if old != "":
		h.add_buff(old, {}, 0.01)
	if int(am["left"]) > 0:
		am["label"] = "%s x%d" % [aname, int(am["left"])]
		h.add_buff(am["label"], {}, maxf(0.05, float(am["until"]) - h.game.time))

static func _use_ammo(h, t) -> float:
	if not h.kit.has("ammo") or h.kit["ammo"].is_empty():
		return 0.0
	var g = h.game
	var extra := 0.0
	for aname in h.kit["ammo"].keys():
		var am: Dictionary = h.kit["ammo"][aname]
		if g.time > float(am["until"]) or int(am["left"]) <= 0:
			h.kit["ammo"].erase(aname)
			continue
		am["left"] = int(am["left"]) - 1
		_ammo_label(h, aname)
		var a: Dictionary = am["a"]
		var spec: Dictionary = a.get("ammo", {})
		if h.pid == "azhar":
			h.p_count = mini(5, h.p_count + 1)   # Dragon Fury: a loaded attack gives 2 Fury
		var col: Color = am["col"]
		var bonus: float = float(Abilities.val(spec, "dmg", int(am["rank"]))) + float(spec.get("ad", 0.0)) * h.get_ad()
		extra += bonus
		var tp: Vector3 = t.flat_pos()
		if spec.has("slow") and not t.structure:
			t.apply_slow(float(spec["slow"]), float(spec.get("slow_dur", 1.5)))
			g.fx.rune(tp, 1.2, col, 0.6, 2.0)
		if spec.has("splash"):
			var r := float(spec["splash"])
			for e in g.enemies_in_radius(tp, r, h.team):
				if e != t:
					e.take_damage(bonus * 0.6 * h.dmg_mult, "phys", h)
			g.fx.blast(tp, r, col, false)
			g.fx.embers(tp + Vector3(0, 1.0, 0), col, 10, r)
		if spec.has("pierce"):
			var d: Vector3 = tp - h.flat_pos()
			d.y = 0.0
			d = d.normalized() if d.length() > 0.1 else Vector3.FORWARD
			var ln := float(spec["pierce"])
			for e in g.enemies_in_radius(tp + d * ln * 0.5, ln * 0.5 + 1.0, h.team):
				if e == t:
					continue
				var v: Vector3 = e.flat_pos() - tp
				if v.dot(d) > 0.0 and (v - d * v.dot(d)).length() < 1.4:
					e.take_damage(bonus * 0.8 * h.dmg_mult, "phys", h)
			g.fx.beam(tp + Vector3(0, 1.2, 0), tp + d * ln + Vector3(0, 1.2, 0), col)
		g.fx.impact(tp + Vector3(0, 1.2, 0), col, 1.3)
		if int(am["left"]) <= 0:
			h.kit["ammo"].erase(aname)
	return extra

# ------------------------------------------------------------------ v1.5: Iskra (Wallwing) - ground form and wall form
const PERCH_TIME := 8.0

## The free spot next to a wall: first looks along the line from `from` toward `aim` (up to `rng` m),
## then around `aim`. Returns Vector3.INF when there is no wall.
static func find_wall(h, from: Vector3, aim: Vector3, rng: float) -> Vector3:
	var g = h.game
	var to := aim - from
	to.y = 0.0
	var dir: Vector3 = to.normalized() if to.length() > 0.1 else h.facing
	var last := from
	var d := 0.5
	while d <= rng + 1.0:
		var p: Vector3 = from + dir * d
		if g.nav.is_solid(p):
			return last if last.distance_to(from) > 0.6 or d < 1.6 else last
		last = p
		d += 0.5
	# nothing on the line: look for a wall around the aim point
	var c: Vector3 = from + dir * minf(to.length(), rng)
	for r in [1.0, 2.0, 3.0]:
		for k in 12:
			var od := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
			var p2: Vector3 = c + od * r
			if g.nav.is_solid(p2) and not g.nav.is_solid(p2 - od * 1.2):
				var spot: Vector3 = p2 - od * 1.2
				if spot.distance_to(from) <= rng + 1.0:
					return spot
	return Vector3.INF

static func _iskra_cast(h, a: Dictionary, rank: int, origin: Vector3, point: Vector3, dir: Vector3, aim: Vector3, col: Color) -> bool:
	var g = h.game
	match str(a["type"]):
		"bird_dive":
			# a spirit hawk folds its wings and smashes into the ground
			var from: Vector3 = origin + Vector3(0, 6.0, 0) - dir * 2.0
			g.fx.swoosh(point + Vector3(0, 2.5, 0), dir, 2.0, col, 200.0, 0.25, 70.0, 0.5)
			g.fx.sparks(from, col.lightened(0.3), 10, 4.0, 0.3, 0.2, false)
			g.fx.ring(point, float(a["radius"]), col.darkened(0.2), float(a.get("delay", 0.25)) + 0.05)
			Abilities.aoe(h, a, rank, point, col)
			g.schedule(float(a.get("delay", 0.25)), func():
				g.fx.sky_blade(point, col, 0.1)
				g.fx.shockwave(point, float(a["radius"]), col, 0.4)
				g.fx.dust(point, float(a["radius"]) * 0.8)
				g.fx.sparks(point + Vector3(0, 0.6, 0), col.lightened(0.3), 14, 6.0, 0.4, 0.2, false))
		"climb":
			var spot := find_wall(h, origin, aim, float(a["range"]))
			if spot == Vector3.INF:
				if h.is_player and g.hud != null:
					g.hud.announce("No wall there - aim at rocks, a jungle wall or the map edge", Color(1, 0.8, 0.5), 1.2)
				return false
			h.kit["perch_on_land"] = true
			h.start_dash(spot, 28.0, 2.6, null, 0.0, false, null)
			g.fx.dust(origin, 1.2)
			Global.sound("dash", origin)
		"wall_flight":
			var spot2 := find_wall(h, origin, aim, float(a["range"]))
			if spot2 == Vector3.INF or spot2.distance_to(origin) < 3.0:
				if h.is_player and g.hud != null:
					g.hud.announce("No other wall there", Color(1, 0.8, 0.5), 1.0)
				return false
			h.kit["perch_on_land"] = true
			h.kit["flying"] = true
			h.kit["fly_atk_t"] = 0.15
			h.start_dash(spot2, float(a.get("speed", 11.0)), 0.0, null, 0.0, false, null)
			g.fx.sparks(origin + Vector3(0, 2.4, 0), col, 12, 4.0, 0.4, 0.2, false)
			Global.sound("dash", origin)
		"wall_drop":
			# drop onto an enemy near where you aim, or onto the spot itself
			var rng := float(a["range"])
			var victim = g.pick_enemy_near(aim, h.team, 1.6 if h.is_human else 4.0, false, h, rng)
			var dest: Vector3
			if victim != null:
				var away: Vector3 = origin - victim.flat_pos()
				away.y = 0.0
				dest = victim.flat_pos() + (away.normalized() * (victim.radius + 0.6) if away.length() > 0.1 else Vector3.ZERO)
			else:
				dest = point
			dest = g.nav.nearest_free(dest)
			if h.kit.has("perch"):
				_end_perch(h)
			var wr: WeakRef = weakref(h)
			h.start_dash(dest, 30.0, 2.4, null, 0.0, false, func():
				var hh = wr.get_ref()
				if hh == null or hh.dead:
					return
				var lp: Vector3 = hh.flat_pos()
				for e in g.enemies_in_radius(lp, float(a["radius"]), hh.team):
					Abilities.hit(hh, a, rank, e)
				g.fx.shockwave(lp, float(a["radius"]), col, 0.4)
				g.fx.dust(lp, 2.0)
				g.fx.sky_blade(lp, col, 0.08)
				Global.sound("hit_heavy", lp))
			g.fx.sparks(origin + Vector3(0, 2.6, 0), col, 12, 4.0, 0.4, 0.2, false)
			Global.sound("dash", origin)
	return true

## Clings to the wall next to him (wall form). `dir` points at the wall.
static func try_perch(h, dir: Vector3) -> void:
	var g = h.game
	if h.dead or h.stun_t > 0.0 or h.knock_t > 0.0:
		return
	var p: Vector3 = h.flat_pos()
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = h.facing
	dir = dir.normalized()
	var wall := Vector3.ZERO
	var wdist := 1.0
	for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 1.57, -1.57, 2.2, -2.2, PI]:
		var pd: Vector3 = dir.rotated(Vector3.UP, ang)
		for dist in [0.5, 1.0, 1.6, 2.3]:
			if g.nav.is_solid(p + pd * dist):
				wall = pd
				wdist = dist
				break
		if wall != Vector3.ZERO:
			break
	if wall == Vector3.ZERO:
		return
	h.kit["perch"] = {"wall": wall, "pos": p, "idle": 0.0, "dist": wdist}
	h.add_buff("Perched", {"as": 0.15}, 1.0e6)
	h.form = 1
	_apply_stance(h)
	h.clear_path()
	h.face(-wall)
	var col: Color = h.fx_col()
	g.fx.dust(p + wall * 1.3, 1.0, Color(0.55, 0.5, 0.45), 10)
	g.fx.sparks(p + wall * 1.0 + Vector3(0, 2.2, 0), col, 12, 4.0, 0.4, 0.2, false)
	g.fx.ring(p, 1.3, col, 0.4)
	Global.sound("blink", p, -4.0)
	if h.is_player and g.hud != null:
		g.hud.announce("On the Wall", col.lightened(0.3), 0.7)
	# Wall Flight is ready almost at once
	h.ability_cd[1] = minf(h.ability_cd[1], 0.3)

## Back to the ground form; the next attack within 3 s Swoops.
static func _end_perch(h) -> void:
	var g = h.game
	h.kit.erase("perch")
	h.add_buff("Perched", {}, 0.01)
	h.form = 0
	_apply_stance(h)
	if h.recast_left.size() > 0:
		for s in 4:
			if h.recast_left[s] > 0:
				h.end_recast(s)
	if not h.dead:
		h.kit["swoop_t"] = g.time + 3.0
		g.fx.sparks(h.flat_pos() + Vector3(0, 2.0, 0), h.fx_col(), 10, 4.0, 0.4, 0.2, false)

## Wall upkeep: leaving the wall, shooting while flying between walls, falling when hit by crowd control,
## and lifting the model up the wall (the health bar goes up with it).
static func _perch_tick(h, delta: float) -> void:
	var g = h.game
	var cc: bool = h.stun_t > 0.0 or h.knock_t > 0.0 or h.root_t > 0.0 or h.silence_t > 0.0 or h.taunt_t > 0.0
	if h.kit.has("flying"):
		if not h.dashing:
			h.kit.erase("flying")
		elif cc or h.dead:
			# hit out of the sky: fall to the ground, stunned for a moment
			h.kit.erase("flying")
			h.kit.erase("perch_on_land")
			h.end_dash()
			if h.kit.has("perch"):
				_end_perch(h)
			if not h.dead:
				h.apply_stun(0.6)
				g.fx.dust(h.flat_pos(), 1.6)
				g.fx.shockwave(h.flat_pos(), 1.5, Color(0.7, 0.65, 0.6), 0.3)
				Global.sound("hit_heavy", h.flat_pos())
				if h.is_player and g.hud != null:
					g.hud.announce("Knocked out of the sky!", Color(1, 0.5, 0.4), 1.0)
		else:
			# shoot the nearest enemy on the way
			h.kit["fly_atk_t"] = float(h.kit["fly_atk_t"]) - delta
			if float(h.kit["fly_atk_t"]) <= 0.0:
				var t = h.target
				if t == null or not is_instance_valid(t) or t.dead or t.untargetable or h.edge_dist(t) > h.get_range():
					t = g.auto_target(h, h.get_range(), h.flat_pos())
				if t != null:
					h.perform_attack(t)
					h.kit["fly_atk_t"] = 1.0 / h.get_as()
				else:
					h.kit["fly_atk_t"] = 0.1
	if h.kit.has("perch") and not h.kit.has("flying"):
		# He stays on the wall: only Wall Drop (3), the ultimate (4), death or being moved away
		# (a recall home, a knockback) take him down. Bots also drop when they walk somewhere,
		# or after 4 s with nothing in reach, so they never get stuck up there.
		var pc: Dictionary = h.kit["perch"]
		var bot: bool = h.controller != null or not h.is_human
		if bot:
			pc["idle"] = 0.0 if g.nearest_enemy(h.flat_pos(), h.team, h.get_range() + 1.0, false) != null else float(pc.get("idle", 0.0)) + delta
		# walking along the wall: a step that leaves the wall is undone (the player slides along it and turns);
		# a big jump (recall home, a knockback) takes him off the wall
		var last: Vector3 = pc.get("pos", h.flat_pos())
		var jump: float = h.flat_pos().distance_to(last)
		var moved: bool = jump > 2.5
		if not moved and not bot and jump > 0.001 and not h.dashing:
			var wd := wall_dir_at(h, h.flat_pos())
			if wd == Vector3.ZERO:
				h.position.x = last.x
				h.position.z = last.z
				h.clear_path()
				if h.is_player and g.hud != null and g.time - float(pc.get("hint_t", -10.0)) > 2.0:
					pc["hint_t"] = g.time
					g.hud.announce("End of the wall - press 3 (Wall Drop) or 4 to get down", Color(1.0, 0.8, 0.45), 1.2)
			else:
				pc["pos"] = h.flat_pos()
				pc["wall"] = wd
				pc["dist"] = _last_wall_d
		if h.dead or moved or (h.dashing and not h.kit.has("perch_on_land")) or (bot and (h.has_path() or float(pc["idle"]) > 4.0)):
			_end_perch(h)
	var up: bool = h.kit.has("perch") or h.kit.has("flurry_t")
	var lift: float = move_toward(float(h.kit.get("lift", 0.0)), (3.4 if h.kit.has("perch") else 2.6) if up else 0.0, delta * (9.0 if up else 6.0))
	h.kit["lift"] = lift
	h.bar_height = 4.7 + lift

static var _last_wall_d := 1.0

## Direction to a wall right next to `p` (within ~1.6 m: he hugs the wall face), or ZERO when there is none.
static func wall_dir_at(h, p: Vector3) -> Vector3:
	var g = h.game
	var best := Vector3.ZERO
	var bd := 99.0
	for k in 12:
		var d := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
		for dist in [0.5, 0.9, 1.3, 1.6]:
			if g.nav.is_solid(p + d * dist):
				if dist < bd:
					bd = dist
					best = d
				break
	_last_wall_d = bd
	return best
