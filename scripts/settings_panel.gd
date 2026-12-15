class_name SettingsPanel
extends PanelContainer
## v1.0 Settings: movement (mouse or WASD), ability keys (1234 / QWER / ZXCV), cast mode,
## and every key binding (click a key, then press the new key). Used by the main menu and
## the in-game pause menu. Everything is saved to user://settings.cfg.

signal closed

var waiting := ""                 # action waiting for a new key
var rows: Dictionary = {}         # action -> Button
var row_labels: Dictionary = {}   # action -> Label
var note: Label
var move_opt: OptionButton
var keys_opt: OptionButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UITheme.get_theme()
	var sb := UITheme.panel_style(22)
	sb.bg_color.a = 0.94
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var t := UITheme.title("Settings", 34, UITheme.GOLD_BRIGHT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var grid := GridContainer.new()
	grid.columns = 4   # v1.5: two options per row, so the panel fits the screen
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	move_opt = _option(grid, "Movement", Global.MOVE_MODE_NAMES, Global.move_mode, func(i):
		Global.move_mode = i
		Global.reset_binds()
		_refresh())
	keys_opt = _option(grid, "Ability keys", Global.KEY_PRESET_NAMES, Global.key_preset, func(i):
		Global.key_preset = i
		Global.reset_binds()
		_refresh())
	_option(grid, "Casting", Global.CAST_MODE_NAMES, Global.cast_mode, func(i):
		Global.cast_mode = i
		Global.save_settings())
	# v1.5 publishing: window mode (F11 switches it too)
	_option(grid, "Display", Global.DISPLAY_NAMES, Global.display_mode, func(i):
		Global.set_display(i)
		Global.save_settings())
	# v1.5: music volume (the menu theme in the music folder)
	var ml := Label.new()
	ml.text = "Music"
	ml.add_theme_font_size_override("font_size", 18)
	grid.add_child(ml)
	var ms := HSlider.new()
	ms.min_value = 0.0
	ms.max_value = 1.0
	ms.step = 0.05
	ms.value = Global.music.level if Global.music else 0.6
	ms.custom_minimum_size = Vector2(220, 30)
	ms.value_changed.connect(func(x):
		if Global.music:
			Global.music.level = x
			Global.music.refresh_volume())
	ms.drag_ended.connect(func(_c): Global.save_settings())
	grid.add_child(ms)
	var kh := Label.new()
	kh.text = "Key bindings  (click a key, then press the new one)"
	kh.add_theme_font_size_override("font_size", 16)
	kh.add_theme_color_override("font_color", Color(1, 0.88, 0.55))
	v.add_child(kh)
	var kg := GridContainer.new()
	kg.columns = 4
	kg.add_theme_constant_override("h_separation", 12)
	kg.add_theme_constant_override("v_separation", 4)
	v.add_child(kg)
	for a in Global.ACTION_ORDER:
		var l := Label.new()
		l.text = Global.ACTION_NAMES[a]
		l.custom_minimum_size = Vector2(190, 0)
		l.add_theme_font_size_override("font_size", 15)
		kg.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		var aa: String = a
		b.pressed.connect(func(): _wait_for(aa))
		kg.add_child(b)
		rows[a] = b
		row_labels[a] = l
	note = Label.new()
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(600, 0)
	v.add_child(note)
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_theme_constant_override("separation", 16)
	v.add_child(br)
	var reset := Button.new()
	reset.text = "Reset keys to defaults"
	reset.custom_minimum_size = Vector2(240, 44)
	reset.pressed.connect(func():
		Global.reset_binds()
		_refresh())
	br.add_child(reset)
	var done := Button.new()
	done.text = "Done"
	done.custom_minimum_size = Vector2(180, 44)
	done.pressed.connect(func():
		Global.save_settings()
		closed.emit())
	br.add_child(done)
	_refresh()

func _option(grid: GridContainer, label: String, names: Array, sel: int, fn: Callable) -> OptionButton:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 18)
	grid.add_child(l)
	var o := OptionButton.new()
	for i in names.size():
		o.add_item(names[i], i)
	o.selected = sel
	o.custom_minimum_size = Vector2(340, 38)
	o.focus_mode = Control.FOCUS_NONE
	o.item_selected.connect(func(i):
		Global.sound("click", null, -6.0, 0.0)
		fn.call(i))
	grid.add_child(o)
	return o

func _refresh() -> void:
	waiting = ""
	for a in rows:
		rows[a].text = Global.key_label(a)
		var show: bool = not (a.begins_with("move_") and Global.move_mode != 1)
		rows[a].disabled = not show
		row_labels[a].modulate.a = 1.0 if show else 0.4
	var txt := ""
	if Global.move_mode == 1:
		txt = "WASD mode: hold %s %s %s %s to walk (right-click still moves and attacks, left-click attack-moves). " % [
			Global.key_label("move_up"), Global.key_label("move_left"), Global.key_label("move_down"), Global.key_label("move_right")]
		if Global.key_preset == 1:
			txt += "W is used for walking, so the abilities are on Q E R F and the summoner spells on 1 and 2. "
	if Global.cast_mode == 1:
		txt += "Quick cast: abilities fire the moment you press the key, at the cursor."
	else:
		txt += "Hold an ability key to see where it will land, release to cast."
	note.text = txt
	Global.save_settings()

func _wait_for(a: String) -> void:
	waiting = a
	rows[a].text = "press a key..."
	Global.sound("click", null, -6.0, 0.0)

func _input(event: InputEvent) -> void:
	if waiting == "" or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode != KEY_ESCAPE:
			Global.rebind(waiting, event.keycode)
		_refresh()
