class_name LoadingScreen
extends CanvasLayer
## v1.5: the screen shown while a match loads. Both teams' Protectors face each other with
## loading bars and a tip. It is added to the root (so it survives the scene change), stays up
## while the map is built, then the game calls LoadingScreen.finish(): every bar fills to 100%,
## the screen fades out and the paused game starts.

const ROLE_COLS := {"vanguard": Color(0.95, 0.6, 0.35), "arcanist": Color(0.7, 0.55, 1.0),
	"stalker": Color(0.5, 0.9, 0.5), "ranger": Color(1.0, 0.85, 0.4)}
const TIPS := [
	"Towers are Fortified: bring your minion wave before you attack one.",
	"Kill jungle monsters near you to get buffs: the blue one helps mana, the red one burns.",
	"Recall (B) to heal and spend gold. Don't carry lots of gold around!",
	"Tall grass hides you. Wait in it to ambush enemies walking past.",
	"Press 5 to buy the recommended next item without opening the shop.",
	"Rangers are fragile early: farm safely, then carry the late game.",
	"Help your jungler take the Drake - it makes your whole team stronger.",
	"An Ace (the whole enemy team down) is the best time to push for towers.",
	"Hero Guides in Training show every Protector's best combos.",
	"Stay near your tower when you are low: it hits enemies who chase you.",
]

var cards: Array = []      # [{bar: ProgressBar, pct: Label, value, speed}]
var root: Control
var finishing := false

## Show the loading screen for this line-up (from Protectors.pick_lineup). Call before changing scene.
static func open(tree: SceneTree, lineup: Array, subtitle: String) -> LoadingScreen:
	var ls := LoadingScreen.new()
	ls.name = "LoadingScreen"
	ls.layer = 90
	ls.process_mode = Node.PROCESS_MODE_ALWAYS
	ls._build(lineup, subtitle)
	tree.root.add_child.call_deferred(ls)   # deferred: may be called while a scene is still setting up
	return ls

## The game is ready: fill the bars, fade out and unpause. Safe to call when there is no screen.
static func finish(tree: SceneTree) -> void:
	var ls = tree.root.get_node_or_null("LoadingScreen")
	if ls != null:
		ls._finish()

func _build(lineup: Array, subtitle: String) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = UITheme.get_theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.03, 0.055)
	root.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	root.add_child(v)
	var title := UITheme.title("REALM OF PROTECTORS", 44, UITheme.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(_lbl(subtitle, 18, Color(0.8, 0.85, 0.95)))
	v.add_child(_rule())
	var teams := [[], []]
	for e in lineup:
		teams[int(e["team"])].append(e)
	for t in [0, 1]:
		if teams[t].is_empty():
			continue
		if t == 1:
			var vs := UITheme.title("VS", 36, Color(1, 0.9, 0.7))
			vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(vs)
		# v1.5: each team's coloured band wraps its own row, so it always lines up with the cards
		# (it used to sit at fixed heights and could cut a card in half)
		var band := PanelContainer.new()
		var tc: Color = Global.team_color(t)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(tc.r, tc.g, tc.b, 0.09)
		bs.border_color = Color(tc.r, tc.g, tc.b, 0.35)
		bs.border_width_top = 1
		bs.border_width_bottom = 1
		bs.content_margin_top = 10
		bs.content_margin_bottom = 14
		band.add_theme_stylebox_override("panel", bs)
		v.add_child(band)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 8)
		band.add_child(tv)
		tv.add_child(_lbl(Global.team_name(t).to_upper() + " TEAM", 16, tc.lightened(0.3)))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		tv.add_child(row)
		for e in teams[t]:
			row.add_child(_card(e))
	if teams[1].is_empty():
		# Test Mode / Hero Guide: no enemy team, just the practice dummies
		v.add_child(_lbl("vs  practice dummies that cannot move", 16, Color(0.75, 0.78, 0.88)))
	v.add_child(_rule())
	var tip := _lbl("Tip: " + TIPS[randi() % TIPS.size()], 17, Color(1, 0.92, 0.75))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(0, 30)
	v.add_child(tip)

## A thin gold line between sections.
func _rule() -> Control:
	var c := CenterContainer.new()
	var r := ColorRect.new()
	r.color = Color(UITheme.GOLD_BRIGHT.r, UITheme.GOLD_BRIGHT.g, UITheme.GOLD_BRIGHT.b, 0.35)
	r.custom_minimum_size = Vector2(520, 1)
	c.add_child(r)
	return c

func _card(e: Dictionary) -> Control:
	var pd: Dictionary = Protectors.LIST[e["pid"]]
	var p := PanelContainer.new()
	var sb := UITheme.box(Color(0.06, 0.07, 0.1, 0.95), UITheme.GOLD_BRIGHT if e["player"] else Global.team_color(int(e["team"])).darkened(0.2), 8, 3 if e["player"] else 2, 12.0)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(220, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var bc := CenterContainer.new()
	bc.add_child(HeroBadge.make(e["pid"], 84, int(e["team"]), bool(e["player"])))
	v.add_child(bc)
	var nm := _lbl(str(pd["name"]) + ("  (You)" if e["player"] else ""), 20, UITheme.GOLD_BRIGHT if e["player"] else Color.WHITE)
	v.add_child(nm)
	v.add_child(_lbl(str(pd["title"]), 13, Color(0.75, 0.78, 0.85)))
	var role: String = e["role"]
	var flex := "" if role == str(pd["role"]) else "  (flex)"
	v.add_child(_lbl(str(Global.ROLE_INFO[role]["name"]) + flex, 15, ROLE_COLS.get(role, Color.WHITE)))
	var sk: String = e.get("skin", "")
	var skin_name := ""
	if sk != "":
		skin_name = str(Skins.for_hero(e["pid"]).get("name", ""))
	v.add_child(_lbl(skin_name if skin_name != "" else " ", 12, Color(1, 0.75, 0.95)))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GOLD if e["player"] else Global.team_color(int(e["team"]))
	fill.set_corner_radius_all(3)
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.12, 0.13, 0.17)
	bgs.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bgs)
	var start := randf_range(8.0, 45.0)
	bar.value = start
	v.add_child(bar)
	var pct := _lbl("%d%%" % int(start), 12, Color(0.8, 0.82, 0.9))
	v.add_child(pct)
	cards.append({"bar": bar, "pct": pct, "value": start, "speed": randf_range(18.0, 40.0)})
	return p

func _lbl(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

func _process(delta: float) -> void:
	# bars creep up while we wait; when finishing they race to 100%
	for c in cards:
		var cap := 100.0 if finishing else 92.0
		var sp: float = float(c["speed"]) * (3.5 if finishing else 1.0)
		c["value"] = minf(cap, float(c["value"]) + sp * delta * (1.0 if finishing else randf_range(0.0, 1.0)))
		c["bar"].value = c["value"]
		c["pct"].text = "%d%%" % int(c["value"])

func _finish() -> void:
	if finishing:
		return
	finishing = true
	get_tree().paused = true
	# wait until every bar is full (at most ~2 s), hold a moment, then fade
	var t := 0.0
	while t < 2.2:
		var full := true
		for c in cards:
			if float(c["value"]) < 100.0:
				full = false
		if full:
			break
		await get_tree().process_frame
		t += get_process_delta_time()
	await get_tree().create_timer(0.35, true, false, true).timeout
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.45)
	await tw.finished
	get_tree().paused = false
	queue_free()
