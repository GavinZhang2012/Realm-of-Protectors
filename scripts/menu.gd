extends Control
## Main menu: title screen -> PLAY (Training / Normal / Ranked) -> lane + Protector -> start.
## Behind the menu a slowly orbiting camera shows the Azure base, built with the real world builder.

var screen_root: Control
var role_buttons: Dictionary = {}     # lane buttons in the picker's sidebar
var hero_grid: GridContainer          # the chosen lane's Protectors
var pick_mode := "normal"             # what the picker is for: normal, ranked or training
var pick_name: Label
var pick_sub: Label
var pick_rating: RatingView
var detail_label: RichTextLabel
var selected_role: String = ""
var selected_protector: String = ""
var backdrop: Node3D
var cam: Camera3D
var orbit: float = 0.6
var shade: ColorRect
var ability_row: HBoxContainer
var skin_row: VBoxContainer

## Paints one vector icon (scripts/visuals/icons.gd).
class IconView extends Control:
	var key := ""
	var bg := Color(0, 0, 0, 0)
	func _draw() -> void:
		Icons.draw_icon(self, key, Rect2(Vector2.ZERO, size), bg)

func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if Global.autotest or Global.start_now:
		Global.start_now = false
		_start.call_deferred()
		return
	theme = UITheme.get_theme()
	_build_backdrop()
	shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0.02, 0.03, 0.06, 0.25)
	add_child(shade)
	_main_screen()
	# v1.5: after a match - Play Again starts the same setup, or open the match history
	var goto := Global.menu_goto
	Global.menu_goto = ""
	Global.online = false
	Global.net.match_started.connect(_on_online_match)   # v1.6: the room's host pressed Start
	if goto == "history":
		_profile_screen("history")
	elif goto == "online":
		_online_screen()
	elif goto == "replay":
		_start()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menushot="):
			if "--online" in OS.get_cmdline_user_args():
				_online_screen()   # v1.6
			elif "--settings" in OS.get_cmdline_user_args():
				_settings_screen()
			elif "--profile" in OS.get_cmdline_user_args():
				for tb in ["info", "history", "honors"]:
					if ("--tab=" + tb) in OS.get_cmdline_user_args():
						_profile_screen(tb)
			elif "--loadout" in OS.get_cmdline_user_args():
				selected_role = Global.player_role
				selected_protector = Global.player_protector
				_loadout_screen()
			elif "--loading" in OS.get_cmdline_user_args():
				LoadingScreen.open(get_tree(), Protectors.pick_lineup(Global.player_protector, Global.player_role, "--lp" in OS.get_cmdline_user_args()), "Test Mode  -  practice on dummies" if "--lp" in OS.get_cmdline_user_args() else "Single Player vs Bots  -  4 vs 4  -  Normal")
			elif "--modes" in OS.get_cmdline_user_args():
				_play_screen()
			elif "--ranked" in OS.get_cmdline_user_args():
				pick_mode = "ranked"
				_setup_screen()
			elif "--training" in OS.get_cmdline_user_args():
				_training_screen()
			elif "--guides" in OS.get_cmdline_user_args():
				_guides_screen()
			elif "--skins" in OS.get_cmdline_user_args():
				_skins_screen()
			elif Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--gallery=")):
				for g in OS.get_cmdline_user_args():
					if g.begins_with("--gallery="):
						_gallery(int(g.substr(10)))
			elif not "--title" in OS.get_cmdline_user_args():
				_setup_screen()
			await get_tree().create_timer(3.0 if "--online" in OS.get_cmdline_user_args() else 1.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()

## v1.5 debug (--menushot=png --gallery=N): page N of every Protector, default look (front row)
## and skin (back row), with names, to check models and skins in one picture.
func _gallery(page: int) -> void:
	_clear()
	shade.color = Color(0, 0, 0, 0)
	var ids: Array = Protectors.LIST.keys()
	ids.sort()
	var per := 4
	var close := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gallery-only="):
			ids = Array(a.substr(15).split(","))   # close-up of these Protectors
			close = true
			per = ids.size()
	var stage := Node3D.new()
	stage.position = Vector3(0, 300, 0)
	add_child(stage)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 20)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.25, 0.3, 0.22)
	floor.material_override = fm
	stage.add_child(floor)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.2
	stage.add_child(sun)
	for i in per:
		var k: int = page * per + i
		if k >= ids.size():
			break
		var pd: Dictionary = Protectors.LIST[ids[k]]
		var x := (i - (per - 1) * 0.5) * 4.4
		for row in 2:
			var sk: Dictionary = Skins.for_hero(ids[k]) if row == 1 else {}
			if row == 1 and sk.is_empty():
				continue
			var m := Models.hero(pd, 0, sk)
			m.position = Vector3(x, 0, -3.2 if row == 1 else 1.2)
			m.rotation.y = 0.0
			stage.add_child(m)
		var lb := Label3D.new()
		lb.text = "%s\n%s" % [pd["name"], str(Skins.for_hero(ids[k]).get("name", "-"))]
		lb.font_size = 64
		lb.pixel_size = 0.006
		lb.position = Vector3(x, 0.05, 3.6)
		lb.rotation_degrees = Vector3(-60, 0, 0)
		stage.add_child(lb)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 8.0, 13.5)
	cam.rotation_degrees = Vector3(-26, 0, 0)
	cam.fov = 50
	if close:
		cam.position = Vector3(0, 4.0, 7.5)
		cam.rotation_degrees = Vector3(-18, 0, 0)
	stage.add_child(cam)
	cam.make_current()

# ------------------------------------------------------------------ 3D backdrop
func _build_backdrop() -> void:
	backdrop = Node3D.new()
	add_child(backdrop)
	var wb := WorldBuilder.new()
	wb.build(backdrop, null, Global.quality)
	WorldBuilder.add_vignette(self, 0.55)
	for t in [0, 1]:
		var core := Models.core(t)
		core.position = MapData.core_pos(t)
		backdrop.add_child(core)
		Props.spin(core.get_node("Crystal"), 9.0, 0.3, 1.8)
		for td in MapData.TOWERS_B:
			var tw := Models.tower(t)
			tw.position = MapData.for_team(td["pos"], t)
			backdrop.add_child(tw)
			Props.spin(tw.get_node("Crystal"), 5.0, 0.25, 1.5)
	# a few Protectors standing guard by the Azure core
	var ids: Array = Protectors.LIST.keys()
	for i in 4:
		var pd: Dictionary = Protectors.LIST[ids[(i * 2) % ids.size()]]
		var h := Models.hero(pd, 0)
		var a := -0.6 + i * 0.45
		h.position = MapData.core_pos(0) + Vector3(cos(a), 0, -sin(a)) * 9.0 + Vector3(4, 0, -4)
		h.scale = Vector3.ONE * 1.35
		h.rotation.y = PI * 0.75 + randf_range(-0.3, 0.3)
		backdrop.add_child(h)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 400.0
	backdrop.add_child(cam)
	cam.current = true
	_place_camera()

func _place_camera() -> void:
	var c := MapData.core_pos(0) + Vector3(6, 0, -6)
	cam.position = c + Vector3(cos(orbit) * 28.0, 21.0, sin(orbit) * 28.0)
	cam.look_at(c + Vector3(0, 3.0, 0), Vector3.UP)

func _process(delta: float) -> void:
	if cam:
		orbit += delta * 0.05
		_place_camera()
	_animate_preview(delta)

func _clear() -> void:
	if screen_root:
		screen_root.queue_free()
	shop_vp = null   # the 3D preview (Skin Shop / Protector picker) goes with the old screen
	screen_root = MarginContainer.new()
	screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		screen_root.add_theme_constant_override("margin_" + side, 40)
	add_child(screen_root)

## Dark rounded glass panel that holds a screen's content.
func _panel(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UITheme.panel_style(28)
	sb.bg_color.a = 0.82
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(child)
	return p

func _btn(text: String, size := Vector2(320, 56), font_size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(func(): Global.sound("click", null, 0.0, 0.0))
	return b

func _label(text: String, size: int, c := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## v1.5: a slightly darker rounded box inside a screen panel (for a section of it).
func _inset(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.3)
	sb.border_color = Color(0.85, 0.7, 0.4, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(child)
	return p

## Section heading in the title font.
func _heading(text: String, size: int) -> Label:
	var l := UITheme.title(text, size, UITheme.GOLD_BRIGHT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ------------------------------------------------------------------ title screen
func _main_screen() -> void:
	_clear()
	Global.music.play("menu")   # v1.5: brave theme (also when coming back from the Skin Shop)
	shade.color = Color(0.02, 0.03, 0.06, 0.2)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	screen_root.add_child(v)
	# v1.5 (user): the game's logo (winged shield, cut from icon.webp into images/logo_emblem.png)
	var logo := TextureRect.new()
	logo.texture = load("res://images/logo_emblem.png")
	logo.custom_minimum_size = Vector2(190, 190)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	v.add_child(_heading("REALM OF PROTECTORS", 76))
	v.add_child(_label("A 3D MOBA  -  4 vs 4  -  three lanes and a jungle", 20, Color(0.86, 0.9, 1.0)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	v.add_child(spacer)
	# v1.5 (user): four big buttons - PLAY, Profile, Skin Shop, Quit. Training is on the Play
	# screen and Settings is a tab in Profile.
	var play := _btn("PLAY", Vector2(380, 66), 28)
	play.tooltip_text = "Single player: you and 3 bots against 4 bots. Training is in here too."
	play.pressed.connect(_play_screen)
	var prof := _btn("Profile", Vector2(380, 54))
	prof.tooltip_text = "Your info, match history, honors and settings."
	prof.pressed.connect(func(): _profile_screen("info"))
	var skins := _btn("Skin Shop", Vector2(380, 54))
	skins.pressed.connect(_skins_screen)
	var online := _btn("Play Online", Vector2(380, 54))   # v1.6: friends and custom rooms
	online.tooltip_text = "Add friends with their UID and play together in custom rooms."
	online.pressed.connect(_online_screen)
	var buttons := [play, online, prof, skins]
	if not Global.is_web:   # v1.6: no Quit in the browser version (the tab is closed by the browser)
		var quit := _btn("Quit", Vector2(380, 54))
		quit.tooltip_text = "Close the game"
		quit.pressed.connect(func(): get_tree().quit())
		buttons.append(quit)
	for b in buttons:
		var c := CenterContainer.new()
		c.add_child(b)
		v.add_child(c)
	v.add_child(_coin_badge())
	screen_root.add_child(_missions_panel())
	# version, bottom-left
	var ver := _label("v" + str(ProjectSettings.get_setting("application/config/version", "1.5")), 14, Color(0.8, 0.82, 0.9, 0.6))
	ver.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ver.size_flags_vertical = Control.SIZE_SHRINK_END
	screen_root.add_child(ver)

## v1.5: your rank and today's 3 daily missions (right side of the title screen).
func _missions_panel() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.06, 0.09, 0.86), UITheme.GOLD.darkened(0.2), 10, 2, 16.0))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_END   # bottom-right, clear of the logo + title
	p.custom_minimum_size = Vector2(380, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	# rank: one tidy line in its own little box
	var rk := HBoxContainer.new()
	rk.alignment = BoxContainer.ALIGNMENT_CENTER
	rk.add_theme_constant_override("separation", 10)
	rk.add_child(_label("RANK", 13, Color(0.7, 0.73, 0.8)))
	rk.add_child(_label(Records.rank_text(), 20, Records.rank_color()))
	var rbox := _inset(rk)
	rbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(rbox)
	# title + when the missions change
	var head := HBoxContainer.new()
	var ht := _label("Daily Missions", 22, UITheme.GOLD_BRIGHT)
	ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ht)
	var now := Time.get_time_dict_from_system()
	var left_min: int = (23 - int(now["hour"])) * 60 + (59 - int(now["minute"]))
	var rs := _label("new in %dh %02dm" % [left_min / 60, left_min % 60], 13, Color(0.65, 0.68, 0.76))
	rs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(rs)
	v.add_child(head)
	var done_n := 0
	for ms in Records.daily_list():
		if ms["done"]:
			done_n += 1
		v.add_child(_mission_row(ms))
	var foot := _label("%d / 3 done today  -  Test Mode doesn't count" % done_n, 12, Color(0.6, 0.63, 0.7))
	v.add_child(foot)
	return p

## v1.5: one mission: status mark | text, progress and a slim bar | coin reward.
func _mission_row(ms: Dictionary) -> Control:
	var done: bool = ms["done"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var mark := _label("✓" if done else "•", 20, Color(0.5, 0.95, 0.6) if done else Color(0.85, 0.7, 0.4))
	mark.custom_minimum_size = Vector2(18, 0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 4)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var top := HBoxContainer.new()
	mid.add_child(top)
	var t := _label(str(ms["text"]), 15, Color(0.6, 0.95, 0.7) if done else Color(0.93, 0.93, 0.96))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(t)
	var goal: int = int(ms["goal"])
	var prog: int = mini(int(ms["prog"]), goal)
	var pl := _label("Done" if done else ("%s / %s" % [_short_num(prog), _short_num(goal)]), 13, Color(0.6, 0.9, 0.65) if done else Color(0.75, 0.78, 0.85))
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pl)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = float(goal)
	bar.value = float(prog)
	bar.custom_minimum_size = Vector2(0, 6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.9, 0.55) if done else UITheme.GOLD
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.14, 0.19)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	mid.add_child(bar)
	# reward chip
	var chip := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.3, 0.24, 0.08, 0.6) if not done else Color(0.12, 0.25, 0.14, 0.6)
	cs.set_corner_radius_all(8)
	cs.content_margin_left = 8
	cs.content_margin_right = 8
	cs.content_margin_top = 3
	cs.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", cs)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.custom_minimum_size = Vector2(64, 0)
	chip.tooltip_text = "Paid" if done else "Coins when you finish it"
	chip.add_child(_label("+%d" % int(ms["coins"]), 15, Color(0.6, 0.9, 0.65) if done else Color(1, 0.85, 0.4)))
	row.add_child(chip)
	return row

## 15000 -> "15k".
func _short_num(n: int) -> String:
	return ("%dk" % (n / 1000)) if n >= 1000 and n % 1000 == 0 else str(n)

# ------------------------------------------------------------------ profile (v1.5)
## Info, Match History and Honors (see ProfileView).
func _profile_screen(tab := "info") -> void:
	_clear()
	shade.color = Color(0.02, 0.03, 0.06, 0.6)
	screen_root.add_child(ProfileView.make(tab, _main_screen, self, func(): _settings_screen("profile")))

# ------------------------------------------------------------------ training hub (v1.5)
## One place for learning: How to Play, Hero Guides, and the Effects Lab (admin) or Test Mode.
## v1.5b: one place for learning. Three big step cards (How to Play, Hero Guide, Test Mode / Effects Lab),
## each with an icon, plus a strip showing which Protector the guide and Test Mode will use.
func _training_screen() -> void:
	_clear()
	Global.music.play("training")   # v1.5: the brave march plays across Training
	shade.color = Color(0.02, 0.03, 0.06, 0.5)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	var outer := _panel(v)
	outer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	screen_root.add_child(outer)
	v.add_child(_heading("TRAINING", 52))
	v.add_child(_label("New here? Go left to right: learn the basics, watch a Protector, then try them yourself.", 18, Color(0.86, 0.9, 1.0)))
	# the Protector the guide and Test Mode will use
	var pid: String = Global.player_protector if Protectors.LIST.has(Global.player_protector) else "brakka"
	var pd: Dictionary = Protectors.LIST[pid]
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 14)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(HeroBadge.make(pid, 52))
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 0)
	var n := _label("%s, %s" % [pd["name"], pd["title"]], 20, UITheme.GOLD_BRIGHT)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.add_child(n)
	var rl := _label("%s  -  %s" % [Global.ROLE_INFO[pd["role"]]["name"], Protectors.diff_name(pid)], 15, Color(0.75, 0.8, 0.9))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.add_child(rl)
	strip.add_child(who)
	var change := _btn("Change", Vector2(120, 40), 16)
	change.tooltip_text = "Pick another Protector"
	change.pressed.connect(func():
		pick_mode = "training"
		_setup_screen())
	strip.add_child(change)
	var sbox := _inset(strip)
	sbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sbox.custom_minimum_size = Vector2(560, 0)
	v.add_child(sbox)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	row.add_child(_training_card(1, "book,#ffd27a", "How to Play", "Lanes, jungle, towers, items, controls and how to win. Five minutes to read.", "Read", _howto_screen))
	row.add_child(_training_card(2, "eye,#8fd8ff", "Hero Guides", "Watch %s play: every skill, the passive, when they are strong and their best combos. All %d Protectors are in here." % [pd["name"], Protectors.LIST.size()], "Watch", _guides_screen))
	if Global.admin:
		row.add_child(_training_card(3, "flame,#ff9a66", "Effects Lab", "Admin: level 15, no cooldowns, every skin. Fire %s's skills to check effects." % pd["name"], "Open lab", func():
			Global.practice = true
			Global.guide = ""
			Global.effects_lab = true
			_start(), Color(1.0, 0.6, 0.4)))
	else:
		row.add_child(_training_card(3, "crosshair,#9cf0a0", "Test Mode", "Try %s's skills on dummies that cannot move. Change your level and turn off cooldowns." % pd["name"], "Practice", func():
			Global.practice = true
			Global.guide = ""
			Global.effects_lab = false
			_start()))
	var back := _btn("Back", Vector2(200, 50), 20)
	back.pressed.connect(_play_screen)   # v1.5.2: Training is a card on the Play screen
	var bc := CenterContainer.new()
	bc.add_child(back)
	v.add_child(bc)

func _training_card(step: int, glyph: String, title: String, desc: String, action: String, fn: Callable, col := Color(1, 0.85, 0.5)) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(330, 0)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	var stepl := _label("STEP %d" % step, 13, Color(0.7, 0.75, 0.85))
	top.add_child(stepl)
	v.add_child(top)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(96, 96)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): Icons.draw_icon(ic, "glyph:" + glyph, Rect2(Vector2.ZERO, Vector2(96, 96)), Color(0.16, 0.17, 0.24)))
	v.add_child(ic)
	v.add_child(_label(title, 28, col))
	var d := _label(desc, 16, Color(0.86, 0.9, 1.0))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(330, 96)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	var b := _btn(action, Vector2(220, 50), 20)
	b.pressed.connect(fn)
	var bc := CenterContainer.new()
	bc.add_child(b)
	v.add_child(bc)
	var card := _inset(v)
	var sb: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate()
	sb.border_color = Color(col.r, col.g, col.b, 0.45)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", sb)
	return card

# ------------------------------------------------------------------ hero guides (v1.1)
func _guides_screen() -> void:
	_clear()
	Global.music.play("training")   # v1.5: the brave march plays across Training
	shade.color = Color(0.02, 0.03, 0.06, 0.5)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	screen_root.add_child(v)
	v.add_child(_heading("HERO GUIDES", 52))
	v.add_child(_label("Watch a Protector play: every skill, the passive, when they are strong, and their best combos.\nPause, skip chapters, or take over and try it yourself at any time.", 17, Color(0.86, 0.9, 1.0)))
	# v1.4: one column per role, easiest Protector at the top
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	var gc := CenterContainer.new()
	gc.add_child(grid)
	v.add_child(gc)
	var lists := {}
	var rows := 0
	for role in Global.ROLES:
		lists[role] = Protectors.for_role_sorted(role, true)
		rows = maxi(rows, lists[role].size())
		var hl := _label(str(Global.ROLE_INFO[role]["name"]).to_upper(), 20, Color(1, 0.85, 0.5))
		grid.add_child(hl)
	for i in rows:
		for role in Global.ROLES:
			if i >= lists[role].size():
				grid.add_child(Control.new())
				continue
			var id: String = lists[role][i]
			var pd: Dictionary = Protectors.LIST[id]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var iv := IconView.new()
			iv.key = "ab:" + str(pd["passive"]["name"])
			iv.bg = pd["accent"].darkened(0.35)
			iv.custom_minimum_size = Vector2(52, 52)
			row.add_child(iv)
			var b := _btn("%s\n%s" % [pd["name"], pd["title"]], Vector2(300, 60), 16)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var rv := RatingView.new()
			rv.compact = true
			rv.pid = id
			rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rv.position = Vector2(206, 22)
			rv.size = Vector2(90, 18)
			b.add_child(rv)
			var iid: String = id
			b.pressed.connect(func():
				Global.practice = true
				Global.guide = iid
				selected_role = Protectors.LIST[iid]["role"]
				selected_protector = iid
				_start())
			row.add_child(b)
			grid.add_child(row)
	var back := _btn("Back", Vector2(220, 54), 20)
	back.pressed.connect(_training_screen)   # v1.5: back to the Training hub
	var bc := CenterContainer.new()
	bc.add_child(back)
	v.add_child(bc)

# ------------------------------------------------------------------ settings (v1.0)
func _settings_screen(back_to := "main") -> void:
	_clear()
	shade.color = Color(0.02, 0.03, 0.06, 0.45)
	var c := CenterContainer.new()
	screen_root.add_child(c)
	var sp := SettingsPanel.new()
	c.add_child(sp)
	sp.closed.connect(func():
		if back_to == "setup":
			_setup_screen()
		elif back_to == "profile":
			_profile_screen("info")
		else:
			_main_screen())

# ------------------------------------------------------------------ how to play
func _howto_screen() -> void:
	_clear()
	Global.music.play("training")   # v1.5: the brave march plays across Training
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	shade.color = Color(0.02, 0.03, 0.06, 0.45)
	screen_root.add_child(_panel(v))
	v.add_child(_heading("How to Play", 44))
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = false
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("normal_font_size", 18)
	t.text = """[b]Goal[/b]: destroy the enemy [color=#ff7070]Core[/color] in their base. Towers guard each lane; a tower is [i]Protected[/i] until the one in front of it falls. The Base Tower unlocks when any Inner Tower falls, and the Core unlocks when the Base Tower falls. Towers and the Core are [i]Fortified[/i]: without your minions next to them, Protectors deal only 30% damage, so push in with a minion wave.

[b]Teams[/b]: 4 Protectors per side, one of each role:
  [color=#9fc5ff]Vanguard[/color] (fighter / tank) - top "Clash Lane"
  [color=#c49fff]Arcanist[/color] (witch / mage) - Mid Lane
  [color=#9fff9f]Stalker[/color] (jungler) - the jungle between the lanes, has Smite
  [color=#ffd27f]Ranger[/color] (marksman) - bottom "Gold Lane"

[b]Gold & levels[/b]: last-hit minions and monsters for gold, kill enemy Protectors (250g, more if they are on a streak) and towers. XP comes from being near dying enemies. Max level 15. Press P to shop [i]anywhere[/i] on the map. Games last about 8 minutes.
[b]Comebacks[/b]: if your team is behind you earn extra gold and XP, and you deal extra damage to higher-level enemy Protectors. Enemies are hidden unless your team can see them.

[b]Abilities[/b]: 1 2 3 and an ultimate on 4 (unlocks at level 4). You get one skill point per level: press the ability key (or click the gold [b]+[/b]) to learn or rank up. Keys can be changed in [b]Settings[/b] (1234, QWER or ZXCV, and WASD movement).
[b]Equipment[/b]: the [color=#ffd27f]Next item[/color] card beside your abilities glows when you can afford your next recommended item - click it or press [b]5[/b]. Or tick "Auto-buy" on the setup screen.

[b]Controls[/b]
  Left-click - basic attack (locks onto the nearest enemy)    Right-click - move / attack
  1 2 3 4 - cast at the mouse cursor              S - stop
  D - Flash        F - Heal (or Smite for Stalkers)
  B - recall to base (6 s, cancelled by damage)    P - shop    5 - buy next item
  Tab - scoreboard    Y - lock/unlock camera    Space - centre camera    Mouse wheel - zoom
  Hold left-click on minimap - look there    Right-click minimap - walk there    Esc - pause

[b]Jungle[/b]: Azure Sentinel (cooldown buff), Ember Brute (burning attacks), wolves and raptors. The [color=#80d0ff]Storm Drake[/color] (1:30) gives the whole team +5% damage; the [color=#c080ff]Ancient Colossus[/color] (5:00) gives the team a big temporary power boost."""
	v.add_child(t)
	var back := _btn("Back", Vector2(200, 46), 20)
	back.pressed.connect(_training_screen)
	var c := CenterContainer.new()
	c.add_child(back)
	v.add_child(c)

# ------------------------------------------------------------------ setup
# ------------------------------------------------------------------ play: choose a mode (v1.5.2)
## v1.5.2 (user): PLAY opens this. Left column: Training and Normal. Right column: Ranked.
func _play_screen() -> void:
	_clear()
	Global.music.play("menu")
	shade.color = Color(0.02, 0.03, 0.06, 0.5)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	var outer := _panel(v)
	outer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	screen_root.add_child(outer)
	v.add_child(_heading("PLAY", 56))
	v.add_child(_label("Choose how you want to play. You pick your Protector next.", 18, Color(0.86, 0.9, 1.0)))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 20)
	v.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 20)
	cols.add_child(left)
	# Training
	left.add_child(_mode_card("book,#9cf0a0", "Training", "How to Play, Hero Guides for every Protector and Test Mode on practice dummies.",
		Color(0.6, 0.95, 0.65), null, "Open", func():
			Global.ranked = false
			_training_screen()))
	# Normal, with the bot difficulty
	var diffs := HBoxContainer.new()
	diffs.add_theme_constant_override("separation", 8)
	var grp := ButtonGroup.new()
	for i in Global.DIFFICULTY_NAMES.size():
		var db := _btn(Global.DIFFICULTY_NAMES[i], Vector2(104, 38), 16)
		db.toggle_mode = true
		db.button_group = grp
		db.button_pressed = Global.difficulty == i
		db.tooltip_text = ["Bots make mistakes and react slowly. Good for learning.", "Bots that farm, trade and gank like real players.", "Bots that dodge, focus targets and punish mistakes."][i]
		var ii: int = i
		db.pressed.connect(func(): Global.difficulty = ii)
		diffs.add_child(db)
	left.add_child(_mode_card("sword,#ffd27a", "Normal", "You and 3 bots against 4 bots. Pick how good the bots are.",
		Color(1.0, 0.85, 0.5), diffs, "Play", func():
			Global.ranked = false
			pick_mode = "normal"
			_setup_screen()))
	# Ranked: its own tall column
	cols.add_child(_ranked_card())
	var back := _btn("Back", Vector2(200, 50), 20)
	back.pressed.connect(_main_screen)
	var bc := CenterContainer.new()
	bc.add_child(back)
	v.add_child(bc)

## A wide card: icon | title, text and an optional extra row | button.
func _mode_card(glyph: String, title: String, desc: String, col: Color, extra: Control, action: String, fn: Callable) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.custom_minimum_size = Vector2(600, 150)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(92, 92)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): Icons.draw_icon(ic, "glyph:" + glyph, Rect2(Vector2.ZERO, Vector2(92, 92)), Color(0.16, 0.17, 0.24)))
	h.add_child(ic)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := UITheme.title(title, 34, col)
	mid.add_child(t)
	var d := _label(desc, 16, Color(0.86, 0.9, 1.0))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(300, 0)
	mid.add_child(d)
	if extra != null:
		mid.add_child(extra)
	h.add_child(mid)
	var b := _btn(action, Vector2(130, 56), 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(fn)
	h.add_child(b)
	return _card_frame(h, col)

func _card_frame(child: Control, col: Color) -> PanelContainer:
	var card := _inset(child)
	var sb: StyleBoxFlat = card.get_theme_stylebox("panel").duplicate()
	sb.border_color = Color(col.r, col.g, col.b, 0.5)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", sb)
	return card

func _ranked_card() -> Control:
	var col := Records.rank_color()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(380, 0)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(120, 120)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): Icons.draw_icon(ic, "glyph:star,#" + col.to_html(false), Rect2(Vector2.ZERO, Vector2(120, 120)), Color(0.16, 0.17, 0.24)))
	v.add_child(ic)
	v.add_child(UITheme.title("Ranked", 44, UITheme.GOLD_BRIGHT))
	var rk := _label(Records.rank_text(), 26, col)
	v.add_child(rk)
	var d := _label("Win to earn stars and climb from Bronze to Mythic. The bots get harder as you rank up (now: %s bots)." % Global.DIFFICULTY_NAMES[Records.ranked_difficulty()], 16, Color(0.86, 0.9, 1.0))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(340, 0)
	v.add_child(d)
	var b := _btn("Play Ranked", Vector2(260, 60), 24)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func():
		Global.ranked = true
		pick_mode = "ranked"
		_setup_screen())
	v.add_child(b)
	var card := _card_frame(v, col)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return card

# ------------------------------------------------------------------ pick your Protector (v1.5.2)
## v1.5.2 (user): lanes in a left sidebar, then that lane's Protectors, then the chosen Protector's
## body in 3D with their skills, skin and a Loadout button. `pick_mode` is normal, ranked or training.
func _setup_screen() -> void:
	_clear()
	if pick_mode == "training":
		Global.music.play("training")
	shade.color = Color(0.02, 0.03, 0.06, 0.5)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	screen_root.add_child(_panel(v))
	# top: what you are picking for
	var head := "Choose your Protector"
	var sub := ""
	match pick_mode:
		"ranked":
			head = "Ranked  -  choose your Protector"
			sub = "%s  -  %s bots" % [Records.rank_text(), Global.DIFFICULTY_NAMES[Records.ranked_difficulty()]]
		"training":
			head = "Training  -  choose your Protector"
			sub = "Hero Guides and Test Mode will use this Protector"
		_:
			head = "Normal match  -  choose your Protector"
			sub = "You and 3 bots vs 4 bots  -  %s bots" % Global.DIFFICULTY_NAMES[clampi(Global.difficulty, 0, 2)]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	var ht := UITheme.title(head, 34, UITheme.GOLD_BRIGHT)
	top.add_child(ht)
	var sl := _label(sub, 17, Color(0.78, 0.84, 0.95))
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sl)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	# 1. lanes
	var lanes := VBoxContainer.new()
	lanes.add_theme_constant_override("separation", 10)
	lanes.custom_minimum_size = Vector2(220, 0)
	lanes.add_child(_side_title("Lanes"))
	role_buttons.clear()
	var lane_glyph := {"vanguard": "shield,#ffb27a", "arcanist": "orb,#c9a2ff", "stalker": "claw,#9cf0a0", "ranger": "bow,#ffd27a"}
	for r in Global.ROLES:
		var lb := _lane_button(r, lane_glyph[r])
		lanes.add_child(lb)
		role_buttons[r] = lb
	body.add_child(_inset(lanes))
	# 2. that lane's Protectors
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pv.add_child(_side_title("Protectors"))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(318, 0)
	pv.add_child(sc)
	hero_grid = GridContainer.new()
	hero_grid.columns = 2
	hero_grid.add_theme_constant_override("h_separation", 10)
	hero_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(hero_grid)
	body.add_child(_inset(pv))
	# 3. the Protector: name, 3D body, skills
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 6)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	pick_name = UITheme.title("", 40, UITheme.GOLD_BRIGHT)
	pick_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(pick_name)
	pick_sub = _label("", 17, Color(0.8, 0.85, 0.95))
	center.add_child(pick_sub)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(380, 300)
	center.add_child(svc)
	shop_vp = SubViewport.new()
	shop_vp.own_world_3d = true
	shop_vp.transparent_bg = true
	shop_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(shop_vp)
	_build_preview_stage()
	ability_row = HBoxContainer.new()
	ability_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ability_row.add_theme_constant_override("separation", 18)
	center.add_child(ability_row)
	# 4. about, ratings, loadout and skin
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(370, 0)
	body.add_child(right)
	detail_label = RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.scroll_active = true
	detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_label.add_theme_font_size_override("normal_font_size", 15)
	detail_label.add_theme_font_size_override("bold_font_size", 15)
	right.add_child(_inset(detail_label))
	pick_rating = RatingView.new()
	pick_rating.custom_minimum_size = Vector2(305, 112)
	pick_rating.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	right.add_child(pick_rating)
	skin_row = VBoxContainer.new()
	skin_row.add_theme_constant_override("separation", 10)
	var sbox := _inset(skin_row)
	sbox.size_flags_vertical = Control.SIZE_SHRINK_END
	right.add_child(sbox)
	# bottom: back, options, start
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var back := _btn("Back", Vector2(160, 54), 20)
	back.pressed.connect(func():
		shop_vp = null
		if pick_mode == "training":
			_training_screen()
		else:
			_play_screen())
	row.add_child(back)
	for o in [["Auto-level my abilities", "auto_level", ""], ["Auto-buy my build", "auto_buy", ""], ["Show my attack range", "show_range", "A ring under your Protector: enemies inside it can be hit by your basic attack."]]:
		var cb := CheckBox.new()
		cb.text = o[0]
		cb.add_theme_font_size_override("font_size", 15)
		cb.tooltip_text = o[2]
		cb.button_pressed = bool(Global.get(o[1]))
		var key: String = o[1]
		cb.toggled.connect(func(on):
			Global.set(key, on)
			if key == "show_range":
				Global.save_settings())
		row.add_child(cb)
	var ql := _label("Graphics:", 15, Color(0.86, 0.9, 1.0))
	row.add_child(ql)
	var qual := OptionButton.new()
	for i in Global.QUALITY_NAMES.size():
		qual.add_item(Global.QUALITY_NAMES[i], i)
	qual.selected = Global.quality
	qual.custom_minimum_size = Vector2(150, 40)
	qual.tooltip_text = "Low is fastest on slow PCs. High adds shadows, glow, grass and particles."
	qual.item_selected.connect(func(i):
		Global.set_quality(i)
		Global.save_settings())
	row.add_child(qual)
	var start := _btn("USE THIS PROTECTOR" if pick_mode == "training" else "START MATCH", Vector2(300, 58), 24)
	start.pressed.connect(func():
		shop_vp = null
		Global.player_role = selected_role
		Global.player_protector = selected_protector
		if pick_mode == "training":
			_training_screen()
			return
		Global.ranked = pick_mode == "ranked"
		Global.practice = false
		Global.effects_lab = false
		Global.guide = ""
		_start())
	row.add_child(start)
	var initial: String = Global.player_role if Global.player_role in Global.ROLES else "vanguard"
	_pick_role(initial)

## A lane in the sidebar: icon, role and lane name.
func _lane_button(r: String, glyph: String) -> Button:
	var info: Dictionary = Global.ROLE_INFO[r]
	var b := _btn("", Vector2(210, 84), 16)
	b.toggle_mode = true
	b.tooltip_text = info["desc"]
	b.pressed.connect(func(): _pick_role(r))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := IconView.new()
	ic.key = "glyph:" + glyph
	ic.bg = Color(0.14, 0.15, 0.21)
	ic.custom_minimum_size = Vector2(52, 52)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var n := _label(info["name"], 20, Color(1, 0.9, 0.65))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(n)
	var ln := _label(info["lane_name"], 14, Color(0.72, 0.78, 0.9))
	ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(ln)
	return b

## A Protector card in the grid: badge, name and difficulty stars (FLEX for a second-role pick).
func _hero_card(id: String, r: String) -> Button:
	var pd: Dictionary = Protectors.LIST[id]
	var b := _btn("", Vector2(146, 124), 16)
	b.toggle_mode = true
	b.set_meta("id", id)
	b.tooltip_text = "%s, %s - difficulty %d/5 (%s)" % [pd["name"], pd["title"], int(pd.get("difficulty", 1)), Protectors.diff_name(id)]
	b.pressed.connect(func(): _pick_protector(id))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var badge := HeroBadge.make(id, 58)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(badge)
	box.add_child(_label(pd["name"], 17, Color(1, 0.92, 0.75)))
	var rv := RatingView.new()
	rv.compact = true
	rv.pid = id
	rv.custom_minimum_size = Vector2(90, 18)
	rv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rv)
	if pd["role"] != r:
		var fl := _label("FLEX", 12, Color(0.45, 0.9, 1.0))
		fl.position = Vector2(104, 4)
		b.add_child(fl)
		b.tooltip_text += "\nFlex pick: usually a %s, here played as a %s" % [Global.ROLE_INFO[pd["role"]]["name"], Global.ROLE_INFO[r]["name"]]
	return b

func _pick_role(r: String) -> void:
	selected_role = r
	for k in role_buttons:
		role_buttons[k].button_pressed = (k == r)
	for c in hero_grid.get_children():
		hero_grid.remove_child(c)
		c.queue_free()
	# easiest first: this role's own Protectors, then flex picks
	var ids: Array = Protectors.for_role_sorted(r, true)
	var flex: Array = Protectors.for_role_sorted(r).filter(func(x): return not x in ids)
	ids.append_array(flex)
	for id in ids:
		hero_grid.add_child(_hero_card(id, r))
	var pick: String = Global.player_protector if Global.player_protector in ids else ids[0]
	if selected_protector in ids:
		pick = selected_protector
	_pick_protector(pick)

func _pick_protector(id: String) -> void:
	selected_protector = id
	for b in hero_grid.get_children():
		if b.has_meta("id"):
			b.button_pressed = (b.get_meta("id") == id)
	var pd: Dictionary = Protectors.LIST[id]
	var info: Dictionary = Global.ROLE_INFO[selected_role]
	pick_name.text = "%s" % pd["name"]
	pick_sub.text = "%s  -  %s  -  %s" % [pd["title"], info["name"], Protectors.diff_name(id)]
	pick_rating.pid = id
	pick_rating.queue_redraw()
	var txt := "[i]%s[/i]\n\n" % pd["lore"]
	var keys := ["1", "2", "3", "4 (ultimate)"]
	var pas: Dictionary = pd.get("passive", {})
	if not pas.is_empty():
		txt += "[color=#9fe0ff][b]Passive - %s[/b][/color]: %s\n" % [pas["name"], pas["desc"]]
	for i in 4:
		var a: Dictionary = pd["abilities"][i]
		txt += "[color=#ffd27f][b]%s - %s[/b][/color]: %s\n" % [keys[i], a["name"], a["desc"]]
		if a.has("stages"):
			for stg in a["stages"]:
				txt += "     [color=#8ff0ff]recast - %s[/color]: %s\n" % [stg["name"], stg["desc"]]
		if a.has("alt"):
			txt += "     [color=#ff9fc0]%s - %s[/color]: %s\n" % [str(pd.get("stances", ["", "Other stance"])[1]), a["alt"]["name"], a["alt"]["desc"]]
	detail_label.text = txt
	detail_label.scroll_to_line(0)
	# skill icons under the body
	for c in ability_row.get_children():
		ability_row.remove_child(c)
		c.queue_free()
	var icons: Array = []
	if not pas.is_empty():
		icons.append(["P", pas, pd["accent"].darkened(0.45), Color(0.62, 0.88, 1.0)])
	for i in 4:
		icons.append([keys[i].substr(0, 1), pd["abilities"][i], pd["accent"].darkened(0.25), Color(1, 0.88, 0.55)])
	for ic in icons:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		var iv := IconView.new()
		iv.key = "ab:" + str(ic[1]["name"])
		iv.bg = ic[2]
		iv.custom_minimum_size = Vector2(56, 56)
		iv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		iv.tooltip_text = "%s: %s" % [ic[1]["name"], ic[1]["desc"]]
		col.add_child(iv)
		col.add_child(_label(ic[0], 14, ic[3]))
		ability_row.add_child(col)
	_skin_row_refresh()   # also rebuilds the 3D body

## The chosen Protector on the turning pedestal, in their equipped skin.
func _pick_model() -> void:
	if shop_vp == null or shop_holder == null or not is_instance_valid(shop_holder):
		return
	var pd: Dictionary = Protectors.LIST[selected_protector]
	var sk: Dictionary = Skins.for_hero(selected_protector)
	var use_skin: bool = not sk.is_empty() and Global.equipped_skin(selected_protector) == sk["id"]
	for ch in shop_holder.get_children():
		shop_holder.remove_child(ch)
		ch.queue_free()
	shop_model = Models.hero(pd, 0, sk if use_skin else {})
	shop_model.scale = Vector3.ONE * 1.6
	shop_holder.add_child(shop_model)
	_preview_rune(sk["fx"] if use_skin else pd["accent"])
	shop_t = 0.0

# ------------------------------------------------------------------ v1.6 online
func _online_screen() -> void:
	_clear()
	Global.music.play("menu")
	shade.color = Color(0.02, 0.03, 0.06, 0.5)
	var os := OnlineScreen.new()
	os.menu = self
	screen_root.add_child(os)

## The server started our room's match: same line-up and seed for everyone in it.
func _on_online_match(m: Dictionary) -> void:
	Global.online = true
	Global.online_match = m
	Global.ranked = false
	Global.practice = false
	Global.guide = ""
	Global.difficulty = clampi(int(m.get("difficulty", 1)), 0, 2)
	var lineup: Array = []
	for e in m.get("lineup", []):
		var d: Dictionary = e.duplicate()
		d["team"] = int(d["team"])
		d["player"] = str(d.get("uid", "")) == Global.net.uid
		lineup.append(d)
	Global.lineup = lineup
	Global.music.stop()
	LoadingScreen.open(get_tree(), lineup, "Online Custom Room  -  4 vs 4  -  %s bots" % Global.DIFFICULTY_NAMES[Global.difficulty])
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _start() -> void:
	if selected_role != "":
		Global.player_role = selected_role
	if selected_protector != "":
		Global.player_protector = selected_protector
	if not Protectors.LIST.has(Global.player_protector) or not Global.player_role in Protectors.roles_of(Global.player_protector):   # v1.5: flex picks are allowed
		Global.player_protector = Protectors.for_role(Global.player_role)[0]
	Global.music.stop()
	# v1.5: pick both teams now and show the loading screen while the map is built
	if Global.ranked and not Global.practice:
		Global.difficulty = Records.ranked_difficulty()   # v1.5: bots follow your rank
	Global.lineup = Protectors.pick_lineup(Global.player_protector, Global.player_role, Global.practice)
	var sub := "Single Player vs Bots  -  4 vs 4  -  %s" % Global.DIFFICULTY_NAMES[clampi(Global.difficulty, 0, 2)]
	if Global.ranked and not Global.practice:
		sub = "Ranked  -  %s  -  %s bots" % [Records.rank_text(), Global.DIFFICULTY_NAMES[Global.difficulty]]
	if Global.guide != "":
		sub = "Hero Guide  -  %s" % str(Protectors.LIST[Global.guide]["name"])
	elif Global.effects_lab:
		sub = "Effects Lab"
	elif Global.practice:
		sub = "Test Mode  -  practice on dummies"
	if not (Global.autotest or Global.uitest or Global.passivetest):
		LoadingScreen.open(get_tree(), Global.lineup, sub)
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/game.tscn")

# ------------------------------------------------------------------ skin shop (v1.2)
var shop_pid := "brakka"
var shop_preview_skin := true       # preview shows the skin (true) or the default look
var shop_vp: SubViewport
var shop_holder: Node3D
var shop_model: Node3D
var shop_t: float = 0.0
var shop_info: RichTextLabel
var shop_buy: Button
var shop_coins: Label
var shop_list: GridContainer
var shop_toggle: Button

## Coins / ADMIN badge shown in the top-right corner of the menus.
func _coin_badge() -> Control:
	var l := Label.new()
	l.text = ("ADMIN  -  coins: Infinite" if Global.admin else "Coins: %s" % Global.coins_text())
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.5, 0.35) if Global.admin else Color(1, 0.85, 0.35))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _skins_screen() -> void:
	_clear()
	Global.music.play("shop")   # v1.5: the calm theme plays in the Skin Shop
	shade.color = Color(0.02, 0.03, 0.06, 0.55)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	screen_root.add_child(_panel(v))
	v.add_child(_heading("SKIN SHOP", 48))
	shop_coins = _label("", 22, Color(1, 0.85, 0.35))
	v.add_child(shop_coins)
	v.add_child(_label("Win matches to earn coins: +80 on Easy, +120 on Normal, +160 on Hard. Test Mode and Hero Guides pay nothing.", 15, Color(0.8, 0.85, 0.95)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	# left: the list of skins
	shop_list = GridContainer.new()
	shop_list.columns = 2   # v1.4: 20 skins in two columns
	shop_list.add_theme_constant_override("h_separation", 6)
	shop_list.add_theme_constant_override("v_separation", 5)
	h.add_child(shop_list)
	# middle: live 3D preview
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(520, 520)
	h.add_child(svc)
	shop_vp = SubViewport.new()
	shop_vp.own_world_3d = true
	shop_vp.transparent_bg = true
	shop_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(shop_vp)
	_build_preview_stage()
	# right: description and buttons
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	r.custom_minimum_size = Vector2(380, 0)
	h.add_child(r)
	shop_info = RichTextLabel.new()
	shop_info.bbcode_enabled = true
	shop_info.custom_minimum_size = Vector2(380, 300)
	shop_info.add_theme_font_size_override("normal_font_size", 17)
	r.add_child(shop_info)
	shop_toggle = _btn("Show default look", Vector2(380, 46), 18)
	shop_toggle.pressed.connect(func():
		shop_preview_skin = not shop_preview_skin
		_shop_select(shop_pid))
	r.add_child(shop_toggle)
	shop_buy = _btn("", Vector2(380, 60), 22)
	shop_buy.pressed.connect(_shop_action)
	r.add_child(shop_buy)
	var back := _btn("Back", Vector2(220, 50), 20)
	back.pressed.connect(func():
		shop_vp = null
		_main_screen())
	var bc := CenterContainer.new()
	bc.add_child(back)
	v.add_child(bc)
	_shop_select(shop_pid)

func _build_preview_stage() -> void:
	var stage := Node3D.new()
	shop_vp.add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.75)
	e.ambient_light_energy = 1.1
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.15
	e.glow_hdr_threshold = 1.0
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.3
	stage.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-3, 4, -4)
	rim.omni_range = 12.0
	rim.light_energy = 2.0
	rim.light_color = Color(0.6, 0.75, 1.0)
	stage.add_child(rim)
	var c := Camera3D.new()
	c.fov = 38.0
	c.position = Vector3(0, 3.8, 11.5)
	stage.add_child(c)
	c.look_at(Vector3(0, 2.1, 0), Vector3.UP)
	c.current = true
	# pedestal
	var ped := MeshInstance3D.new()
	ped.mesh = Models.cyl(2.2, 2.4, 0.35, 32)
	ped.material_override = Models.mat(Color(0.2, 0.21, 0.26), 0.6)
	ped.position = Vector3(0, -0.18, 0)
	stage.add_child(ped)
	shop_holder = Node3D.new()
	stage.add_child(shop_holder)

func _shop_select(pid: String) -> void:
	shop_pid = pid
	var pd: Dictionary = Protectors.LIST[pid]
	var sk: Dictionary = Skins.for_hero(pid)
	shop_coins.text = "ADMIN  -  Coins: Infinite (every skin unlocked)" if Global.admin else "Your coins: %s" % Global.coins_text()
	# list
	for ch in shop_list.get_children():
		shop_list.remove_child(ch)
		ch.queue_free()
	for id in Protectors.LIST:
		var s: Dictionary = Skins.for_hero(id)
		var state: String = "EQUIPPED" if Global.equipped_skin(id) == s["id"] else ("OWNED" if Global.owns_skin(s["id"]) else "%d coins" % s["price"])
		var b := _btn("%s  -  %s\n%s" % [Protectors.LIST[id]["name"], s["name"], state], Vector2(236, 46), 14)
		b.toggle_mode = true
		b.button_pressed = id == pid
		var iid: String = id
		b.pressed.connect(func(): _shop_select(iid))
		shop_list.add_child(b)
	# preview model
	if shop_model != null:
		shop_model.queue_free()
	shop_model = Models.hero(pd, 0, sk if shop_preview_skin else {})
	shop_model.scale = Vector3.ONE * 1.3
	shop_holder.add_child(shop_model)
	for ch in shop_holder.get_children():
		if ch is MeshInstance3D:
			ch.queue_free()
	_preview_rune(sk["fx"] if shop_preview_skin else pd["accent"])
	shop_t = 0.0
	_shop_text(pid, pd, sk)

## A glowing rune that turns under the preview pedestal.
func _preview_rune(fxc: Color) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(4.6, 4.6)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = VfxTex.rune()
	m.albedo_color = Color(fxc.r * 1.8, fxc.g * 1.8, fxc.b * 1.8, 1.0)
	var rune := MeshInstance3D.new()
	rune.name = "Rune"
	rune.mesh = q
	rune.material_override = m
	rune.position = Vector3(0, 0.02, 0)
	shop_holder.add_child(rune)

func _shop_text(pid: String, pd: Dictionary, sk: Dictionary) -> void:
	var owned: bool = Global.owns_skin(sk["id"])
	var equipped: bool = Global.equipped_skin(pid) == sk["id"]
	shop_info.text = "[font_size=26][b]%s[/b][/font_size]\n[color=#ffd27f]Skin for %s, %s[/color]\n\n%s\n\n[color=#9fe0ff]Changes:[/color] new colours and armour, themed parts, a glowing aura around your feet, and every ability and weapon trail in the skin's colour.\n\n[b]Price:[/b] %s" % [
		sk["name"], pd["name"], pd["title"], sk["desc"], "Owned" if owned else "%d coins" % sk["price"]]
	shop_toggle.text = "Show default look" if shop_preview_skin else "Show %s" % sk["name"]
	if equipped:
		shop_buy.text = "Unequip (use default look)"
	elif owned:
		shop_buy.text = "Equip %s" % sk["name"]
	else:
		shop_buy.text = "Buy for %d coins" % sk["price"]
		shop_buy.disabled = Global.coins < int(sk["price"])
		if shop_buy.disabled:
			shop_buy.text = "Need %d coins  (you have %d)" % [sk["price"], Global.coins]
		return
	shop_buy.disabled = false

func _shop_action() -> void:
	var sk: Dictionary = Skins.for_hero(shop_pid)
	if Global.equipped_skin(shop_pid) == sk["id"]:
		Global.equip_skin(shop_pid, "")
	elif Global.owns_skin(sk["id"]):
		Global.equip_skin(shop_pid, sk["id"])
	elif Global.buy_skin(sk["id"]):
		Global.equip_skin(shop_pid, sk["id"])
		Global.sound("levelup", null, 0.0, 0.0)
	shop_preview_skin = true
	_shop_select(shop_pid)

## Turn the preview and play a little attack pose every few seconds.
func _animate_preview(delta: float) -> void:
	if shop_vp == null or not is_instance_valid(shop_model):
		return
	shop_t += delta
	shop_model.rotation.y = shop_t * 0.7
	var rn := shop_holder.get_node_or_null("Rune")
	if rn != null:
		rn.rotation.y += delta * 0.6
	var ph := fmod(shop_t, 3.0)
	var arm: Node3D = shop_model.get_node_or_null("ArmR")
	var arm_l: Node3D = shop_model.get_node_or_null("ArmL")
	if arm != null:
		var k := 0.0
		if ph > 2.0:
			var p := (ph - 2.0) / 1.0
			k = -2.4 * sin(p * PI) if p < 0.5 else lerpf(-2.4, 0.5, (p - 0.5) * 2.0) * (1.0 - smoothstep(0.7, 1.0, p))
		arm.rotation.x = k
	if arm_l != null:
		arm_l.rotation.x = sin(shop_t * 2.0) * 0.08
	var sp: Node3D = shop_model.get_node_or_null("Spin")
	if sp != null and str(shop_model.get_meta("extra", "")) != "wings":
		sp.rotation.y = shop_t * 1.5

## Skin picker on the setup screen: Default / the hero's skin (if owned).
## v1.5: your loadout (2 spells + build) on the setup screen, with a button to change it.
func _loadout_summary() -> void:
	skin_row.add_child(_side_title("Loadout"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	skin_row.add_child(line)
	var keys: Array = []
	for sp in Loadout.spells_for(selected_protector, selected_role):
		keys.append("spell:" + sp)
	keys.append("")
	for id in Loadout.build_for(selected_protector, selected_role):
		keys.append("item:" + id)
	for k in keys:
		if k == "":
			var sep := VSeparator.new()
			line.add_child(sep)
			continue
		var iv := IconView.new()
		iv.key = k
		iv.custom_minimum_size = Vector2(34, 34)
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var parts: PackedStringArray = k.split(":")
		iv.tooltip_text = str(Hero.SPELLS[parts[1]]["name"]) if parts[0] == "spell" else str(Items.LIST[parts[1]]["name"])
		line.add_child(iv)
	# v1.5.2: a big Loadout button under the icons
	var e := _btn("LOADOUT", Vector2(320, 46), 19)
	e.tooltip_text = "Choose your battle spells and item build for this Protector."
	e.pressed.connect(_loadout_screen)
	e.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skin_row.add_child(e)

func _loadout_screen() -> void:
	Global.player_role = selected_role
	Global.player_protector = selected_protector
	_clear()
	shade.color = Color(0.02, 0.03, 0.06, 0.6)
	screen_root.add_child(LoadoutView.make(selected_protector, selected_role, _setup_screen))

func _skin_row_refresh() -> void:
	if skin_row == null or not is_instance_valid(skin_row):
		return
	for ch in skin_row.get_children():
		skin_row.remove_child(ch)
		ch.queue_free()
	_pick_model()   # v1.5.2: the 3D body shows the skin you just picked
	_loadout_summary()   # v1.5
	var sk: Dictionary = Skins.for_hero(selected_protector)
	if sk.is_empty():
		return
	skin_row.add_child(_side_title("Skin   -   coins: %s" % Global.coins_text()))
	var sline := HBoxContainer.new()
	sline.add_theme_constant_override("separation", 10)
	sline.alignment = BoxContainer.ALIGNMENT_CENTER
	skin_row.add_child(sline)
	var cur := Global.equipped_skin(selected_protector)
	var d := _btn("Default", Vector2(110, 40), 15)
	d.toggle_mode = true
	d.button_pressed = cur == ""
	d.pressed.connect(func():
		Global.equip_skin(selected_protector, "")
		_skin_row_refresh())
	sline.add_child(d)
	var owned: bool = Global.owns_skin(sk["id"])
	var s := _btn(str(sk["name"]) if owned else "%s  (%d coins)" % [sk["name"], sk["price"]], Vector2(200, 40), 15)
	if not owned:
		s.tooltip_text = "Opens the Skin Shop"
	s.toggle_mode = true
	s.button_pressed = cur == sk["id"]
	s.pressed.connect(func():
		if Global.owns_skin(sk["id"]):
			Global.equip_skin(selected_protector, sk["id"])
			_skin_row_refresh()
		else:
			Global.player_role = selected_role
			Global.player_protector = selected_protector
			shop_pid = selected_protector
			_skins_screen())
	sline.add_child(s)

## v1.5: small gold label over a section of the side box.
func _side_title(t: String) -> Label:
	var l := _label(t.to_upper(), 14, Color(0.95, 0.8, 0.5, 0.85))
	return l
