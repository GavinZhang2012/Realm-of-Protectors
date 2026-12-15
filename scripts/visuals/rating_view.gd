class_name RatingView
extends Control
## v1.4: a Protector's difficulty stars (1-5) and, unless `compact`, bars for damage, survival,
## control and mobility (1-10). Drawn with shapes so it does not depend on font glyphs.

const STAT_KEYS := ["damage", "survival", "control", "mobility"]
const STAT_NAMES := ["Damage", "Survival", "Control", "Mobility"]
const STAT_COLS := [Color(1.0, 0.45, 0.35), Color(0.45, 0.85, 0.45), Color(0.5, 0.7, 1.0), Color(1.0, 0.85, 0.35)]
const DIFF_COLS := [Color.WHITE, Color(0.45, 0.9, 0.45), Color(0.65, 0.9, 0.35), Color(1.0, 0.82, 0.3), Color(1.0, 0.55, 0.25), Color(1.0, 0.3, 0.4)]

var pid: String = "":
	set(v):
		pid = v
		queue_redraw()
var compact: bool = false

static func diff_color(d: int) -> Color:
	return DIFF_COLS[clampi(d, 1, 5)]

func _draw() -> void:
	if not Protectors.LIST.has(pid):
		return
	var pd: Dictionary = Protectors.LIST[pid]
	var d: int = int(pd.get("difficulty", 1))
	var col := diff_color(d)
	var font := get_theme_default_font()
	var s := 7.0 if compact else 10.0
	var y := s + 1.0
	var x := s + 1.0
	if not compact:
		draw_string(font, Vector2(0, y + 6), "Difficulty", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.85, 0.88, 0.95))
		x = 92.0
	for i in 5:
		_star(Vector2(x + i * s * 2.3, y), s, col if i < d else Color(0.3, 0.32, 0.38))
	if compact:
		return
	draw_string(font, Vector2(x + 5 * s * 2.3 + 4, y + 6), Protectors.diff_name(pid), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	var r: Dictionary = pd.get("rating", {})
	for k in STAT_KEYS.size():
		var by := 30.0 + k * 21.0
		draw_string(font, Vector2(0, by + 12), STAT_NAMES[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.88, 0.95))
		var v: int = int(r.get(STAT_KEYS[k], 5))
		for j in 10:
			var rect := Rect2(92.0 + j * 21.0, by + 2, 18, 12)
			draw_rect(rect, STAT_COLS[k] if j < v else Color(0.2, 0.21, 0.26))

func _star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rad := r if i % 2 == 0 else r * 0.45
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, color)
