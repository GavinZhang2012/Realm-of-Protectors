class_name Abilities
extends RefCounted
## Executes Protector abilities described as data in protectors.gd.

static func val(a: Dictionary, key: String, rank: int, def = 0.0):
	var v = a.get(key, def)
	if v is Array:
		return v[clampi(rank - 1, 0, v.size() - 1)]
	return v

static func resolve_stats(stats: Dictionary, rank: int) -> Dictionary:
	var out := {}
	for k in stats:
		var v = stats[k]
		out[k] = float(v[clampi(rank - 1, 0, v.size() - 1)]) if v is Array else float(v)
	return out

static func damage_of(h, a: Dictionary, rank: int) -> float:
	var d := float(val(a, "dmg", rank, 0.0))
	d += float(a.get("ad", 0.0)) * h.get_ad() + float(a.get("ap", 0.0)) * h.get_ap() + float(a.get("hpr", 0.0)) * h.max_hp
	return d * h.dmg_mult * h.game.team_mult(h.team) * h.ability_amp()

static func hit(h, a: Dictionary, rank: int, u, scale := 1.0) -> void:
	if u == null or not is_instance_valid(u) or u.dead or not is_instance_valid(h):
		return
	var dmg := damage_of(h, a, rank) * scale
	if a.has("missing_hp"):
		dmg += (u.max_hp - u.hp) * float(a["missing_hp"]) * scale
	if dmg > 0.0:
		if u.kind == "monster":
			dmg *= 1.0 + h.monster_bonus
		var dealt: float = u.take_damage(dmg, a.get("dtype", "magic"), h)
		if a.has("vamp"):
			h.heal(dealt * float(a["vamp"]))
	if u.dead:
		return
	h.on_ability_hit(u)
	if a.has("stun"):
		u.apply_stun(float(val(a, "stun", rank)))
	if a.has("root"):
		u.apply_root(float(val(a, "root", rank)))
	if a.has("knockup"):
		u.apply_knockup(float(val(a, "knockup", rank)))
	if a.has("silence"):
		u.apply_silence(float(val(a, "silence", rank)))
	if a.has("taunt") and u.kind in ["hero", "minion"]:
		u.apply_taunt(h, float(val(a, "taunt", rank)))
	if a.has("slow"):
		u.apply_slow(float(a["slow"]), float(a.get("slow_dur", 1.5)))

## Returns false when the cast is not possible (e.g. no target) so no mana/cooldown is spent.
static func cast(h, slot: int, aim: Vector3, tgt) -> bool:
	var a: Dictionary = h.abilities[slot]
	var rank: int = h.ability_ranks[slot]
	var g = h.game
	var origin: Vector3 = h.flat_pos()
	var to := aim - origin
	to.y = 0.0
	var dir: Vector3 = to.normalized() if to.length() > 0.1 else h.facing
	var rng := float(a.get("range", 0.0))
	var reach: float = minf(to.length(), rng) if rng > 0.0 else to.length()
	var point: Vector3 = origin + dir * reach
	var col: Color = h.pdata["accent"]
	var t: String = a["type"]
	var style: String = h.pdata["style"]
	match t:
		"projectile":
			var cb := func(u): hit(h, a, rank, u)
			g.fx.muzzle(origin + dir * 1.2 + Vector3(0, 1.3, 0), dir, col)
			Global.sound({"archer": "arrow", "gunner": "gun"}.get(style, "magic"), origin)
			g.spawn_skillshot(h, origin, dir, float(a["speed"]), rng, float(a["width"]), bool(a.get("pierce", false)), col, cb, bool(a.get("heroes_first", false)))
		"aoe_target":
			aoe(h, a, rank, point, col)
		"aoe_self":
			aoe(h, a, rank, origin, col)
			if style == "beast" or style == "fighter":
				Global.sound("roar", origin)
				for k in 3:
					g.schedule(k * 0.12, func(): g.fx.shockwave(origin, float(a["radius"]) * (0.6 + k * 0.25), col, 0.5))
			else:
				Global.sound("quake", origin)
				g.fx.cracks(origin, float(a["radius"]))
				g.fx.dust(origin, float(a["radius"]))
				_shake(g, origin, 0.45)
		"cone":
			var half := float(a["angle"]) * 0.5
			for u in g.enemies_in_radius(origin, rng, h.team):
				var v: Vector3 = u.flat_pos() - origin
				if v.length() < 1.0 or rad_to_deg(dir.angle_to(v.normalized())) <= half:
					hit(h, a, rank, u)
			g.fx.fan(origin, dir, rng, float(a["angle"]), col, 0.35)
			if style == "gunner":
				Global.sound("gun", origin, 2.0)
				g.fx.muzzle(origin + dir * 1.2 + Vector3(0, 1.3, 0), dir, Color(1, 0.75, 0.35))
				for k in 7:
					var sd: Vector3 = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-0.5, 0.5) * float(a["angle"])))
					g.fx.sparks(origin + sd * rng * randf_range(0.5, 0.95) + Vector3(0, 1.2, 0), Color(1, 0.8, 0.4), 4, 4.0, 0.25, 0.18, false)
			else:
				Global.sound("slash", origin)
				g.fx.swoosh(origin + Vector3(0, 1.2, 0), dir, rng * 0.9, col.lightened(0.3), float(a["angle"]) + 40.0, 0.25, 0.0, 0.6)
		"dash":
			var dest: Vector3 = g.nav.last_free_along(origin, origin + dir * float(a["dist"]))
			var hcb = null
			if a.has("dmg"):
				hcb = func(u): hit(h, a, rank, u)
			h.start_dash(dest, 30.0, 0.0, hcb, float(a.get("hit_radius", 1.8)), bool(a.get("stop_on_hero", false)), null)
			g.fx.trail(origin, dest, col)
			g.fx.afterimages(h, col, 6, 0.04)
			g.fx.dust(origin, 1.2, Color(0.55, 0.48, 0.38), 12)
			Global.sound("dash", origin)
		"blink":
			var dist := minf(to.length(), float(a["dist"]))
			var dest2: Vector3 = g.nav.blink_target(origin, origin + dir * maxf(dist, 2.0))
			g.fx.burst(origin + Vector3(0, 1, 0), col, 1.3)
			g.fx.pillar(origin, 0.9, col, 6.0, 0.4)
			Global.sound("blink", origin)
			h.teleport(dest2)
			g.fx.burst(dest2 + Vector3(0, 1, 0), col, 1.3)
			g.fx.pillar(dest2, 0.9, col, 6.0, 0.4)
			g.fx.sparks(dest2 + Vector3(0, 1, 0), col, 16, 5.0, 0.5, 0.2, false)
		"leap":
			var land: Vector3 = g.nav.nearest_free(point)
			var ecb := func():
				aoe(h, a, rank, h.flat_pos(), col)
				g.fx.cracks(h.flat_pos(), float(a["radius"]))
				g.fx.dust(h.flat_pos(), float(a["radius"]))
				Global.sound("quake", h.flat_pos())
				_shake(g, h.flat_pos(), 0.8)
			Global.sound("dash", origin)
			g.fx.dust(origin, 1.5, Color(0.55, 0.48, 0.38), 14)
			g.fx.afterimages(h, col, 6, 0.06)
			g.fx.telegraph(land, float(a["radius"]), col, land.distance_to(origin) / 26.0)
			h.start_dash(land, 26.0, float(a.get("arc", 4.0)), null, 0.0, false, ecb)
		"target", "target_dash":
			var victim = null
			var heroes_only := bool(a.get("heroes_only", false))
			if tgt != null and is_instance_valid(tgt) and tgt.is_valid_target_for(h.team) and (not heroes_only or tgt.kind == "hero") and h.edge_dist(tgt) <= rng:
				victim = tgt
			else:
				# v0.6: the player must aim close to the enemy (bots pass their target directly)
				victim = g.pick_enemy_near(aim, h.team, 1.6 if h.is_player else 4.0, heroes_only, h, rng)
			if victim == null:
				return false
			if t == "target":
				hit(h, a, rank, victim)
				g.fx.slash(victim.flat_pos(), col)
				g.fx.blast(victim.flat_pos(), 2.5, col, false)
				_shake(g, victim.flat_pos(), 0.5)
			else:
				var vp: Vector3 = victim.flat_pos()
				var away: Vector3 = (origin - vp)
				away.y = 0
				var stop: Vector3 = vp + away.normalized() * (victim.radius + h.radius * 0.5) if away.length() > 0.1 else vp
				var v2 = victim
				var ecb2 := func():
					if v2 == null or not is_instance_valid(v2) or not is_instance_valid(h):
						return
					hit(h, a, rank, v2)
					g.fx.slash(v2.flat_pos(), col)
					if is_instance_valid(v2) and not v2.dead:
						h.target = v2
				h.start_dash(g.nav.nearest_free(stop), 34.0, 1.0, null, 0.0, false, ecb2)
			g.fx.afterimages(h, col, 5, 0.04)
			Global.sound("dash", origin)
		"buff":
			pass
	# effects on self that any ability can carry
	if a.has("unstoppable"):
		# Unstoppable: immune to crowd control (and a little damage reduction) for a moment
		var ud := float(a["unstoppable"])
		h.cleanse(true)
		h.add_buff("Unstoppable", {"unstoppable": 1.0, "dr": 0.15}, ud)
		g.fx.aura(h, Color(1.0, 0.85, 0.4), ud)
		g.fx.ring(h.flat_pos(), 1.8, Color(1.0, 0.85, 0.4), 0.5)
	if a.get("cleanse", false):
		h.cleanse()
		g.fx.ring(h.flat_pos(), 1.4, Color(0.9, 1.0, 1.0), 0.4)
	if a.has("buff"):
		h.add_buff(a["name"], resolve_stats(a["buff"], rank), float(a.get("duration", 3.0)))
		# v0.9: some Vanguard buffs are shared with allied Protectors nearby
		if a.get("ally_buff", false):
			for al in g.heroes_near(origin, 10.0, h.team):
				if al != h:
					al.add_buff(a["name"], resolve_stats(a["buff"], rank), float(a.get("duration", 3.0)))
					g.fx.aura(al, col, float(a.get("duration", 3.0)))
		if t == "buff" and a.has("taunt"):
			for u in g.enemies_in_radius(origin, float(a.get("radius", 5.0)), h.team):
				if u.kind in ["hero", "minion"]:
					u.apply_taunt(h, float(val(a, "taunt", rank)))
			g.fx.shockwave(origin, float(a.get("radius", 5.0)), Color(1.0, 0.5, 0.3), 0.4)
		if t == "buff":
			g.fx.aura(h, col, float(a.get("duration", 3.0)))
			Global.sound("roar" if a["name"] == "Battle Cry" else "buff", origin)
	if a.has("shield"):
		var amt: float = float(val(a, "shield", rank)) + float(a.get("shield_ap", 0.0)) * h.get_ap() + float(a.get("shield_hp", 0.0)) * h.max_hp
		h.add_shield(amt, float(a.get("duration", 3.0)))
		g.fx.ring(h.flat_pos(), 1.5, col, 0.5)
		g.fx.bubble(h, col, float(a.get("duration", 3.0)))
		Global.sound("shield", origin)
	if a.has("empower") and t != "dash":
		Global.sound("buff", origin)
	if a.has("empower"):
		h.empower_dmg = float(val(a, "empower", rank)) + float(a.get("empower_ad", 0.0)) * h.get_ad()
		h.empower_t = 5.0
	if t == "buff" and not a.has("shield"):
		g.fx.ring(h.flat_pos(), 1.4, col, 0.5)
	return true

static func aoe(h, a: Dictionary, rank: int, pos: Vector3, col: Color) -> void:
	var g = h.game
	var r := float(a["radius"])
	var ticks := int(a.get("ticks", 0))
	var delay := float(a.get("delay", 0.0))
	if ticks > 0:
		var dur := float(a.get("dot_time", 2.0))
		g.fx.zone(pos, r, col, dur)
		if h.pdata["style"] == "archer":
			g.fx.rain(pos, r, col, dur)
			for k in 5:
				g.schedule(k * dur / 5.0, func(): Global.sound("arrow", pos, -2.0, 0.15))
		else:
			Global.sound("fire", pos)
			g.schedule(dur * 0.5, func(): Global.sound("fire", pos, -2.0))
		for i in ticks:
			var tick_fn := func():
				if not is_instance_valid(h):
					return
				for u in g.enemies_in_radius(pos, r, h.team):
					hit(h, a, rank, u, 1.0 / ticks)
			g.schedule(dur * (i + 0.5) / ticks, tick_fn)
	elif delay > 0.0:
		g.fx.telegraph(pos, r, col, delay)
		var rooting := a.has("root")
		if not rooting:
			g.fx.meteor(pos, col, delay, 0.5 + r * 0.12)
		else:
			Global.sound("cast", h.flat_pos())
		var fn := func():
			if not is_instance_valid(h):
				return
			for u in g.enemies_in_radius(pos, r, h.team):
				hit(h, a, rank, u)
			if rooting:
				g.fx.spikes(pos, r, col)
			else:
				g.fx.blast(pos, r, col)
				g.fx.pillar(pos, r * 0.35, col, 10.0, 0.45)
				g.fx.cracks(pos, r * 0.8)
				_shake(g, pos, 0.25 + r * 0.06)
		g.schedule(delay, fn)
	else:
		for u in g.enemies_in_radius(pos, r, h.team):
			hit(h, a, rank, u)
		g.fx.blast(pos, r, col)

## Shake the camera a little if the effect is near what the player is looking at.
static func _shake(g, pos: Vector3, amount: float) -> void:
	if g.camera_rig and g.camera_rig.focus.distance_to(pos) < 30.0:
		g.camera_rig.shake(amount, 0.3)