extends Control
## Main menu: title screen -> pick role -> pick Protector -> difficulty -> start.
## Behind the menu a slowly orbiting camera shows the Azure base, built with the real world builder.

var screen_root: Control
var role_buttons: Dictionary = {}
var protector_box: HBoxContainer
var detail_label: RichTextLabel
var selected_role: String = ""
var selected_protector: String = ""
var backdrop: Node3D
var cam: Camera3D
var orbit: float = 0.6
var shade: ColorRect
var ability_row: HBoxContainer
var skin_row: HBoxContainer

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
	if goto == "history":
		_profile_screen("history")
	elif goto == "replay":
		_start()
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menushot="):
			if "--settings" in OS.get_cmdline_user_args():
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
				LoadingScreen.open(get_tree(), Protectors.pick_lineup(Global.player_protector, Global.player_role), "Single Player vs Bots  -  4 vs 4  -  Normal")
			elif "--training" in OS.get_cmdline_user_args():
				_training_screen()
			elif "--guides" in OS.get_cmdline_user_args():
				_guides_screen()
			elif "--skins" in OS.get_cmdline_user_args():
				_skins_screen()
			elif not "--title" in OS.get_cmdline_user_args():
				_setup_screen()
			await get_tree().create_timer(1.5).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()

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
	v.add_child(_heading("REALM OF PROTECTORS", 76))
	v.add_child(_label("A 3D MOBA  -  4 vs 4  -  three lanes and a jungle", 20, Color(0.86, 0.9, 1.0)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	v.add_child(spacer)
	# v1.5: a shorter menu. How to Play, Hero Guides and the Effects Lab / Test Mode live in Training.
	var play := _btn("PLAY", Vector2(380, 66), 28)
	play.tooltip_text = "Single player: you and 3 bots against 4 bots."
	play.pressed.connect(_setup_screen)
	var train := _btn("Training", Vector2(380, 54))
	train.tooltip_text = "How to Play, Hero Guides and %s." % ("the Effects Lab" if Global.admin else "Test Mode")
	train.pressed.connect(_training_screen)
	var prof := _btn("Profile", Vector2(380, 54))
	prof.tooltip_text = "Your info, match history and honors."
	prof.pressed.connect(func(): _profile_screen("info"))
	var skins := _btn("Skin Shop", Vector2(380, 54))
	skins.pressed.connect(_skins_screen)
	# v1.5: at most four big buttons (user request): no Quit (close the window instead),
	# Settings is a small gear button in the top-left corner.
	for b in [play, train, prof, skins]:
		var c := CenterContainer.new()
		c.add_child(b)
		v.add_child(c)
	v.add_child(_coin_badge())
	screen_root.add_child(_missions_panel())
	var sett := _btn("⚙  Settings", Vector2(170, 44), 18)
	sett.tooltip_text = "Sound, graphics, controls and key binds."
	sett.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sett.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	sett.pressed.connect(_settings_screen)
	screen_root.add_child(sett)

## v1.5: your rank and today's 3 daily missions (right side of the title screen).
func _missions_panel() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.06, 0.09, 0.86), UITheme.GOLD.darkened(0.2), 10, 2, 16.0))
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(360, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(_label("Ranked", 15, Color(0.75, 0.78, 0.85)))
	v.add_child(_label(Records.rank_text(), 22, Records.rank_color()))
	v.add_child(HSeparator.new())
	v.add_child(_label("Daily Missions", 22, UITheme.GOLD_BRIGHT))
	for ms in Records.daily_list():
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var t := _label(("✓  " if ms["done"] else "") + str(ms["text"]), 16, Color(0.6, 1.0, 0.7) if ms["done"] else Color(0.92, 0.92, 0.95))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(t)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = float(ms["goal"])
		bar.value = float(ms["prog"])
		bar.custom_minimum_size = Vector2(0, 8)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.45, 0.9, 0.55) if ms["done"] else UITheme.GOLD
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.13, 0.14, 0.19)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		var s := _label("Done  -  +%d coins paid" % ms["coins"] if ms["done"] else "%d / %d   -   +%d coins" % [ms["prog"], ms["goal"], ms["coins"]], 13, Color(1, 0.85, 0.45) if not ms["done"] else Color(0.6, 0.9, 0.65))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(s)
		v.add_child(row)
	v.add_child(_label("New missions every day. Test Mode does not count.", 12, Color(0.6, 0.63, 0.7)))
	return p

# ------------------------------------------------------------------ profile (v1.5)
## Info, Match History and Honors (see ProfileView).
func _profile_screen(tab := "info") -> void:
	_clear()
	shade.color = Color(0.02, 0.03, 0.06, 0.6)
	screen_root.add_child(ProfileView.make(tab, _main_screen, self))

# ------------------------------------------------------------------ training hub (v1.5)
## One place for learning: How to Play, Hero Guides, and the Effects Lab (admin) or Test Mode.
func _training_screen() -> void:
	_clear()
	Global.music.play("training")   # v1.5: the brave march plays across Training
	shade.color = Color(0.02, 0.03, 0.06, 0.45)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	screen_root.add_child(v)
	v.add_child(_heading("TRAINING", 56))
	v.add_child(_label("Learn the game, watch every Protector in action, or try skills on practice dummies.", 18, Color(0.86, 0.9, 1.0)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	row.add_child(_training_card("How to Play", "The basics: lanes, jungle, towers, items, controls and how to win.", "Read", _howto_screen))
	row.add_child(_training_card("Hero Guides", "Watch each of the %d Protectors play: every skill, the passive, when they are strong and their best combos." % Protectors.LIST.size(), "Watch", _guides_screen))
	var pname: String = str(Protectors.LIST.get(Global.player_protector, {}).get("name", "your Protector"))
	if Global.admin:
		row.add_child(_training_card("Effects Lab", "Admin: level 15, no cooldowns, every skin. Fire %s's skills to check effects. Pick another Protector on the Play screen." % pname, "Open lab", func():
			Global.practice = true
			Global.guide = ""
			Global.effects_lab = true
			_start(), Color(1.0, 0.6, 0.4)))
	else:
		row.add_child(_training_card("Test Mode", "Try %s's skills on dummies that cannot move. Change your level and turn off cooldowns. Pick another Protector on the Play screen." % pname, "Practice", func():
			Global.practice = true
			Global.guide = ""
			Global.effects_lab = false
			_start()))
	var back := _btn("Back", Vector2(200, 50), 20)
	back.pressed.connect(_main_screen)
	var bc := CenterContainer.new()
	bc.add_child(back)
	v.add_child(bc)

func _training_card(title: String, desc: String, action: String, fn: Callable, col := Color(1, 0.85, 0.5)) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(320, 230)
	var t := _label(title, 28, col)
	v.add_child(t)
	var d := _label(desc, 16, Color(0.86, 0.9, 1.0))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(320, 110)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	var b := _btn(action, Vector2(220, 50), 20)
	b.pressed.connect(fn)
	var bc := CenterContainer.new()
	bc.add_child(b)
	v.add_child(bc)
	return _panel(v)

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
func _settings_screen(back_to_setup := false) -> void:
	_clear()
	shade.color = Color(0.02, 0.03, 0.06, 0.45)
	var c := CenterContainer.new()
	screen_root.add_child(c)
	var sp := SettingsPanel.new()
	c.add_child(sp)
	sp.closed.connect(func():
		if back_to_setup:
			_setup_screen()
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
func _setup_screen() -> void:
	_clear()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	shade.color = Color(0.02, 0.03, 0.06, 0.45)
	screen_root.add_child(_panel(v))
	v.add_child(_heading("1. Choose your role", 32))
	var roles := HBoxContainer.new()
	roles.alignment = BoxContainer.ALIGNMENT_CENTER
	roles.add_theme_constant_override("separation", 14)
	v.add_child(roles)
	role_buttons.clear()
	for r in Global.ROLES:
		var info: Dictionary = Global.ROLE_INFO[r]
		var b := _btn("%s\n%s" % [info["name"], info["lane_name"]], Vector2(300, 74), 20)
		b.toggle_mode = true
		b.tooltip_text = info["desc"]
		var rr: String = r
		b.pressed.connect(func(): _pick_role(rr))
		roles.add_child(b)
		role_buttons[r] = b
	v.add_child(_heading("2. Choose your Protector", 32))
	protector_box = HBoxContainer.new()
	protector_box.alignment = BoxContainer.ALIGNMENT_CENTER
	protector_box.add_theme_constant_override("separation", 12)
	protector_box.custom_minimum_size = Vector2(0, 90)
	v.add_child(protector_box)
	ability_row = HBoxContainer.new()
	ability_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ability_row.add_theme_constant_override("separation", 26)
	v.add_child(ability_row)
	skin_row = HBoxContainer.new()
	skin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	skin_row.add_theme_constant_override("separation", 12)
	v.add_child(skin_row)
	detail_label = RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.custom_minimum_size = Vector2(0, 230)
	detail_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_label.add_theme_font_size_override("normal_font_size", 17)
	v.add_child(detail_label)
	var opts := HBoxContainer.new()
	opts.alignment = BoxContainer.ALIGNMENT_CENTER
	opts.add_theme_constant_override("separation", 24)
	v.add_child(opts)
	var dl := Label.new()
	dl.text = "Match:"
	dl.add_theme_font_size_override("font_size", 18)
	opts.add_child(dl)
	var diff := OptionButton.new()
	for i in Global.DIFFICULTY_NAMES.size():
		diff.add_item("Casual - " + Global.DIFFICULTY_NAMES[i] + " bots", i)
	diff.add_item("Ranked - " + Records.rank_text(), 3)
	diff.selected = 3 if Global.ranked else Global.difficulty
	diff.custom_minimum_size = Vector2(250, 40)
	diff.tooltip_text = "Ranked: win to earn stars and climb from Bronze to Mythic. The bots get harder as you rank up."
	diff.item_selected.connect(func(i):
		Global.ranked = i == 3
		if i < 3:
			Global.difficulty = i)
	opts.add_child(diff)
	var al := CheckBox.new()
	al.text = "Auto-level my abilities"
	al.button_pressed = Global.auto_level
	al.toggled.connect(func(on): Global.auto_level = on)
	opts.add_child(al)
	var ab := CheckBox.new()
	ab.text = "Auto-buy my build"
	ab.button_pressed = Global.auto_buy
	ab.toggled.connect(func(on): Global.auto_buy = on)
	opts.add_child(ab)
	var sr := CheckBox.new()
	sr.text = "Show my attack range"
	sr.tooltip_text = "A ring under your Protector: enemies inside it can be hit by your basic attack."
	sr.button_pressed = Global.show_range
	sr.toggled.connect(func(on):
		Global.show_range = on
		Global.save_settings())
	opts.add_child(sr)
	var ql := Label.new()
	ql.text = "Graphics:"
	ql.add_theme_font_size_override("font_size", 18)
	opts.add_child(ql)
	var qual := OptionButton.new()
	for i in Global.QUALITY_NAMES.size():
		qual.add_item(Global.QUALITY_NAMES[i], i)
	qual.selected = Global.quality
	qual.custom_minimum_size = Vector2(200, 40)
	qual.tooltip_text = "Low is fastest on slow PCs. High adds shadows, glow, grass and particles."
	qual.item_selected.connect(func(i):
		Global.set_quality(i)
		Global.save_settings())
	opts.add_child(qual)
	var sl := Label.new()
	sl.text = "Sound:"
	sl.add_theme_font_size_override("font_size", 18)
	opts.add_child(sl)
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Global.sfx.volume if Global.sfx else 0.8
	vol.custom_minimum_size = Vector2(140, 30)
	vol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vol.value_changed.connect(func(x):
		if Global.sfx:
			Global.sfx.volume = x
		if Global.music:
			Global.music.refresh_volume()
	)
	vol.drag_ended.connect(func(_c):
		Global.sound("hit", null, 0.0, 0.0)
		Global.save_settings())
	opts.add_child(vol)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var back := _btn("Back", Vector2(180, 56), 20)
	back.pressed.connect(_main_screen)
	row.add_child(back)
	var sett := _btn("Settings", Vector2(180, 56), 20)
	sett.pressed.connect(func():
		Global.player_role = selected_role
		Global.player_protector = selected_protector
		_settings_screen(true))
	row.add_child(sett)
	var test := _btn("TEST MODE", Vector2(220, 56), 22)
	test.tooltip_text = "Try your Protector's skills on dummies that cannot move. Change your level, turn off cooldowns, and see your damage."
	test.pressed.connect(func():
		Global.practice = true
		Global.effects_lab = false
		Global.guide = ""
		_start())
	row.add_child(test)
	var gbtn := _btn("HERO GUIDE", Vector2(200, 56), 20)
	gbtn.tooltip_text = "Watch this Protector play: every skill, the passive, when they are strong and their best combos."
	gbtn.pressed.connect(func():
		Global.practice = true
		Global.guide = selected_protector
		_start())
	row.add_child(gbtn)
	if Global.admin:
		var lab := _btn("EFFECTS LAB", Vector2(200, 56), 20)
		lab.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4))
		lab.tooltip_text = "Admin: Test Mode at level 15, no cooldowns, every skin unlocked."
		lab.pressed.connect(func():
			Global.practice = true
			Global.guide = ""
			Global.effects_lab = true
			_start())
		row.add_child(lab)
	var start := _btn("START MATCH", Vector2(360, 56), 26)
	start.pressed.connect(func():
		Global.practice = false
		Global.effects_lab = false
		Global.guide = ""
		_start())
	row.add_child(start)
	var initial: String = Global.player_role if Global.player_role in Global.ROLES else "arcanist"
	_pick_role(initial)

func _pick_role(r: String) -> void:
	selected_role = r
	for k in role_buttons:
		role_buttons[k].button_pressed = (k == r)
	for c in protector_box.get_children():
		c.queue_free()
	# v1.4: easiest first. v1.5: this role's own Protectors, then flex picks after a divider,
	# with narrower buttons when there are more than 5 so the row never runs off the screen.
	var ids: Array = Protectors.for_role_sorted(r, true)
	var flex: Array = Protectors.for_role_sorted(r).filter(func(x): return not x in ids)
	ids.append_array(flex)
	var avail: float = get_viewport().get_visible_rect().size.x - 200.0 - 16.0   # panel margins and the divider
	var bw: float = clampf((avail - 12.0 * ids.size()) / float(ids.size()), 150.0, 290.0)
	var fs: int = 18 if bw >= 250.0 else 16
	for id in ids:
		var pd: Dictionary = Protectors.LIST[id]
		if id == (flex[0] if not flex.is_empty() else ""):
			var sep := VSeparator.new()
			sep.custom_minimum_size = Vector2(4, 80)
			protector_box.add_child(sep)
		var b := _btn("%s
%s
 " % [pd["name"], pd["title"]], Vector2(bw, 88), fs)
		var rv := RatingView.new()
		rv.compact = true
		rv.pid = id
		rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv.position = Vector2((bw - 90.0) * 0.5 + 6.0, 66)
		rv.size = Vector2(90, 18)
		b.add_child(rv)
		b.tooltip_text = "%s - difficulty %d/5 (%s)" % [pd["name"], int(pd.get("difficulty", 1)), Protectors.diff_name(id)]
		if pd["role"] != r:
			# v1.5: a flex pick (this Protector's main role is another one)
			var fl := _label("FLEX", 13, Color(0.45, 0.9, 1.0))
			fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fl.position = Vector2(bw - 48.0, 4)
			b.add_child(fl)
			b.tooltip_text += "
Flex pick: usually a %s, here played as a %s" % [Global.ROLE_INFO[pd["role"]]["name"], Global.ROLE_INFO[r]["name"]]
		b.toggle_mode = true
		b.set_meta("id", id)
		var iid: String = id
		b.pressed.connect(func(): _pick_protector(iid))
		protector_box.add_child(b)
	var pick: String = Global.player_protector if Global.player_protector in ids else ids[0]
	_pick_protector(pick)

func _pick_protector(id: String) -> void:
	selected_protector = id
	for b in protector_box.get_children():
		if b.has_meta("id"):
			b.button_pressed = (b.get_meta("id") == id)
	var pd: Dictionary = Protectors.LIST[id]
	var info: Dictionary = Global.ROLE_INFO[pd["role"]]
	var txt := "[center][b][font_size=24]%s, %s[/font_size][/b]\n[i]%s[/i]\nRole: %s (%s). %s[/center]\n" % [pd["name"], pd["title"], pd["lore"], info["name"], info["lane_name"], info["desc"]]
	var keys := ["1", "2", "3", "4 (ultimate)"]
	var pas: Dictionary = pd.get("passive", {})
	if not pas.is_empty():
		txt += "[color=#9fe0ff][b]Passive - %s[/b][/color]: %s\n" % [pas["name"], pas["desc"]]
	for i in 4:
		var a: Dictionary = pd["abilities"][i]
		txt += "[color=#ffd27f][b]%s - %s[/b][/color]: %s\n" % [keys[i], a["name"], a["desc"]]
		# v1.4: recast stages and the other stance's version
		if a.has("stages"):
			for stg in a["stages"]:
				txt += "     [color=#8ff0ff]recast - %s[/color]: %s\n" % [stg["name"], stg["desc"]]
		if a.has("alt"):
			txt += "     [color=#ff9fc0]%s - %s[/color]: %s\n" % [str(pd.get("stances", ["", "Other stance"])[1]), a["alt"]["name"], a["alt"]["desc"]]
	detail_label.text = txt
	# ability icons with names
	for c in ability_row.get_children():
		c.queue_free()
	if not pas.is_empty():
		var pc := VBoxContainer.new()
		pc.add_theme_constant_override("separation", 4)
		var piv := IconView.new()
		piv.key = "ab:" + str(pas["name"])
		piv.bg = pd["accent"].darkened(0.45)
		piv.custom_minimum_size = Vector2(64, 64)
		piv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		piv.tooltip_text = "Passive - %s: %s" % [pas["name"], pas["desc"]]
		pc.add_child(piv)
		pc.add_child(_label("Passive  %s" % pas["name"], 14, Color(0.62, 0.88, 1.0)))
		ability_row.add_child(pc)
	for i in 4:
		var a2: Dictionary = pd["abilities"][i]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		var iv := IconView.new()
		iv.key = "ab:" + str(a2["name"])
		iv.bg = pd["accent"].darkened(0.25)
		iv.custom_minimum_size = Vector2(64, 64)
		iv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		iv.tooltip_text = "%s: %s" % [a2["name"], a2["desc"]]
		col.add_child(iv)
		var nl := _label("%s  %s" % [keys[i].substr(0, 1), a2["name"]], 14, Color(1, 0.88, 0.55))
		col.add_child(nl)
		ability_row.add_child(col)
	# v1.4: difficulty and ratings
	var rv := RatingView.new()
	rv.pid = id
	rv.custom_minimum_size = Vector2(305, 112)
	ability_row.add_child(rv)
	_skin_row_refresh()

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
	var fxc: Color = sk["fx"] if shop_preview_skin else pd["accent"]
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
	shop_t = 0.0
	# text and button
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
	var l := _label("Loadout:", 18)
	skin_row.add_child(l)
	var keys: Array = []
	for sp in Loadout.spells_for(selected_protector, selected_role):
		keys.append("spell:" + sp)
	keys.append("")
	for id in Loadout.build_for(selected_protector, selected_role):
		keys.append("item:" + id)
	for k in keys:
		if k == "":
			var sep := VSeparator.new()
			skin_row.add_child(sep)
			continue
		var iv := IconView.new()
		iv.key = k
		iv.custom_minimum_size = Vector2(40, 40)
		iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var parts: PackedStringArray = k.split(":")
		iv.tooltip_text = str(Hero.SPELLS[parts[1]]["name"]) if parts[0] == "spell" else str(Items.LIST[parts[1]]["name"])
		skin_row.add_child(iv)
	var e := _btn("Edit Loadout", Vector2(180, 40), 17)
	e.tooltip_text = "Choose your battle spells and item build for this Protector."
	e.pressed.connect(_loadout_screen)
	skin_row.add_child(e)
	skin_row.add_child(VSeparator.new())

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
	_loadout_summary()   # v1.5
	var sk: Dictionary = Skins.for_hero(selected_protector)
	if sk.is_empty():
		return
	var l := Label.new()
	l.text = "Skin:"
	l.add_theme_font_size_override("font_size", 18)
	skin_row.add_child(l)
	var cur := Global.equipped_skin(selected_protector)
	var d := _btn("Default", Vector2(150, 40), 17)
	d.toggle_mode = true
	d.button_pressed = cur == ""
	d.pressed.connect(func():
		Global.equip_skin(selected_protector, "")
		_skin_row_refresh())
	skin_row.add_child(d)
	var owned: bool = Global.owns_skin(sk["id"])
	var s := _btn(str(sk["name"]) if owned else "%s  (%d coins - Skin Shop)" % [sk["name"], sk["price"]], Vector2(260, 40), 17)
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
	skin_row.add_child(s)
	var c := _label("Coins: %s" % Global.coins_text(), 17, Color(1, 0.85, 0.35))
	skin_row.add_child(c)
