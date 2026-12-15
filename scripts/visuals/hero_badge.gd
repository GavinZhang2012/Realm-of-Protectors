class_name HeroBadge
extends Control
## v1.5: a small Protector portrait - the hero's passive icon on their colour, framed in the team
## colour (gold for you). Used by the loading screen, match results, history and honors.

var pid: String = "":
	set(v):
		pid = v
		queue_redraw()
var team: int = -1          # -1: neutral grey frame
var is_you := false
var dim := false            # greyed out (e.g. a Protector you have not mastered)

static func make(id: String, size: float, t := -1, you := false) -> HeroBadge:
	var b := HeroBadge.new()
	b.pid = id
	b.team = t
	b.is_you = you
	b.custom_minimum_size = Vector2(size, size)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _draw() -> void:
	if not Protectors.LIST.has(pid):
		return
	var pd: Dictionary = Protectors.LIST[pid]
	var r := Rect2(Vector2.ZERO, size)
	var c: Color = pd.get("color", Color(0.4, 0.4, 0.5))
	draw_rect(r, c.darkened(0.55))
	var key := "ab:" + str(pd["passive"]["name"])
	if Icons.has_icon(key):
		Icons.draw_icon(self, key, r.grow(-3.0), c.darkened(0.25), dim)
	else:
		var f := get_theme_default_font()
		draw_string(f, Vector2(0, size.y * 0.68), str(pd["name"]).left(1), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.5), Color.WHITE)
	var frame := Color(0.6, 0.62, 0.7)
	if is_you:
		frame = UITheme.GOLD_BRIGHT
	elif team >= 0:
		frame = Global.team_color(team)
	draw_rect(r, frame, false, 3.0 if is_you else 2.0)
	if dim:
		draw_rect(r, Color(0, 0, 0, 0.45))
