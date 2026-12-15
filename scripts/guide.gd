extends Node
## v1.1 Hero Guides: a narrated tutorial "video" for one Protector, played live in Test Mode.
## Chapters: intro, passive, each ability, when they are strong, combos, and a summary.
## The Protector performs every step on the dummies while the sidebar explains it, a key cap
## pops up for each key "pressed", and the player can pause, skip, replay or take over.
## Started by practice.gd (start_guide) when Global.guide is set or from the Test Mode panel.
## The script for each Protector is in data/guides.gd.

var game
var practice
var pid: String = ""
var pd: Dictionary = {}
var gd: Dictionary = {}
var chapters: Array = []
var idx: int = 0
var gen: int = 0               # bumped whenever a chapter starts, so older coroutines stop
var finished: bool = false
var chapter_start: float = 0.0

var layer: CanvasLayer
var panel: PanelContainer
var title_l: Label
var sub_l: Label
var body_l: RichTextLabel
var chips: HBoxContainer
var chip_nodes: Array = []
var curve_view: CurveView
var dots: HBoxContainer
var pause_btn: Button
var key_pop: PanelContainer
var key_pop_l: Label
var key_pop_t: float = 0.0

## Bars for a role's damage and health in the early, mid and late game (from Hero.ROLE_CURVE).
class CurveView extends Control:
	var role := "vanguard"
	var phase := -1
	func _vals(stat: String) -> Array:
		var v: Array = Hero.ROLE_CURVE[role][stat]
		return [(v[0] + v[1]) * 0.5, (v[2] + v[3]) * 0.5, (v[4] + v[5]) * 0.5]
	func _draw() -> void:
		var font := get_theme_default_font()
		var names := ["Early", "Mid", "Late"]
		var rows := [["Damage", _vals("dmg"), Color(1.0, 0.55, 0.35)], ["Health", _vals("hp"), Color(0.45, 0.9, 0.5)]]
		var col_w := (size.x - 70.0) / 3.0
		for c in 3:
			var x := 70.0 + c * col_w
			if c == phase:
				draw_rect(Rect2(x + 2, 0, col_w - 4, size.y), Color(1, 0.85, 0.4, 0.16))
			draw_string(font, Vector2(x, 14), names[c], HORIZONTAL_ALIGNMENT_CENTER, col_w, 14, Color(1, 0.9, 0.6) if c == phase else Color(0.8, 0.85, 0.95))
		for r in 2:
			var row: Array = rows[r]
			var y := 18.0 + r * 32.0
			draw_string(font, Vector2(0, y + 20), row[0], HORIZONTAL_ALIGNMENT_LEFT, 66, 14, Color(0.85, 0.88, 0.95))
			for c in 3:
				var val: float = row[1][c]
				var x := 70.0 + c * col_w + 8.0
				var w := col_w - 16.0
				draw_rect(Rect2(x, y + 7, w, 17), Color(0, 0, 0, 0.35))
				draw_rect(Rect2(x, y + 7, w * clampf(val / 1.7, 0.05, 1.0), 17), row[2])
				draw_string(font, Vector2(x, y + 20), "x%.2f" % val, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(1, 1, 1))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pid = game.player.pid
	pd = Protectors.LIST[pid]
	gd = Guides.LIST.get(pid, {})
	game.player.guided = true
	game.camera_rig.zoom = 0.8
	_build_chapters()
	_build_ui()
	_play.call_deferred(clampi(Global.guide_step, 0, chapters.size() - 1))

# ------------------------------------------------------------------ chapters
func _build_chapters() -> void:
	chapters.clear()
	var info: Dictionary = Global.ROLE_INFO[pd["role"]]
	chapters.append({"kind": "intro", "title": "%s, %s" % [pd["name"], pd["title"]],
		"sub": "%s  -  %s" % [info["name"], info["lane_name"]],
		"body": "[i]%s[/i]\n\n%s\n\n[color=#ffd27f][b]How to win:[/b][/color] %s" % [pd["lore"], info["desc"], gd.get("how", "")]})
	var pas: Dictionary = pd["passive"]
	chapters.append({"kind": "passive", "title": "Passive: %s" % pas["name"], "sub": "Always on, no key needed",
		"body": "%s\n\n[color=#9fe0ff][b]In practice:[/b][/color] %s" % [pas["desc"], gd.get("passive", "")]})
	var tips: Array = gd.get("tips", ["", "", "", ""])
	for i in 4:
		var a: Dictionary = pd["abilities"][i]
		chapters.append({"kind": "ability", "slot": i, "title": ("Ultimate: " if i == 3 else "") + str(a["name"]), "sub": "",
			"body": "%s\n\n[color=#9fe0ff][b]Tip:[/b][/color] %s" % [a["desc"], tips[i]]})
	var st: Array = Guides.ROLE_STRONG[pd["role"]]
	chapters.append({"kind": "strong", "title": "When is %s strong?" % pd["name"], "sub": "Damage and health compared with other roles (x1.00 = normal)",
		"body": "[color=#ffd27f][b]Early (0-3 min):[/b][/color] %s\n[color=#ffd27f][b]Mid (3-7 min):[/b][/color] %s\n[color=#ffd27f][b]Late (8+ min):[/b][/color] %s" % [st[0], st[1], st[2]]})
	for c in gd.get("combos", []):
		chapters.append({"kind": "combo", "combo": c, "title": "Combo: %s" % c["name"], "sub": "", "body": c["desc"]})
	chapters.append({"kind": "outro", "title": "Your turn!", "sub": "Guide complete",
		"body": "[color=#ffd27f][b]Remember:[/b][/color] %s\n\nPress [b]Try it yourself[/b] to practise on these dummies (Test Mode tools come back), [b]Next Protector[/b] for another guide, or [b]Replay[/b] to watch a chapter again." % gd.get("how", "")})

func _play(i: int) -> void:
	gen += 1
	var g := gen
	idx = clampi(i, 0, chapters.size() - 1)
	finished = false
	_reset_scene()
	_show_chapter()
	chapter_start = game.time
	await _wait(0.9)
	if g != gen:
		return
	var ch: Dictionary = chapters[idx]
	await _demo(ch, g)
	if g != gen:
		return
	var read := clampf(_plain(str(ch["body"])).length() / 26.0, 4.5, 11.0)
	# abilities: if there is still reading time left, show the skill once more
	if ch["kind"] == "ability" and game.time - chapter_start < read - 4.0:
		await _wait(0.8)
		if g != gen:
			return
		_reset_scene()
		await _demo(ch, g)
		if g != gen:
			return
	while game.time - chapter_start < read:
		await _wait(0.2)
		if g != gen:
			return
	await _wait(1.2)
	if g != gen:
		return
	if idx < chapters.size() - 1:
		_play(idx + 1)
	else:
		finished = true

## Pausable wait (stops while the game is paused).
func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout

func _plain(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(s, "", true)

## Put the hero back at the start with full health, mana and cooldowns, and heal the dummies.
func _reset_scene() -> void:
	var p: Hero = game.player
	if p.dead:
		p.respawn()
	p.cmd_stop()
	p.teleport(game.nav.nearest_free(practice.CENTER - practice.dir_fwd * 11.0))
	p.face(practice.dir_fwd)
	p.hp = p.max_hp
	p.mana = p.max_mana
	for k in 4:
		p.ability_cd[k] = 0.0
	p.p_count = 0
	p.p_t = 0.0
	p.shields.clear()
	p.buffs.clear()
	# v1.4: back to the first stance, no open recasts, no traps
	p.form = 0
	Kits._apply_stance(p)
	for k in 4:
		p.recast_left[k] = 0
		p.recast_stage[k] = 0
	p.kit["traps"].clear()
	for d in practice.dummies:
		if is_instance_valid(d) and not d.dead:
			d.hp = d.max_hp
			d.shields.clear()
			if d.has_meta("hex_t"):
				d.remove_meta("hex_t")
	practice.phase_min = -1.0
	for h in game.heroes:
		h.curve_t = 0.0
	curve_view.phase = -1
	game.camera_rig.snap_to(p.flat_pos())

func _target(which := 1):
	var list: Array = practice.dummies
	if which < list.size() and is_instance_valid(list[which]) and not list[which].dead:
		return list[which]
	for d in list:
		if is_instance_valid(d) and not d.dead:
			return d
	return null

# ------------------------------------------------------------------ the demos
func _demo(ch: Dictionary, g: int) -> void:
	match str(ch["kind"]):
		"intro":
			await _approach(9.0, g)
			await _attack(2, g)
		"passive":
			await _passive_demo(g)
		"ability":
			await _ability_demo(int(ch["slot"]), g)
		"strong":
			for ph in 3:
				if g != gen:
					return
				practice.phase_min = [2.0, 5.0, 9.0][ph]
				for h in game.heroes:
					h.curve_t = 0.0
				curve_view.phase = ph
				curve_view.queue_redraw()
				game.hud.announce(["Early game", "Mid game", "Late game"][ph], Color(1, 0.85, 0.45), 1.6)
				if ph == 0:
					await _approach(game.player.get_range() + 0.5, g)
				game.player.cmd_attack(_target())
				await _wait(3.2)
			practice.phase_min = -1.0
			game.player.cmd_stop()
		"combo":
			await _run_steps(ch["combo"]["steps"], g, true)
		"outro":
			await _approach(game.player.get_range() + 0.5, g)
			await _attack(2, g)

func _ability_demo(slot: int, g: int) -> void:
	var a: Dictionary = game.player.ability(slot)
	var typ: String = a["type"]
	var rng := float(a.get("range", a.get("dist", 6.0)))
	match typ:
		"buff", "ammo":
			await _approach(game.player.get_range() + 0.5, g)
			await _cast(slot, "", g)
			await _attack(3, g)
		"aoe_self":
			await _approach(2.0, g)
			await _cast(slot, "", g)
			await _wait(0.8)
		"dash", "blink":
			if a.has("dmg") or a.has("empower"):
				await _approach(minf(rng, 8.0), g)
				await _cast(slot, "", g)
				await _attack(1, g)
			else:
				await _approach(5.0, g)
				await _cast(slot, "away", g)
		"stance":
			await _approach(game.player.get_range() + 0.5, g)
			await _cast(slot, "self", g)
			await _attack(2, g)
			await _cast(slot, "self", g)
			await _attack(1, g)
		"cone":
			await _approach(minf(rng, 5.0) - 0.5, g)
			await _cast(slot, "", g)
			await _wait(0.6)
		_:
			await _approach(clampf(rng * 0.7, 3.0, 13.0), g)
			await _cast(slot, "", g)
			await _wait(1.2 if a.has("delay") or a.has("ticks") else 0.6)
	# v1.4: show the recast too
	var tries := 0
	while g == gen and game.player.in_recast(slot) and tries < 3:
		tries += 1
		await _wait(0.35)
		await _cast(slot, "", g)
		await _wait(0.5)

func _passive_demo(g: int) -> void:
	var p: Hero = game.player
	match pid:
		"brakka":
			await _approach(3.0, g)
			game.hud.announce("Taking heavy damage...", Color(1, 0.6, 0.5), 1.2)
			await _wait(0.6)
			p.take_damage(p.max_hp * 0.7, "true", null)
			await _wait(2.5)
		"kaida":
			await _approach(2.0, g)
			await _attack(3, g)
			await _attack(3, g)
		"grit":
			await _approach(9.0, g)
			await _attack(5, g)
		"lyra":
			await _approach(9.0, g)
			await _attack(4, g)
			await _approach(4.0, g)
		"morwen":
			await _approach(9.0, g)
			await _cast(0, "", g)
			await _attack(1, g)
		"solis":
			await _approach(14.0, g)
			for s in [1, 0, 2, 0]:
				await _cast(s, "", g)
				if g != gen:
					return
				game.hud.announce("Astral Charge %d / 3" % p.p_count if p.p_count > 0 else "EMPOWERED spell!", Color(0.6, 0.85, 1.0), 0.9)
		"vex":
			await _approach(2.0, g)
			await _attack(1, g)
			var t = _target()
			if t != null:
				t.hp = t.max_hp * 0.12
				practice.last_hit_on[t] = game.time
			game.hud.announce("Below half health: +15% damage", Color(1, 0.5, 0.55), 1.4)
			p.ability_cd[0] = 6.0
			await _attack(2, g)
			if p.ability_cd[0] <= 0.0:
				game.hud.announce("Takedown! Pounce is ready again", Color(1, 0.5, 0.55), 1.6)
			await _wait(1.0)
		"thorne":
			# walk into the nearest brush with 55% health and watch the regen
			var best: Array = []
			var bd := 1e9
			for b in MapData.all_brush():
				var c := Vector3(b[0], 0, b[1])
				var d := c.distance_to(p.flat_pos())
				if d < bd:
					bd = d
					best = b
			if best.is_empty():
				return
			var c2 := Vector3(best[0], 0, best[1])
			var dirb := (p.flat_pos() - c2).normalized()
			p.teleport(game.nav.nearest_free(c2 + dirb * 7.0))
			game.camera_rig.snap_to(p.flat_pos())
			p.hp = p.max_hp * 0.55
			p.cmd_move(c2)
			await _wait(4.5)
		# v1.4 advanced Protectors
		"rhogar":
			await _approach(3.0, g)
			game.hud.announce("Low health = less damage taken", Color(1, 0.6, 0.5), 1.4)
			p.take_damage(p.max_hp * 0.6, "true", null)
			await _attack(3, g)
		"corsa":
			await _approach(8.0, g)
			await _cast(1, "", g)
			await _attack(1, g)
			game.hud.announce("Undertow wave!", Color(0.5, 0.85, 1.0), 1.0)
			await _wait(0.8)
		"ysolde", "faen":
			await _approach(3.0 if pid == "ysolde" else 9.0, g)
			await _attack(2, g)
			await _cast(1, "self", g)
			await _attack(2, g)
			await _cast(1, "self", g)
			await _attack(1, g)
		"veyl":
			await _approach(12.0, g)
			for s in [0, 2]:
				await _cast(s, "", g)
				await _wait(0.8)
			game.hud.announce("Rune Marks stack to 3, then detonate", Color(0.4, 0.95, 1.0), 1.4)
			p.ability_cd[0] = 0.0
			await _cast(0, "", g)
			await _wait(1.2)
		"lirael":
			p.hp = p.max_hp * 0.5
			await _approach(10.0, g)
			await _cast(0, "", g)
			game.hud.announce("Each hit on a Protector heals you", Color(1.0, 0.6, 0.75), 1.4)
			await _wait(1.5)
		"kestrel":
			await _approach(20.0, g)
			game.hud.announce("From far away: +35% damage", Color(1.0, 0.85, 0.3), 1.4)
			await _cast(0, "", g)
			await _wait(1.2)
		"selka":
			await _approach(5.0, g)
			await _cast(0, "", g)
			await _attack(1, g)
			game.hud.announce("Mark popped by an attack", Color(0.75, 0.85, 1.0), 1.2)
			await _cast(0, "", g)
			await _wait(0.6)
		"kaelen", "ryn":
			await _approach(2.0, g)
			await _attack(4, g)
		"azhar":
			await _approach(9.0, g)
			await _attack(6, g)
		"tamsin":
			await _approach(9.0, g)
			await _cast(0, "side", g)
			await _attack(1, g)
			game.hud.announce("Loaded Round: longer range, more damage", Color(1.0, 0.6, 0.3), 1.4)
			await _attack(2, g)
		_:
			await _approach(3.0, g)
			await _attack(3, g)

func _run_steps(steps: Array, g: int, show_chips: bool) -> void:
	for si in steps.size():
		if g != gen:
			return
		var st: Array = steps[si]
		if show_chips:
			_highlight_chip(si)
		match str(st[0]):
			"approach":
				await _approach(float(st[1]), g)
			"cast":
				await _cast(int(st[1]), str(st[2]) if st.size() > 2 else "", g)
			"attack":
				await _attack(int(st[1]), g)
			"low":
				var t = _target()
				if t != null:
					t.hp = t.max_hp * float(st[1])
					practice.last_hit_on[t] = game.time
			"wait":
				await _wait(float(st[1]))
	if show_chips:
		_highlight_chip(-1)

func _approach(m: float, g: int) -> void:
	var p: Hero = game.player
	var t = _target()
	if t == null or g != gen:
		return
	var dir: Vector3 = p.flat_pos() - t.flat_pos()
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = -practice.dir_fwd
	var spot: Vector3 = game.nav.nearest_free(t.flat_pos() + dir.normalized() * m)
	if spot.distance_to(p.flat_pos()) > 0.8:
		p.cmd_move(spot)
		var tt := 0.0
		while p.flat_pos().distance_to(spot) > 0.8 and tt < 4.0:
			await _wait(0.1)
			tt += 0.1
			if g != gen:
				return
		p.cmd_stop()
	p.face(t.flat_pos() - p.flat_pos())

func _cast(slot: int, mode: String, g: int) -> void:
	var p: Hero = game.player
	var t = _target(2 if mode == "next" else 1)
	if t == null or g != gen:
		return
	var a: Dictionary = p.ability(slot)
	var typ: String = a["type"]
	var fwd: Vector3 = t.flat_pos() - p.flat_pos()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else practice.dir_fwd
	var aim: Vector3 = t.flat_pos()
	match mode:
		"away":
			aim = p.flat_pos() - fwd * 8.0
		"side":
			aim = p.flat_pos() + fwd.cross(Vector3.UP) * 6.0
		"self":
			aim = p.flat_pos()
	if typ == "buff" or typ == "aoe_self":
		aim = p.flat_pos()
	elif typ == "blink" and mode == "":
		aim = t.flat_pos() - fwd * 1.5
	p.ability_cd[slot] = 0.0
	p.mana = p.max_mana
	_key_pop(slot)
	if typ in ["target", "target_dash", "flurry"]:
		p.queue_cast(slot, t)
	else:
		p.cmd_cast(slot, aim, t)
	await _wait(0.15)
	var tt := 0.0
	while (p.dashing or p.pending_slot != -1) and tt < 3.0:
		await _wait(0.1)
		tt += 0.1
		if g != gen:
			return
	p.pending_slot = -1
	await _wait(0.3)

func _attack(n: int, g: int) -> void:
	var p: Hero = game.player
	var t = _target()
	if t == null or g != gen:
		return
	var start: int = p.attacks_landed
	p.cmd_attack(t)
	var tt := 0.0
	while p.attacks_landed < start + n and tt < 2.5 + n * 2.0:
		await _wait(0.05)
		tt += 0.05
		if g != gen:
			return
		if not is_instance_valid(t) or t.dead:
			break
	p.cmd_stop()

# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	panel = PanelContainer.new()
	panel.theme = UITheme.get_theme()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(14))
	panel.position = Vector2(10.0, 300.0)   # left side: the dummies are always up and to the right
	panel.custom_minimum_size = Vector2(440, 0)
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var head := Label.new()
	head.text = "HERO GUIDE  -  %s" % str(pd["name"]).to_upper()
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	v.add_child(head)
	dots = HBoxContainer.new()
	dots.add_theme_constant_override("separation", 3)
	v.add_child(dots)
	for i in chapters.size():
		var b := Button.new()
		b.text = str(i + 1)
		b.custom_minimum_size = Vector2(36, 26)
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(chapters[i]["title"])
		var ii := i
		b.pressed.connect(func(): _jump(ii))
		dots.add_child(b)
	title_l = UITheme.title("", 24, UITheme.GOLD_BRIGHT)
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_l.custom_minimum_size = Vector2(410, 0)
	v.add_child(title_l)
	sub_l = Label.new()
	sub_l.add_theme_font_size_override("font_size", 14)
	sub_l.add_theme_color_override("font_color", Color(0.62, 0.88, 1.0))
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.custom_minimum_size = Vector2(410, 0)
	v.add_child(sub_l)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 4)
	v.add_child(chips)
	curve_view = CurveView.new()
	curve_view.role = pd["role"]
	curve_view.custom_minimum_size = Vector2(410, 82)
	v.add_child(curve_view)
	body_l = RichTextLabel.new()
	body_l.bbcode_enabled = true
	body_l.fit_content = true
	body_l.scroll_active = false
	body_l.custom_minimum_size = Vector2(410, 0)
	body_l.add_theme_font_size_override("normal_font_size", 15)
	body_l.add_theme_font_size_override("bold_font_size", 15)
	body_l.add_theme_font_size_override("italics_font_size", 15)
	v.add_child(body_l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)
	row.add_child(_btn("< Prev", 96, func(): _jump(idx - 1)))
	pause_btn = _btn("Pause", 96, _toggle_pause)
	row.add_child(pause_btn)
	row.add_child(_btn("Next >", 96, func(): _jump(idx + 1)))
	row.add_child(_btn("Replay", 96, func(): _jump(idx)))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	v.add_child(row2)
	row2.add_child(_btn("Try it yourself", 148, take_over))
	row2.add_child(_btn("Next Protector", 148, _next_hero))
	row2.add_child(_btn("Exit", 92, func():
		Global.guide = ""
		game.hud._to_menu()))
	# key cap that pops up for every key the guide "presses"
	key_pop = PanelContainer.new()
	key_pop.add_theme_stylebox_override("panel", UITheme.box(Color(0.08, 0.09, 0.14, 0.92), Color(1, 0.85, 0.45), 10, 2, 12.0))
	key_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pop.modulate.a = 0.0
	layer.add_child(key_pop)
	key_pop_l = Label.new()
	key_pop_l.add_theme_font_size_override("font_size", 28)
	key_pop_l.add_theme_color_override("font_color", Color(1, 0.92, 0.65))
	key_pop.add_child(key_pop_l)

func _btn(text: String, w: float, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 32)
	b.add_theme_font_size_override("font_size", 15)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Global.sound("click", null, -6.0, 0.0)
		fn.call())
	return b

func _chip(text: String, gold := true) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UITheme.box(Color(0.12, 0.13, 0.2), Color(1, 0.85, 0.45) if gold else Color(0.5, 0.6, 0.8), 6, 2, 5.0, 0))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	c.add_child(l)
	return c

func _show_chapter() -> void:
	var ch: Dictionary = chapters[idx]
	title_l.text = str(ch["title"])
	var sub: String = str(ch["sub"])
	if ch["kind"] == "ability":
		var p: Hero = game.player
		var s: int = int(ch["slot"])
		var r: int = maxi(1, p.ability_ranks[s])
		sub = "Key %s  -  Cooldown %.0f s  -  Mana %d" % [Global.key_label("ability%d" % (s + 1)), p.ability_cooldown(s, r), int(p.ability_mana(s))]
	sub_l.text = sub
	sub_l.visible = sub != ""
	body_l.text = str(ch["body"])
	curve_view.visible = ch["kind"] == "strong"
	curve_view.phase = -1
	curve_view.queue_redraw()
	for c in chips.get_children():
		chips.remove_child(c)   # not just queue_free: the count below must start at 0
		c.queue_free()
	chip_nodes.clear()
	chips.visible = ch["kind"] == "combo"
	if ch["kind"] == "combo":
		var steps: Array = ch["combo"]["steps"]
		for st in steps:
			var node = null
			match str(st[0]):
				"cast":
					node = _chip(Global.key_label("ability%d" % (int(st[1]) + 1)))
					node.tooltip_text = str(game.player.ability(int(st[1]))["name"])
				"attack":
					node = _chip("Attack" + (" x%d" % int(st[1]) if int(st[1]) > 1 else ""), false)
			if node != null:
				if chips.get_child_count() > 0:
					var arrow := Label.new()
					arrow.text = ">"
					arrow.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
					chips.add_child(arrow)
				chips.add_child(node)
			chip_nodes.append(node)
	for i in dots.get_child_count():
		var b: Button = dots.get_child(i)
		b.modulate = Color(1.0, 0.85, 0.4) if i == idx else (Color(0.75, 0.8, 0.9) if i < idx else Color(0.55, 0.58, 0.65))
	panel.reset_size()
	panel.reset_size.call_deferred()   # again after the new text has been laid out

func _highlight_chip(i: int) -> void:
	for k in chip_nodes.size():
		var n = chip_nodes[k]
		if n != null and is_instance_valid(n):
			n.modulate = Color(1.4, 1.25, 0.7) if k == i else (Color(1, 1, 1) if i == -1 else Color(0.7, 0.7, 0.75))

func _key_pop(slot: int) -> void:
	key_pop_l.text = "[%s]  %s" % [Global.key_label("ability%d" % (slot + 1)), game.player.ability(slot)["name"]]
	key_pop.reset_size()
	var w: float = game.hud.overlay.size.x - 460.0
	key_pop.position = Vector2(460.0 + (w - key_pop.size.x) * 0.5, game.hud.overlay.size.y * 0.7)
	key_pop.modulate.a = 1.0
	key_pop_t = 1.3

func _process(delta: float) -> void:
	_frame_camera()
	if key_pop_t > 0.0 and not get_tree().paused:
		key_pop_t -= delta
		key_pop.modulate.a = clampf(key_pop_t / 0.4, 0.0, 1.0)

## Keep both the Protector and the target dummy in view, shifted right of the sidebar.
func _frame_camera() -> void:
	var p: Hero = game.player
	var t = _target()
	var c: Vector3 = p.flat_pos()
	if t != null and t.flat_pos().distance_to(c) < 22.0:
		c = (c + t.flat_pos()) * 0.5
	game.camera_rig.peek = c - Vector3(5.0, 0, 0)

func _jump(i: int) -> void:
	if i < 0 or i >= chapters.size():
		return
	if get_tree().paused:
		_toggle_pause()
	_play(i)

func _toggle_pause() -> void:
	var now := not get_tree().paused
	get_tree().paused = now
	if not now and game.hud.pause_panel.visible:
		game.hud.pause_panel.visible = false
	pause_btn.text = "Play" if now else "Pause"

func _next_hero() -> void:
	var ids: Array = Protectors.LIST.keys()
	var nid: String = ids[(ids.find(pid) + 1) % ids.size()]
	Global.guide = nid
	Global.player_protector = nid
	Global.player_role = Protectors.LIST[nid]["role"]
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/game.tscn")

## Hand control back to the player: the guide closes and the Test Mode panel returns.
func take_over() -> void:
	gen += 1
	if get_tree().paused:
		get_tree().paused = false
	Global.guide = ""
	var p: Hero = game.player
	p.guided = false
	p.cmd_stop()
	practice.phase_min = -1.0
	game.camera_rig.zoom = Global.role_zoom(p.role)
	game.camera_rig.peek = null
	game.hud.announce("Your turn! Try the combos on the dummies.", Color(1, 0.9, 0.5), 2.5)
	practice.end_guide()

func is_over(mp: Vector2) -> bool:
	return panel != null and panel.visible and panel.get_global_rect().has_point(mp)
