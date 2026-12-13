class_name UITheme
extends RefCounted
## One shared look for every menu, button and panel: dark glassy panels with gold trim.

const GOLD := Color(0.86, 0.72, 0.42)
const GOLD_BRIGHT := Color(1.0, 0.86, 0.5)
const PANEL_BG := Color(0.055, 0.065, 0.095, 0.9)
const TEXT := Color(0.93, 0.92, 0.88)

static var _theme: Theme

static func box(bg: Color, border: Color, radius := 8, bw := 2, margin := 10.0, shadow := 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = shadow
	sb.anti_aliasing = true
	return sb

static func panel_style(margin := 18.0) -> StyleBoxFlat:
	var sb := box(PANEL_BG, Color(GOLD.r, GOLD.g, GOLD.b, 0.75), 12, 2, margin, 10)
	return sb

static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	if Global.ui_font:
		t.default_font = Global.ui_font
	t.default_font_size = 17
	# buttons
	var normal := box(Color(0.08, 0.09, 0.13, 0.92), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 9, 2, 10.0, 4)
	var hover := box(Color(0.14, 0.14, 0.18, 0.96), GOLD_BRIGHT, 9, 2, 10.0, 6)
	var pressed := box(Color(0.32, 0.25, 0.1, 0.96), GOLD_BRIGHT, 9, 2, 10.0, 2)
	var disabled := box(Color(0.06, 0.06, 0.08, 0.7), Color(0.4, 0.4, 0.4, 0.5), 9, 2, 10.0, 0)
	var focus := StyleBoxEmpty.new()
	for cls in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, GOLD_BRIGHT)
		t.set_color("font_pressed_color", cls, Color(1, 0.95, 0.75))
		t.set_color("font_hover_pressed_color", cls, Color(1, 0.95, 0.75))
		t.set_color("font_focus_color", cls, TEXT)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "PopupMenu", box(Color(0.07, 0.08, 0.11, 0.98), GOLD, 6, 1, 6.0, 6))
	t.set_color("font_hover_color", "PopupMenu", GOLD_BRIGHT)
	t.set_stylebox("hover", "PopupMenu", box(Color(0.3, 0.24, 0.1, 0.9), Color(0, 0, 0, 0), 4, 0, 4.0, 0))
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	# scroll bars
	var grab := box(Color(GOLD.r, GOLD.g, GOLD.b, 0.6), Color(0, 0, 0, 0), 4, 0, 2.0, 0)
	var track := box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 4, 0, 2.0, 0)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.05, 0.06, 0.08, 0.97), GOLD, 6, 1, 8.0, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	_theme = t
	return t

## A big title label using the serif title font with a soft glow-like shadow.
static func title(text: String, size: int, c := GOLD_BRIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Global.title_font:
		l.add_theme_font_override("font", Global.title_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	return l
