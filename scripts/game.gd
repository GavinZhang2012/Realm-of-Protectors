extends Node3D
## The match: builds the map, spawns everything, runs waves / camps / rewards and decides the winner.

const HUDScript := preload("res://scripts/hud.gd")
const PlayerInputScript := preload("res://scripts/player_input.gd")
const BotAIScript := preload("res://scripts/bot_ai.gd")
const ROLE_LANE := {"vanguard": "top", "arcanist": "mid", "stalker": "jungle", "ranger": "bot"}
const FIRST_WAVE := 10.0
const WAVE_EVERY := 25.0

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
var first_blood: bool = false
var lane_cum: Dictionary = {}    # lane -> cumulative lengths along LANES (blue -> red)
var report_t: float = 0.0
var vision_t: float = 0.0

func _ready() -> void:
	randomize()
	Engine.time_scale = 1.0
	nav = NavGrid.new()
	_build_environment()
	_build_map()
	fx = FX.new()
	fx.game = self
	add_child(fx)
	_prepare_lanes()
	_spawn_structures()
	_setup_camps()
	_spawn_heroes()
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.follow = player
	camera_rig.snap_to(player.flat_pos())
	hud = HUDScript.new()
	hud.game = self
	add_child(hud)
	player_input = PlayerInputScript.new()
	player_input.game = self
	add_child(player_input)
	hud.announce("Welcome to the Realm. Minions spawn in %d seconds!" % int(FIRST_WAVE), Color(1, 0.95, 0.7), 3.0)
	if Global.autotest:
		print("[autotest] player = %s (%s)" % [player.display_name, player.role])
	if Global.uitest:
		var tst = load("res://scripts/ui_test.gd").new()
		tst.game = self
		add_child(tst)

# ================================================================== world building
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.16, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.75)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = Global.shadows
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _flat_box(center: Vector3, size: Vector3, rot_y: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.box(size)
	mi.material_override = Models.mat(c, 0.0, 0.95)
	mi.position = center
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _flat_disc(center: Vector3, r: float, c: Color, rough := 0.95) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.cyl(r, r, 0.04, 32)
	mi.material_override = Models.mat(c, 0.0, rough)
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## A flat strip from a to b with round ends (lanes, river).
func _strip(a: Vector3, bb: Vector3, width: float, y: float, c: Color, rough := 0.95) -> void:
	var mid := (a + bb) * 0.5
	var d := bb - a
	var box := _flat_box(Vector3(mid.x, y, mid.z), Vector3(width, 0.04, d.length()), atan2(d.x, d.z), c)
	box.material_override = Models.mat(c, 0.0, rough)
	_flat_disc(Vector3(a.x, y, a.z), width * 0.5, c, rough)
	_flat_disc(Vector3(bb.x, y, bb.z), width * 0.5, c, rough)

func _build_map() -> void:
	var lim := MapData.MAP_LIMIT
	var cr := MapData.CORNER_R
	# dark forest floor outside, rounded grass play area inside
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	ground.mesh = pm
	ground.material_override = Models.mat(Color(0.08, 0.15, 0.07), 0.0, 1.0)
	add_child(ground)
	var grass := Color(0.16, 0.3, 0.13)
	_flat_box(Vector3(0, 0.005, 0), Vector3(lim * 2.0 + 6.0, 0.02, (lim - cr) * 2.0), 0.0, grass)
	_flat_box(Vector3(0, 0.005, 0), Vector3((lim - cr) * 2.0, 0.02, lim * 2.0 + 6.0), 0.0, grass)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_flat_disc(Vector3(sx * (lim - cr), 0.005, sz * (lim - cr)), cr + 3.0, grass, 1.0)
	# river along the diagonal z = x, between the two lane bends, with sandy banks
	var r0 := Vector3(-55, 0, -55)
	var r1 := Vector3(55, 0, 55)
	_strip(r0, r1, 17.0, 0.015, Color(0.3, 0.27, 0.18))
	_strip(r0, r1, 12.5, 0.02, Color(0.11, 0.25, 0.32), 0.15)
	_strip(r0, r1, 6.0, 0.025, Color(0.14, 0.32, 0.4), 0.1)
	for i in 26:
		var tpos := r0.lerp(r1, randf())
		var side := Vector3(1, 0, -1).normalized() * randf_range(-5.5, 5.5)
		var lily := _flat_disc(tpos + side + Vector3(0, 0.035, 0), randf_range(0.4, 0.9), Color(0.2, 0.42, 0.18))
		lily.scale.y = 0.5
	for i in 30:
		var bpos := r0.lerp(r1, randf())
		var bank := Vector3(1, 0, -1).normalized() * (7.5 + randf() * 1.5) * (1.0 if randf() < 0.5 else -1.0)
		var rk := MeshInstance3D.new()
		rk.mesh = Models.sphere(randf_range(0.35, 0.8), 7)
		rk.material_override = Models.mat(Color(0.4, 0.38, 0.34), 0.0, 1.0)
		rk.position = bpos + bank + Vector3(0, 0.1, 0)
		rk.scale = Vector3(1.0, 0.55, 1.0)
		add_child(rk)
	# lanes (rounded joints)
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		for i in range(pts.size() - 1):
			_strip(pts[i], pts[i + 1], 12.0, 0.035, Color(0.36, 0.3, 0.2))
		for i in range(pts.size() - 1):
			_strip(pts[i], pts[i + 1], 8.0, 0.04, Color(0.42, 0.35, 0.24))
	# bases
	for t in [0, 1]:
		var cp := MapData.core_pos(t)
		var plat := MeshInstance3D.new()
		plat.mesh = Models.cyl(16, 16, 0.1, 40)
		plat.material_override = Models.mat(Color(0.33, 0.33, 0.35), 0.0, 0.9)
		plat.position = Vector3(cp.x, 0.05, cp.z)
		add_child(plat)
		var fp := MapData.fountain_pos(t)
		var f := MeshInstance3D.new()
		f.mesh = Models.cyl(MapData.FOUNTAIN_RADIUS, MapData.FOUNTAIN_RADIUS, 0.12, 40)
		f.material_override = Models.mat(Global.team_color(t).darkened(0.35), 0.3, 0.6)
		f.position = Vector3(fp.x, 0.08, fp.z)
		add_child(f)
		var pool := MeshInstance3D.new()
		pool.mesh = Models.cyl(3.5, 4.0, 0.8, 24)
		pool.material_override = Models.mat(Global.team_color(t).lightened(0.3), 1.2)
		pool.position = Vector3(fp.x, 0.4, fp.z)
		add_child(pool)
	# walls
	var rock := Color(0.42, 0.4, 0.37)
	var tree_tf: Array = []
	for w in MapData.all_walls():
		var cx: float = w[0]
		var cz: float = w[1]
		var sx: float = w[2]
		var sz: float = w[3]
		# rounded rock wall: a row of overlapping boulders along the long side
		var long_x := sx >= sz
		var length := maxf(sx, sz)
		var thick := minf(sx, sz)
		var k := maxi(1, int(ceil(length / thick)))
		for j in k:
			var off := -length * 0.5 + thick * 0.5 + (length - thick) * (float(j) / maxf(1.0, k - 1.0) if k > 1 else 0.5)
			var bp := Vector3(cx + (off if long_x else 0.0), 0, cz + (0.0 if long_x else off))
			var rh := randf_range(2.4, 3.4)
			var mi := MeshInstance3D.new()
			mi.mesh = Models.cyl(thick * 0.5, thick * 0.62, rh, 9)
			mi.material_override = Models.mat(rock.lerp(Color(0.33, 0.31, 0.28), randf()), 0.0, 1.0)
			mi.position = bp + Vector3(0, rh * 0.5, 0)
			mi.rotation.y = randf() * TAU
			add_child(mi)
			var cap := MeshInstance3D.new()
			cap.mesh = Models.sphere(thick * 0.5, 9)
			cap.material_override = mi.material_override
			cap.position = bp + Vector3(0, rh, 0)
			cap.scale = Vector3(1, 0.45, 1)
			add_child(cap)
		nav.block_rect(cx, cz, sx, sz)
		# trees on top of the wall
		var nx := maxi(1, int(sx / 3.0))
		var nz := maxi(1, int(sz / 3.0))
		for ix in nx:
			for iz in nz:
				var px := cx - sx * 0.5 + (ix + 0.5) * sx / nx + randf_range(-0.4, 0.4)
				var pz := cz - sz * 0.5 + (iz + 0.5) * sz / nz + randf_range(-0.4, 0.4)
				tree_tf.append(Vector4(px, 2.6, pz, randf_range(0.6, 0.95)))
	nav.block_outside()
	# forest around the rounded edge of the map
	var x := -110.0
	while x <= 110.0:
		var z := -110.0
		while z <= 110.0:
			var tx := x + randf_range(-1.5, 1.5)
			var tz := z + randf_range(-1.5, 1.5)
			if not MapData.inside(tx, tz, -3.5):
				tree_tf.append(Vector4(tx, 0.0, tz, randf_range(0.9, 1.6)))
			z += 5.5
		x += 5.5
	_build_trees(tree_tf)

func _build_trees(list: Array) -> void:
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = Models.cyl(0.35, 0.45, 2.0, 6)
	trunk_mm.instance_count = list.size()
	var leaf_mm := MultiMesh.new()
	leaf_mm.transform_format = MultiMesh.TRANSFORM_3D
	leaf_mm.mesh = Models.cyl(0.0, 2.2, 4.5, 7)
	leaf_mm.instance_count = list.size()
	for i in list.size():
		var v: Vector4 = list[i]
		var s := v.w
		var bs := Basis().scaled(Vector3(s, s, s))
		trunk_mm.set_instance_transform(i, Transform3D(bs, Vector3(v.x, v.y + 1.0 * s, v.z)))
		leaf_mm.set_instance_transform(i, Transform3D(bs, Vector3(v.x, v.y + 4.0 * s, v.z)))
	var t1 := MultiMeshInstance3D.new()
	t1.multimesh = trunk_mm
	t1.material_override = Models.mat(Color(0.4, 0.28, 0.18))
	add_child(t1)
	var t2 := MultiMeshInstance3D.new()
	t2.multimesh = leaf_mm
	t2.material_override = Models.mat(Color(0.16, 0.36, 0.18))
	add_child(t2)

func _prepare_lanes() -> void:
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		var cum: Array = [0.0]
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + (pts[i] as Vector3).distance_to(pts[i - 1]))
		lane_cum[lane] = cum

func add_unit(u) -> void:
	add_child(u)
	units.append(u)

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
		by_key["base3"].requires_any = [by_key["top2"], by_key["mid2"], by_key["bot2"]]
		var c := Structure.new()
		c.init_structure(self, t, "core", "base", 4)
		c.position = MapData.core_pos(t)
		c.requires = [by_key["base3"]]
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
	for t in [0, 1]:
		var i := 0
		for role in Global.ROLES:
			var pid: String
			var options: Array = Protectors.for_role(role)
			if t == 0 and role == Global.player_role:
				pid = Global.player_protector if Protectors.LIST.has(Global.player_protector) else options[0]
			elif role == Global.player_role and options.size() > 1:
				options.erase(Global.player_protector)
				pid = options[randi() % options.size()]
			else:
				pid = options[randi() % options.size()]
			var h := Hero.new()
			h.init_hero(self, t, pid, ROLE_LANE[role])
			var fp := MapData.fountain_pos(t)
			var a := i * PI / 2.0 + PI / 4.0
			h.position = fp + Vector3(cos(a) * 4.0, 0, sin(a) * 4.0)
			if t == 0 and role == Global.player_role:
				player = h
				h.is_player = true
				if Global.autotest:
					h.controller = BotAIScript.new(h, self)
			else:
				h.controller = BotAIScript.new(h, self)
			if t == 1:
				h.dmg_mult = [0.85, 1.0, 1.12][Global.difficulty]
				h.gold_mult = [0.85, 1.0, 1.15][Global.difficulty]
			if h.controller != null:
				h.auto_level()
			elif Global.auto_level:
				h.auto_level()
			add_unit(h)
			heroes.append(h)
			i += 1

# ================================================================== main loop
func _process(delta: float) -> void:
	if game_over:
		return
	time += delta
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
			var pts: Array = m.lane_pts
			var dir: Vector3 = (pts[1] - pts[0]).normalized()
			m.position = pts[0] + dir * 7.0 + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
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
		if u.dead or u.team == h.team or u.untargetable or not u.visible:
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

## Simple vision: enemies are only shown when one of your units can see them.
func _update_vision() -> void:
	var pt: int = player.team
	var eyes: Array = []
	for u in units:
		if not u.dead and u.team == pt:
			var r := 13.0
			if u.kind == "hero" or u.structure:
				r = 18.0
			eyes.append([u.flat_pos(), r])
	for u in units:
		if u.team == pt:
			continue
		if u.kind == "hero" and u.dead:
			u.visible = false
			continue
		if u.structure:
			u.visible = true
			continue
		var seen := false
		var p: Vector3 = u.flat_pos()
		for e in eyes:
			if p.distance_to(e[0]) <= e[1]:
				seen = true
				break
		u.visible = seen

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
		var score := d - (3.0 if u.kind == "hero" else 0.0)
		if score < bs:
			bs = score
			best = u
	return best

## Unit under a screen position (for clicking).
func unit_at_screen(screen: Vector2, exclude_team: int = -99):
	var cam: Camera3D = camera_rig.cam
	var best = null
	var bd := 1e9
	for u in units:
		if u.dead or u.team == exclude_team or not u.visible:
			continue
		var top: Vector3 = u.position + Vector3(0, u.bar_height * 0.45, 0)
		if cam.is_position_behind(top):
			continue
		var sp := cam.unproject_position(top)
		var sp_feet := cam.unproject_position(u.position)
		var rad := maxf(26.0, absf(sp.y - sp_feet.y) * 0.9)
		var d := sp.distance_to(screen)
		if d < rad and d < bd:
			bd = d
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
		for s in structures:
			if s.team == team and not s.dead and s.lane == "base":
				return s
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
	p.width = width
	p.pierce = pierce
	p.heroes_first = heroes_first
	p.on_hit = cb
	p.make_mesh(color, maxf(0.35, width * 0.45))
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
				if kh.role == "stalker":
					kh.heal(kh.max_hp * 0.06)   # Stalker passive: feed on the hunt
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
			if victim.streak >= 3:
				announce_all("Shutdown! %s ended %s's streak (+%dg)" % [_hname(kh) if kh != null else "The Realm", victim.display_name, bounty], Color(1, 0.8, 0.3))
			victim.streak = 0
			if not first_blood and kh != null:
				first_blood = true
				bounty += 100
				announce_all("First Blood!", Color(1, 0.3, 0.3))
			var assist_list: Array = victim.assist_heroes()
			if kh != null and kh.team != victim.team:
				kh.kills += 1
				kh.streak += 1
				kh.add_gold(bounty)
				feed("%s  slew  %s" % [_hname(kh), _hname(victim)], Global.team_color(kh.team))
				if kh.streak == 3:
					announce_all("%s is on a killing spree!" % kh.display_name, Global.team_color(kh.team))
			else:
				var by := "a tower" if killer != null and is_instance_valid(killer) and killer.kind == "tower" else "the Realm"
				if killer != null and is_instance_valid(killer) and killer.kind == "minion":
					by = "minions"
				if killer != null and is_instance_valid(killer) and killer.kind == "monster":
					by = killer.display_name
				feed("%s was slain by %s" % [_hname(victim), by], Color(0.8, 0.8, 0.8))
			for a in assist_list:
				if a != kh and a.team != victim.team:
					a.assists += 1
					a.add_gold(bounty * 0.5)
			_share_xp(victim, 140.0 + 30.0 * victim.level, 24.0)
			if victim == player:
				hud.announce("You have been slain!  Respawning in %d" % int(ceil(victim.respawn_t)), Color(1, 0.35, 0.35), 2.5)
			elif kh == player:
				hud.announce("You slew %s!" % victim.display_name, Color(1, 0.85, 0.3), 2.0)
			fx.burst(victim.position + Vector3(0, 1.2, 0), Global.team_color(victim.team), 2.0)
		"tower":
			team_towers[1 - victim.team] += 1
			for h in heroes:
				if h.team != victim.team:
					h.add_gold(125)
			if kh != null:
				kh.add_gold(100)
			announce_all("%s %s destroyed!" % [Global.team_name(victim.team), victim.display_name], Global.team_color(1 - victim.team))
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

func announce_all(text: String, c: Color) -> void:
	if hud:
		hud.announce(text, c, 2.5)
		hud.feed(text, c)

func _remove_unit(u) -> void:
	units.erase(u)
	fx.burst(u.position + Vector3(0, 1.0, 0), Color(0.9, 0.9, 0.9), 0.8)
	u.queue_free()

func _destroy_structure(s) -> void:
	units.erase(s)
	fx.blast(s.flat_pos(), 5.0, Global.team_color(s.team))
	if s.model:
		s.model.queue_free()
		s.model = null
	var rubble := Node3D.new()
	for i in 6:
		Models.part(rubble, Models.box(Vector3(1.2, 0.8, 1.0) * randf_range(0.6, 1.4)), Color(0.45, 0.43, 0.4),
			Vector3(randf_range(-2, 2), 0.4, randf_range(-2, 2)), Vector3(randf() * 40, randf() * 90, randf() * 40))
	s.add_child(rubble)

func _end_game(win_team: int) -> void:
	if game_over:
		return
	game_over = true
	winner = win_team
	Engine.time_scale = 1.0
	Global.result = {"win": win_team == player.team, "time": time}
	camera_rig.follow = null
	camera_rig.locked = false
	camera_rig.snap_to(cores[1 - win_team].flat_pos())
	fx.blast(cores[1 - win_team].flat_pos(), 12.0, Color(1, 1, 1))
	hud.show_end(win_team == player.team)
	if Global.autotest:
		print("[autotest] GAME OVER at %s - winner %s - kills %d:%d - towers %d:%d" % [_clock(), Global.team_name(win_team), team_kills[0], team_kills[1], team_towers[0], team_towers[1]])
		_print_heroes()
		get_tree().quit()

func _clock() -> String:
	return "%d:%02d" % [int(time) / 60, int(time) % 60]

func _print_heroes() -> void:
	for h in heroes:
		print("   %s %-7s %-8s lvl %2d  K/D/A %d/%d/%d  cs %3d  gold %5d  items %s" % [Global.team_name(h.team), h.display_name, h.role, h.level, h.kills, h.deaths, h.assists, h.cs, int(h.gold), str(h.items)])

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
