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
	dmg *= Kits.hit_mult(h, a, u)
	if dmg > 0.0:
		if u.kind == "monster":
			dmg *= 1.0 + h.monster_bonus
		var dealt: float = u.take_damage(dmg, a.get("dtype", "magic"), h)
		if a.has("vamp"):
			h.heal(dealt * float(a["vamp"]))
	if u.dead:
		return
	Themes.hit_fx(h, a, u)
	h.on_ability_hit(u)
	Kits.on_hit(h, a, rank, u)
	if u.dead:
		return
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
	var a: Dictionary = h.ability(slot)
	var rank: int = h.ability_ranks[slot]
	var g = h.game
	var origin: Vector3 = h.flat_pos()
	var to := aim - origin
	to.y = 0.0
	var dir: Vector3 = to.normalized() if to.length() > 0.1 else h.facing
	var rng := float(a.get("range", 0.0))
	var reach: float = minf(to.length(), rng) if rng > 0.0 else to.length()
	var point: Vector3 = origin + dir * reach
	var col: Color = h.fx_col()
	# v1.4: knockbacks and pulls remember the cast direction and the centre of the area
	if a.has("knockback") or a.has("pull"):
		a = a.duplicate()
		a["_dir"] = dir
		a["_center"] = origin if a["type"] == "aoe_self" else point
	var t: String = a["type"]
	var style: String = h.pdata["style"]
	h.anim_cast(t)
	if Global.sfx:
		Global.sfx.play_hero("ab_%s_%d" % [h.pid, slot], origin)   # v1.5: each Protector sounds different
	if slot == 3:
		ult_cast(h, a, origin, point, dir, col)
	match t:
		"projectile":
			var cb := func(u): hit(h, a, rank, u)
			g.fx.muzzle(origin + dir * 1.2 + Vector3(0, 1.3, 0), dir, col)
			Global.sound({"archer": "arrow", "gunner": "gun"}.get(style, "magic"), origin)
			g.spawn_skillshot(h, origin, dir, float(a["speed"]), rng, float(a["width"]), bool(a.get("pierce", false)), col, cb, bool(a.get("heroes_first", false)))
			if a.get("return", false):
				# v1.4 (Lirael): the projectile flies back to the caster
				var endp: Vector3 = origin + dir * rng
				g.schedule(rng / float(a["speed"]), func():
					if not is_instance_valid(h) or h.dead:
						return
					var back: Vector3 = h.flat_pos() - endp
					back.y = 0.0
					g.spawn_skillshot(h, endp, back.normalized(), float(a["speed"]), back.length(), float(a["width"]), true, col, cb))
		"aoe_target":
			aoe(h, a, rank, point, col)
		"aoe_self":
			aoe(h, a, rank, origin, col)
			if is_light(h):
				# v1.5 light heroes: a quick spinning cut, not a ground slam
				Global.sound("slash", origin, -2.0)
				for k in 2:
					g.fx.swoosh(origin + Vector3(0, 1.1, 0), dir.rotated(Vector3.UP, k * PI), float(a["radius"]) * 0.9, col, 520.0, 0.18, 6.0, 0.3)
			elif style == "beast" or style == "fighter":
				Global.sound("roar", origin)
				for k in 3:
					g.schedule(k * 0.12, func(): g.fx.shockwave(origin, float(a["radius"]) * (0.6 + k * 0.25), col, 0.5))
			else:
				Global.sound("quake", origin)
				g.fx.cracks(origin, float(a["radius"]))
				g.fx.dust(origin, float(a["radius"]))
				_shake(g, origin, 0.45)
		"cone":
			if a.has("windup"):
				# v1.5: heavy skills wind up first (you stand still and the area is shown)
				var wu := float(a["windup"])
				h.root_t = maxf(h.root_t, wu)
				h.play_pose("cast_up", wu)
				g.fx.fan(origin, dir, rng, float(a["angle"]), col.darkened(0.2), wu + 0.1)
				g.fx.rune(origin, 1.6, col, wu + 0.2, 4.0)
				Global.sound("buff", origin, -4.0)
				var wr: WeakRef = weakref(h)
				g.schedule(wu, func():
					var hh = wr.get_ref()
					if hh != null and not hh.dead and hh.can_act():
						hh.play_pose("slam", 0.45)
						_cone(hh, a, rank, hh.flat_pos(), dir, rng, col, style))
			else:
				_cone(h, a, rank, origin, dir, rng, col, style)
		"dash":
			if a.get("backward", false):
				dir = -dir   # v1.5: hop away from where you aim (Kestrel)
			var dest: Vector3 = g.nav.last_free_along(origin, origin + dir * float(a["dist"]))
			var hcb = null
			if a.has("dmg"):
				hcb = func(u): hit(h, a, rank, u)
			if a.get("carry", false):
				h.kit["carry"].clear()
				h.kit["carry_walled"] = dest.distance_to(origin) < float(a["dist"]) * 0.85
				g.fx.zone(origin, 2.5, col, 0.6)
			h.start_dash(dest, float(a.get("dash_speed", 30.0)), 0.0, hcb, float(a.get("hit_radius", 1.8)), bool(a.get("stop_on_hero", false)), null)
			g.fx.trail(origin, dest, col)
			if is_light(h):
				g.fx.afterimages(h, col, 3, 0.03)
			else:
				g.fx.afterimages(h, col, 6, 0.04)
				g.fx.dust(origin, 1.2, Color(0.55, 0.48, 0.38), 12)
			Global.sound("dash", origin)
		"blink":
			var dist := minf(to.length(), float(a["dist"]))
			var dest2: Vector3 = g.nav.blink_target(origin, origin + dir * maxf(dist, 2.0))
			g.fx.burst(origin + Vector3(0, 1, 0), col, 1.3)
			g.fx.pillar(origin, 0.9, col, 6.0, 0.4)
			Global.sound("blink", origin)
			if a.get("sigil", false):
				h.kit["sigil"] = origin
				g.fx.rune(origin, 1.6, col, float(a.get("recast_window", 4.0)), 2.0)
			h.teleport(dest2)
			g.fx.burst(dest2 + Vector3(0, 1, 0), col, 1.3)
			g.fx.pillar(dest2, 0.9, col, 6.0, 0.4)
			g.fx.sparks(dest2 + Vector3(0, 1, 0), col, 16, 5.0, 0.5, 0.2, false)
		"leap":
			var land: Vector3 = g.nav.nearest_free(point)
			var ecb := func():
				aoe(h, a, rank, h.flat_pos(), col)
				if slot == 3:
					ult_impact(h, h.flat_pos(), float(a["radius"]), col)
				if is_light(h):
					# v1.5 light heroes land like a feather: a ring and a swish, no quake
					g.fx.ring(h.flat_pos(), float(a["radius"]), col, 0.3)
					g.fx.swoosh(h.flat_pos() + Vector3(0, 0.9, 0), dir, float(a["radius"]), col, 360.0, 0.16, 0.0, 0.3)
					Global.sound("slash", h.flat_pos(), -2.0)
					_shake(g, h.flat_pos(), 0.12)
				else:
					g.fx.cracks(h.flat_pos(), float(a["radius"]))
					g.fx.dust(h.flat_pos(), float(a["radius"]))
					Global.sound("quake", h.flat_pos())
					_shake(g, h.flat_pos(), 0.8)
			var light := is_light(h)
			Global.sound("dash", origin)
			if not light:
				g.fx.dust(origin, 1.5, Color(0.55, 0.48, 0.38), 14)
			g.fx.afterimages(h, col, 3 if light else 6, 0.04 if light else 0.06)
			var lsp := float(a.get("leap_speed", 26.0))
			g.fx.telegraph(land, float(a["radius"]), col, land.distance_to(origin) / lsp)
			h.start_dash(land, lsp, float(a.get("arc", 4.0)) * (0.6 if light else 1.0), null, 0.0, false, ecb)
			if a.get("transform", false):
				Kits.start_transform(h, a, col)   # v1.5: Azhar takes off as a dragon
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
				if slot == 3:
					g.fx.sky_blade(victim.flat_pos(), col)
					g.schedule(0.14, func(): ult_impact(h, victim.flat_pos() if is_instance_valid(victim) else point, 3.0, col))
				g.fx.blast(victim.flat_pos(), 1.6 if is_light(h) else 2.5, col, false)
				_shake(g, victim.flat_pos(), 0.15 if is_light(h) else 0.5)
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
					if slot == 3:
						ult_impact(h, v2.flat_pos(), 2.5, col)
					if is_instance_valid(v2) and not v2.dead:
						h.target = v2
				h.start_dash(g.nav.nearest_free(stop), float(a.get("dash_speed", 34.0)), 1.0, null, 0.0, false, ecb2)
			g.fx.afterimages(h, col, 5, 0.04)
			Global.sound("dash", origin)
		"buff":
			pass
		_:
			# v1.4 types (stance, trap, rune_swap, cage, return_mark, flurry, transform)
			if not Kits.cast(h, a, rank, slot, origin, point, dir, aim, tgt, col):
				return false
	# v1.5: each Protector's own signature effects on top of the shared ones
	Themes.cast_fx(h, a, slot, origin, point, dir, col)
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
		var follow: bool = a.get("follow", false)
		if follow:
			# v1.4: the circle follows the caster (spinning spear, petal storm)
			g.fx.aura(h, col, dur)
			for k in ticks:
				g.schedule(dur * (k + 0.5) / ticks, func():
					if is_instance_valid(h) and not h.dead:
						g.fx.shockwave(h.flat_pos(), r, col, 0.3)
						g.fx.swoosh(h.flat_pos() + Vector3(0, 1.1, 0), h.facing.rotated(Vector3.UP, k * 2.1), r * 0.85, col.lightened(0.3), 300.0, 0.25, 0.0, 0.6))
		else:
			g.fx.zone(pos, r, col, dur)
		if follow:
			Global.sound("slash", pos)
		elif h.pdata["style"] == "archer":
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
				var c: Vector3 = h.flat_pos() if follow else pos
				for u in g.enemies_in_radius(c, r, h.team):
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

## v1.5: quick, agile Protectors (most junglers) get lighter, faster effects: no ground slams,
## quakes, dust clouds or freeze-frames (set with "light": true in Protectors).
static func is_light(h) -> bool:
	return h != null and is_instance_valid(h) and h.kind == "hero" and bool(h.pdata.get("light", false))

## Shake the camera a little if the effect is near what the player is looking at.
static func _shake(g, pos: Vector3, amount: float) -> void:
	if g.camera_rig and g.camera_rig.focus.distance_to(pos) < 30.0:
		g.camera_rig.shake(amount, 0.3)
# ================================================================== v1.2: signature ultimates
## The moment an ultimate is cast: a magic circle under the caster, a burst of light, the ultimate
## banner (player only) and the hero's own signature effect.
static func ult_cast(h, a: Dictionary, origin: Vector3, point: Vector3, dir: Vector3, col: Color) -> void:
	var g = h.game
	var fx = g.fx
	fx.rune(origin, 3.2, col, 1.0, 2.5)
	fx.light_flash(origin, col, 3.0, 8.0, 0.4)
	if h.is_player and g.hud != null and not h.in_recast(3):
		g.hud.ult_banner(str(a["name"]), h.display_name, col)
	match h.pid:
		"morwen":
			# a turning curse circle with a funnel of witchfire above it
			var r := float(a["radius"])
			var dur := float(a.get("dot_time", 3.0))
			fx.rune(point, r, col, dur + 0.3, 1.2)
			fx.vortex(point, r * 0.85, 7.0, col, dur)
			fx.light_flash(point, col, 4.0, r * 2.5, dur)
		"lyra":
			var r2 := float(a["radius"])
			fx.rune(point, r2, col, float(a.get("dot_time", 2.5)) + 0.3, -1.0)
			fx.energy_pillar(origin, 0.9, 9.0, col, 0.5, Vector2(0, -3.0))
		"solis":
			# a huge star circle marks where the Supernova will fall
			fx.rune(point, float(a["radius"]) * 1.1, col, float(a.get("delay", 1.0)) + 0.2, 4.0)
			fx.energy_pillar(origin, 0.8, 8.0, col, 0.6)
		"thorne":
			var r3 := float(a["radius"])
			fx.rays(origin + Vector3(0, 1.2, 0), col, r3 * 0.9, 12)
			fx.energy_pillar(origin, 1.4, 6.0, col, 0.55, Vector2(0.6, -1.4))
			fx.flare(origin + Vector3(0, 1.6, 0), col, 9.0, 0.4)
			_big_moment(h, origin, col, 0.45)
		"grit":
			var mz: Vector3 = origin + dir * 1.5 + Vector3(0, 1.3, 0)
			fx.flare(mz, col, 8.0, 0.35)
			fx.rays(mz, col, 3.5, 8, 0.3)
			fx.light_flash(origin, col, 6.0, 12.0, 0.3)
			_big_moment(h, origin, col, 0.35)
		"vex":
			fx.afterimages(h, col, 8, 0.03)
			# a hunting mark flashes under the prey before Vex strikes
			fx.rune(point, 2.4, col, 0.7, -5.0)
			fx.flare(point + Vector3(0, 1.4, 0), col, 5.0, 0.3)
			fx.flare(origin + Vector3(0, 1.4, 0), col, 4.0, 0.25)
		"brakka", "kaida":
			pass
		# v1.4 advanced Protectors
		"rhogar":
			fx.rays(origin + Vector3(0, 1.4, 0), col, 6.0, 10)
			fx.energy_pillar(origin, 1.0, 7.0, col, 0.5)
			_big_moment(h, origin, col, 0.35)
		"corsa":
			# a wall of water rises behind her
			fx.energy_pillar(origin - dir * 1.5, 2.6, 6.0, Color(0.45, 0.8, 1.0), 0.9, Vector2(0.8, -0.6))
			fx.shockwave(origin, 5.0, Color(0.5, 0.85, 1.0), 0.6)
			fx.dust(origin, 3.0, Color(0.7, 0.9, 1.0), 30)
			_big_moment(h, origin, col, 0.45)
		"ysolde", "faen":
			fx.afterimages(h, col, 6, 0.03)
			fx.rays(origin + Vector3(0, 1.2, 0), col, 5.0, 10)
			fx.flare(origin + Vector3(0, 1.4, 0), col, 6.0, 0.3)
		"veyl":
			fx.rune(point, float(a.get("radius", 8.0)) * 1.15, col, 1.2, 3.0)
			fx.light_flash(point, col, 5.0, 16.0, 0.6)
			_big_moment(h, point, col, 0.35)
		"lirael":
			fx.vortex(origin, 3.0, 6.0, col, 1.0)
			fx.rays(origin + Vector3(0, 1.2, 0), col, 6.0, 12)
		"kestrel":
			var mz2: Vector3 = origin + dir * 1.5 + Vector3(0, 1.4, 0)
			fx.flare(mz2, col, 7.0, 0.35)
			fx.rays(mz2, col, 4.0, 10, 0.3)
			fx.beam(origin + Vector3(0, 1.4, 0), origin + dir * float(a.get("range", 30.0)) + Vector3(0, 1.4, 0), col)
			_big_moment(h, origin, col, 0.3)
		"selka", "ryn":
			fx.afterimages(h, col, 8, 0.03)
			fx.rune(point, 2.4, col, 0.7, -5.0)
			fx.flare(origin + Vector3(0, 1.4, 0), col, 4.0, 0.25)
		"kaelen":
			fx.vortex(origin, 2.5, 5.0, col, 2.4)
			fx.rays(origin + Vector3(0, 1.2, 0), col, 6.0, 10)
			_big_moment(h, origin, col, 0.35)
		"azhar":
			fx.flare(origin + Vector3(0, 2.0, 0), col, 10.0, 0.5)
			_big_moment(h, origin, col, 0.5)
		"tamsin":
			var mz3: Vector3 = origin + dir * 1.5 + Vector3(0, 1.3, 0)
			fx.flare(mz3, col, 9.0, 0.4)
			fx.rays(mz3, col, 4.0, 10, 0.3)
			fx.dust(origin, 2.5, Color(0.6, 0.55, 0.5), 20)
			_big_moment(h, origin, col, 0.5)

## The moment an ultimate lands: flare, rays of light, burnt ground, real light, a hit-stop for the
## player and a screen flash when it is on screen.
static func ult_impact(h, pos: Vector3, r: float, col: Color) -> void:
	if not is_instance_valid(h):
		return
	var fx = h.game.fx
	fx.flare(pos + Vector3(0, 1.2, 0), col, r * 3.0 + 4.0, 0.45)
	fx.rays(pos + Vector3(0, 0.8, 0), col, r * 1.2 + 2.0, 12, 0.5)
	if not is_light(h):
		fx.energy_pillar(pos, r * 0.35 + 0.6, 9.0, col, 0.55)
		fx.scorch(pos, r * 0.9, 3.0)
	fx.rune(pos, r * 1.05, col, 0.9 if not is_light(h) else 0.5, -3.0)
	if h.pid in ["kaida", "vex", "ysolde", "selka", "ryn", "faen", "rhogar"]:
		fx.x_slash(pos, col, 2.6)
	_big_moment(h, pos, col, 0.55)

static func _big_moment(h, pos: Vector3, col: Color, shake: float) -> void:
	var g = h.game
	var light := is_light(h)   # v1.5: light heroes get a quick flick, not a freeze-frame
	g.fx.light_flash(pos, col, 6.0, 14.0, 0.25 if light else 0.45)
	_shake(g, pos, shake * (0.35 if light else 1.0))
	if g.fx.near_view(pos):
		if g.hud != null:
			g.hud.flash(col.lerp(Color.WHITE, 0.5), (0.1 if light else 0.22) if h.is_player else 0.08, 0.18 if light else 0.3)
		if h.is_player and not light:
			g.fx.hit_stop(0.06)

## Cone hit + its shared effects (split out in v1.5 so heavy cones can wind up first).
static func _cone(h, a: Dictionary, rank: int, origin: Vector3, dir: Vector3, rng: float, col: Color, style: String) -> void:
	var g = h.game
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
	Themes.cone_fx(h, a, origin, dir, rng, col)
