extends Control
## Main menu: title screen -> pick role -> pick Protector -> difficulty -> start.

var screen_root: Control
var role_buttons: Dictionary = {}
var protector_box: HBoxContainer
var detail_label: RichTextLabel
var selected_role: String = ""
var selected_protector: String = ""

func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if Global.autotest or Global.start_now:
		Global.start_now = false
		_start.call_deferred()
		return
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_main_screen()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menushot="):
			_setup_screen()
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()

func _clear() -> void:
	if screen_root:
		screen_root.queue_free()
	screen_root = MarginContainer.new()
	screen_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		screen_root.add_theme_constant_override("margin_" + side, 40)
	add_child(screen_root)

func _btn(text: String, size := Vector2(320, 56), font_size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	return b

func _label(text: String, size: int, c := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ------------------------------------------------------------------ title screen
func _main_screen() -> void:
	_clear()
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	screen_root.add_child(v)
	v.add_child(_label("REALM OF PROTECTORS", 64, Color(1, 0.85, 0.45)))
	v.add_child(_label("A 3D MOBA  -  4 vs 4  -  three lanes and a jungle", 20, Color(0.8, 0.85, 0.95)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	v.add_child(spacer)
	var play := _btn("Play  -  Single Player vs Bots")
	play.pressed.connect(_setup_screen)
	var how := _btn("How to Play")
	how.pressed.connect(_howto_screen)
	var quit := _btn("Quit")
	quit.pressed.connect(func(): get_tree().quit())
	for b in [play, how, quit]:
		var c := CenterContainer.new()
		c.add_child(b)
		v.add_child(c)
	v.add_child(_label("Ranked and multiplayer modes are planned for later versions.", 14, Color(0.55, 0.6, 0.7)))

# ------------------------------------------------------------------ how to play
func _howto_screen() -> void:
	_clear()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	screen_root.add_child(v)
	v.add_child(_label("How to Play", 40, Color(1, 0.85, 0.45)))
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = false
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("normal_font_size", 18)
	t.text = """[b]Goal[/b]: destroy the enemy [color=#ff7070]Core[/color] in their base. Towers guard each lane; a tower is [i]Protected[/i] until the one in front of it falls. The Base Tower unlocks when any Inner Tower falls, and the Core unlocks when the Base Tower falls.

[b]Teams[/b]: 4 Protectors per side, one of each role:
  [color=#9fc5ff]Vanguard[/color] (fighter / tank) - top "Clash Lane"
  [color=#c49fff]Arcanist[/color] (witch / mage) - Mid Lane
  [color=#9fff9f]Stalker[/color] (jungler) - the jungle between the lanes, has Smite
  [color=#ffd27f]Ranger[/color] (marksman) - bottom "Gold Lane"

[b]Gold & levels[/b]: last-hit minions and monsters for gold, kill enemy Protectors (250g, more if they are on a streak) and towers. XP comes from being near dying enemies. Max level 15. Press P to shop [i]anywhere[/i] on the map. Games last about 8 minutes.
[b]Comebacks[/b]: if your team is behind you earn extra gold and XP, and you deal extra damage to higher-level enemy Protectors. Enemies are hidden unless your team can see them.

[b]Abilities[/b]: 1 2 3 and an ultimate on 4 (unlocks at level 4). You get one skill point per level: press [b]Ctrl + 1/2/3/4[/b] to learn or rank up.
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
	back.pressed.connect(_main_screen)
	var c := CenterContainer.new()
	c.add_child(back)
	v.add_child(c)

# ------------------------------------------------------------------ setup
func _setup_screen() -> void:
	_clear()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	screen_root.add_child(v)
	v.add_child(_label("1. Choose your role", 30, Color(1, 0.85, 0.45)))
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
	v.add_child(_label("2. Choose your Protector", 30, Color(1, 0.85, 0.45)))
	protector_box = HBoxContainer.new()
	protector_box.alignment = BoxContainer.ALIGNMENT_CENTER
	protector_box.add_theme_constant_override("separation", 20)
	protector_box.custom_minimum_size = Vector2(0, 90)
	v.add_child(protector_box)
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
	dl.text = "Bot difficulty:"
	dl.add_theme_font_size_override("font_size", 18)
	opts.add_child(dl)
	var diff := OptionButton.new()
	for i in Global.DIFFICULTY_NAMES.size():
		diff.add_item(Global.DIFFICULTY_NAMES[i], i)
	diff.selected = Global.difficulty
	diff.custom_minimum_size = Vector2(160, 40)
	diff.item_selected.connect(func(i): Global.difficulty = i)
	opts.add_child(diff)
	var al := CheckBox.new()
	al.text = "Auto-level my abilities"
	al.button_pressed = Global.auto_level
	al.toggled.connect(func(on): Global.auto_level = on)
	opts.add_child(al)
	var ab := CheckBox.new()
	ab.text = "Auto-buy recommended equipment"
	ab.button_pressed = Global.auto_buy
	ab.toggled.connect(func(on): Global.auto_buy = on)
	opts.add_child(ab)
	var sh := CheckBox.new()
	sh.text = "Shadows (turn off on slow PCs)"
	sh.button_pressed = Global.shadows
	sh.toggled.connect(func(on): Global.shadows = on)
	opts.add_child(sh)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var back := _btn("Back", Vector2(180, 56), 20)
	back.pressed.connect(_main_screen)
	row.add_child(back)
	var start := _btn("START MATCH", Vector2(360, 56), 26)
	start.pressed.connect(_start)
	row.add_child(start)
	var initial: String = Global.player_role if Global.player_role in Global.ROLES else "arcanist"
	_pick_role(initial)

func _pick_role(r: String) -> void:
	selected_role = r
	for k in role_buttons:
		role_buttons[k].button_pressed = (k == r)
	for c in protector_box.get_children():
		c.queue_free()
	var ids := Protectors.for_role(r)
	for id in ids:
		var pd: Dictionary = Protectors.LIST[id]
		var b := _btn("%s, %s" % [pd["name"], pd["title"]], Vector2(380, 70), 21)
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
	for i in 4:
		var a: Dictionary = pd["abilities"][i]
		txt += "[color=#ffd27f][b]%s - %s[/b][/color]: %s\n" % [keys[i], a["name"], a["desc"]]
	detail_label.text = txt

func _start() -> void:
	if selected_role != "":
		Global.player_role = selected_role
	if selected_protector != "":
		Global.player_protector = selected_protector
	if not Protectors.LIST.has(Global.player_protector) or Protectors.LIST[Global.player_protector]["role"] != Global.player_role:
		Global.player_protector = Protectors.for_role(Global.player_role)[0]
	get_tree().change_scene_to_file("res://scenes/game.tscn")
