class_name Themes
extends RefCounted
## v1.5: every Protector's own signature effects, drawn on top of the shared ability effects,
## so each one feels different to play. Keyed by ability name (stance and recast versions too).
##   Kaida  - burning blade: fire arcs, embers, scorched ground
##   Brakka - living mountain: boulders, amber cracks, a golden shield
##   Rhogar - molten giant: slow heavy charges that split the ground, rocks thrown into the air
##   Corsa  - the tide: water walls, splashes, a wave she rides across the map
##   Ysolde - Swift Stance pink petals and light cuts, Iron Stance steel-blue heavy blades

## Called once when an ability is cast (after the shared effects).
static func cast_fx(h, a: Dictionary, slot: int, origin: Vector3, point: Vector3, dir: Vector3, col: Color) -> void:
	var g = h.game
	var fx = g.fx
	var up := Vector3(0, 1.2, 0)
	match str(a["name"]):
		# ------------------------------------------------------------ Kaida
		"Battle Cry":
			fx.rays(origin + Vector3(0, 1.6, 0), col, 6.0, 12)
			fx.energy_pillar(origin, 1.0, 6.0, col, 0.6, Vector2(0.4, -2.0))
			fx.embers(origin + up, col, 24, 2.0)
			for k in 2:
				g.schedule(k * 0.15, func(): fx.shockwave(origin, 5.0 + k * 1.5, col, 0.5))
		"Lunge":
			_flame_trail(g, origin, _dash_end(g, origin, dir, a), col)
		# ------------------------------------------------------------ Brakka
		"Shield Bash":
			fx.fissure(origin, _dash_end(g, origin, dir, a), col)
			fx.flare(origin + up, Color(1.0, 0.85, 0.4), 4.0, 0.3)
		"Granite Skin":
			fx.boulders(origin, 2.0, col, 6)
			fx.rune(origin, 2.4, col, float(a.get("duration", 4.0)), 1.0)
		"Quake":
			fx.boulders(origin, float(a.get("radius", 3.0)), col, 10)
			fx.shockwave(origin, float(a.get("radius", 3.0)), col, 0.6)
		"Mountain Fall":
			var land: Vector3 = g.nav.nearest_free(point)
			g.schedule(land.distance_to(origin) / 26.0, func():
				fx.boulders(land, float(a.get("radius", 3.0)), col, 14)
				fx.shockwave(land, float(a.get("radius", 3.0)) * 1.3, col, 0.7))
		# ------------------------------------------------------------ Rhogar
		"Overrun":
			# the giant lumbers forward: the ground breaks under every step
			var end: Vector3 = _dash_end(g, origin, dir, a)
			var dur: float = end.distance_to(origin) / float(a.get("dash_speed", 30.0))
			var steps := int(dur / 0.14) + 1
			var wr: WeakRef = weakref(h)
			for k in steps:
				g.schedule(k * 0.14, func():
					var hh = wr.get_ref()
					if hh != null and not hh.dead:
						var p: Vector3 = hh.flat_pos()
						fx.cracks(p, 2.2)
						fx.dust(p, 2.0, Color(0.5, 0.42, 0.34), 10)
						if k % 2 == 0:
							fx.boulders(p, 1.8, col, 3)
						Abilities._shake(g, p, 0.18))
			Global.sound("quake", origin, -3.0)
		"War Banner":
			fx.energy_pillar(origin, 0.35, 7.0, col, float(a.get("duration", 4.0)), Vector2(0.0, -1.0))
			fx.flare(origin + Vector3(0, 6.5, 0), Color(1.0, 0.8, 0.35), 5.0, 0.5)
			fx.rune(origin, 5.0, col, float(a.get("duration", 4.0)), 0.6)
			fx.rays(origin + Vector3(0, 2.0, 0), Color(1.0, 0.8, 0.35), 6.0, 10)
			fx.cracks(origin, 2.5)
			Abilities._shake(g, origin, 0.25)
		"Conqueror's Charge":
			fx.fissure(origin, point, col)
			fx.afterimages(h, col, 6, 0.06)
		# ------------------------------------------------------------ Corsa
		"Anchor Guard":
			fx.splash(origin, 2.5, col)
			fx.vortex(origin, 1.8, 3.2, col, float(a.get("duration", 2.5)))
		"Riptide Leap":
			fx.splash(origin, 2.0, col)
			fx.energy_pillar(origin, 1.0, 5.0, col, 0.5, Vector2(0.2, -2.5))
			var land2: Vector3 = g.nav.nearest_free(point)
			g.schedule(land2.distance_to(origin) / 26.0, func():
				fx.splash(land2, float(a.get("radius", 3.0)) * 1.2, col)
				fx.energy_pillar(land2, 1.6, 4.0, col, 0.5, Vector2(0.3, -2.5)))
		"Breaker Charge":
			var end2: Vector3 = _dash_end(g, origin, dir, a)
			fx.wave_ride(h, col, end2.distance_to(origin) / float(a.get("dash_speed", 30.0)))
			fx.splash(origin, 2.0, col)
		"Tidal Voyage":
			var end3: Vector3 = _dash_end(g, origin, dir, a)
			var dur3: float = end3.distance_to(origin) / float(a.get("dash_speed", 30.0))
			fx.wave_ride(h, col, dur3)
			fx.splash(origin, 4.0, col)
			fx.vortex(origin, 3.0, 5.0, col, 0.8)
			g.schedule(dur3, func():
				fx.splash(end3, 6.0, col)
				fx.energy_pillar(end3, 3.0, 6.0, col, 0.7, Vector2(0.3, -2.5))
				fx.light_flash(end3, col, 5.0, 14.0, 0.4)
				Abilities._shake(g, end3, 0.5))
		# ------------------------------------------------------------ Ysolde
		"Switch Stance":
			# a full blade spin in the new stance's colour
			var c2: Color = h.fx_col()
			for k in 2:
				fx.swoosh(origin + up, dir.rotated(Vector3.UP, k * PI), 2.6, c2, 200.0, 0.3, 15.0 if k == 0 else -15.0, 0.55)
			fx.rune(origin, 2.4, c2, 0.6, 6.0)
			if h.form == 0:
				fx.petals(origin + up, c2, 26, 2.5)
			else:
				fx.sparks(origin + up, Color(0.85, 0.93, 1.0), 20, 6.0, 0.5, 0.22, false)
				fx.flare(origin + up, Color(1.0, 0.85, 0.45), 5.0, 0.3)
		"Gale Slash":
			var end4: Vector3 = _dash_end(g, origin, dir, a)
			for k in 4:
				fx.petals(origin.lerp(end4, k / 3.0) + up, col, 8, 1.0)
			g.schedule(end4.distance_to(origin) / 30.0, func():
				fx.swoosh(end4 + up, dir, 2.4, col.lightened(0.3), 220.0, 0.22, 30.0, 0.5)
				fx.x_slash(end4, col, 1.8))
		"Rising Cut":
			for k in 3:
				fx.swoosh(origin + up * 0.6, dir.rotated(Vector3.UP, k * TAU / 3.0), float(a.get("radius", 3.0)) * 0.9, col.lightened(0.25), 160.0, 0.3, 75.0, 0.5)
			fx.petals(origin + up, col, 30, float(a.get("radius", 3.0)))
		"Iron Whirl":
			for k in 2:
				g.schedule(k * 0.12, func():
					fx.swoosh(origin + up, dir.rotated(Vector3.UP, k * PI), float(a.get("radius", 3.0)), col, 300.0, 0.3, 0.0, 0.75))
			fx.cracks(origin, float(a.get("radius", 3.0)))
			fx.sparks(origin + up, Color(0.85, 0.93, 1.0), 24, 7.0, 0.5, 0.22, false)
		"Earthsplitter":
			var land3: Vector3 = g.nav.nearest_free(point)
			g.schedule(land3.distance_to(origin) / 26.0, func():
				for k in 6:
					var ang := TAU * k / 6.0
					fx.sky_blade(land3 + Vector3(cos(ang), 0, sin(ang)) * float(a.get("radius", 3.0)) * 0.65, col, 0.1 + k * 0.03)
				fx.boulders(land3, float(a.get("radius", 3.0)), Color(0.5, 0.8, 1.0), 10)
				fx.rays(land3 + up, Color(1.0, 0.85, 0.45), 7.0, 12))
		# ------------------------------------------------------------ Lirael (pink petals, a blooming flower)
		"Petal Fan":
			fx.petals(origin + up, col, 10, 1.0)
		"Dance Step":
			var e5: Vector3 = _dash_end(g, origin, dir, a)
			fx.streaks(origin, e5, col, 4)
			for k in 3:
				fx.petals(origin.lerp(e5, k / 2.0) + up, col, 8, 0.9)
		"Moonlit Bloom":
			var p5: Vector3 = g.nav.nearest_free(point)
			fx.flower(p5, float(a.get("radius", 3.5)), col, float(a.get("delay", 0.8)) + 0.6)
			g.schedule(float(a.get("delay", 0.8)), func():
				fx.petals(p5 + up, col, 30, float(a.get("radius", 3.5)))
				fx.flare(p5 + up, Color(1.0, 0.9, 0.6), 5.0, 0.35))
		"Petal Storm":
			fx.flower(origin, float(a.get("radius", 6.0)), col, float(a.get("duration", 5.0)), h)
			fx.petals(origin + up, col, 40, 4.0)
			fx.rays(origin + up, Color(1.0, 0.9, 0.6), 6.0, 10)
		# ------------------------------------------------------------ Kestrel (gold light, scope glint)
		"Needle Ray":
			_glint(fx, origin + up + dir * 0.9, col)
			fx.beam(origin + up, origin + up + dir * float(a.get("range", 24.0)), col)
		"Recoil Hop":
			_glint(fx, origin + up, col)
			fx.streaks(origin, _dash_end(g, origin, dir, a), col, 4)
			fx.rune(origin, 1.6, col, 0.5, 6.0)
		"Gravity Well":
			var p6: Vector3 = g.nav.nearest_free(point)
			fx.vortex(p6, float(a.get("radius", 4.0)) * 0.8, 3.0, col, float(a.get("delay", 0.6)) + 0.5)
			fx.rune(p6, float(a.get("radius", 4.0)), col, float(a.get("delay", 0.6)) + 0.4, -4.0)
		"Starpiercer":
			_glint(fx, origin + up + dir * 1.0, col)
			var end6: Vector3 = origin + up + dir * float(a.get("range", 38.0))
			fx.beam(origin + up, end6, col)
			fx.beam(origin + up + Vector3(0, 0.15, 0), end6, Color(1.0, 1.0, 0.9))
			fx.rays(origin + up, col, 5.0, 10)
			fx.light_flash(origin, col, 4.0, 12.0, 0.3)
		# ------------------------------------------------------------ Kaelen (light jade wind)
		"Spear Vault":
			fx.streaks(origin, g.nav.nearest_free(point), col, 5)
			fx.swoosh(origin + up, dir, 2.2, col, 160.0, 0.22, 70.0, 0.35)
		"Wind Step", "Skyward Thrust":
			var e7: Vector3 = _dash_end(g, origin, dir, a)
			fx.streaks(origin, e7, col, 7 if str(a["name"]) == "Skyward Thrust" else 5)
			fx.swoosh(e7 + up, dir, 2.0, col, 140.0, 0.2, -20.0, 0.3)
			if str(a["name"]) == "Skyward Thrust":
				fx.rays(e7 + up, col, 5.0, 8)
		"Whirlwind Spear":
			var wr2: WeakRef = weakref(h)
			# v1.5: quick thin cuts every 0.2 s (lighter than slow heavy rings)
			for k in int(float(a.get("dot_time", 1.6)) / 0.2):
				g.schedule(k * 0.2, func():
					var hh = wr2.get_ref()
					if hh != null and not hh.dead:
						fx.swoosh(hh.flat_pos() + up, Vector3(1, 0, 0).rotated(Vector3.UP, k * 2.3), float(a.get("radius", 5.0)) * (0.7 + 0.2 * (k % 2)), col.lightened(0.25), 220.0, 0.12, 10.0, 0.18))
		# ------------------------------------------------------------ Ryn (violet rifts)
		"Phase Cut", "Rift Step":
			var e8: Vector3 = _dash_end(g, origin, dir, a)
			fx.streaks(origin, e8, col, 4)
			for p8 in [origin, e8]:
				fx.flare(p8 + up, col, 3.0, 0.3)
				fx.swoosh(p8 + up, dir, 1.4, col.lightened(0.3), 60.0, 0.18, 90.0, 0.25)
		# ------------------------------------------------------------ Selka (silver moon)
		"Moon Disc":
			fx.swoosh(origin + up, dir, 1.6, col.lightened(0.3), 200.0, 0.2, 0.0, 0.4)
		"Lunar Step", "Eclipse Rush":
			var e9: Vector3 = _dash_end(g, origin, dir, a)
			fx.streaks(origin, e9, col, 5)
			fx.swoosh(e9 + up, dir, 2.4, col.lightened(0.3), 220.0, 0.24, 20.0, 0.4)
			fx.rune(e9, 1.4, col, 0.5, 5.0)
		"Moon Veil":
			fx.rune(origin, float(a.get("radius", 4.0)), col, 0.6, 3.0)
			fx.sparks(origin + up, col.lightened(0.3), 16, 4.0, 0.5, 0.18, true)
		# ------------------------------------------------------------ Azhar (fire ammo, dragon dive)
		"Fire Rounds":
			fx.embers(origin + up, col, 14, 1.0)
		"Ash Rounds":
			fx.dust(origin, 1.5, Color(0.45, 0.42, 0.42), 16)
			fx.sparks(origin + up, Color(0.75, 0.7, 0.7), 10, 3.0, 0.6, 0.2, true)
		"Lance Rounds":
			fx.flare(origin + up, Color(1.0, 0.85, 0.4), 4.0, 0.3)
			fx.beam(origin + up, origin + up + dir * 3.0, Color(1.0, 0.85, 0.4))
		"Dragon Ascent":
			var land9: Vector3 = g.nav.nearest_free(point)
			fx.energy_pillar(origin, 1.4, 9.0, col, 0.6, Vector2(0.4, -3.0))
			fx.embers(origin + up, col, 30, 2.5)
			fx.rays(origin + up, col, 6.0, 12)
			g.schedule(land9.distance_to(origin) / float(a.get("leap_speed", 26.0)), func():
				fx.blast(land9, float(a.get("radius", 4.0)) * 1.2, col)
				fx.embers(land9 + up, col, 30, 3.0)
				fx.scorch(land9, float(a.get("radius", 4.0)), 4.0)
				fx.energy_pillar(land9, 2.0, 7.0, col, 0.6, Vector2(0.4, -3.0)))
		# ------------------------------------------------------------ Faen (forest green leaves)
		"Split Arrow":
			for k in 3:
				fx.petals(origin + up + dir * (4.0 + k * 4.0), col, 6, 0.8)
		"Shift":
			var c3: Color = h.fx_col()
			fx.petals(origin + up, c3, 24, 2.0)
			fx.swoosh(origin + up, dir, 2.2, c3, 300.0, 0.3, 0.0, 0.4)
			fx.rune(origin, 2.0, c3, 0.5, -5.0)
		"Thorn Trap":
			var p10: Vector3 = g.nav.nearest_free(point)
			g.schedule(float(a.get("delay", 0.6)), func():
				fx.cracks(p10, float(a.get("radius", 3.0)))
				fx.petals(p10 + Vector3(0, 0.6, 0), col, 20, float(a.get("radius", 3.0)))
				fx.rune(p10, float(a.get("radius", 3.0)), col, 1.0, 2.0))
		"Verdant Volley":
			var p11: Vector3 = g.nav.nearest_free(point)
			for k in 5:
				g.schedule(k * 0.4, func():
					fx.petals(p11 + Vector3(randf_range(-3, 3), 3.0, randf_range(-3, 3)), col, 16, 3.0))
		"Reaping Dash":
			var e12: Vector3 = _dash_end(g, origin, dir, a)
			fx.streaks(origin, e12, col, 5)
			fx.petals(e12 + up, col, 12, 1.2)
			fx.swoosh(e12 + up, dir, 2.2, col, 200.0, 0.22, 25.0, 0.45)
		"Whirling Blades":
			for k in 2:
				fx.swoosh(origin + up, dir.rotated(Vector3.UP, k * PI), float(a.get("radius", 4.0)), col, 300.0, 0.28, 12.0 * (1 - 2 * k), 0.5)
			fx.petals(origin + up, col, 24, float(a.get("radius", 4.0)))


## Extra effects on top of the shared cone fan and swing.
static func cone_fx(h, a: Dictionary, origin: Vector3, dir: Vector3, rng: float, col: Color) -> void:
	var fx = h.game.fx
	var up := Vector3(0, 1.2, 0)
	match str(a["name"]):
		"Cleave":
			fx.fire_swing(origin + up, dir, rng * 0.95, col, float(a["angle"]) + 50.0)
			fx.scorch(origin + dir * rng * 0.55, rng * 0.5, 2.0)
		"Hurl":
			fx.swoosh(origin + up, dir, rng, col, float(a["angle"]) + 40.0, 0.35, -25.0, 0.85)
			for k in 3:
				var d: Vector3 = dir.rotated(Vector3.UP, deg_to_rad((k - 1) * float(a["angle"]) * 0.3))
				fx.boulders(origin + d * rng * 0.6, 1.6, col, 3)
			fx.cracks(origin + dir * 2.0, rng * 0.7)
			Abilities._shake(h.game, origin, 0.4)
		"Anchor Swing":
			fx.swoosh(origin + up, dir, rng, Color(0.85, 0.97, 1.0), float(a["angle"]) + 30.0, 0.3, 0.0, 0.8)
			for k in 4:
				var d2: Vector3 = dir.rotated(Vector3.UP, deg_to_rad((k - 1.5) * float(a["angle"]) * 0.28))
				fx.splash(origin + d2 * rng * 0.75, 1.8, col)
			Abilities._shake(h.game, origin, 0.3)
		"Sundering Blow":
			var tip: Vector3 = origin + dir * rng * 0.6
			fx.sky_blade(tip, col, 0.08)
			fx.cracks(tip, rng * 0.6)
			fx.rays(tip + up, Color(1.0, 0.85, 0.45), 5.0, 8)
			fx.flare(tip + up, col, 5.0, 0.35)

## Called for every enemy an ability hits (keep these light: ticking abilities call it often).
static func hit_fx(h, a: Dictionary, u) -> void:
	var fx = h.game.fx
	var p: Vector3 = u.flat_pos()
	var col: Color = h.fx_col()
	match str(a["name"]):
		"Executioner":
			fx.sky_blade(p, col, 0.08)
			fx.energy_pillar(p, 1.0, 7.0, col, 0.5, Vector2(0.4, -2.5))
			fx.embers(p + Vector3(0, 1.2, 0), col, 26, 2.0)
			fx.scorch(p, 2.5, 3.0)
		"Shield Bash":
			fx.flare(p + Vector3(0, 1.3, 0), Color(1.0, 0.85, 0.4), 5.0, 0.3)
			fx.shockwave(p, 2.5, Color(1.0, 0.85, 0.4), 0.4)
		"Conqueror's Charge":
			fx.boulders(p, 3.0, col, 8)
			fx.rays(p + Vector3(0, 1.2, 0), col, 6.0, 10)
		"Breaker Charge":
			fx.splash(p, 2.5, col)
		"Blade Tempest":
			fx.petals(p + Vector3(0, 1.2, 0), col, 30, 2.5)
			for k in 3:
				fx.swoosh(p + Vector3(0, 1.3, 0), Vector3(1, 0, 0).rotated(Vector3.UP, k * TAU / 3.0), 2.2, col.lightened(0.3), 200.0, 0.25, 50.0 * (k - 1), 0.5)
		"Gale Slash":
			fx.petals(p + Vector3(0, 1.2, 0), col, 10, 1.2)
		"Lunge":
			fx.embers(p + Vector3(0, 1.0, 0), col, 10, 1.0)
		"Needle Ray", "Starpiercer":
			fx.flare(p + Vector3(0, 1.2, 0), col, 4.0, 0.25)
			fx.sparks(p + Vector3(0, 1.2, 0), Color(1.0, 1.0, 0.85), 10, 6.0, 0.3, 0.16, false)
		"Piercing Lunge":
			fx.beam(h.flat_pos() + Vector3(0, 1.2, 0), p + Vector3(0, 1.2, 0), col)
			fx.sparks(p + Vector3(0, 1.2, 0), col.lightened(0.4), 10, 6.0, 0.3, 0.16, false)
		"Moon Disc":
			fx.swoosh(p + Vector3(0, 1.3, 0), Vector3(1, 0, 0).rotated(Vector3.UP, randf() * TAU), 1.6, col.lightened(0.3), 220.0, 0.2, 40.0, 0.4)
			fx.rune(p, 1.1, col, 0.6, 3.0)
		"Eclipse Rush":
			fx.flare(p + Vector3(0, 1.4, 0), col.lightened(0.3), 4.0, 0.3)
		"Wild Hunt":
			fx.sky_blade(p, col, 0.08)
			fx.petals(p + Vector3(0, 1.2, 0), col, 24, 2.0)
			fx.rays(p + Vector3(0, 1.2, 0), col, 5.0, 10)
		"Split Arrow":
			fx.petals(p + Vector3(0, 1.2, 0), col, 6, 0.8)


## Basic attack flavour for the heavy Protectors (called when an attack lands).
static func attack_fx(h, t) -> void:
	var fx = h.game.fx
	match h.pid:
		"rhogar":
			fx.cracks(t.flat_pos(), 1.4)
			fx.dust(t.flat_pos(), 1.2, Color(0.5, 0.42, 0.34), 8)
			fx.impact(t.flat_pos() + Vector3(0, 1.2, 0), h.fx_col(), 1.3)
		"kaida":
			fx.embers(t.flat_pos() + Vector3(0, 1.2, 0), h.fx_col(), 6, 0.6)
		"corsa":
			fx.sparks(t.flat_pos() + Vector3(0, 1.0, 0), Color(0.85, 0.97, 1.0), 8, 4.0, 0.4, 0.2, true)

# ------------------------------------------------------------------ helpers
static func _dash_end(g, origin: Vector3, dir: Vector3, a: Dictionary) -> Vector3:
	return g.nav.last_free_along(origin, origin + dir * float(a.get("dist", 6.0)))

static func _flame_trail(g, a: Vector3, b: Vector3, col: Color) -> void:
	var n := int(clampf(a.distance_to(b) / 1.5, 2.0, 12.0))
	for i in n:
		var p := a.lerp(b, float(i) / float(n - 1))
		g.schedule(i * 0.03, func():
			g.fx.embers(p + Vector3(0, 0.6, 0), col, 6, 0.8)
			g.fx.scorch(p, 1.0, 2.0))

## A sniper's scope glint: a sharp cross of light.
static func _glint(fx, p: Vector3, col: Color) -> void:
	fx.flare(p, Color(1.0, 1.0, 0.9), 3.5, 0.22)
	fx.flare(p, col, 6.0, 0.15)
	fx.sparks(p, Color(1.0, 1.0, 0.85), 6, 3.0, 0.2, 0.12, false)
