class_name LoadoutView
extends VBoxContainer
## v1.5: the Loadout screen (opened from the match setup). Pick the 2 battle spells and the
## 6-item build for one Protector in one role. Changes are saved straight away (Loadout.set_loadout).
##   Spells: click a slot, then a spell (Stalkers always keep Smite in slot 2).
##   Build:  click a slot, then an item. Click a filled slot again to empty it.

const CATS := [["attack", "Attack"], ["magic", "Magic"], ["defense", "Defense"], ["boots", "Boots"], ["jungle", "Jungle"]]

var pid := ""
var role := ""
var spells: Array = []
var build: Array = []          # always 6 entries, "" = empty slot
var spell_sel := 0
var build_sel := 0
var cat := "attack"
var on_back: Callable

var spell_slots: Array = []
var build_slots: Array = []
var spell_grid: GridContainer
var item_grid: GridContainer
var cat_btns: Dictionary = {}
var info: RichTextLabel
var custom_lbl: Label

static func make(p: String, r: String, back: Callable) -> LoadoutView:
	var v := LoadoutView.new()
	v.pid = p
	v.role = r
	v.on_back = back
	v.spells = Loadout.spells_for(p, r)
	var b: Array = Loadout.build_for(p, r)
	v.build = b.duplicate()
	while v.build.size() < Items.MAX_SLOTS:
		v.build.append("")
	v.cat = "magic" if r == "arcanist" else ("defense" if r == "vanguard" else "attack")
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v._build_ui()
	return v

# ------------------------------------------------------------------ layout
func _build_ui() -> void:
	var pd: Dictionary = Protectors.LIST[pid]
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 16)
	add_child(head)
	head.add_child(HeroBadge.make(pid, 64, -1, true))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	head.add_child(hv)
	hv.add_child(UITheme.title("LOADOUT", 40, UITheme.GOLD_BRIGHT))
	hv.add_child(_lbl("%s  -  %s" % [pd["name"], Global.ROLE_INFO[role]["name"]], 18, LoadingScreen.ROLE_COLS.get(role, Color.WHITE)))

	var panel := PanelContainer.new()
	var sb := UITheme.panel_style(20)
	sb.bg_color.a = 0.9
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(1260, 0)
	var pc := CenterContainer.new()
	pc.add_child(panel)
	add_child(pc)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)

	# --- battle spells
	body.add_child(_section("Battle Spells", "Pick 2. Press D / F (or 1 / 2) in the match to cast them."))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 26)
	body.add_child(srow)
	var sl := HBoxContainer.new()
	sl.add_theme_constant_override("separation", 10)
	srow.add_child(sl)
	for i in 2:
		var s := Slot.new()
		s.custom_minimum_size = Vector2(74, 74)
		var ii := i
		s.pressed.connect(func(): _pick_spell_slot(ii))
		sl.add_child(s)
		spell_slots.append(s)
	srow.add_child(VSeparator.new())
	spell_grid = GridContainer.new()
	spell_grid.columns = Loadout.SPELL_ORDER.size()
	spell_grid.add_theme_constant_override("h_separation", 8)
	srow.add_child(spell_grid)
	for sp in Loadout.SPELL_ORDER:
		spell_grid.add_child(_card("spell:" + sp, str(Hero.SPELLS[sp]["name"]), "%ds" % int(Hero.SPELLS[sp]["cd"]), _on_spell.bind(sp), 52))

	body.add_child(HSeparator.new())
	# --- item build
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 12)
	body.add_child(bh)
	bh.add_child(_section("Item Build", "6 finished items, in the order you want to buy them. Quick buy (5) and auto-buy follow it."))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(spacer)
	custom_lbl = _lbl("", 15, Color(0.6, 0.9, 1.0))
	bh.add_child(custom_lbl)
	var rec := _small_btn("Use Recommended")
	rec.tooltip_text = "Put back this Protector's recommended build."
	rec.pressed.connect(_use_recommended)
	bh.add_child(rec)
	var clr := _small_btn("Clear")
	clr.pressed.connect(func():
		for i in build.size():
			build[i] = ""
		build_sel = 0
		_info("Build cleared. Pick items for each slot - an empty build uses the recommended one.")
		_save())
	bh.add_child(clr)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	body.add_child(brow)
	for i in Items.MAX_SLOTS:
		var s := Slot.new()
		s.custom_minimum_size = Vector2(74, 74)
		s.number = i + 1
		var ii := i
		s.pressed.connect(func(): _pick_build_slot(ii))
		brow.add_child(s)
		build_slots.append(s)
	var ctabs := HBoxContainer.new()
	ctabs.add_theme_constant_override("separation", 8)
	body.add_child(ctabs)
	for c in CATS:
		var b := _small_btn(c[1])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(130, 36)
		var cc: String = c[0]
		b.pressed.connect(func():
			cat = cc
			_fill_items())
		ctabs.add_child(b)
		cat_btns[cc] = b
	item_grid = GridContainer.new()
	item_grid.columns = 9
	item_grid.add_theme_constant_override("h_separation", 8)
	item_grid.add_theme_constant_override("v_separation", 6)
	item_grid.custom_minimum_size = Vector2(0, 230)
	body.add_child(item_grid)

	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(0, 52)
	info.add_theme_font_size_override("normal_font_size", 16)
	body.add_child(info)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	add_child(row)
	var reset := _small_btn("Reset All")
	reset.custom_minimum_size = Vector2(180, 50)
	reset.tooltip_text = "Recommended spells and build for this Protector."
	reset.pressed.connect(func():
		spells = Loadout.default_spells(role)
		spell_sel = 0
		_use_recommended())
	row.add_child(reset)
	var done := _small_btn("Done")
	done.custom_minimum_size = Vector2(240, 50)
	done.add_theme_font_size_override("font_size", 22)
	done.pressed.connect(func():
		Global.sound("click", null, 0.0, 0.0)
		on_back.call())
	row.add_child(done)

	build_sel = _first_empty()
	_fill_items()
	_refresh()
	_info("Click a slot, then a spell or an item to put in it.")

func _section(title: String, sub: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var t := _lbl(title, 22, UITheme.GOLD_BRIGHT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var s := _lbl(sub, 14, Color(0.72, 0.75, 0.82))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(s)
	return v

func _lbl(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

func _small_btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(170, 38)
	b.add_theme_font_size_override("font_size", 17)
	return b

## A pickable spell or item: icon with its name and cost / cooldown underneath.
func _card(key: String, title: String, sub: String, fn: Callable, icon := 56) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.custom_minimum_size = Vector2(122, 0)
	var s := Slot.new()
	s.key = key
	s.custom_minimum_size = Vector2(icon, icon)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.pressed.connect(fn)
	s.mouse_entered.connect(func(): _hover(key))
	v.add_child(s)
	var n := _lbl(title, 13, Color(0.92, 0.92, 0.95))
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size = Vector2(122, 0)
	v.add_child(n)
	v.add_child(_lbl(sub, 12, Color(1, 0.85, 0.45)))
	v.set_meta("key", key)
	v.set_meta("slot", s)
	return v

func _fill_items() -> void:
	for c in item_grid.get_children():
		c.queue_free()
	for k in cat_btns:
		cat_btns[k].button_pressed = k == cat
	for id in Loadout.finished_items(cat):
		item_grid.add_child(_card("item:" + id, str(Items.LIST[id]["name"]), "%d gold" % int(Items.LIST[id]["cost"]), _on_item.bind(id)))
	_refresh()

# ------------------------------------------------------------------ actions
func _pick_spell_slot(i: int) -> void:
	Global.sound("click", null, 0.0, 0.0)
	if i == Loadout.locked_slot(role):
		_info("[color=#ffb070]Stalkers always carry Smite - the jungle needs it.[/color]")
		return
	spell_sel = i
	_refresh()

func _on_spell(sp: String) -> void:
	_hover("spell:" + sp)
	var why := Loadout.spell_block_reason(sp, role)
	if why != "":
		_info("[color=#ffb070]%s: %s.[/color]" % [Hero.SPELLS[sp]["name"], why])
		Global.sound("error", null, -6.0, 0.0, 250)
		return
	if spell_sel == Loadout.locked_slot(role):
		spell_sel = 0
	var other := 1 - spell_sel
	if spells[other] == sp:
		if other == Loadout.locked_slot(role):
			return
		spells[other] = spells[spell_sel]   # swap the two
	spells[spell_sel] = sp
	Global.sound("click", null, 0.0, 0.0)
	# moving on to the other slot makes picking both quick
	if Loadout.locked_slot(role) == -1:
		spell_sel = other
	_save()

func _pick_build_slot(i: int) -> void:
	Global.sound("click", null, 0.0, 0.0)
	if build_sel == i and build[i] != "":
		_info("Removed %s from the build." % Items.LIST[build[i]]["name"])
		build[i] = ""
		_save()
		return
	build_sel = i
	if build[i] != "":
		_hover("item:" + build[i])
	_refresh()

func _on_item(id: String) -> void:
	_hover("item:" + id)
	var trial := build.duplicate()
	var at := trial.find(id)
	if at >= 0:
		trial[at] = trial[build_sel]   # already in the build: swap places
	trial[build_sel] = id
	var why := Loadout.build_problem(_compact(trial), spells)
	if why != "":
		_info("[color=#ffb070]Can't add %s: %s.[/color]" % [Items.LIST[id]["name"], why])
		Global.sound("error", null, -6.0, 0.0, 250)
		return
	build = trial
	Global.sound("click", null, 0.0, 0.0)
	var nxt := _first_empty()
	if nxt >= 0:
		build_sel = nxt
	_save()

func _use_recommended() -> void:
	var b: Array = Items.build_for(pid, role)
	for i in build.size():
		build[i] = b[i] if i < b.size() else ""
	build_sel = 0
	_info("Using the recommended build.")
	_save()

func _first_empty() -> int:
	for i in build.size():
		if build[i] == "":
			return i
	return clampi(build_sel, 0, build.size() - 1)

func _compact(b: Array) -> Array:
	return b.filter(func(x): return x != "")

func _save() -> void:
	var b := _compact(build)
	# a jungle item without Smite (e.g. after changing spells) is dropped from the build
	if Loadout.build_problem(b, spells) == "jungle items need Smite":
		for i in build.size():
			if build[i] != "" and Items.LIST[build[i]]["cat"] == "jungle":
				build[i] = ""
		b = _compact(build)
	Loadout.set_loadout(pid, role, spells, b if not b.is_empty() else Items.build_for(pid, role))
	_refresh()

# ------------------------------------------------------------------ display
func _hover(key: String) -> void:
	var parts := key.split(":")
	if parts[0] == "spell":
		var s: Dictionary = Hero.SPELLS[parts[1]]
		var why := Loadout.spell_block_reason(parts[1], role)
		_info("[b][color=#ffd27f]%s[/color][/b]  (cooldown %ds)%s\n%s" % [s["name"], int(s["cd"]), "   [color=#ff9070]%s[/color]" % why if why != "" else "", s["desc"]])
	else:
		var id := parts[1]
		var it: Dictionary = Items.LIST[id]
		var txt := "[b][color=#ffd27f]%s[/color][/b]  (%d gold)   [color=#c8d0e0]%s[/color]" % [it["name"], int(it["cost"]), Items.stat_lines(id).replace("\n", ",  ")]
		if it.has("passive"):
			txt += "\n[color=#9fe0ff]%s:[/color] %s" % [it["passive"]["name"], it["passive"]["desc"]]
		_info(txt)

func _info(t: String) -> void:
	if info != null:
		info.text = t

func _refresh() -> void:
	var lock := Loadout.locked_slot(role)
	for i in spell_slots.size():
		var s: Slot = spell_slots[i]
		s.key = "spell:" + str(spells[i])
		s.selected = i == spell_sel
		s.locked = i == lock
		s.tooltip_text = "%s: %s" % [Hero.SPELLS[spells[i]]["name"], Hero.SPELLS[spells[i]]["desc"]]
		s.queue_redraw()
	for c in spell_grid.get_children():
		var sp: String = str(c.get_meta("key")).split(":")[1]
		var s2: Slot = c.get_meta("slot")
		s2.dim = Loadout.spell_block_reason(sp, role) != ""
		s2.chosen = sp in spells
		s2.queue_redraw()
	for i in build_slots.size():
		var s: Slot = build_slots[i]
		s.key = ("item:" + str(build[i])) if build[i] != "" else ""
		s.selected = i == build_sel
		s.tooltip_text = str(Items.LIST[build[i]]["name"]) if build[i] != "" else "Empty - pick an item below"
		s.queue_redraw()
	for c in item_grid.get_children():
		if c.is_queued_for_deletion():
			continue
		var id: String = str(c.get_meta("key")).split(":")[1]
		var s3: Slot = c.get_meta("slot")
		s3.chosen = id in build
		s3.dim = Items.LIST[id]["cat"] == "jungle" and not "smite" in spells
		s3.queue_redraw()
	var custom := _compact(build) != Items.build_for(pid, role)
	custom_lbl.text = "Custom build" if custom else "Recommended build"

## A square icon button: selected = gold frame, chosen = tick, locked = padlock, dim = greyed.
class Slot extends Button:
	var key := ""
	var selected := false
	var chosen := false
	var locked := false
	var dim := false
	var number := 0

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		flat = true

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if key == "":
			draw_rect(r, Color(0.09, 0.1, 0.14))
			var f := get_theme_default_font()
			draw_string(f, Vector2(0, size.y * 0.62), "+", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.42), Color(0.4, 0.42, 0.5))
		else:
			Icons.draw_icon(self, key, r.grow(-2.0), Color(0, 0, 0, 0), dim)
		if number > 0:
			var f2 := get_theme_default_font()
			draw_string(f2, Vector2(5, 16), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))
		var frame := Color(0.35, 0.37, 0.45)
		var w := 1.5
		if chosen:
			frame = Color(0.5, 0.95, 0.6)
			w = 2.5
		if selected:
			frame = UITheme.GOLD_BRIGHT
			w = 3.5
		if is_hovered() and not selected:
			frame = frame.lightened(0.35)
		draw_rect(r, frame, false, w)
		if chosen and not selected:
			var c := Vector2(size.x - 11, 11)
			draw_circle(c, 8, Color(0.2, 0.6, 0.3))
			draw_polyline(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 3), c + Vector2(4, -3)]), Color.WHITE, 2.0)
		if locked:
			var lc := Vector2(size.x - 12, size.y - 12)
			draw_rect(Rect2(lc - Vector2(6, 3), Vector2(12, 9)), Color(1, 0.85, 0.45))
			draw_arc(lc + Vector2(0, -3), 4.0, PI, TAU, 8, Color(1, 0.85, 0.45), 2.0)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
			queue_redraw()
