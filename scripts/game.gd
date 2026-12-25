extends Node3D
## The match: builds the map, spawns everything, runs waves / camps / rewards and decides the winner.

const HUDScript := preload("res://scripts/hud.gd")
const PlayerInputScript := preload("res://scripts/player_input.gd")
const BotAIScript := preload("res://scripts/bot_ai.gd")
const ROLE_LANE := {"vanguard": "top", "arcanist": "mid", "stalker": "jungle", "ranger": "bot"}
const FIRST_WAVE := 5.0   # v1.5: was 15 - the first wave leaves almost right away, so bots walk out with it
const WAVE_EVERY := 40.0

var units: Array = []
var heroes: Array = []
var structures: Array = []
var projectiles: Array = []
var scheduled: Array = []
var camps: Array = []
var cores: Array = [null, null]
var nav: NavGrid
var fx: FX
var hud
var camera_rig: CameraRig
var player: Hero
var player_input
var time: float = 0.0
var team_kills: Array = [0, 0]
var team_drakes: Array = [0, 0]
var team_towers: Array = [0, 0]
var wave_n: int = 0
var next_wave: float = FIRST_WAVE
var spawn_queue: Array = []
var game_over: bool = false
var winner: int = -1
var team_aces := [0, 0]   # v1.5 records
var first_blood: bool = false
var empowered: Dictionary = {}   # "team:lane" -> true once that team broke the lane's base tower
var lane_cum: Dictionary = {}    # lane -> cumulative lengths along LANES (blue -> red)
var report_t: float = 0.0
var vision_t: float = 0.0
var practice = null              # PracticeMode node in Test Mode (v0.7), else null
var phase: int = 0                # 0 early, 1 mid, 2 late (v0.9)
var rng := RandomNumberGenerator.new()   # v1.6: random numbers for the game rules (seeded online)
var net_match = null              # v1.6: NetMatch node in an online match (scripts/net/net_match.gd)
var _next_id := 1
var by_id: Dictionary = {}        # v1.6: net_id -> unit (commands name units by id)
const PHASE_TIPS := [
	"Early game: Arcanists and Vanguards are strongest. Mid lane, go gank!",
	"Mid game: Stalkers hunt and take towers. Vanguards get very tanky. Arcanists guard towers.",
	"Late game: Rangers deal huge damage. Group up for team fights. Stalkers split-push."]

func _ready() -> void:
	# v1.6 online: every game in the match runs the same simulation from the same seed, so all the
	# game rules draw their random numbers from `rng` (looks and sounds keep using randf()).
	if Global.online:
		var sd := int(Global.online_match.get("seed", 1))
		seed(sd)
		rng.seed = sd
	else:
		randomize()
		rng.randomize()
	Engine.time_scale = 1.0
	nav = NavGrid.new()
	_build_world()
	VfxTex.warm_up()
	fx = FX.new()
	fx.game = self
	add_child(fx)
	_prepare_lanes()
	_spawn_structures()
	_setup_camps()
	_spawn_heroes()
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	if Global.shot_at_set:
		player.teleport(Global.shot_at)
	camera_rig.follow = player
	camera_rig.zoom = Global.role_zoom(player.role)   # v1.0: Rangers and Arcanists see a bit further
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-zoom="):
			camera_rig.zoom = float(a.substr(12))   # screenshots: zoom in or out
	camera_rig.snap_to(player.flat_pos())
	if Global.sfx:
		Global.sfx.listener = camera_rig
	hud = HUDScript.new()
	hud.game = self
	add_child(hud)
	player_input = PlayerInputScript.new()
	player_input.game = self
	add_child(player_input)
	if Global.online:
		net_match = NetMatch.new()   # v1.6: the match moves with the server's turns
		net_match.game = self
		add_child(net_match)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wallpaper="):
			_wallpaper(a.substr(12))   # v1.5: key art of the whole map (scripts/visuals/wallpaper.gd)
	if Global.practice:
		hud.announce("Test Mode: try your skills on the dummies. Use the panel on the right.", Color(1, 0.95, 0.7), 4.0)
	else:
		hud.announce("Welcome to the Realm. Minions spawn in %d seconds!" % int(FIRST_WAVE), Color(1, 0.95, 0.7), 3.0)
		_match_start_voice()
	if Global.autotest:
		print("[autotest] player = %s (%s)" % [player.display_name, player.role])
	if Global.practice:
		practice = load("res://scripts/practice.gd").new()
		practice.game = self
		add_child(practice)
	if Global.passivetest:
		var pt = load("res://scripts/passive_test.gd").new()
		pt.game = self
		add_child(pt)
	if Global.uitest:
		var tst = load("res://scripts/ui_test.gd").new()
		tst.game = self
		add_child(tst)
	# v1.5: the map is built - let the loading screen fill up and fade (the game waits, paused)
	LoadingScreen.finish.call_deferred(get_tree())

# ================================================================== world building
var world: WorldBuilder

func _build_world() -> void:
	world = WorldBuilder.new()
	world.build(self, nav, Global.quality)
	nav.mark_river()
	WorldBuilder.add_vignette(self, 0.42)


func _prepare_lanes() -> void:
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		var cum: Array = [0.0]
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + (pts[i] as Vector3).distance_to(pts[i - 1]))
		lane_cum[lane] = cum

func add_unit(u) -> void:
	u.net_id = _next_id
	by_id[_next_id] = u
	_next_id += 1
	add_child(u)
	units.append(u)

## v1.6: the unit with this net_id, or null (gone, or -1).
func unit_by_id(id) -> Variant:
	var u = by_id.get(int(id), null)
	return u if u != null and is_instance_valid(u) else null

func _spawn_structures() -> void:
	for t in [0, 1]:
		var by_key := {}
		for td in MapData.TOWERS_B:
			var s := Structure.new()
			s.init_structure(self, t, "tower", td["lane"], td["tier"])
			s.position = MapData.for_team(td["pos"], t)
			add_unit(s)
			structures.append(s)
			by_key["%s%d" % [td["lane"], td["tier"]]] = s
		for lane in ["top", "mid", "bot"]:
			by_key[lane + "2"].requires = [by_key[lane + "1"]]
			by_key[lane + "3"].requires = [by_key[lane + "2"]]
		var c := Structure.new()
		c.init_structure(self, t, "core", "base", 4)
		c.position = MapData.core_pos(t)
		# the Core opens as soon as ANY lane's base tower falls
		c.requires_any = [by_key["top3"], by_key["mid3"], by_key["bot3"]]
		add_unit(c)
		structures.append(c)
		cores[t] = c

func _setup_camps() -> void:
	for t in [0, 1]:
		for cd in MapData.CAMPS_B:
			camps.append({"type": cd["type"], "pos": MapData.for_team(cd["pos"], t), "side": t, "alive": [],
				"respawn_at": Monster.CAMP_TYPES[cd["type"]]["first"]})
	camps.append({"type": "drake", "pos": MapData.DRAKE_POS, "side": -1, "alive": [], "respawn_at": Monster.CAMP_TYPES["drake"]["first"]})
	camps.append({"type": "colossus", "pos": MapData.COLOSSUS_POS, "side": -1, "alive": [], "respawn_at": Monster.CAMP_TYPES["colossus"]["first"]})

func _spawn_camp(camp: Dictionary) -> void:
	var ct: Dictionary = Monster.CAMP_TYPES[camp["type"]]
	var total_hp := 0.0
	for md in ct["monsters"]:
		total_hp += float(md["hp"])
	for md in ct["monsters"]:
		var m := Monster.new()
		m.init_monster(self, camp, md, time / 60.0)
		m.home = camp["pos"] + md["off"]
		m.position = m.home
		m.set_meta("gold", ct["gold"] * float(md["hp"]) / total_hp)
		m.set_meta("xp", ct["xp"] * float(md["hp"]) / total_hp)
		# face the centre of the map
		m.face(-camp["pos"])
		add_unit(m)
		camp["alive"].append(m)
	camp["respawn_at"] = -1.0
	if camp["type"] in ["drake", "colossus"]:
		hud.announce("%s has spawned!" % ct["name"], Color(0.8, 0.7, 1.0), 2.5)
		hud.feed("%s has appeared in the river" % ct["name"], Color(0.8, 0.7, 1.0))

func _spawn_heroes() -> void:
	# v1.5: the line-up is usually picked on the menu (for the loading screen); otherwise pick it now
	var lineup: Array = Global.lineup
	Global.lineup = []
	if lineup.is_empty() or Global.practice:
		lineup = Protectors.pick_lineup(Global.player_protector, Global.player_role, Global.practice)
	var per_team := [0, 0]
	for e in lineup:
		var t: int = e["team"]
		var role: String = e["role"]
		var pid: String = e["pid"]
		var sk: String = e["skin"]
		var i: int = per_team[t]
		per_team[t] += 1
		var h := Hero.new()
		h.init_hero(self, t, pid, ROLE_LANE[role], sk, role)
		var fp := MapData.fountain_pos(t)
		var a := i * PI / 2.0 + PI / 4.0
		h.position = fp + Vector3(cos(a) * 4.0, 0, sin(a) * 4.0)
		if Global.online:
			# v1.6: a person's slot (you or another player) or a bot. Everything here comes from the
			# server's line-up, so every game in the match sets the heroes up the same way.
			var uid := str(e.get("uid", ""))
			if uid != "":
				h.is_human = true
				h.owner_name = str(e.get("name", ""))
				h.auto_lvl = bool(e.get("auto_level", false))
				var sp: Array = e.get("spells", [])
				if sp.size() == 2 and Hero.SPELLS.has(sp[0]) and Hero.SPELLS.has(sp[1]) and sp[0] != sp[1]:
					h.spells = sp.duplicate()
				var bl: Array = e.get("build", [])
				if not bl.is_empty():
					h.custom_build = bl.filter(func(id): return Items.LIST.has(id))
				if uid == Global.net.uid:
					player = h
					h.is_player = true
			else:
				h.controller = BotAIScript.new(h, self)
				h.dmg_mult = [0.85, 1.0, 1.12][Global.difficulty]   # online: the room's bot level, on both teams
				h.gold_mult = [0.85, 1.0, 1.15][Global.difficulty]
		elif e["player"]:
			player = h
			h.is_player = true
			h.is_human = true
			h.auto_lvl = Global.auto_level
			if Global.guide == "" and not (Global.autotest or Global.uitest or Global.passivetest):
				h.spells = Loadout.spells_for(pid, role)   # v1.5 loadout
				h.custom_build = Loadout.build_for(pid, role)
			if Global.autotest:
				h.controller = BotAIScript.new(h, self)
		else:
			h.controller = BotAIScript.new(h, self)
		if t == 1 and not Global.online:
			h.dmg_mult = [0.85, 1.0, 1.12][Global.difficulty]
			h.gold_mult = [0.85, 1.0, 1.15][Global.difficulty]
		if h.controller != null or h.auto_lvl:
			h.auto_level()
		add_unit(h)
		heroes.append(h)
# ================================================================== main loop
const SIM_DT := 1.0 / 60.0   # v1.6 online: the fixed tick every game in the match uses

func _process(delta: float) -> void:
	if net_match != null:
		net_match.advance(delta)   # online: steps of SIM_DT, only as far as the server's turns go
	else:
		sim_step(delta)

## One step of the match simulation.
func sim_step(delta: float) -> void:
	if game_over:
		return
	time += delta
	if not pings.is_empty() and time - float(pings[0]["t"]) > 4.5:
		pings.pop_front()
	_enemy_surrender()
	_demo_extras()
	if Global.end_at > 0.0 and time >= Global.end_at:
		_end_game(player.team)
		return
	_waves()
	_update_camps()
	if time > FIRST_WAVE:
		for h in heroes:
			if not h.dead:
				h.add_gold(3.0 * delta)
	_run_scheduled()
	for u in units.duplicate():
		if is_instance_valid(u) and not (u.dead and u.kind != "hero"):
			u.update(delta)
	for i in range(projectiles.size() - 1, -1, -1):
		var p = projectiles[i]
		if not p.update(delta):
			projectiles.remove_at(i)
			p.queue_free()
	_separate()
	_fountains(delta)
	_river(delta)
	if practice == null:
		var ph: int = Hero.phase_of(time / 60.0)
		if ph != phase:
			phase = ph
			announce_all(PHASE_TIPS[ph], Color(1.0, 0.9, 0.55))
	if world and world.motes and camera_rig:
		world.motes.global_position = Vector3(camera_rig.focus.x, 1.5, camera_rig.focus.z)
	vision_t -= delta
	if vision_t <= 0.0:
		vision_t = 0.1
		_update_vision()
	if Global.autotest:
		_autotest_report(delta)
	if Global.shot_path != "" and time >= Global.shot_time:
		var path := Global.shot_path
		Global.shot_path = ""
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("[shot] saved ", path)
		get_tree().quit()

func _wallpaper(path: String) -> void:
	await get_tree().create_timer(5.0).timeout   # after the loading screen has faded out
	Wallpaper.build(self)
	get_tree().paused = true
	for i in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[wallpaper] saved ", path)
	get_tree().quit()

func schedule(delay: float, fn: Callable) -> void:
	scheduled.append([time + delay, fn])

func _run_scheduled() -> void:
	var due: Array = []
	for i in range(scheduled.size() - 1, -1, -1):
		if scheduled[i][0] <= time:
			due.append(scheduled[i][1])
			scheduled.remove_at(i)
	for fn in due:
		if fn.is_valid():
			fn.call()

func _waves() -> void:
	if Global.practice:
		return
	if time >= next_wave:
		wave_n += 1
		next_wave += WAVE_EVERY
		var types := ["melee", "melee", "melee", "caster", "caster"]
		if wave_n % 3 == 0:
			types.insert(3, "cannon")
		for lane in ["top", "mid", "bot"]:
			for t in [0, 1]:
				for i in types.size():
					spawn_queue.append({"t": time + i * 0.9, "type": types[i], "lane": lane, "team": t})
	for i in range(spawn_queue.size() - 1, -1, -1):
		var s: Dictionary = spawn_queue[i]
		if s["t"] <= time:
			spawn_queue.remove_at(i)
			if cores[s["team"]].dead or units.size() > 260:
				continue
			var m := Minion.new()
			m.init_minion(self, s["team"], s["type"], s["lane"], time / 60.0)
			if empowered.has("%d:%s" % [s["team"], s["lane"]]):
				m.empower()
			var pts: Array = m.lane_pts
			var dir: Vector3 = (pts[1] - pts[0]).normalized()
			m.position = pts[0] + dir * 7.0 + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			m.face(dir)
			add_unit(m)

func _update_camps() -> void:
	for camp in camps:
		if camp["alive"].is_empty() and camp["respawn_at"] >= 0.0 and time >= camp["respawn_at"]:
			_spawn_camp(camp)

func _separate() -> void:
	var movers: Array = []
	var statics: Array = []
	for u in units:
		if u.dead:
			continue
		if u.structure:
			statics.append(u)
		elif not u.dashing:
			movers.append(u)
	var n := movers.size()
	for i in n:
		var a = movers[i]
		var pa: Vector3 = a.position
		for j in range(i + 1, n):
			var bu = movers[j]
			var dx: float = bu.position.x - pa.x
			var dz: float = bu.position.z - pa.z
			var min_d: float = (a.radius + bu.radius) * 0.85
			var d2 := dx * dx + dz * dz
			if d2 >= min_d * min_d or d2 < 0.000001:
				continue
			var d := sqrt(d2)
			var push := (min_d - d) * 0.25 / d
			var wa := 0.5
			if a.kind == "hero" and bu.kind != "hero":
				wa = 0.3
			elif bu.kind == "hero" and a.kind != "hero":
				wa = 0.7
			_nudge(a, -dx * push * wa * 2.0, -dz * push * wa * 2.0)
			_nudge(bu, dx * push * (1.0 - wa) * 2.0, dz * push * (1.0 - wa) * 2.0)
	for s in statics:
		for u in movers:
			var dx2: float = u.position.x - s.position.x
			var dz2: float = u.position.z - s.position.z
			var min2: float = s.radius + u.radius * 0.6
			var dd := dx2 * dx2 + dz2 * dz2
			if dd < min2 * min2 and dd > 0.000001:
				var dl := sqrt(dd)
				u.position.x = s.position.x + dx2 / dl * min2
				u.position.z = s.position.z + dz2 / dl * min2

func _nudge(u, dx: float, dz: float) -> void:
	var np := Vector3(u.position.x + dx, 0, u.position.z + dz)
	if not nav.is_solid(np):
		u.position.x = np.x
		u.position.z = np.z

func _fountains(delta: float) -> void:
	for h in heroes:
		if h.dead:
			continue
		if h.flat_pos().distance_to(h.fountain) <= MapData.FOUNTAIN_RADIUS:
			h.heal(h.max_hp * 0.15 * delta)
			h.mana = minf(h.max_mana, h.mana + h.max_mana * 0.15 * delta)
		var enemy_f := MapData.fountain_pos(1 - h.team)
		if h.flat_pos().distance_to(enemy_f) <= MapData.FOUNTAIN_RADIUS + 3.0:
			h.take_damage(900.0 * delta, "true", null, false)

## v0.6: the river water burns Protectors (4% max health per second, true damage).
## Cross on one of the three bridges, or around the dry boss islands, to stay safe.
const RIVER_DPS := 0.04
var river_acc: Dictionary = {}
var river_warn_t: float = 0.0
var player_in_river: bool = false

func _river(delta: float) -> void:
	river_warn_t -= delta
	player_in_river = false
	for h in heroes:
		if h.dead or h.dashing or h.position.y > 0.3:
			continue
		if not MapData.in_river(h.flat_pos()):
			river_acc.erase(h)
			continue
		if h == player:
			player_in_river = true
		var acc: float = float(river_acc.get(h, 0.35)) + delta
		if acc >= 0.5:
			acc -= 0.5
			var dmg: float = h.max_hp * RIVER_DPS * 0.5
			h.take_damage(dmg, "true", null, h == player)
			var col := Color(0.45, 0.8, 1.0)
			fx.sparks(h.flat_pos() + Vector3(0, 0.3, 0), col, 8, 3.5, 0.45, 0.12)
			fx.ring(h.flat_pos(), 1.4, col, 0.4)
			if h == player:
				Global.sound("hit", h.flat_pos(), -12.0, 0.2, 300)
				if river_warn_t <= 0.0:
					river_warn_t = 10.0
					hud.announce("The river water hurts! Cross on a bridge.", Color(0.55, 0.85, 1.0), 2.2)
		river_acc[h] = acc

# ================================================================== queries
func team_mult(t: int) -> float:
	if t < 0 or t > 1:
		return 1.0
	return 1.0 + 0.05 * mini(team_drakes[t], 3)

func avg_level(t: int) -> float:
	var s := 0.0
	var n := 0
	for h in heroes:
		if h.team == t:
			s += h.level
			n += 1
	return s / maxf(1.0, n)

## Comeback gold: the team that has earned less gold gets up to +35% gold.
func comeback_mult(t: int) -> float:
	if t < 0 or t > 1:
		return 1.0
	var mine := 0.0
	var theirs := 0.0
	for h in heroes:
		if h.team == t:
			mine += h.total_gold
		else:
			theirs += h.total_gold
	if theirs <= mine or theirs < 1000.0:
		return 1.0
	return 1.0 + minf(0.35, (theirs - mine) / theirs * 0.8)

## Best enemy for a Protector to auto-attack: enemy Protectors with low health first, then
## whatever is closest. `around` is where to search (the hero, or a clicked point).
func auto_target(h, r: float, around: Vector3, include_structures := false):
	var best = null
	var bs := 1e9
	for u in units:
		if u.dead or u.team == h.team or u.untargetable or not vis(h.team, u):
			continue
		if u.structure and (not include_structures or u.invulnerable):
			continue
		var d: float = u.flat_pos().distance_to(around) - u.radius
		if d > r:
			continue
		var score := d
		if u.kind == "hero":
			score -= 6.0 + (1.0 - u.hp_ratio()) * 4.0
		elif u.structure:
			score += 4.0
		if score < bs:
			bs = score
			best = u
	return best

## Vision (v0.6 adds brush): enemies are only shown when one of your units can see them.
## A unit standing in brush is hidden unless an enemy is in the same brush, right next to
## it (3 m), or it attacked / cast in the last 1.2 s. Both teams use the same rules, so
## bots cannot see you in brush either (that is what makes ganks work).
var seen: Array = [{}, {}]

func sees(t: int, u) -> bool:
	if u.team == t or t < 0 or t > 1:
		return true
	return seen[t].has(u)

## v1.6: can team `t` see `u`, for the game rules? Offline this is what you see (as before);
## online it is that team's own vision, the same in every game of the match.
func vis(t: int, u) -> bool:
	if Global.online:
		return u.structure or sees(t, u)
	return u.visible

func _update_vision() -> void:
	var pt: int = player.team
	for u in units:
		if u.dead:
			u.brush = -1
		else:
			u.brush = MapData.brush_at(u.flat_pos()) if not u.structure else -1
	for t in [0, 1]:
		var eyes: Array = []
		for u in units:
			if not u.dead and u.team == t:
				var r := 13.0
				if u.kind == "hero" or u.structure:
					r = 18.0
				eyes.append([u.flat_pos(), r, u.brush])
		var out := {}
		for u in units:
			if u.team == t or u.dead:
				continue
			# the bots only need to know about Protectors; the player team needs everything
			if t != pt and u.kind != "hero" and not Global.online:   # v1.6: online both teams see everything they should
				continue
			if u.structure:
				out[u] = true
				continue
			var p: Vector3 = u.flat_pos()
			var hidden: bool = u.brush != -1 and time - u.reveal_t > 1.2
			for e in eyes:
				var d: float = p.distance_to(e[0])
				if d > e[1]:
					continue
				if not hidden or d <= 3.0 or e[2] == u.brush:
					out[u] = true
					break
		seen[t] = out
	for u in units:
		if u.team == pt:
			continue
		if u.kind == "hero" and u.dead:
			u.visible = false
			continue
		u.visible = u.structure or seen[pt].has(u)

func enemies_in_radius(pos: Vector3, r: float, team: int) -> Array:
	var out: Array = []
	for u in units:
		if u.dead or u.team == team or u.untargetable or u.structure:
			continue
		if u.flat_pos().distance_to(pos) <= r + u.radius:
			out.append(u)
	return out

func heroes_near(pos: Vector3, r: float, team: int) -> Array:
	var out: Array = []
	for h in heroes:
		if not h.dead and h.team == team and h.flat_pos().distance_to(pos) <= r:
			out.append(h)
	return out

func nearest_enemy(pos: Vector3, team: int, r: float, include_structures := true):
	var best = null
	var bd := r
	for u in units:
		if u.dead or u.team == team or u.untargetable or u.invulnerable:
			continue
		if u.structure and not include_structures:
			continue
		var d: float = u.flat_pos().distance_to(pos) - u.radius
		if d < bd:
			bd = d
			best = u
	return best

func pick_enemy_near(aim: Vector3, team: int, r: float, heroes_only: bool, caster, max_range: float):
	var best = null
	var bs := 1e9
	for u in units:
		if u.dead or u.team == team or u.untargetable or u.structure:
			continue
		if heroes_only and u.kind != "hero":
			continue
		var d: float = u.flat_pos().distance_to(aim)
		if d > r + u.radius:
			continue
		if caster != null and caster.edge_dist(u) > max_range + 0.5:
			continue
		if caster != null and u.kind == "hero" and not sees(caster.team, u):
			continue
		var score := d - (3.0 if u.kind == "hero" else 0.0)
		if score < bs:
			bs = score
			best = u
	return best

## Unit under a screen position (for clicking).
## v0.6: measures the distance from the cursor to the unit's whole body on screen (feet to
## head), so clicking anywhere on a model works. Protectors win close calls over minions.
func unit_at_screen(screen: Vector2, exclude_team: int = -99, pad := 0.0):
	var cam: Camera3D = camera_rig.cam
	var best = null
	var bd := 1e9
	for u in units:
		if u.dead or u.team == exclude_team or not u.visible or u.untargetable:
			continue
		var top: Vector3 = u.position + Vector3(0, u.bar_height * 0.8, 0)
		if cam.is_position_behind(top):
			continue
		var sp_top := cam.unproject_position(top)
		var sp_feet := cam.unproject_position(u.position)
		var side := cam.unproject_position(u.position + cam.global_transform.basis.x * u.radius * (1.4 if u.kind == "hero" else 1.0))
		var half_w := maxf(16.0, sp_feet.distance_to(side) * 1.1)
		var d := Geometry2D.get_closest_point_to_segment(screen, sp_feet, sp_top).distance_to(screen)
		if d > half_w + pad:
			continue
		var score := d - (12.0 if u.kind == "hero" else 0.0) + (8.0 if u.structure else 0.0)
		if score < bd:
			bd = score
			best = u
	return best

func in_fountain(h) -> bool:
	return h.flat_pos().distance_to(h.fountain) <= MapData.FOUNTAIN_RADIUS

## Distance along a lane from the team's own core.
func lane_progress(lane: String, pos: Vector3, team: int) -> float:
	var pts: Array = MapData.LANES[lane]
	var cum: Array = lane_cum[lane]
	var best_d := 1e9
	var best_prog := 0.0
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var bb: Vector3 = pts[i + 1]
		var cp := Geometry3D.get_closest_point_to_segment(pos, a, bb)
		var d := cp.distance_to(pos)
		if d < best_d:
			best_d = d
			best_prog = cum[i] + a.distance_to(cp)
	if team == 1:
		return cum[cum.size() - 1] - best_prog
	return best_prog

func lane_point(lane: String, team: int, prog: float) -> Vector3:
	var pts: Array = MapData.LANES[lane]
	var cum: Array = lane_cum[lane]
	var total: float = cum[cum.size() - 1]
	var p := clampf(prog if team == 0 else total - prog, 0.0, total)
	for i in range(pts.size() - 1):
		if p <= cum[i + 1]:
			var seg: float = cum[i + 1] - cum[i]
			return (pts[i] as Vector3).lerp(pts[i + 1], (p - cum[i]) / maxf(0.001, seg))
	return pts[pts.size() - 1]

func lane_front(team: int, lane: String):
	var best = null
	var bp := -1.0
	for u in units:
		if u.kind != "minion" or u.dead or u.team != team or u.lane != lane:
			continue
		var p := lane_progress(lane, u.flat_pos(), team)
		if p > bp:
			bp = p
			best = u
	return best

func outer_tower(team: int, lane: String):
	var best = null
	for s in structures:
		if s.team == team and not s.dead and s.lane == lane and s.kind == "tower":
			if best == null or s.tier < best.tier:
				best = s
	if best == null:
		return cores[team]
	return best

# ================================================================== spawning helpers
func spawn_homing(src, tgt, color: Color) -> void:
	var p := Projectile.new()
	p.game = self
	p.source = src
	p.team = src.team
	p.homing_target = tgt
	p.speed = 30.0 if src.kind != "tower" else 26.0
	p.make_mesh(color, 0.5 if src.kind == "tower" else 0.22)
	add_child(p)
	p.position = src.position + Vector3(0, 7.5 if src.kind == "tower" else 1.5, 0)
	projectiles.append(p)

func spawn_skillshot(src, from: Vector3, dir: Vector3, speed: float, rng: float, width: float, pierce: bool, color: Color, cb: Callable, heroes_first := false) -> void:
	var p := Projectile.new()
	p.game = self
	p.source = src
	p.team = src.team
	p.dir = dir
	p.speed = speed
	p.range_left = rng
	p.width = width * 0.8   # v0.6: narrower skillshots (they have to be aimed)
	p.pierce = pierce
	p.heroes_first = heroes_first
	p.on_hit = cb
	var st: String = src.pdata["style"] if src.kind == "hero" else ""
	p.make_mesh(color, maxf(0.35, width * 0.45), st, dir)
	add_child(p)
	p.position = from + Vector3(0, 1.3, 0)
	projectiles.append(p)

# ================================================================== combat events
func on_damage_number(victim, source, amount: float, dtype: String) -> void:
	if player == null or amount < 1.0:
		return
	var involves_player: bool = (source == player) or (victim == player)
	if not involves_player:
		return
	var c := Color(1, 1, 1)
	if dtype == "magic":
		c = Color(0.75, 0.55, 1.0)
	elif dtype == "true":
		c = Color(1, 1, 1)
	else:
		c = Color(1, 0.75, 0.35)
	if victim == player:
		c = Color(1, 0.3, 0.3)
	fx.number(victim.position + Vector3(0, victim.bar_height, 0), str(int(amount)), c, 16 if victim.kind != "hero" else 20)

func _credit_hero(victim, killer):
	if killer != null and is_instance_valid(killer) and killer.kind == "hero":
		return killer
	if victim.kind == "minion":
		return null
	var lh = victim.last_hero_attacker
	if lh != null and is_instance_valid(lh) and time - victim.last_hero_attacker_t < 10.0 and lh.team != victim.team:
		return lh
	return null

func _share_xp(victim, amount: float, r := 20.0) -> void:
	var takers: Array = []
	for h in heroes:
		if not h.dead and h.team != victim.team and h.flat_pos().distance_to(victim.flat_pos()) <= r:
			takers.append(h)
	if takers.is_empty():
		return
	var each := amount / takers.size() * (1.0 if takers.size() == 1 else 1.25)
	for h in takers:
		h.gain_xp(each)

func on_unit_killed(victim, killer) -> void:
	var kh = _credit_hero(victim, killer)
	match victim.kind:
		"minion":
			if kh != null and kh.team != victim.team:
				kh.add_gold(victim.gold_value)
				kh.cs += 1
				if kh == player:
					fx.number(victim.position + Vector3(0, 2.5, 0), "+%dg" % victim.gold_value, Color(1, 0.85, 0.2), 16)
			_share_xp(victim, victim.xp_value)
			_remove_unit(victim)
		"monster":
			var camp: Dictionary = victim.camp
			camp["alive"].erase(victim)
			var ct: Dictionary = Monster.CAMP_TYPES[camp["type"]]
			if kh != null:
				kh.cs += 1
				kh.on_monster_kill(victim.is_boss or victim.max_hp > 1000.0)
				if kh.role == "stalker":
					# Stalker role passive: feed on the hunt (v0.8: much stronger, so junglers recall less)
					var big_m: bool = victim.is_boss or victim.max_hp > 1000.0
					kh.heal(kh.max_hp * (0.16 if big_m else 0.11))
					kh.mana = minf(kh.max_mana, kh.mana + kh.max_mana * 0.1)
					fx.ring(kh.flat_pos(), 1.4, Color(0.4, 1.0, 0.5), 0.4)
				else:
					kh.heal(kh.max_hp * 0.04)
				if ct.get("team_reward", false):
					for h in heroes:
						if h.team == kh.team:
							h.add_gold(ct["gold"])
							h.gain_xp(ct["xp"] * (1.0 if h == kh else 0.5))
					if camp["type"] == "drake":
						team_drakes[kh.team] += 1
						announce_all("%s team slew the Storm Drake! (+5%% damage, max 3)" % Global.team_name(kh.team), Global.team_color(kh.team))
					else:
						for h in heroes:
							if h.team == kh.team and not h.dead:
								h.add_buff("Colossus Might", {"ad": 30.0, "ap": 50.0, "hp_regen": 0.0}, 150.0)
						announce_all("%s team slew the Ancient Colossus!" % Global.team_name(kh.team), Global.team_color(kh.team))
				else:
					kh.add_gold(victim.get_meta("gold", 30.0))
					kh.gain_xp(victim.get_meta("xp", 50.0))
					if kh == player:
						fx.number(victim.position + Vector3(0, 2.5, 0), "+%dg" % int(victim.get_meta("gold", 30.0)), Color(1, 0.85, 0.2), 16)
				if ct.has("buff"):
					var bf: Dictionary = ct["buff"]
					kh.add_buff(bf["name"], bf["stats"], bf["dur"])
					if kh == player:
						hud.announce("%s: %s" % [bf["name"], bf["desc"]], Color(0.7, 0.9, 1.0), 2.5)
			if camp["alive"].is_empty():
				camp["respawn_at"] = time + ct["respawn"]
			_remove_unit(victim)
		"hero":
			var kteam: int = 1 - victim.team
			var by_monster: bool = killer != null and is_instance_valid(killer) and killer.kind == "monster" and kh == null
			if not by_monster:
				team_kills[kteam] += 1
			# bounty: 250 + 60 per kill in the victim's streak (shutdowns pay more)
			var bounty: int = 250 + mini(victim.streak, 5) * 60
			# v1.5 announcer: collect what this kill means, then show the biggest one
			var ann := []   # [priority, key, title, sub]
			if victim.streak >= 3:
				ann.append([3, "shutdown", "Shutdown", "%s ended %s's streak (+%dg)" % [_hname(kh) if kh != null else "The Realm", victim.display_name, bounty]])
			victim.streak = 0
			victim.multi_n = 0
			if not first_blood and kh != null:
				first_blood = true
				bounty += 100
				kh.got_first_blood = true
				ann.append([2, "first_blood", "First Blood", "%s drew first blood" % kh.display_name])
			var assist_list: Array = victim.assist_heroes()
			if kh != null and kh.team != victim.team:
				kh.kills += 1
				kh.streak += 1
				kh.add_gold(bounty)
				feed("%s  slew  %s" % [_hname(kh), _hname(victim)], Global.team_color(kh.team))
				kh.multi_n = kh.multi_n + 1 if time - kh.multi_t <= MULTI_WINDOW else 1
				kh.multi_t = time
				kh.best_multi = maxi(kh.best_multi, kh.multi_n)
				kh.best_streak = maxi(kh.best_streak, kh.streak)
				if kh.multi_n >= 2:
					var mk: int = mini(kh.multi_n, 4)
					ann.append([3 + mk, ["", "", "double", "triple", "quadra"][mk], ["", "", "Double Kill", "Triple Kill", "Quadra Kill"][mk], kh.display_name])
				if kh.streak in SPREES:
					ann.append([1, "spree", SPREES[kh.streak], "%s has %d kills in a row" % [kh.display_name, kh.streak]])
				var wiped := true
				for h2 in heroes:
					if h2.team == victim.team and h2 != victim and not h2.dead:
						wiped = false
				if wiped:
					team_aces[kh.team] += 1
					ann.append([9, "ace", "Ace", "%s team wiped out %s team" % [Global.team_name(kh.team), Global.team_name(victim.team)]])
				if not ann.is_empty():
					ann.sort_custom(func(x, y): return x[0] > y[0])
					_announce(ann[0][1], ann[0][2], ann[0][3], kh.team)
					for k in range(1, ann.size()):
						feed("%s  -  %s" % [ann[k][2], ann[k][3]], Global.team_color(kh.team))
			else:
				var by := "a tower" if killer != null and is_instance_valid(killer) and killer.kind == "tower" else "the Realm"
				if killer != null and is_instance_valid(killer) and killer.kind == "minion":
					by = "minions"
				if killer != null and is_instance_valid(killer) and killer.kind == "monster":
					by = killer.display_name
				feed("%s was slain by %s" % [_hname(victim), by], Color(0.8, 0.8, 0.8))
			if kh != null and kh.team != victim.team:
				kh.on_takedown()
			for a in assist_list:
				if a != kh and a.team != victim.team:
					a.assists += 1
					a.add_gold(bounty * 0.5)
					a.on_takedown()
			_share_xp(victim, 140.0 + 30.0 * victim.level, 24.0)
			if victim == player:
				# v1.5: the death recap and respawn timer show it (text overlapped the kill banner); voice only
				_say_later("you_have_been_slain")
			elif victim.team == player.team:
				_say_later("your_teammate_has_been_slain", 2500)
			elif kh == player:
				hud.announce("You slew %s!" % victim.display_name, Color(1, 0.85, 0.3), 2.0)
				Global.sound("kill", null, -2.0, 0.0)
			fx.burst(victim.position + Vector3(0, 1.2, 0), Global.team_color(victim.team), 2.0)
		"tower":
			team_towers[1 - victim.team] += 1
			for h in heroes:
				if h.team != victim.team:
					h.add_gold(125)
			if kh != null:
				kh.add_gold(100)
			announce_all("%s %s destroyed!" % [Global.team_name(victim.team), victim.display_name], Global.team_color(1 - victim.team))
			if victim.tier == 3:
				empowered["%d:%s" % [1 - victim.team, victim.lane]] = true
				announce_all("%s minions in %s lane are now Empowered!" % [Global.team_name(1 - victim.team), victim.lane], Global.team_color(1 - victim.team))
			_destroy_structure(victim)
		"core":
			_destroy_structure(victim)
			_end_game(1 - victim.team)

func _hname(h) -> String:
	if h == player:
		return "You (%s)" % h.display_name
	return h.display_name

func feed(text: String, c: Color) -> void:
	if hud:
		hud.feed(text, c)

const MULTI_WINDOW := 10.0
const SPREES := {3: "Killing Spree", 5: "Rampage", 7: "Legendary"}
var _voices: Dictionary = {}
var last_announce := ""   # for tests

## v1.5 announcer: a big banner and a fanfare (a darker one when the enemy team scores).
## Optional voice lines: put sounds/announcer/<banner>.mp3|ogg|wav in the project (see
## announcer_voice) and they play over the fanfare.
func _announce(key: String, title: String, sub: String, team: int) -> void:
	last_announce = key
	var c: Color = Global.team_color(team)
	if hud:
		hud.kill_banner(title, sub, c)
		hud.feed("%s  -  %s" % [title, sub], c)
	if Global.sfx == null:
		return
	var good: bool = player == null or team == player.team
	Global.sfx.play("ann_" + key if good else "ann_enemy", null, -1.0, 0.0, 0)
	# the voice file is named after the banner: first_blood, double_kill, triple_kill, quadra_kill,
	# killing_spree, rampage, legendary, shutdown, ace
	say(title.to_snake_case())

var _voice_ms := -100000   # when the announcer last spoke (Time.get_ticks_msec)

## The announcer says sounds/announcer/<name>. `gap_ms` > 0 skips it if any line was said that recently
## (so "your teammate has been slain" doesn't talk over "Double Kill").
func say(name: String, gap_ms := 0) -> void:
	if Global.sfx == null or Global.autotest:
		return
	if gap_ms > 0 and Time.get_ticks_msec() - _voice_ms < gap_ms:
		return
	if not _voices.has(name):
		_voices[name] = announcer_voice(name)
	if _voices[name] == null:
		return
	_voice_ms = Time.get_ticks_msec()
	Global.sfx.streams["voice_" + name] = _voices[name]
	Global.sfx.play("voice_" + name, null, 2.0, 0.0, 0)

## Say a line after `delay` seconds. With gap_ms 0 it waits for a line said just before (like
## "First Blood") to finish instead of talking over it; with gap_ms > 0 it is skipped instead.
func _say_later(name: String, gap_ms := 0, delay := 0.0) -> void:
	if Global.sfx == null or Global.autotest:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if gap_ms == 0:
		var left := 1700 - (Time.get_ticks_msec() - _voice_ms)
		if left > 0:
			await get_tree().create_timer(left / 1000.0).timeout
	if is_inside_tree():
		say(name, gap_ms)

## A voice line from sounds/announcer/<name>.mp3|ogg|wav (imported, so it also works in the
## exported game), or null when there is no such file.
static func announcer_voice(name: String) -> AudioStream:
	for ext in ["mp3", "ogg", "wav"]:
		var p := "res://sounds/announcer/%s.%s" % [name, ext]
		if ResourceLoader.exists(p):
			return load(p)
	return null

## v1.5 (user): the announcer says "Outplay. Outbuild. Outlast. Fight for the Realm!" at the start
## of every match (not Test Mode). The line is sounds/announcer/match_start.mp3|ogg|wav; swap the
## file to change it. Waits for the loading screen to fade first.
func _match_start_voice() -> void:
	if Global.sfx == null or Global.autotest or announcer_voice("match_start") == null:
		return
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	say("match_start")
	if hud:
		hud.announce("Outplay. Outbuild. Outlast. Fight for the Realm!", Color(1, 0.85, 0.4), 4.5)

func announce_all(text: String, c: Color) -> void:
	if hud:
		hud.announce(text, c, 2.5)
		hud.feed(text, c)

func _remove_unit(u) -> void:
	units.erase(u)
	by_id.erase(u.net_id)
	var c: Color = Global.team_color(u.team).lightened(0.4) if u.team != Global.NEUTRAL else Color(1.0, 0.85, 0.5)
	if u.visible:
		fx.sparks(u.position + Vector3(0, 1.0, 0), c, 12, 6.0, 0.55, 0.24)
		fx.burst(u.position + Vector3(0, 1.0, 0), c, 0.6)
	u.queue_free()

func _destroy_structure(s) -> void:
	units.erase(s)
	var tc := Global.team_color(s.team)
	fx.blast(s.flat_pos(), 7.0, tc)
	fx.shockwave(s.flat_pos(), 14.0, tc.lightened(0.3), 0.9)
	fx.sparks(s.flat_pos() + Vector3(0, 6.0, 0), tc.lightened(0.4), 50, 12.0, 1.2, 0.45)
	Global.sound("tower_fall", s.flat_pos(), 2.0, 0.03)
	if camera_rig and camera_rig.focus.distance_to(s.flat_pos()) < 45.0:
		camera_rig.shake(0.6, 0.5)
	if s.model:
		s.model.queue_free()
		s.model = null
	var lp = s.get_node_or_null("LightPool")
	if lp:
		lp.queue_free()
	if s.range_ring:
		s.range_ring.queue_free()
		s.range_ring = null
	s.add_child(Models.rubble(s.team))

func _end_game(win_team: int) -> void:
	if game_over:
		return
	game_over = true
	winner = win_team
	Engine.time_scale = 1.0
	if Global.online:
		Global.net.send({"t": "match_end"})   # v1.6: the room goes back to its lobby
	Global.result = {"win": win_team == player.team, "time": time}
	camera_rig.follow = null
	camera_rig.locked = false
	camera_rig.snap_to(cores[1 - win_team].flat_pos())
	fx.blast(cores[1 - win_team].flat_pos(), 12.0, Color(1, 1, 1))
	hud.show_end(win_team == player.team)
	Global.sound("victory" if win_team == player.team else "defeat", null, 0.0, 0.0)
	_say_later("victory" if win_team == player.team else "defeated", 0, 0.9)
	if Global.autotest:
		print("[autotest] GAME OVER at %s - winner %s - kills %d:%d - towers %d:%d" % [_clock(), Global.team_name(win_team), team_kills[0], team_kills[1], team_towers[0], team_towers[1]])
		_print_heroes()
	if Global.endshot != "":
		await get_tree().create_timer(4.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(Global.endshot)
		get_tree().quit()
	elif Global.autotest:
		if "--write-movie" in OS.get_cmdline_args():
			await get_tree().create_timer(6.0).timeout   # recording a video: keep the Core blast and the end screen
		get_tree().quit()

func _clock() -> String:
	return "%d:%02d" % [int(time) / 60, int(time) % 60]

func _print_heroes() -> void:
	for h in heroes:
		print("   %s %-7s %-8s lvl %2d  K/D/A %d/%d/%d  cs %3d  dmgHero %6d  dmgTower %6d  taken %6d  items %d" % [Global.team_name(h.team), h.display_name, h.role, h.level, h.kills, h.deaths, h.assists, h.cs, int(h.st_hero), int(h.st_struct), int(h.st_taken), h.items.size()])

func _autotest_report(delta: float) -> void:
	report_t += delta
	if report_t >= 60.0:
		report_t = 0.0
		var alive := [0, 0]
		for s in structures:
			if not s.dead and s.kind == "tower":
				alive[s.team] += 1
		var minions := 0
		for u in units:
			if u.kind == "minion":
				minions += 1
		print("[autotest] %s kills %d:%d towers alive %d:%d minions %d units %d fps %d" % [_clock(), team_kills[0], team_kills[1], alive[0], alive[1], minions, units.size(), Engine.get_frames_per_second()])
		if Global.debug_lanes:
			var txt := ""
			for ln in ["top", "mid", "bot"]:
				var total: float = lane_cum[ln][lane_cum[ln].size() - 1]
				for tm in [0, 1]:
					var f = lane_front(tm, ln)
					var n := 0
					for u in units:
						if u.kind == "minion" and not u.dead and u.team == tm and u.lane == ln:
							n += 1
					txt += " %s%d:%d%%(%d)" % [ln, tm, int(lane_progress(ln, f.flat_pos(), tm) / total * 100.0) if f != null else -1, n]
					if f != null:
						txt += "@(%d,%d)wp%d tgt=%s" % [int(f.position.x), int(f.position.z), f.wp_i, f.target.kind if f.target != null and is_instance_valid(f.target) else "-"]
			print("[lanes]" + txt)
		if int(time) % 300 < 60:
			_print_heroes()
	if time > 45.0 * 60.0:
		print("[autotest] TIME LIMIT reached without a winner")
		_print_heroes()
		get_tree().quit()

# ------------------------------------------------------------------ v1.5 signals (pings)
const PING_INFO := {"attack": ["Attack!", Color(1.0, 0.4, 0.35)], "gather": ["Gather here!", Color(0.45, 0.8, 1.0)],
	"defend": ["Defend!", Color(0.5, 1.0, 0.6)], "retreat": ["Retreat!", Color(1.0, 0.85, 0.3)]}
var pings: Array = []       # {kind, pos, t, team, text}
var ping_ready := 0.0

func _unit_label(u) -> String:
	if u.kind == "hero" or u.kind == "monster":
		return str(u.display_name)
	if u.kind == "core":
		return "the Core"
	return "this tower" if u.kind == "tower" else ("the minions" if u.kind == "minion" else "this")

## Signal to your team. The player's signals make up to 2 nearby allied bots answer and help.
## v1.6 online: your ping is sent to the server and happens in every game when its turn comes.
func ping(kind: String, pos: Vector3, from, tgt = null) -> void:
	if from == player:
		if time < ping_ready:
			return
		ping_ready = time + 0.7
		if net_match != null:
			order("ping", [kind, pos, tgt])
			return
	do_ping(kind, pos, from, tgt)

func do_ping(kind: String, pos: Vector3, from, tgt = null) -> void:
	var text: String = PING_INFO[kind][0]
	if kind == "attack" and tgt != null:
		text = "Attack %s!" % _unit_label(tgt)
	elif kind == "defend" and tgt != null:
		text = "Defend %s!" % _unit_label(tgt)
	elif kind == "gather":
		if pos.distance_to(MapData.DRAKE_POS) < 12.0:
			text = "Gather at the Storm Drake!"
		elif pos.distance_to(MapData.COLOSSUS_POS) < 12.0:
			text = "Gather at the Colossus!"
	var col: Color = PING_INFO[kind][1]
	pings.append({"kind": kind, "pos": pos, "t": time, "team": from.team, "text": text})
	if from.is_human:
		_answer_ping(kind, pos, tgt, from)   # allied bots answer people's signals (in every game alike)
	if from.team != player.team:
		return
	var who: String = "You" if from == player else (from.owner_name if from.owner_name != "" else from.display_name)
	hud.feed("%s: %s" % [who, text], col)
	fx.ring(pos, 2.6, col, 1.2)
	fx.pillar(pos, 0.5, col, 5.0, 1.0)
	Global.sound("ping_retreat" if kind == "retreat" else "ping", null, -4.0, 0.0, 200)

func _answer_ping(kind: String, pos: Vector3, tgt, from) -> void:
	var cands: Array = []
	for h in heroes:
		if h != from and h.team == from.team and not h.dead and h.controller != null and h.controller.has_method("answer_call"):
			cands.append(h)
	cands.sort_custom(func(a, b): return a.flat_pos().distance_to(pos) < b.flat_pos().distance_to(pos))
	var n := 0
	for h in cands:
		if n >= 2:
			break
		if h.controller.answer_call(kind, pos, tgt):
			n += 1
			var hh = h
			var line: String = "Falling back!" if kind == "retreat" else ("On my way!" if hh.flat_pos().distance_to(pos) > 12.0 else "I'm here!")
			schedule(0.5 + 0.4 * n, func():
				if is_instance_valid(hh) and hh.team == player.team:
					hud.feed("%s: %s" % [hh.display_name, line], Global.team_color(hh.team).lightened(0.35)))

# ------------------------------------------------------------------ v1.5 surrender
var surrendered := -1         # team that gave up (-1 = none)
var enemy_surrender_check := 480.0

## How far team `t` is behind (kills, plus 4 per tower difference).
func behind_score(t: int) -> int:
	return (team_kills[1 - t] - team_kills[t]) + 4 * (team_towers[1 - t] - team_towers[t])

## Crushed enemy bots may give up after 8:00 (not in bot tests or Test Mode).
func _enemy_surrender() -> void:
	if Global.autotest or Global.practice or Global.online or game_over or time < enemy_surrender_check:
		return
	enemy_surrender_check = time + 60.0
	var et: int = 1 - player.team
	if behind_score(et) >= 14 and rng.randf() < 0.6:
		surrendered = et
		hud.kill_banner("ENEMY SURRENDERS", "The %s team gave up!" % Global.team_name(et), Color(1.0, 0.85, 0.35))
		schedule(2.0, func(): _end_game(player.team))

## v1.5 debug (--demo-extras, screenshots): pings at 3 s, and with --demo-death the player dies at 4 s.
var _demo_done := 0
func _demo_extras() -> void:
	if not "--demo-extras" in OS.get_cmdline_user_args():
		return
	if _demo_done == 0 and time > 3.0:
		_demo_done = 1
		var foe = null
		for h in heroes:
			if h.team != player.team:
				foe = h
		ping("gather", player.flat_pos() + Vector3(8, 0, -6), player)
		ping_ready = 0.0
		ping("attack", player.flat_pos() + Vector3(-6, 0, -9), player, foe)
		ping_ready = 0.0
		ping("retreat", player.flat_pos() + Vector3(10, 0, 4), player)
	if _demo_done == 1 and time > 3.5 and "--demo-perch" in OS.get_cmdline_user_args():
		_demo_done = 3
		for r in range(4, 40, 2):
			for k in 16:
				var d := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
				var p: Vector3 = player.flat_pos() + d * float(r)
				if _demo_done == 3 and nav.is_solid(p) and not nav.is_solid(p - d * 1.5):
					player.teleport(p - d * 1.5)
					Kits.try_perch(player, d)
					_demo_done = 4
	if _demo_done == 1 and time > 4.0 and "--demo-death" in OS.get_cmdline_user_args():
		_demo_done = 2
		var foes: Array = heroes.filter(func(h): return h.team != player.team)
		player.invulnerable = false
		player.take_damage(250.0, "phys", foes[0])
		player.take_damage(180.0, "magic", foes[1])
		player.take_damage(90.0, "true", foes[0])
		player.take_damage(9999.0, "magic", foes[2])

# ------------------------------------------------------------------ v1.6 orders (online-ready)
## Everything you tell your Protector to do goes through here. Offline it happens right away.
## Online it is sent to the server and happens in every game when its turn arrives (exec_order),
## and this returns whether it will probably work (for the click sound and hints).
func order(cmd: String, args := []) -> bool:
	if net_match == null:
		return exec_order(player, cmd, args)
	net_match.send(cmd, args)
	var p: Hero = player
	match cmd:
		"level": return p.can_level(int(args[0]))
		"cast":
			var t: String = p.ability(int(args[0]))["type"]
			return p.can_cast(int(args[0])) and (args[2] != null or not t in ["target", "target_dash", "flurry"])
		"buy": return p.can_buy(str(args[0])) == ""
		"sell": return int(args[0]) >= 0 and int(args[0]) < p.items.size()
	return true

## Carries out an order for hero `h`. Positions may come as Vector3 or (from the server) [x, z],
## units as nodes or net_ids.
func exec_order(h, cmd: String, a: Array) -> bool:
	if h == null or not is_instance_valid(h):
		return false
	match cmd:
		"move": h.cmd_move(_ov(a[0]))
		"attack":
			var u = _ou(a[0])
			if u != null:
				h.cmd_attack(u)
		"amove": h.cmd_attack_move(_ov(a[0]))
		"stop": h.cmd_stop()
		"recall": h.cmd_recall()
		"spell": return h.cmd_spell(int(a[0]), _ov(a[1]))
		"cast": return h.cmd_cast(int(a[0]), _ov(a[1]), _ou(a[2]))
		"qcast":
			var u2 = _ou(a[1])
			if u2 != null:
				h.queue_cast(int(a[0]), u2)
		"level": return h.level_ability(int(a[0]))
		"buy": return h.buy(str(a[0]))
		"sell": return h.sell(int(a[0]))
		"wasd":
			h.wasd_dir = _ov(a[0])
			if h.wasd_dir != Vector3.ZERO:
				h.wasd_dir = h.wasd_dir.normalized()
				h.cancel_recall()
		"ping": do_ping(str(a[0]), _ov(a[1]), h, _ou(a[2]))
		"left":
			# a player left the match: a bot plays their Protector from now on
			h.is_human = false
			h.controller = BotAIScript.new(h, self)
			var who: String = h.owner_name if h.owner_name != "" else h.display_name
			hud.feed("%s left the match - a bot plays %s now" % [who, h.display_name], Color(1, 0.75, 0.5))
	return true

func _ov(v) -> Vector3:
	if v is Vector3:
		return v
	if v is Array and v.size() >= 2:
		return Vector3(float(v[0]), 0.0, float(v[1]))
	return Vector3.ZERO

func _ou(v):
	if v == null:
		return null
	if v is Object:
		return v if is_instance_valid(v) else null
	return unit_by_id(v)

## v1.6 online: a short checksum of the match, the same in every game unless they went out of sync.
func sync_hash() -> String:
	var s := 0
	for h in heroes:
		s = (s * 31 + int(round(h.position.x * 100.0)) * 7 + int(round(h.position.z * 100.0)) * 13 + int(round(h.hp)) + int(h.gold) * 3) % 1000000007
	for st in structures:
		s = (s * 31 + int(round(st.hp))) % 1000000007
	return "%d:%d:%d" % [s, units.size(), int(round(time * 60.0))]
