class_name ProfileView
extends VBoxContainer
## v1.5: the Profile screen with three tabs (and a Settings tab that opens the settings screen):
##   Info          - your name, account level, overall stats, role win rates and recent form
##   Match History - your last 50 matches; click one to see its full match report
##   Honors        - achievements (each pays coins once) and Protector mastery tiers

var tab := "info"
var content: Control
var tab_btns: Dictionary = {}
var on_back: Callable
var overlay_parent: Control   # where a match report opens (full screen)
var on_settings: Callable     # v1.5: the Settings tab opens the settings screen

static func make(start_tab: String, back: Callable, overlay_host: Control, settings := Callable()) -> ProfileView:
	var p := ProfileView.new()
	p.on_settings = settings
	p.tab = start_tab
	p.on_back = back
	p.overlay_parent = overlay_host
	p.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_theme_constant_override("separation", 12)
	p._build()
	return p

func _build() -> void:
	Records.ensure()
	var h := UITheme.title("PROFILE", 48, UITheme.GOLD_BRIGHT)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(h)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	add_child(tabs)
	var tab_list := [["info", "Info"], ["history", "Match History"], ["honors", "Honors"]]
	if on_settings.is_valid():
		tab_list.append(["settings", "Settings"])   # v1.5 (user): Settings lives in Profile
	for t in tab_list:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(220, 46)
		b.add_theme_font_size_override("font_size", 20)
		var id: String = t[0]
		b.pressed.connect(func():
			Global.sound("click", null, 0.0, 0.0)
			if id == "settings":
				on_settings.call()
			else:
				_show(id))
		tabs.add_child(b)
		tab_btns[id] = b
	content = PanelContainer.new()
	var sb := UITheme.panel_style(22)
	sb.bg_color.a = 0.88
	content.add_theme_stylebox_override("panel", sb)
	content.custom_minimum_size = Vector2(1180, 600)
	var cc := CenterContainer.new()
	cc.add_child(content)
	add_child(cc)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(200, 48)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func():
		Global.sound("click", null, 0.0, 0.0)
		on_back.call())
	var bc := CenterContainer.new()
	bc.add_child(back)
	add_child(bc)
	_show(tab)

func _show(id: String) -> void:
	tab = id
	for k in tab_btns:
		tab_btns[k].button_pressed = k == id
	for c in content.get_children():
		c.queue_free()
	match id:
		"history": content.add_child(_history())
		"honors": content.add_child(_honors())
		_: content.add_child(_info())

func _lbl(text: String, size: int, c := Color(0.93, 0.92, 0.88), align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

# ------------------------------------------------------------------ Info
func _favourite() -> String:
	var best := ""
	var n := 0
	for pid in Records.data["mastery"]:
		var g := int(Records.data["mastery"][pid]["games"])
		if g > n:
			n = g
			best = pid
	return best if best != "" else Global.player_protector

func _info() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	# left: who you are
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(330, 0)
	h.add_child(left)
	var fav := _favourite()
	var bc := CenterContainer.new()
	bc.add_child(HeroBadge.make(fav, 130, -1, true))
	left.add_child(bc)
	var name_edit := LineEdit.new()
	name_edit.text = Records.player_name()
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.max_length = 18
	name_edit.add_theme_font_size_override("font_size", 24)
	name_edit.tooltip_text = "Click to change your name"
	name_edit.text_submitted.connect(func(t): Records.set_player_name(t))
	name_edit.focus_exited.connect(func(): Records.set_player_name(name_edit.text))
	left.add_child(name_edit)
	left.add_child(_lbl("Account Level %d" % Records.level(), 22, UITheme.GOLD_BRIGHT))
	var xp := _bar(Records.level_progress(), UITheme.GOLD, Vector2(0, 12))
	left.add_child(xp)
	left.add_child(_lbl("%d XP  -  next level at %d" % [Records.stat("xp"), Records.level() * Records.level() * 150], 13, Color(0.7, 0.74, 0.82)))
	left.add_child(_lbl("Favourite Protector: %s" % str(Protectors.LIST.get(fav, {}).get("name", "-")), 16))
	left.add_child(_lbl("Coins: %s" % Global.coins_text(), 18, Color(1, 0.85, 0.35)))
	left.add_child(_lbl("Rank: " + Records.rank_text(), 18, Records.rank_color()))
	left.add_child(_lbl("Best: %s   -   Ranked %d / %d wins" % [Records.RANKS[Records.rank_tier(Records.stat("best_rank"))][0], Records.stat("ranked_wins"), Records.stat("ranked_games")], 13, Color(0.7, 0.73, 0.8)))
	# right: numbers
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	var games := Records.stat("games")
	var wins := Records.stat("wins")
	var g := maxf(1.0, games)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 12)
	right.add_child(grid)
	var honors_n: int = Records.data["honors"].size()
	var tiles := [
		["Matches", str(games)], ["Wins", str(wins)], ["Win rate", ("%d%%" % int(round(wins / g * 100.0))) if games > 0 else "-"],
		["MVPs", str(Records.stat("mvp"))],
		["Avg K / D / A", ("%.1f / %.1f / %.1f" % [Records.stat("total_k") / g, Records.stat("total_d") / g, Records.stat("total_a") / g]) if games > 0 else "-"],
		["Total kills", str(Records.stat("total_k"))], ["Avg damage", str(int(Records.stat("total_dmg") / g)) if games > 0 else "-"],
		["Honors", "%d / %d" % [honors_n, Records.HONORS.size()]]]
	for t in tiles:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(170, 0)
		v.add_child(_lbl(t[1], 28, Color.WHITE))
		v.add_child(_lbl(t[0], 13, Color(0.68, 0.72, 0.8)))
		grid.add_child(v)
	right.add_child(_lbl("Roles", 18, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	for r in Global.ROLES:
		var rg := Records.stat("games_" + r)
		var rw := Records.stat("wins_" + r)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_cell(_lbl(str(Global.ROLE_INFO[r]["name"]), 16, LoadingScreen.ROLE_COLS[r], HORIZONTAL_ALIGNMENT_LEFT), 120))
		var bar := _bar(float(rw) / maxf(1.0, rg), LoadingScreen.ROLE_COLS[r], Vector2(380, 12))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(_lbl("%d games  -  %s win rate" % [rg, ("%d%%" % int(round(float(rw) / rg * 100.0))) if rg > 0 else "no"], 14, Color(0.8, 0.83, 0.9), HORIZONTAL_ALIGNMENT_LEFT))
		right.add_child(row)
	right.add_child(_lbl("Recent form (newest first)", 18, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var form := HBoxContainer.new()
	form.add_theme_constant_override("separation", 6)
	var hist := Records.history()
	for i in mini(10, hist.size()):
		var w: bool = hist[i]["win"]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UITheme.box(Color(0.15, 0.4, 0.2) if w else Color(0.45, 0.13, 0.13), Color(0.5, 0.9, 0.5) if w else Color(1.0, 0.4, 0.4), 4, 1, 4.0, 0))
		p.custom_minimum_size = Vector2(36, 32)
		p.add_child(_lbl("W" if w else "L", 15))
		form.add_child(p)
	if hist.is_empty():
		form.add_child(_lbl("No matches yet - press Play!", 15, Color(0.7, 0.74, 0.82)))
	right.add_child(form)
	return h

## A thin coloured progress bar (0..1).
func _bar(v: float, c: Color, sz: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.value = v
	b.custom_minimum_size = sz
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.14, 0.19)
	bg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b

func _cell(c: Control, w: float) -> Control:
	c.custom_minimum_size.x = w
	return c

# ------------------------------------------------------------------ Match History
func _history() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var hist := Records.history()
	v.add_child(_lbl("Your last %d matches  -  click one to see the full report" % hist.size() if not hist.is_empty() else "No matches yet. Finish a match and it will show up here.", 16, Color(0.8, 0.84, 0.92)))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1140, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in hist.size():
		list.add_child(_history_row(hist[i]))
	return v

func _history_row(m: Dictionary) -> Control:
	var w: bool = m["win"]
	var me: Dictionary = m["me"]
	var b := Button.new()
	b.custom_minimum_size = Vector2(1120, 64)
	b.add_theme_stylebox_override("normal", UITheme.box(Color(0.07, 0.09, 0.08) if w else Color(0.1, 0.06, 0.065), Color(0.35, 0.7, 0.4) if w else Color(0.7, 0.3, 0.3), 6, 1, 6.0, 0))
	b.add_theme_stylebox_override("hover", UITheme.box(Color(0.1, 0.13, 0.11) if w else Color(0.14, 0.08, 0.09), UITheme.GOLD, 6, 2, 6.0, 0))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var strip := ColorRect.new()
	strip.color = Color(0.4, 0.9, 0.45) if w else Color(1.0, 0.4, 0.4)
	strip.custom_minimum_size = Vector2(6, 0)
	h.add_child(strip)
	h.add_child(_cell(_lbl("VICTORY" if w else "DEFEAT", 18, strip.color, HORIZONTAL_ALIGNMENT_LEFT), 100))
	var bc := CenterContainer.new()
	bc.add_child(HeroBadge.make(m["pid"], 48, int(m["team"]), true))
	h.add_child(bc)
	var nv := VBoxContainer.new()
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.add_child(_lbl(str(Protectors.LIST.get(m["pid"], {}).get("name", m["pid"])), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
	nv.add_child(_lbl(str(Global.ROLE_INFO[m["role"]]["name"]), 13, LoadingScreen.ROLE_COLS.get(m["role"], Color.WHITE), HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(_cell(nv, 150))
	h.add_child(_cell(_lbl("%d / %d / %d" % [me["k"], me["d"], me["a"]], 20), 130))
	var badge := ""
	if me.get("mvp", false):
		badge = "MVP"
	elif me.get("svp", false):
		badge = "SVP"
	h.add_child(_cell(_lbl("Score %.1f  %s" % [float(me["score"]), badge], 16, Color(1, 0.85, 0.4) if badge == "MVP" else Color(0.85, 0.88, 0.95)), 150))
	h.add_child(_cell(_lbl("%d dmg  -  %d gold" % [int(me["dmg"]), int(me["gold"])], 15, Color(0.8, 0.83, 0.9)), 210))
	var secs := int(m["time"])
	h.add_child(_cell(_lbl("%d:%02d  -  %s" % [secs / 60, secs % 60, Global.DIFFICULTY_NAMES[clampi(int(m["difficulty"]), 0, 2)]], 15, Color(0.75, 0.78, 0.86)), 140))
	h.add_child(_cell(_lbl(str(m.get("date", "")).replace("T", "  ").substr(5, 12), 14, Color(0.6, 0.64, 0.72)), 150))
	b.pressed.connect(func():
		Global.sound("click", null, 0.0, 0.0)
		var rep: MatchReport
		rep = MatchReport.make(m, [["Back to History", func(): rep.queue_free()]])
		overlay_parent.add_child(rep))
	return b

# ------------------------------------------------------------------ Honors
func _honors() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1140, 580)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(_lbl("Honors  -  %d / %d unlocked  (each pays coins once)" % [Records.data["honors"].size(), Records.HONORS.size()], 20, UITheme.GOLD_BRIGHT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for hn in Records.HONORS:
		grid.add_child(_honor_card(hn))
	v.add_child(_lbl("Protector Mastery  -  play and win with a Protector to raise its tier", 20, UITheme.GOLD_BRIGHT))
	var tiers := ""
	for t in Records.MASTERY:
		if int(t[1]) > 0:
			tiers += "%s: %d games%s     " % [t[0], t[1], (", %d wins" % t[2]) if int(t[2]) > 0 else ""]
	v.add_child(_lbl(tiers, 13, Color(0.7, 0.74, 0.82)))
	var mg := GridContainer.new()
	mg.columns = 5
	mg.add_theme_constant_override("h_separation", 10)
	mg.add_theme_constant_override("v_separation", 10)
	v.add_child(mg)
	for pid in Protectors.LIST:
		mg.add_child(_mastery_card(pid))
	return scroll

func _honor_card(hn: Array) -> Control:
	var got := Records.has_honor(hn[0])
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.09, 0.08, 0.05) if got else Color(0.06, 0.065, 0.08), UITheme.GOLD if got else Color(0.25, 0.27, 0.33), 6, 2 if got else 1, 8.0, 0))
	p.custom_minimum_size = Vector2(370, 78)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var medal := Medal.new()
	medal.lit = got
	medal.custom_minimum_size = Vector2(52, 52)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(medal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_lbl(hn[1], 17, UITheme.GOLD_BRIGHT if got else Color(0.75, 0.77, 0.83), HORIZONTAL_ALIGNMENT_LEFT))
	var d := _lbl(hn[2], 13, Color(0.82, 0.84, 0.9) if got else Color(0.58, 0.6, 0.66), HORIZONTAL_ALIGNMENT_LEFT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var when := str(Records.data["honors"].get(hn[0], "")).left(10)
	v.add_child(_lbl(("Unlocked " + when) if got else "+%d coins" % hn[3], 12, Color(0.6, 0.85, 0.6) if got else Color(1, 0.85, 0.35), HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(v)
	return p

func _mastery_card(pid: String) -> Control:
	var ms := Records.mastery_of(pid)
	var tier := Records.mastery_tier(pid)
	var tdat: Array = Records.MASTERY[tier]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.065, 0.085), (tdat[3] as Color).darkened(0.2), 6, 1, 6.0, 0))
	p.custom_minimum_size = Vector2(220, 64)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var bdg := HeroBadge.make(pid, 46)
	bdg.dim = int(ms["games"]) == 0
	h.add_child(bdg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(_lbl(str(Protectors.LIST[pid]["name"]), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(str(tdat[0]), 14, tdat[3], HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl("%d games  -  %d wins" % [ms["games"], ms["wins"]], 12, Color(0.65, 0.68, 0.76), HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(v)
	return p


## A drawn medal: gold with a star when unlocked, grey when locked.
class Medal extends Control:
	var lit := false

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		var ribbon := Color(0.75, 0.25, 0.3) if lit else Color(0.3, 0.3, 0.35)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r), c + Vector2(-r * 0.1, -r), c + Vector2(-r * 0.25, 0), c + Vector2(-r * 0.7, 0)]), ribbon)
		draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.1, -r), c + Vector2(r * 0.55, -r), c + Vector2(r * 0.7, 0), c + Vector2(r * 0.25, 0)]), ribbon.darkened(0.15))
		var gold := Color(1.0, 0.8, 0.3) if lit else Color(0.38, 0.4, 0.45)
		var mc := c + Vector2(0, r * 0.25)
		var mr := r * 0.72
		draw_circle(mc, mr, gold.darkened(0.3))
		draw_circle(mc, mr * 0.82, gold)
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			var rr := mr * (0.55 if i % 2 == 0 else 0.24)
			pts.append(mc + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color(1, 0.97, 0.85) if lit else Color(0.55, 0.57, 0.62))
