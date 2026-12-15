class_name MatchReport
extends Control
## v1.5: the after-match screen (also opened from Match History). Both teams' players with
## level, K/D/A, CS, gold, damage dealt, damage taken and tower damage - each with its share
## of the team total as a bar and a percentage - score and MVP, items, and your highlights
## (damage share, kill participation, best multi-kill, XP, coins and new honors).

const ROLE_SHORT := {"vanguard": "Clash", "arcanist": "Mid", "stalker": "Jungle", "ranger": "Gold"}
const COLS := [["Protector", 230], ["Lvl", 44], ["K / D / A", 96], ["CS", 50], ["Gold", 150], ["Damage dealt", 170],
	["Damage taken", 150], ["Tower damage", 140], ["Score", 96], ["Items", 186]]

var m: Dictionary
var buttons: Array = []   # [[text, Callable]]

static func make(match_data: Dictionary, btns: Array) -> MatchReport:
	var r := MatchReport.new()
	r.m = match_data
	r.buttons = btns
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.theme = UITheme.get_theme()
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r._build()
	return r

func _build() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.025, 0.045, 0.94)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	cc.add_child(v)
	var won: bool = m["win"]
	var t := UITheme.title("VICTORY" if won else "DEFEAT", 58, Color(1, 0.85, 0.35) if won else Color(0.92, 0.38, 0.38))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var my_t: int = m["team"]
	var secs := int(m["time"])
	v.add_child(_lbl("%d:%02d   -   %s   -   Kills %d : %d   -   Towers %d : %d%s" % [secs / 60, secs % 60,
		("Ranked " if m.get("ranked", false) else "") + Global.DIFFICULTY_NAMES[clampi(int(m["difficulty"]), 0, 2)] + (" (surrender)" if int(m.get("surrender", -1)) >= 0 else ""), m["kills"][my_t], m["kills"][1 - my_t],
		m["towers"][my_t], m["towers"][1 - my_t], ("   -   " + str(m["date"]).replace("T", "  ")) if m.has("date") else ""], 17, Color(0.8, 0.84, 0.95)))
	for team in [my_t, 1 - my_t]:
		v.add_child(_team_table(team))
	v.add_child(_highlights())
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_theme_constant_override("separation", 16)
	v.add_child(br)
	for bt in buttons:
		var b := Button.new()
		b.text = bt[0]
		b.custom_minimum_size = Vector2(240, 50)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(bt[1])
		br.add_child(b)

func _lbl(text: String, size: int, c := Color(0.93, 0.92, 0.88), align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

func _cell(child: Control, w: float) -> Control:
	child.custom_minimum_size.x = w
	child.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return child

func _team_table(team: int) -> Control:
	var rows: Array = []
	var tot := {"gold": 0.0, "dmg": 0.0, "taken": 0.0, "tower": 0.0}
	for r in m["rows"]:
		if int(r["team"]) == team:
			rows.append(r)
			for k in tot:
				tot[k] += float(r[k])
	var tc: Color = Global.team_color(team)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.06, 0.09, 0.92), tc.darkened(0.25), 8, 2, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var won_team: bool = (team == int(m["team"])) == bool(m["win"])
	v.add_child(_lbl("%s TEAM  -  %s" % [Global.team_name(team).to_upper(), "VICTORY" if won_team else "DEFEAT"], 16, tc.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	for c in COLS:
		head.add_child(_cell(_lbl(c[0], 13, Color(0.65, 0.68, 0.76)), c[1]))
	v.add_child(head)
	for r in rows:
		v.add_child(_row(r, tot, team))
	return p

func _row(r: Dictionary, tot: Dictionary, team: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var you: bool = r["player"]
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	who.add_child(HeroBadge.make(r["pid"], 42, team, you))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.add_child(_lbl(str(r["name"]) + ("  (You)" if you else ""), 17, UITheme.GOLD_BRIGHT if you else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT))
	nv.add_child(_lbl("%s  -  %s" % [Global.ROLE_INFO[r["role"]]["name"], ROLE_SHORT.get(r["role"], "")], 12, LoadingScreen.ROLE_COLS.get(r["role"], Color.WHITE), HORIZONTAL_ALIGNMENT_LEFT))
	who.add_child(nv)
	h.add_child(_cell(who, COLS[0][1]))
	h.add_child(_cell(_lbl(str(r["lvl"]), 16), COLS[1][1]))
	h.add_child(_cell(_lbl("%d / %d / %d" % [r["k"], r["d"], r["a"]], 16), COLS[2][1]))
	h.add_child(_cell(_lbl(str(r["cs"]), 16), COLS[3][1]))
	var bar_col := Global.team_color(team)
	h.add_child(_cell(ShareBar.make(float(r["gold"]), tot["gold"], Color(1.0, 0.82, 0.3)), COLS[4][1]))
	h.add_child(_cell(ShareBar.make(float(r["dmg"]), tot["dmg"], Color(1.0, 0.45, 0.35)), COLS[5][1]))
	h.add_child(_cell(ShareBar.make(float(r["taken"]), tot["taken"], Color(0.5, 0.75, 1.0)), COLS[6][1]))
	h.add_child(_cell(ShareBar.make(float(r["tower"]), tot["tower"], bar_col.lightened(0.2)), COLS[7][1]))
	var sc := HBoxContainer.new()
	sc.alignment = BoxContainer.ALIGNMENT_CENTER
	sc.add_child(_lbl("%.1f" % float(r["score"]), 17, Color(0.95, 0.95, 1.0)))
	if r.get("mvp", false):
		sc.add_child(_tag("MVP", Color(1.0, 0.8, 0.25)))
	elif r.get("svp", false):
		sc.add_child(_tag("SVP", Color(0.75, 0.8, 0.95)))
	h.add_child(_cell(sc, COLS[8][1]))
	h.add_child(_cell(ItemStrip.make(r.get("items", [])), COLS[9][1]))
	return h

func _tag(text: String, c: Color) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(c.darkened(0.6), c, 4, 1, 3.0, 0))
	p.add_child(_lbl(text, 12, c))
	return p

func _highlights() -> Control:
	var me: Dictionary = m["me"]
	var my_t: int = m["team"]
	var tot := {"gold": 0.0, "dmg": 0.0, "taken": 0.0}
	for r in m["rows"]:
		if int(r["team"]) == my_t:
			for k in tot:
				tot[k] += float(r[k])
	var kp := float(me["k"] + me["a"]) / maxf(1.0, float(m["kills"][my_t]))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.06, 0.08, 0.92), UITheme.GOLD, 8, 2, 12.0))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 34)
	p.add_child(h)
	var mk: String = ["-", "-", "Double Kill", "Triple Kill", "Quadra Kill"][clampi(int(me.get("multi", 0)), 0, 4)]
	var stats := [
		["Damage share", "%d%%" % int(round(float(me["dmg"]) / maxf(1.0, tot["dmg"]) * 100.0)), Color(1.0, 0.5, 0.4)],
		["Gold share", "%d%%" % int(round(float(me["gold"]) / maxf(1.0, tot["gold"]) * 100.0)), Color(1.0, 0.82, 0.3)],
		["Damage taken share", "%d%%" % int(round(float(me["taken"]) / maxf(1.0, tot["taken"]) * 100.0)), Color(0.5, 0.75, 1.0)],
		["Kill participation", "%d%%" % int(round(kp * 100.0)), Color(0.6, 0.95, 0.6)],
		["Best multi-kill", mk, Color(1.0, 0.7, 0.95)],
		["Gold earned", str(int(me["gold"])), Color(1.0, 0.82, 0.3)],
	]
	if m.has("coins"):
		stats.append(["Coins", "+%d" % int(m["coins"]), Color(1.0, 0.85, 0.35)])
	if int(m.get("xp", 0)) > 0:
		stats.append(["Account XP", "+%d" % int(m["xp"]), Color(0.7, 0.85, 1.0)])
	for s in stats:
		var v := VBoxContainer.new()
		v.add_child(_lbl(s[1], 26, s[2]))
		v.add_child(_lbl(s[0], 13, Color(0.7, 0.73, 0.8)))
		h.add_child(v)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	outer.add_child(p)
	if m.has("rank"):
		var rk: Dictionary = m["rank"]
		var dl: int = int(rk["delta"])
		var ch := ("+%d star%s" % [dl, "s" if dl > 1 else ""]) if dl > 0 else ("-1 star" if dl < 0 else "no change")
		var extra: String = ("   -   " + str(rk["note"])) if str(rk["note"]) != "" else ""
		if str(rk["promo"]) != "":
			extra += "   -   " + str(rk["promo"])
		outer.add_child(_lbl("Rank: %s   (%s)%s" % [Records.rank_text(int(rk["after"])), ch, extra], 20, Records.rank_color(int(rk["after"]))))
	for ms in m.get("missions_done", []):
		outer.add_child(_lbl("Daily mission complete: %s   (+%d coins)" % [ms[0], ms[1]], 18, Color(0.6, 1.0, 0.7)))
	for hn in m.get("new_honors", []):
		outer.add_child(_lbl("New honor unlocked: %s   (+%d coins)" % [hn[1], hn[2]], 18, Color(1.0, 0.85, 0.35)))
	if m.has("practice_note"):
		outer.add_child(_lbl(str(m["practice_note"]), 14, Color(0.7, 0.73, 0.8)))
	return outer


## A value with its share of the team total: "12,345" and a bar with "32%".
class ShareBar extends Control:
	var value := 0.0
	var total := 1.0
	var col := Color.WHITE

	static func make(v: float, t: float, c: Color) -> ShareBar:
		var b := ShareBar.new()
		b.value = v
		b.total = maxf(1.0, t)
		b.col = c
		b.custom_minimum_size = Vector2(120, 34)
		return b

	func _draw() -> void:
		var f := get_theme_default_font()
		var share := clampf(value / total, 0.0, 1.0)
		draw_string(f, Vector2(0, 14), _fmt(int(value)), HORIZONTAL_ALIGNMENT_LEFT, size.x, 14, Color(0.93, 0.93, 0.95))
		draw_string(f, Vector2(0, 14), "%d%%" % int(round(share * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6, 13, col)
		var r := Rect2(0, 20, size.x - 6, 8)
		draw_rect(r, Color(0.14, 0.15, 0.2))
		draw_rect(Rect2(r.position, Vector2(r.size.x * share, r.size.y)), col)

	static func _fmt(n: int) -> String:
		var s := str(n)
		var out := ""
		while s.length() > 3:
			out = "," + s.right(3) + out
			s = s.left(s.length() - 3)
		return s + out


## A row of small item icons.
class ItemStrip extends Control:
	var items: Array = []

	static func make(ids: Array) -> ItemStrip:
		var s := ItemStrip.new()
		s.items = ids
		s.custom_minimum_size = Vector2(186, 28)
		return s

	func _draw() -> void:
		for i in 6:
			var r := Rect2(i * 31, 0, 28, 28)
			draw_rect(r, Color(0.1, 0.11, 0.15))
			if i < items.size() and Items.LIST.has(items[i]):
				Icons.draw_icon(self, "item:" + str(items[i]), r.grow(-1.0))
			draw_rect(r, Color(0.3, 0.32, 0.4), false, 1.0)
