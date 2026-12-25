extends CanvasLayer
## Everything on screen: health bars, ability bar, minimap, team panels, kill feed,
## shop, scoreboard (Tab), pause menu (Esc) and the end screen.

var game
var overlay: Control
var font: Font
var announcements: Array = []
var feed_list: Array = []
var selected = null
var hovered = null      # enemy under the cursor (set by PlayerInput)
var show_help: bool = true
var flash_t: Array = [0.0, 0.0, 0.0, 0.0]

var shop_panel: PanelContainer
var shop_grid: GridContainer
var shop_gold: Label
var shop_msg: Label
var shop_inv: HBoxContainer
var shop_cat: String = "recommended"
var shop_refresh_t: float = 0.0
var pause_panel: PanelContainer
var end_panel: PanelContainer

const SLOT_KEYS := ["1", "2", "3", "4"]
const PANEL_W := 720.0
const PANEL_H := 150.0
const MM := 230.0
const MM_WORLD := 81.0   # half-size of the world area shown on the minimap

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = Global.ui_font if Global.ui_font != null else ThemeDB.fallback_font
	overlay = Control.new()
	overlay.theme = UITheme.get_theme()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	_build_shop()
	_build_pause()
	if Global.autotest:
		show_help = false
	if "--open-shop" in OS.get_cmdline_user_args():
		toggle_shop.call_deferred()

func _process(delta: float) -> void:
	var rd := delta / maxf(0.01, Engine.time_scale)
	for i in range(announcements.size() - 1, -1, -1):
		announcements[i]["t"] -= rd
		if announcements[i]["t"] <= 0.0:
			announcements.remove_at(i)
	for i in range(feed_list.size() - 1, -1, -1):
		feed_list[i]["t"] -= rd
		if feed_list[i]["t"] <= 0.0:
			feed_list.remove_at(i)
	for i in 4:
		flash_t[i] = maxf(0.0, flash_t[i] - rd)
	flash_fx["t"] = maxf(0.0, float(flash_fx["t"]) - rd)
	ult_fx["t"] = maxf(0.0, float(ult_fx["t"]) - rd)
	kill_fx["t"] = maxf(0.0, float(kill_fx["t"]) - rd)
	_item_reminder(rd)
	if shop_panel.visible:
		shop_refresh_t -= rd
		if shop_refresh_t <= 0.0:
			shop_refresh_t = 0.3
			_refresh_shop()
	overlay.queue_redraw()

# ================================================================== public API
var _remind_t: float = 0.0
var _auto_buy_t := 0.0   # v1.6: online, an auto-buy waits for its turn before trying again
var _reminded_id: String = ""

## Don't let the player forget to buy: auto-buy (menu option), or a reminder when an item becomes affordable
## and again every 25 s while it stays unbought.
func _item_reminder(rd: float) -> void:
	if game == null or game.player == null or game.game_over or Global.autotest or get_tree().paused:
		return
	var p: Hero = game.player
	var id := next_item()
	if id == "" or p.can_buy(id) != "":
		_reminded_id = ""
		return
	if Global.auto_buy:
		_auto_buy_t -= rd
		if game.net_match == null or _auto_buy_t <= 0.0:
			_auto_buy_t = 0.6
			quick_buy()
		return
	_remind_t -= rd
	if id != _reminded_id or _remind_t <= 0.0:
		_reminded_id = id
		_remind_t = 25.0
		announce("You can buy %s!  Press 5" % Items.LIST[id]["name"], Color(1, 0.85, 0.3), 2.5)

# v1.2: full-screen flash (ultimate explosions) and the ultimate banner that sweeps across the screen
var flash_fx := {"c": Color(1, 1, 1), "a": 0.0, "dur": 0.3, "t": 0.0}
var ult_fx := {"t": 0.0, "title": "", "sub": "", "c": Color(1, 1, 1)}

func flash(c: Color, a: float, dur := 0.3) -> void:
	if Global.quality == 0:
		a *= 0.5
	flash_fx = {"c": c, "a": a, "dur": dur, "t": dur}

func ult_banner(title: String, sub: String, c: Color) -> void:
	ult_fx = {"t": 1.35, "title": title.to_upper(), "sub": sub, "c": c}

## v1.5 announcer: a big centred title that pops in (First Blood, Double Kill, Ace...).
func kill_banner(title: String, sub: String, c: Color) -> void:
	kill_fx = {"t": KILL_DUR, "title": title.to_upper(), "sub": sub, "c": c}

const KILL_DUR := 2.2
var kill_fx := {"t": 0.0, "title": "", "sub": "", "c": Color(1, 1, 1)}

func _draw_kill_banner() -> void:
	var t: float = KILL_DUR - float(kill_fx["t"])
	var c: Color = kill_fx["c"]
	var a := minf(clampf(t / 0.12, 0.0, 1.0), clampf(float(kill_fx["t"]) / 0.4, 0.0, 1.0))
	var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - t / 0.18)   # starts big and settles
	var cx := overlay.size.x * 0.5
	var y := overlay.size.y * 0.2
	var hw := 260.0
	var plate := PackedVector2Array([Vector2(cx - hw - 30, y + 36), Vector2(cx - hw, y), Vector2(cx + hw, y), Vector2(cx + hw + 30, y + 36), Vector2(cx + hw, y + 78), Vector2(cx - hw, y + 78)])
	overlay.draw_colored_polygon(plate, Color(0.03, 0.03, 0.06, 0.75 * a))
	overlay.draw_polyline(plate + PackedVector2Array([plate[0]]), Color(c.r, c.g, c.b, a), 2.5, true)
	var tf: Font = Global.title_font if Global.title_font != null else font
	var fs := int(42 * pop)
	overlay.draw_string(tf, Vector2(cx - 400 + 3, y + 50 + 3), str(kill_fx["title"]), HORIZONTAL_ALIGNMENT_CENTER, 800, fs, Color(0, 0, 0, 0.6 * a))
	overlay.draw_string(tf, Vector2(cx - 400, y + 50), str(kill_fx["title"]), HORIZONTAL_ALIGNMENT_CENTER, 800, fs, Color(c.lerp(Color.WHITE, 0.55), a))
	overlay.draw_string(font, Vector2(cx - 400, y + 72), str(kill_fx["sub"]), HORIZONTAL_ALIGNMENT_CENTER, 800, 16, Color(0.9, 0.92, 1.0, a))

func _draw_fx_overlays() -> void:
	if kill_fx["t"] > 0.0:
		_draw_kill_banner()
	if flash_fx["t"] > 0.0:
		var fc: Color = flash_fx["c"]
		fc.a = float(flash_fx["a"]) * float(flash_fx["t"]) / float(flash_fx["dur"])
		overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), fc)
	if ult_fx["t"] > 0.0:
		var t: float = 1.35 - float(ult_fx["t"])   # 0 -> 1.35
		var c: Color = ult_fx["c"]
		var inn := clampf(t / 0.18, 0.0, 1.0)
		var out := clampf(float(ult_fx["t"]) / 0.3, 0.0, 1.0)
		var a := minf(inn, out)
		var y := overlay.size.y * 0.34
		var w := overlay.size.x
		var slide := (1.0 - inn) * -w * 0.25 + t * 40.0
		var band := PackedVector2Array([Vector2(slide - 40, y), Vector2(w + slide, y - 26), Vector2(w + slide, y + 64), Vector2(slide - 40, y + 90)])
		overlay.draw_colored_polygon(band, Color(0.03, 0.03, 0.06, 0.72 * a))
		overlay.draw_line(Vector2(slide - 40, y), Vector2(w + slide, y - 26), Color(c.r, c.g, c.b, a), 3.0, true)
		overlay.draw_line(Vector2(slide - 40, y + 90), Vector2(w + slide, y + 64), Color(c.r, c.g, c.b, a), 3.0, true)
		var tf: Font = Global.title_font if Global.title_font != null else font
		var tx := overlay.size.x * 0.5 - 300.0 + slide * 0.6
		overlay.draw_string(tf, Vector2(tx + 3, y + 54), str(ult_fx["title"]), HORIZONTAL_ALIGNMENT_CENTER, 600, 44, Color(0, 0, 0, 0.6 * a))
		overlay.draw_string(tf, Vector2(tx, y + 51), str(ult_fx["title"]), HORIZONTAL_ALIGNMENT_CENTER, 600, 44, Color(1, 0.95, 0.85, a))
		overlay.draw_string(font, Vector2(tx, y + 76), str(ult_fx["sub"]) + "  -  ULTIMATE", HORIZONTAL_ALIGNMENT_CENTER, 600, 16, Color(c.r, c.g, c.b, a))

func announce(text: String, c: Color, dur: float) -> void:
	announcements.append({"text": text, "color": c, "t": dur})
	if announcements.size() > 3:
		announcements.remove_at(0)

func feed(text: String, c: Color) -> void:
	feed_list.append({"text": text, "color": c, "t": 10.0})
	if Global.autotest and "--write-movie" in OS.get_cmdline_args():
		print("[feed] %.1f %s" % [game.time, text])   # recording a video: timestamps to find the fights
	if feed_list.size() > 6:
		feed_list.remove_at(0)

func flash_slot(i: int) -> void:
	flash_t[i] = 0.4

func select_at(mp: Vector2) -> void:
	selected = game.unit_at_screen(mp)

func _panel_rect() -> Rect2:
	var s := overlay.size
	return Rect2((s.x - PANEL_W) * 0.5, s.y - PANEL_H, PANEL_W, PANEL_H)

func _stats_rect() -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x - 150.0, r.position.y + 10.0, 146.0, PANEL_H - 10.0)

func _mm_rect() -> Rect2:
	var s := overlay.size
	return Rect2(10.0, 10.0, MM, MM)   # top-left corner

## The "Next item" card to the right of the ability bar.
func quick_buy_rect() -> Rect2:
	var r := _panel_rect()
	return Rect2(r.end.x + 4.0, r.position.y + 10.0, 200.0, PANEL_H - 10.0)

## v1.3 HoK quick buy: the next part (or finished item) of your Protector's build ("" when done).
func next_item() -> String:
	return game.player.next_buy()

func quick_buy() -> void:
	var p: Hero = game.player
	var id := next_item()
	if id == "":
		announce("Your build is complete - press P to browse the shop", Color(0.9, 0.9, 0.9), 1.5)
		return
	var why: String = p.can_buy(id)
	if why == "":
		var merged: bool = not p.components_used(id).is_empty()
		game.order("buy", [id])
		announce(("%s completed!" if merged else "Bought %s!") % Items.LIST[id]["name"], Color(1, 0.85, 0.3), 1.6)
		game.fx.number(p.position + Vector3(0, 4.5, 0), "+ " + Items.LIST[id]["name"], Color(1, 0.85, 0.3))
		if shop_panel.visible:
			_rebuild_shop_items()
	else:
		announce(why, Color(1, 0.7, 0.4), 1.2)

func is_over_ui(mp: Vector2) -> bool:
	if levelup_slot_at(mp) != -1:
		return true
	if _panel_rect().has_point(mp) or _stats_rect().has_point(mp) or _mm_rect().has_point(mp) or quick_buy_rect().has_point(mp):
		return true
	if shop_panel.visible and shop_panel.get_global_rect().has_point(mp):
		return true
	if game.practice != null and game.practice.is_over(mp):
		return true
	return false

func minimap_world(mp: Vector2):
	var r := _mm_rect()
	if not r.has_point(mp):
		return null
	var rel := (mp - r.position) / r.size
	return Vector3(rel.x * MM_WORLD * 2.0 - MM_WORLD, 0, rel.y * MM_WORLD * 2.0 - MM_WORLD)

func _to_mm(p: Vector3) -> Vector2:
	var r := _mm_rect()
	return r.position + Vector2((p.x + MM_WORLD) / (MM_WORLD * 2.0), (p.z + MM_WORLD) / (MM_WORLD * 2.0)) * r.size

# ================================================================== drawing helpers
func _text(pos: Vector2, text: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := true) -> void:
	if outline:
		overlay.draw_string_outline(font, pos, text, align, width, size, 4, Color(0, 0, 0, 0.85))
	overlay.draw_string(font, pos, text, align, width, size, c)

var _sb_cache: Dictionary = {}

func _sb(bg: Color, border: Color, radius: int, bw: int, shadow := 0) -> StyleBoxFlat:
	var key := "%s%s%d%d%d" % [bg.to_html(), border.to_html(), radius, bw, shadow]
	if _sb_cache.size() > 300:
		_sb_cache.clear()
	if not _sb_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(radius)
		sb.anti_aliasing = true
		if shadow > 0:
			sb.shadow_color = Color(0, 0, 0, 0.45)
			sb.shadow_size = shadow
			sb.shadow_offset = Vector2(0, 2)
		_sb_cache[key] = sb
	return _sb_cache[key]

## Rounded bar with a dark track and a glossy highlight on the top half.
func _bar(r: Rect2, ratio: float, c: Color, bg := Color(0, 0, 0, 0.75)) -> void:
	var rad := int(minf(r.size.y * 0.5, 5.0))
	overlay.draw_style_box(_sb(bg, Color(0, 0, 0, 0.6), rad + 1, 1), r.grow(1.0))
	var w := r.size.x * clampf(ratio, 0.0, 1.0)
	if w < 1.0:
		return
	var fr := Rect2(r.position, Vector2(w, r.size.y))
	overlay.draw_style_box(_sb(c, Color(0, 0, 0, 0), rad, 0), fr)
	if r.size.y >= 5.0:
		overlay.draw_style_box(_sb(Color(1, 1, 1, 0.22), Color(0, 0, 0, 0), rad, 0), Rect2(fr.position + Vector2(1, 1), Vector2(maxf(0.0, w - 2.0), r.size.y * 0.4)))

## Clock-style cooldown shade: covers `frac` of the rect, sweeping clockwise from 12 o'clock.
func _pie(r: Rect2, frac: float, c: Color) -> void:
	if frac <= 0.0:
		return
	var ctr := r.get_center()
	var rad := r.size.length() * 0.5
	var pts := PackedVector2Array([ctr])
	var n := maxi(2, int(32 * frac))
	var start := -PI * 0.5 + TAU * (1.0 - frac)
	for k in n + 1:
		var a := start + TAU * frac * k / n
		var q := ctr + Vector2(cos(a), sin(a)) * rad
		pts.append(Vector2(clampf(q.x, r.position.x, r.end.x), clampf(q.y, r.position.y, r.end.y)))
	overlay.draw_colored_polygon(pts, c)

## Rounded panel with a soft drop shadow.
func _box(r: Rect2, c: Color, border := Color(0.75, 0.65, 0.4, 0.9)) -> void:
	var bg := Color(c.r * 0.7 + 0.02, c.g * 0.7 + 0.03, c.b * 0.7 + 0.05, maxf(c.a, 0.86)) if c.a > 0.5 else c
	overlay.draw_style_box(_sb(bg, border, 8, 2, 6), r)

func _team_bar_color(u) -> Color:
	if u.team == Global.NEUTRAL:
		return Color(0.95, 0.7, 0.25)
	if u == game.player:
		return Color(0.35, 0.9, 0.35)
	if u.team == game.player.team:
		return Color(0.3, 0.6, 1.0)
	return Color(0.95, 0.25, 0.25)

# ================================================================== main draw
func _draw_overlay() -> void:
	if game == null or game.player == null:
		return
	if game.player_in_river and not game.player.dead:
		_edge_glow(Color(0.25, 0.6, 1.0, 0.35 + 0.12 * sin(game.time * 6.0)), 90.0)
	_draw_ground_marks()
	_draw_aim()
	_draw_world_bars()
	_draw_numbers()
	_draw_top()
	_draw_team_panels()
	_draw_feed()
	_draw_minimap()
	_draw_pings()
	_draw_bottom()
	_draw_next_item()
	_draw_selected()
	_draw_fx_overlays()
	_draw_announcements()
	if show_help:
		_draw_help()
	if game.player.dead and not game.game_over:
		overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color(0.1, 0.1, 0.15, 0.35))
		_text(Vector2(0, overlay.size.y * 0.42), "Respawning in %d" % int(ceil(game.player.respawn_t)), 40, Color(1, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x)
		_text(Vector2(0, overlay.size.y * 0.42 + 32), "You can shop while dead (P)", 18, Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x)
		_draw_recap()
	if Input.is_key_pressed(KEY_TAB) and not game.game_over:
		_draw_scoreboard()

# ================================================================== aim indicators (v0.6)
## Projects a ground polygon (world XZ points) to the screen; returns empty if behind the camera.
func _proj(pts: Array) -> PackedVector2Array:
	var cam: Camera3D = game.camera_rig.cam
	var out := PackedVector2Array()
	for wp in pts:
		var w: Vector3 = wp + Vector3(0, 0.12, 0)
		if cam.is_position_behind(w):
			return PackedVector2Array()
		out.append(cam.unproject_position(w))
	return out

func _circle_pts(c: Vector3, r: float, n := 48) -> Array:
	var pts: Array = []
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
	return pts

func _shape(pts: Array, fill: Color, line: Color, w := 2.0) -> void:
	var sp := _proj(pts)
	if sp.size() < 3:
		return
	overlay.draw_colored_polygon(sp, fill)
	sp.append(sp[0])
	overlay.draw_polyline(sp, line, w, true)

func _draw_aim() -> void:
	var pi = game.player_input
	if pi == null or pi.aiming == -1 or game.player.dead:
		return
	var p: Hero = game.player
	var a: Dictionary = p.ability(pi.aiming)
	var t: String = a["type"]
	var o: Vector3 = p.flat_pos()
	var m: Vector3 = pi.aim_point()
	m.y = 0.0
	var to := m - o
	var dir: Vector3 = to.normalized() if to.length() > 0.1 else p.facing
	var rng := float(a.get("range", a.get("dist", 0.0)))
	var fill := Color(0.45, 0.8, 1.0, 0.16)
	var line := Color(0.65, 0.9, 1.0, 0.9)
	# range circle
	if rng > 0.0:
		var rc := _proj(_circle_pts(o, rng, 64))
		if rc.size() > 2:
			rc.append(rc[0])
			overlay.draw_polyline(rc, Color(1, 1, 1, 0.35), 1.5, true)
	var side := Vector3(-dir.z, 0, dir.x)
	match t:
		"projectile":
			var hw := float(a.get("width", 1.2)) * 0.8 + 0.5
			var e := o + dir * rng
			_shape([o + side * hw, e + side * hw, e + dir * hw * 1.4, e - side * hw, o - side * hw], fill, line)
		"aoe_target", "trap", "cage":
			var pt := o + dir * minf(to.length(), rng)
			_shape(_circle_pts(pt, float(a["radius"])), fill, line)
			if a.has("ticks") or a.has("delay"):
				_shape(_circle_pts(pt, 0.5, 16), Color(1, 1, 1, 0.5), line, 1.0)
		"cone":
			var half := deg_to_rad(float(a["angle"]) * 0.5)
			var pts: Array = [o]
			for k in 17:
				var ang := -half + 2.0 * half * k / 16.0
				pts.append(o + dir.rotated(Vector3.UP, ang) * rng)
			_shape(pts, fill, line)
		"dash":
			var d := float(a["dist"])
			var hw2 := float(a.get("hit_radius", 1.0))
			var e2: Vector3 = game.nav.last_free_along(o, o + dir * d)
			_shape([o + side * hw2, e2 + side * hw2, e2 - side * hw2, o - side * hw2], fill, line)
			_shape(_circle_pts(e2, 1.0, 20), Color(1, 1, 1, 0.25), line)
		"blink", "rune_swap":
			var e3: Vector3 = game.nav.blink_target(o, o + dir * maxf(2.0, minf(to.length(), float(a["dist"]))))
			_shape(_circle_pts(e3, 1.1, 20), fill, line)
			var ln := _proj([o, e3])
			if ln.size() == 2:
				overlay.draw_dashed_line(ln[0], ln[1], line, 2.0, 8.0)
		"leap":
			var e4 := o + dir * minf(to.length(), rng)
			_shape(_circle_pts(e4, float(a["radius"])), fill, line)
			var ln2 := _proj([o, e4])
			if ln2.size() == 2:
				overlay.draw_dashed_line(ln2[0], ln2[1], line, 2.0, 8.0)
		"target", "target_dash", "flurry":
			var tgt = hovered
			var ok: bool = tgt != null and (not a.get("heroes_only", false) or tgt.kind == "hero") and p.edge_dist(tgt) <= rng
			var c := Color(0.4, 1.0, 0.5, 0.9) if ok else Color(1.0, 0.4, 0.3, 0.9)
			_shape(_circle_pts(m, 1.6, 24), Color(c.r, c.g, c.b, 0.15), c)
			if ok:
				_ground_ring(tgt, c, 3.5)

## Coloured glow around the screen edges (river warning).
func _edge_glow(c: Color, w: float) -> void:
	var s := overlay.size
	var clear := Color(c.r, c.g, c.b, 0.0)
	var quads := [
		[Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)],
		[Vector2(0, s.y), Vector2(w, s.y - w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)],
		[Vector2(0, 0), Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)],
		[Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(s.x - w, w)]]
	for k in 4:
		var cols := PackedColorArray([c, clear, clear, c]) if k == 1 or k == 2 else PackedColorArray([c, c, clear, clear])
		overlay.draw_polygon(PackedVector2Array(quads[k]), cols)

## Ground outlines: red under the enemy the cursor is on, gold under your current target.
func _draw_ground_marks() -> void:
	var p = game.player
	if p.target != null and is_instance_valid(p.target) and not p.target.dead and p.target.visible and p.target != hovered:
		_ground_ring(p.target, Color(1.0, 0.8, 0.3, 0.8), 2.0)
	if hovered != null and is_instance_valid(hovered) and not hovered.dead and hovered.visible:
		_ground_ring(hovered, Color(1.0, 0.25, 0.2, 0.95), 3.0)

func _ground_ring(u, c: Color, w: float) -> void:
	var cam: Camera3D = game.camera_rig.cam
	var rr: float = u.radius + 0.45
	var pts := PackedVector2Array()
	for k in 33:
		var a := TAU * k / 32.0
		var wp: Vector3 = u.position + Vector3(cos(a) * rr, 0.1, sin(a) * rr)
		if cam.is_position_behind(wp):
			return
		pts.append(cam.unproject_position(wp))
	overlay.draw_polyline(pts, Color(0, 0, 0, c.a * 0.5), w + 2.0, true)
	overlay.draw_polyline(pts, c, w, true)

func _draw_world_bars() -> void:
	var cam: Camera3D = game.camera_rig.cam
	var vs := overlay.size
	for u in game.units:
		if u.dead or not u.visible:
			continue
		var wp: Vector3 = u.position + Vector3(0, u.bar_height, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		if sp.x < -100 or sp.y < -50 or sp.x > vs.x + 100 or sp.y > vs.y + 50:
			continue
		var w := 36.0
		var hh := 5.0
		match u.kind:
			"hero":
				w = 84.0
				hh = 10.0
			"tower", "core":
				w = 120.0
				hh = 9.0
			"monster":
				w = 100.0 if u.is_boss else (60.0 if u.max_hp > 800 else 40.0)
				hh = 8.0 if u.is_boss else 6.0
			"minion":
				w = 40.0 if u.mtype == "cannon" else 34.0
		var r := Rect2(sp.x - w * 0.5, sp.y, w, hh)
		var c := _team_bar_color(u)
		var total := maxf(u.max_hp, u.hp + u.shield_total())
		overlay.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.8))
		overlay.draw_rect(Rect2(r.position, Vector2(w * u.hp / total, hh)), c)
		var sh: float = u.shield_total()
		if sh > 0.0:
			overlay.draw_rect(Rect2(r.position + Vector2(w * u.hp / total, 0), Vector2(w * sh / total, hh)), Color(0.95, 0.95, 0.95))
		if u.kind == "hero":
			# hp ticks every 250
			var tick := 250.0
			var n := int(u.max_hp / tick)
			for i in range(1, n + 1):
				var x: float = r.position.x + w * (i * tick) / total
				if x < r.end.x:
					overlay.draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + hh * 0.6), Color(0, 0, 0, 0.6), 1.0)
			_bar(Rect2(r.position.x, r.end.y + 2, w, 4), u.mana / maxf(1.0, u.max_mana), Color(0.3, 0.55, 1.0))
			overlay.draw_rect(Rect2(r.position.x - 22, r.position.y - 3, 20, 18), Color(0.1, 0.1, 0.12, 0.9))
			_text(Vector2(r.position.x - 22, r.position.y + 11), str(u.level), 13, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 20, false)
			var nm: String = "You" if u == game.player else u.display_name
			_text(Vector2(r.position.x - 20, r.position.y - 6), nm, 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, w + 40)
			var status := ""
			var sc := Color(1, 0.8, 0.3)
			if u.knock_t > 0.0:
				status = "KNOCKED UP"
			elif u.taunt_t > 0.0:
				status = "TAUNTED"
				sc = Color(1.0, 0.5, 0.35)
			elif u.stun_t > 0.0:
				status = "STUNNED"
			elif u.root_t > 0.0:
				status = "ROOTED"
			elif u.silence_t > 0.0:
				status = "SILENCED"
				sc = Color(0.8, 0.6, 1.0)
			elif u.b("unstoppable") > 0.0:
				status = "UNSTOPPABLE"
				sc = Color(1, 0.95, 0.6)
			elif u.cc_shield_t > 0.0:
				status = "CC immune"
				sc = Color(0.85, 0.95, 1.0)
			elif u.slow_amount() > 0.0:
				status = "slowed"
			if u.brush != -1 and (u.team == game.player.team) and status == "":
				status = "hidden in brush"
				sc = Color(0.6, 1.0, 0.6)
			if status != "":
				_text(Vector2(r.position.x - 20, r.end.y + 20), status, 13, sc, HORIZONTAL_ALIGNMENT_CENTER, w + 40)
			if u.recall_t > 0.0:
				_bar(Rect2(r.position.x, r.end.y + 24, w, 4), 1.0 - u.recall_t / 6.0, Color(0.5, 0.8, 1.0))
			if u.tp_t > 0.0:
				_bar(Rect2(r.position.x, r.end.y + 24, w, 4), 1.0 - u.tp_t / Hero.TELEPORT_CHANNEL, Color(0.7, 0.55, 1.0))
		elif u.structure:
			if u.invulnerable:
				_text(Vector2(r.position.x, r.position.y - 4), "Protected", 12, Color(0.8, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, w)
			elif u.team != game.player.team and game.player.flat_pos().distance_to(u.flat_pos()) < 22.0 and not u.has_minion_cover(game.player.team):
				# v1.5: tell the player why their hits are weak
				_text(Vector2(r.position.x - 40, r.position.y - 4), "Fortified - bring minions", 12, Color(0.55, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER, w + 80)
		elif u.kind == "monster" and (u.is_boss or u.max_hp > 1500):
			_text(Vector2(r.position.x - 20, r.position.y - 4), u.display_name, 13, Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER, w + 40)
		if u == selected:
			overlay.draw_rect(r.grow(3.0), Color(1, 1, 0.5), false, 1.5)

func _draw_numbers() -> void:
	var cam: Camera3D = game.camera_rig.cam
	for n in game.fx.numbers:
		if cam.is_position_behind(n["pos"]):
			continue
		var sp := cam.unproject_position(n["pos"])
		var a := 1.0 - clampf((n["t"] - 0.5) / 0.4, 0.0, 1.0)
		var c: Color = n["color"]
		c.a = a
		_text(sp - Vector2(40, 0), n["text"], n["size"], c, HORIZONTAL_ALIGNMENT_CENTER, 80)

func _draw_top() -> void:
	var cx := overlay.size.x * 0.5
	_box(Rect2(cx - 150, 0, 300, 44), Color(0.08, 0.09, 0.12, 0.85))
	var pt: int = game.player.team
	_text(Vector2(cx - 145, 31), str(game.team_kills[0]), 26, Global.team_color(0), HORIZONTAL_ALIGNMENT_CENTER, 60)
	_text(Vector2(cx + 85, 31), str(game.team_kills[1]), 26, Global.team_color(1), HORIZONTAL_ALIGNMENT_CENTER, 60)
	_text(Vector2(cx - 60, 30), "%d:%02d" % [int(game.time) / 60, int(game.time) % 60], 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 120)
	var sub := "Towers %d - %d   Drakes %d - %d" % [game.team_towers[0], game.team_towers[1], game.team_drakes[0], game.team_drakes[1]]
	_text(Vector2(cx - 150, 62), sub, 13, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 300)
	# v0.9: match phase and how strong your role is right now
	var p: Hero = game.player
	var ph: int = Hero.phase_of(p.phase_minutes())
	var pw: float = p.role_curve("dmg")
	var word := "strong" if pw >= 1.1 else ("weak" if pw <= 0.85 else "even")
	var wc := Color(0.5, 1.0, 0.5) if word == "strong" else (Color(1.0, 0.55, 0.45) if word == "weak" else Color(0.9, 0.9, 0.8))
	overlay.draw_rect(Rect2(cx - 215, 67, 430, 18), Color(0.05, 0.05, 0.08, 0.8))
	_text(Vector2(cx - 220, 80), "%s - your %s is %s (damage %d%%, health %d%%)" % [Hero.PHASE_NAMES[ph], Global.ROLE_INFO[p.role]["name"], word, int(pw * 100.0), int(p.role_curve("hp") * 100.0)], 13, wc, HORIZONTAL_ALIGNMENT_CENTER, 440)
	# FPS
	_text(Vector2(cx + 160, 16), "FPS %d" % Engine.get_frames_per_second(), 12, Color(0.7, 0.7, 0.7))

func _draw_team_panels() -> void:
	var pt: int = game.player.team
	for side in [0, 1]:
		var t: int = pt if side == 0 else 1 - pt
		var x := 10.0 if side == 0 else overlay.size.x - 210.0
		var y := 12.0 if side == 1 else MM + 18.0   # your team sits under the minimap
		_text(Vector2(x, y + 10), ("Your team - " if side == 0 else "Enemy team - ") + Global.team_name(t), 13, Global.team_color(t))
		y += 18.0
		for h in game.heroes:
			if h.team != t:
				continue
			_box(Rect2(x, y, 200, 40), Color(0.08, 0.09, 0.12, 0.8), Global.team_color(t).darkened(0.3))
			overlay.draw_circle(Vector2(x + 20, y + 20), 15, h.pdata["color"] if not h.dead else Color(0.3, 0.3, 0.3))
			_text(Vector2(x + 5, y + 26), str(h.level), 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 30)
			var nm: String = h.display_name + (" (You)" if h == game.player else "")
			_text(Vector2(x + 42, y + 15), nm, 13, Color(1, 1, 1))
			_text(Vector2(x + 140, y + 15), "%d/%d/%d" % [h.kills, h.deaths, h.assists], 12, Color(0.85, 0.85, 0.85))
			if h.dead:
				_text(Vector2(x + 42, y + 34), "Respawn %ds" % int(ceil(h.respawn_t)), 12, Color(1, 0.5, 0.5))
			elif t == pt:
				_bar(Rect2(x + 42, y + 22, 150, 6), h.hp_ratio(), Color(0.35, 0.85, 0.35))
				_bar(Rect2(x + 42, y + 30, 150, 3), h.mana / maxf(1.0, h.max_mana), Color(0.3, 0.55, 1.0))
			else:
				# enemy health is secret: only show where they are seen
				_text(Vector2(x + 42, y + 34), Global.ROLE_INFO[h.role]["name"] + ("  - in sight" if h.visible else "  - missing"), 11, Color(0.75, 0.75, 0.75) if h.visible else Color(0.55, 0.55, 0.6))
			y += 44.0

func _draw_feed() -> void:
	var y := 220.0
	for f in feed_list:
		var a := clampf(f["t"] / 2.0, 0.0, 1.0)
		var c: Color = f["color"]
		c.a = a
		_text(Vector2(overlay.size.x - 420, y), f["text"], 15, c, HORIZONTAL_ALIGNMENT_RIGHT, 410)
		y += 20.0

func _draw_announcements() -> void:
	var y := overlay.size.y * 0.22
	for a in announcements:
		var c: Color = a["color"]
		c.a = clampf(a["t"] / 0.4, 0.0, 1.0)
		_text(Vector2(0, y), a["text"], 28, c, HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x)
		y += 36.0

func _draw_minimap() -> void:
	var r := _mm_rect()
	# frame: soft shadow, dark rounded backing, gold rim
	overlay.draw_style_box(_sb(Color(0.03, 0.04, 0.05, 0.92), Color(0.75, 0.62, 0.35, 0.95), 16, 2, 8), r.grow(7))
	if game.world != null and game.world.minimap_tex != null:
		overlay.draw_texture_rect(game.world.minimap_tex, r, false)
	else:
		overlay.draw_rect(r, Color(0.13, 0.24, 0.12))
	var pt: int = game.player.team
	# fountains
	for t in [0, 1]:
		var fc := Global.team_color(t)
		var fp := _to_mm(MapData.fountain_pos(t))
		overlay.draw_circle(fp, 8.0, Color(fc.r, fc.g, fc.b, 0.3), true, -1.0, true)
		overlay.draw_arc(fp, 8.0, 0, TAU, 24, Color(fc.r, fc.g, fc.b, 0.8), 1.5, true)
	# jungle camps and bosses
	for camp in game.camps:
		var cp := _to_mm(camp["pos"])
		var big: bool = camp["type"] in ["drake", "colossus"]
		var up: bool = not camp["alive"].is_empty()
		if big:
			var bc := Color(0.75, 0.5, 1.0) if camp["type"] == "colossus" else Color(0.45, 0.85, 1.0)
			if not up:
				bc = Color(0.35, 0.35, 0.4)
			var dia := PackedVector2Array([cp + Vector2(0, -7), cp + Vector2(7, 0), cp + Vector2(0, 7), cp + Vector2(-7, 0)])
			overlay.draw_colored_polygon(dia, Color(0.05, 0.05, 0.08, 0.9))
			var dia2 := PackedVector2Array([cp + Vector2(0, -5), cp + Vector2(5, 0), cp + Vector2(0, 5), cp + Vector2(-5, 0)])
			overlay.draw_colored_polygon(dia2, bc)
			if not up and camp["respawn_at"] > 0.0:
				_text(cp + Vector2(-20, 19), str(int(ceil(camp["respawn_at"] - game.time))), 10, Color(0.85, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 40)
		elif up:
			overlay.draw_circle(cp, 3.6, Color(0.05, 0.05, 0.05, 0.9), true, -1.0, true)
			overlay.draw_circle(cp, 2.6, Color(1.0, 0.78, 0.3), true, -1.0, true)
	# minions
	for u in game.units:
		if u.dead or not u.visible or u.kind != "minion":
			continue
		var mc := Global.team_color(u.team).lightened(0.25)
		overlay.draw_rect(Rect2(_to_mm(u.position) - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), mc)
	# towers and cores
	for st in game.structures:
		var sp := _to_mm(st.position)
		var tcol := Global.team_color(st.team)
		if st.dead:
			overlay.draw_line(sp - Vector2(3, 3), sp + Vector2(3, 3), Color(0.5, 0.5, 0.5), 1.5)
			overlay.draw_line(sp - Vector2(3, -3), sp + Vector2(3, -3), Color(0.5, 0.5, 0.5), 1.5)
			continue
		if st.kind == "core":
			var hex := PackedVector2Array()
			for k in 6:
				hex.append(sp + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * 8.5)
			overlay.draw_colored_polygon(hex, Color(0.03, 0.03, 0.05))
			var hex2 := PackedVector2Array()
			for k in 6:
				hex2.append(sp + Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * 6.5)
			overlay.draw_colored_polygon(hex2, tcol)
		else:
			# turret: dark disc, team ring, bright core; a red ring while it shoots you
			overlay.draw_circle(sp, 5.8, Color(0.03, 0.03, 0.05), true, -1.0, true)
			overlay.draw_circle(sp, 4.3, tcol, true, -1.0, true)
			overlay.draw_circle(sp, 1.8, tcol.lightened(0.6), true, -1.0, true)
			if st.target == game.player:
				overlay.draw_arc(sp, 8.0, 0, TAU, 20, Color(1, 0.2, 0.15), 2.0, true)
	# Protectors: round portraits with an initial, ringed in team colour
	for h in game.heroes:
		if h.dead or not h.visible:
			continue
		var hp := _to_mm(h.position)
		var ring: Color = Global.team_color(h.team)
		if h == game.player:
			ring = Color(1.0, 0.86, 0.35)
		overlay.draw_circle(hp, 10.5, Color(0, 0, 0, 0.75), true, -1.0, true)
		overlay.draw_circle(hp, 9.0, ring, true, -1.0, true)
		overlay.draw_circle(hp, 7.2, h.pdata["color"].darkened(0.1), true, -1.0, true)
		_text(hp + Vector2(-10, 4.5), h.display_name.substr(0, 1), 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 20)
		if h.tp_t > 0.0 and h.tp_target != null and is_instance_valid(h.tp_target):
			var tp := _to_mm(h.tp_target.position)
			overlay.draw_dashed_line(hp, tp, Color(0.8, 0.65, 1.0, 0.9), 1.5, 4.0)
			overlay.draw_arc(tp, 6.0 + 2.0 * sin(game.time * 8.0), 0, TAU, 16, Color(0.8, 0.65, 1.0), 1.5, true)
	# camera view (trapezoid), clipped to the minimap
	var vs := overlay.size
	var corners := [Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(0, vs.y), Vector2(0, 0)]
	var poly := PackedVector2Array()
	for c2 in corners:
		var g: Vector3 = game.camera_rig.ground_at(c2)
		var mp := _to_mm(g)
		poly.append(Vector2(clampf(mp.x, r.position.x, r.end.x), clampf(mp.y, r.position.y, r.end.y)))
	overlay.draw_polyline(poly, Color(1, 1, 1, 0.85), 1.5, true)
func _ability_rect(i: int) -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x + 140.0 + i * 70.0, r.position.y + 18.0, 62.0, 62.0)

## The "+" button that levels up ability i (only shown while you can level it).
func levelup_rect(i: int) -> Rect2:
	var ar := _ability_rect(i)
	return Rect2(ar.position.x + ar.size.x * 0.5 - 17.0, ar.position.y - 36.0, 34.0, 28.0)

## Which "+" button is under the mouse (-1 if none).
func levelup_slot_at(mp: Vector2) -> int:
	var p: Hero = game.player
	if p == null or p.skill_points <= 0 or p.dead:
		return -1
	for i in 4:
		if p.can_level(i) and levelup_rect(i).grow(4.0).has_point(mp):
			return i
	return -1

func passive_rect() -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x + 6.0, r.position.y + 8.0, 36.0, 36.0)

func _spell_rect(i: int) -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x + 428.0 + i * 52.0, r.position.y + 26.0, 46.0, 46.0)

func _item_rect(i: int) -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x + 545.0 + (i % 3) * 52.0, r.position.y + 14.0 + (i / 3) * 52.0, 46.0, 46.0)

func _initials(s: String) -> String:
	var out := ""
	for w in s.split(" "):
		if w.length() > 0 and w[0] != "'":
			out += w[0]
	return out.substr(0, 3)

func _draw_bottom() -> void:
	var p: Hero = game.player
	var r := _panel_rect()
	_box(r, Color(0.07, 0.08, 0.11, 0.92))
	# portrait
	var pc := r.position + Vector2(70, 70)
	overlay.draw_circle(pc, 52, Color(0.75, 0.65, 0.4))
	overlay.draw_circle(pc, 48, p.pdata["color"])
	_text(pc + Vector2(-50, 10), p.display_name.substr(0, 1), 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 100)
	overlay.draw_circle(pc + Vector2(36, 36), 15, Color(0.1, 0.1, 0.12))
	_text(pc + Vector2(21, 42), str(p.level), 16, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 30)
	_bar(Rect2(r.position.x + 20, r.position.y + 132, 100, 6), p.xp / p.xp_needed() if p.level < 15 else 1.0, Color(0.7, 0.4, 1.0))
	# passive (v0.7): small icon on the portrait, stacks in the corner, tooltip on hover
	var pas: Dictionary = p.passive()
	if not pas.is_empty():
		var pr := passive_rect()
		_box(pr.grow(2.0), p.pdata["accent"].darkened(0.45), Color(0.9, 0.8, 0.5))
		Icons.draw_icon(overlay, "ab:" + str(pas["name"]), pr.grow(-1.0), p.pdata["accent"].darkened(0.3))
		var stk: int = p.passive_stacks()
		if stk >= 0:
			overlay.draw_circle(pr.end - Vector2(4, 4), 9, Color(0.05, 0.05, 0.08, 0.9), true, -1.0, true)
			_text(pr.end - Vector2(13, -1), str(stk), 12, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 18)
		if pr.has_point(overlay.get_local_mouse_position()):
			_tooltip(pr.position, "Passive: " + str(pas["name"]), str(pas["desc"]))
	# abilities
	var mp := overlay.get_local_mouse_position()
	var hover := -1
	for i in 4:
		var ar := _ability_rect(i)
		var a: Dictionary = p.ability(i)
		var rank: int = p.ability_ranks[i]
		var col: Color = p.pdata["accent"].darkened(0.35) if rank > 0 else Color(0.2, 0.2, 0.22)
		var ready: bool = rank > 0 and p.ability_cd[i] <= 0.0 and p.mana >= p.ability_mana(i)
		_box(ar.grow(2.0), col, Color(1, 0.9, 0.5) if flash_t[i] > 0.0 else (Color(1.0, 0.85, 0.45) if ready else Color(0.55, 0.5, 0.38)))
		Icons.draw_icon(overlay, "ab:" + str(a["name"]), ar.grow(-2.0), p.pdata["accent"].darkened(0.25), rank == 0)
		if rank > 0 and p.ability_cd[i] > 0.0:
			var a_cd := p.ability_cooldown(i, rank)
			var frac := clampf(p.ability_cd[i] / maxf(0.1, a_cd), 0.0, 1.0)
			_pie(ar.grow(-2.0), frac, Color(0, 0, 0, 0.62))
			_text(Vector2(ar.position.x, ar.position.y + 42), ("%d" % int(ceil(p.ability_cd[i]))) if p.ability_cd[i] >= 1.0 else ("%.1f" % p.ability_cd[i]), 24, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x)
		elif rank > 0 and p.mana < p.ability_mana(i):
			overlay.draw_style_box(_sb(Color(0.1, 0.2, 0.7, 0.5), Color(0, 0, 0, 0), 6, 0), ar.grow(-2.0))
		elif ready and flash_t[i] > 0.0:
			overlay.draw_style_box(_sb(Color(1, 1, 0.8, flash_t[i] * 2.0), Color(0, 0, 0, 0), 6, 0), ar.grow(-2.0))
		overlay.draw_circle(ar.position + Vector2(9, 10), 9, Color(0.05, 0.05, 0.08, 0.85), true, -1.0, true)
		if p.in_recast(i):
			# v1.4: recast window open - glowing frame, time left and casts left
			var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
			overlay.draw_style_box(_sb(Color(0, 0, 0, 0), Color(0.5, 1.0, 1.0, pulse), 6, 3), ar.grow(1.0))
			_text(Vector2(ar.position.x, ar.position.y + 30), "%.1f" % float(p.recast_t[i]), 15, Color(0.7, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x)
			overlay.draw_circle(ar.end - Vector2(9, 9), 9, Color(0.05, 0.2, 0.25, 0.95), true, -1.0, true)
			_text(ar.end - Vector2(18, 3), "x%d" % int(p.recast_left[i]), 11, Color(0.7, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 18)
		_text(ar.position + Vector2(4.5, 15), Global.key_label("ability%d" % (i + 1)), 13, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 9)
		# rank pips
		for k in p.max_rank(i):
			var pip := Rect2(ar.position.x + 4 + k * 14.0, ar.end.y + 3, 11, 4)
			overlay.draw_rect(pip, Color(1, 0.85, 0.3) if k < rank else Color(0.3, 0.3, 0.3))
		if ar.has_point(mp):
			hover = i
	# v0.6: unspent skill points -> big pulsing "+" buttons above the abilities you can level
	if p.skill_points > 0 and not p.dead:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		var any := false
		for i in 4:
			if not p.can_level(i):
				continue
			any = true
			var lr := levelup_rect(i)
			var hov := lr.has_point(mp)
			var gold := Color(1.0, 0.82, 0.25).lerp(Color(1, 1, 0.7), pulse * 0.6)
			overlay.draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 0.85, 0.3, 0.25 + 0.35 * pulse), 9, 3), lr.grow(3.0 + pulse * 3.0))
			overlay.draw_style_box(_sb(gold if hov else gold.darkened(0.15), Color(0.35, 0.22, 0.02), 8, 2, 4), lr)
			var c := lr.get_center()
			overlay.draw_rect(Rect2(c.x - 9, c.y - 2.5, 18, 5), Color(0.25, 0.12, 0.0))
			overlay.draw_rect(Rect2(c.x - 2.5, c.y - 9, 5, 18), Color(0.25, 0.12, 0.0))
			var ar2 := _ability_rect(i)
			overlay.draw_style_box(_sb(Color(0, 0, 0, 0), Color(1, 0.85, 0.3, 0.5 + 0.5 * pulse), 7, 2), ar2.grow(4.0))
		if any:
			var txt := ("Skill point ready!  Press %s or click  +" % _ability_keys()) if p.skill_points == 1 else ("%d skill points ready!  Press %s or click  +" % [p.skill_points, _ability_keys()])
			var tr := Rect2(r.position.x + 130, r.position.y - 66, 300, 26)
			overlay.draw_style_box(_sb(Color(0.08, 0.06, 0.02, 0.85), Color(1, 0.8, 0.3, 0.6 + 0.4 * pulse), 8, 1), tr)
			_text(Vector2(tr.position.x, tr.position.y + 18), txt, 14, Color(1, 0.9, 0.45), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	# summoner spells
	for i in 2:
		var sr := _spell_rect(i)
		var sp: String = p.spells[i]
		var sc: Color = Icons.SPELL[sp][1] if Icons.SPELL.has(sp) else Color(0.6, 0.6, 0.7)
		_box(sr.grow(2.0), sc.darkened(0.3))
		Icons.draw_icon(overlay, "spell:" + sp, sr.grow(-2.0))
		if p.spell_cd[i] > 0.0:
			_pie(sr.grow(-2.0), clampf(p.spell_cd[i] / maxf(1.0, float(Hero.SPELLS[sp]["cd"])), 0.0, 1.0), Color(0, 0, 0, 0.62))
			_text(Vector2(sr.position.x, sr.position.y + 30), str(int(ceil(p.spell_cd[i]))), 18, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
		_text(sr.position + Vector2(3, 13), Global.key_label("spell%d" % (i + 1)), 12, Color(1, 0.9, 0.6))
		if sr.has_point(mp):
			_tooltip(sr.position, Hero.SPELLS[sp]["name"], Hero.SPELLS[sp]["desc"] + "\nCooldown: %ds" % int(Hero.SPELLS[sp]["cd"]))
	# hp / mana
	var hb := Rect2(r.position.x + 140, r.position.y + 98, 390, 18)
	_bar(hb, p.hp / maxf(1.0, p.max_hp), Color(0.3, 0.8, 0.3))
	if p.shield_total() > 0.0:
		_text(Vector2(hb.end.x - 80, hb.position.y + 14), "+%d shield" % int(p.shield_total()), 12, Color(1, 1, 1))
	_text(Vector2(hb.position.x, hb.position.y + 14), "%d / %d" % [int(p.hp), int(p.max_hp)], 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, hb.size.x)
	var mb := Rect2(r.position.x + 140, r.position.y + 121, 390, 13)
	_bar(mb, p.mana / maxf(1.0, p.max_mana), Color(0.3, 0.5, 1.0))
	_text(Vector2(mb.position.x, mb.position.y + 11), "%d / %d" % [int(p.mana), int(p.max_mana)], 11, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, mb.size.x)
	# items
	var hover_item := -1
	for i in 6:
		var ir := _item_rect(i)
		if i < p.items.size():
			var id: String = p.items[i]
			var cat: String = Items.LIST[id]["cat"]
			var cc: Color = CAT_COLORS[cat]
			_box(ir.grow(1.0), cc, Color(1, 0.8, 0.35) if Items.tier(id) >= 3 else Color(0.35, 0.32, 0.25))
			Icons.draw_icon(overlay, "item:" + id, ir.grow(-2.0))
			if Items.LIST[id].has("stack"):
				_text(Vector2(ir.position.x, ir.end.y - 3), str(p.jungle_stacks) if p.jungle_stacks < Items.MAX_STACKS else "MAX", 11, Color(0.6, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, ir.size.x - 3)
			if ir.has_point(mp):
				hover_item = i
		else:
			_box(ir, Color(0.12, 0.12, 0.14), Color(0.35, 0.32, 0.25))
	_text(Vector2(r.position.x + 545, r.position.y + 134), "Gold: %d" % int(p.gold), 16, Color(1, 0.85, 0.25))
	_text(Vector2(r.position.x + 640, r.position.y + 134), "P = Shop", 12, Color(0.8, 0.8, 0.8))
	# stats panel
	var st := _stats_rect()
	_box(st, Color(0.07, 0.08, 0.11, 0.88))
	var lines := [
		["AD", "%d" % int(p.get_ad())], ["AP", "%d" % int(p.get_ap())],
		["Armor", "%d" % int(p.get_armor())], ["MR", "%d" % int(p.get_mr())],
		["Atk Spd", "%.2f" % p.get_as()], ["Move", "%.1f" % p.get_ms()],
		["CDR", "%d%%" % int(p.get_cdr() * 100)], ["Crit", "%d%%" % int(p.crit * 100)],
		["CS", "%d" % p.cs],
	]
	var ly := st.position.y + 16
	for l in lines:
		_text(Vector2(st.position.x + 8, ly), l[0], 12, Color(0.75, 0.75, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		_text(Vector2(st.position.x + 8, ly), l[1], 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT, 128, false)
		ly += 14.5
	# buffs
	# row 1 above the panel: skill points (left) ; row 2: active buffs ; row 3: recall bar
	var bx := r.position.x
	for bf in p.buffs:
		var txt := "%s %ds" % [bf["name"], int(ceil(bf["t"]))]
		if float(bf["t"]) > 9999.0:
			# v1.5: permanent buffs (stances) show their name, not a huge timer
			txt = str(p.pdata["stances"][p.form]) if bf["name"] == "Stance" and p.pdata.has("stances") else str(bf["name"])
		_text(Vector2(bx, r.position.y - 46), txt, 13, Color(0.7, 1, 0.8))
		bx += font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16
	if p.recall_t > 0.0:
		var rr := Rect2(overlay.size.x * 0.5 - 120, r.position.y - 80, 240, 14)
		_bar(rr, 1.0 - p.recall_t / 6.0, Color(0.5, 0.8, 1.0))
		_text(Vector2(rr.position.x, rr.position.y - 4), "Recalling...", 14, Color(0.8, 0.9, 1), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	# tooltips last
	if hover != -1:
		_ability_tooltip(hover)
	if hover_item != -1:
		var id2: String = p.items[hover_item]
		_tooltip(_item_rect(hover_item).position, Items.LIST[id2]["name"], Items.stat_lines(id2))

const CAT_COLORS := {"attack": Color(0.6, 0.25, 0.2), "magic": Color(0.4, 0.25, 0.6), "defense": Color(0.25, 0.45, 0.3), "boots": Color(0.45, 0.4, 0.25), "jungle": Color(0.25, 0.42, 0.18)}

## Big "Next item" card: shows what to buy next, how close you are, and glows when you can afford it.
func _draw_next_item() -> void:
	var p: Hero = game.player
	var r := quick_buy_rect()
	var id := next_item()
	if id == "":
		_box(r, Color(0.07, 0.08, 0.11, 0.88))
		_text(Vector2(r.position.x, r.position.y + 60), "Build complete!", 16, Color(0.8, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_text(Vector2(r.position.x, r.position.y + 84), "P = browse the shop", 12, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var it: Dictionary = Items.LIST[id]
	var price: int = p.price_of(id)
	var ok: bool = p.can_buy(id) == ""
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
	var border := Color(1, 0.85, 0.25).lerp(Color(1, 1, 0.7), pulse) if ok else Color(0.75, 0.65, 0.4)
	_box(r, Color(0.16, 0.13, 0.05, 0.95) if ok else Color(0.07, 0.08, 0.11, 0.9), border)
	if ok:
		overlay.draw_rect(r.grow(3.0 + 3.0 * pulse), Color(1, 0.85, 0.25, 0.25 + 0.4 * pulse), false, 3.0)
	_text(Vector2(r.position.x + 8, r.position.y + 16), "COMPLETE ITEM" if p.components_used(id).size() > 0 else "QUICK BUY", 12, Color(1, 0.88, 0.5))
	var goal := _build_goal(id)
	if goal != "" and goal != id:
		_text(Vector2(r.position.x + 60, r.position.y + 76), "for " + str(Items.LIST[goal]["name"]), 10, Color(0.7, 0.75, 0.85), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64)
	var ic := Rect2(r.position.x + 8, r.position.y + 24, 46, 46)
	_box(ic.grow(1.0), CAT_COLORS[it["cat"]])
	Icons.draw_icon(overlay, "item:" + id, ic.grow(-2.0))
	_text(Vector2(r.position.x + 60, r.position.y + 40), it["name"], 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64)
	_text(Vector2(r.position.x + 60, r.position.y + 60), "%dg" % price, 14, Color(1, 0.85, 0.25))
	_bar(Rect2(r.position.x + 8, r.position.y + 84, r.size.x - 16, 10), p.gold / maxf(1.0, price), Color(1, 0.8, 0.2) if ok else Color(0.7, 0.55, 0.2))
	if ok:
		_text(Vector2(r.position.x, r.position.y + 112), "CLICK or press 5 to BUY", 14, Color(1, 0.95, 0.5).lerp(Color(1, 1, 1), pulse), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		_text(Vector2(r.position.x, r.position.y + 112), "Need %dg more" % maxi(0, price - int(p.gold)), 13, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(Vector2(r.position.x, r.position.y + 132), "P = full shop", 11, Color(0.65, 0.65, 0.65), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if r.has_point(overlay.get_local_mouse_position()):
		_tooltip(r.position, it["name"], Items.stat_lines(id))

func _ability_tooltip(i: int) -> void:
	var p: Hero = game.player
	var a: Dictionary = p.ability(i)
	var rank: int = maxi(1, p.ability_ranks[i])
	var lines: PackedStringArray = []
	lines.append(a["desc"])
	if a.has("dmg"):
		var dmg := Abilities.damage_of(p, a, rank)
		var dt: String = {"phys": "physical", "magic": "magic", "true": "true"}[a.get("dtype", "magic")]
		lines.append("Damage: %d %s" % [int(dmg), dt])
	if a.has("shield"):
		lines.append("Shield: %d" % int(float(Abilities.val(a, "shield", rank)) + float(a.get("shield_ap", 0.0)) * p.get_ap() + float(a.get("shield_hp", 0.0)) * p.max_hp))
	if a.has("stun"):
		lines.append("Stun: %.1fs" % float(Abilities.val(a, "stun", rank)))
	if a.has("root"):
		lines.append("Root: %.1fs" % float(Abilities.val(a, "root", rank)))
	if a.has("knockup"):
		lines.append("Knock-up: %.1fs (tenacity does not shorten it)" % float(Abilities.val(a, "knockup", rank)))
	if a.has("silence"):
		lines.append("Silence: %.1fs" % float(Abilities.val(a, "silence", rank)))
	if a.has("taunt"):
		lines.append("Taunt: %.1fs (enemies must attack you)" % float(Abilities.val(a, "taunt", rank)))
	if a.has("unstoppable"):
		lines.append("Unstoppable: %.1fs (immune to crowd control)" % float(a["unstoppable"]))
	lines.append("Cooldown: %.1fs   Mana: %d" % [p.ability_cooldown(i, rank), int(Abilities.val(a, "mana", rank, 0))])
	var title := "%s  [%s]  rank %d/%d" % [a["name"], SLOT_KEYS[i], p.ability_ranks[i], p.max_rank(i)]
	if i == 3:
		title += "  (ultimate, unlocks at level 4/8/12)"
	_tooltip(_ability_rect(i).position, title, "\n".join(lines))

func _tooltip(anchor: Vector2, title: String, body: String) -> void:
	var lines := body.split("\n")
	var w := 360.0
	var h := 30.0 + lines.size() * 18.0
	var pos := Vector2(clampf(anchor.x - 40, 5, overlay.size.x - w - 5), anchor.y - h - 10)
	_box(Rect2(pos, Vector2(w, h)), Color(0.05, 0.06, 0.08, 0.95))
	_text(pos + Vector2(10, 20), title, 15, Color(1, 0.88, 0.5))
	var y := pos.y + 40
	for l in lines:
		_text(Vector2(pos.x + 10, y), l, 13, Color(0.92, 0.92, 0.92), HORIZONTAL_ALIGNMENT_LEFT, w - 20, false)
		y += 18.0

func _draw_selected() -> void:
	if selected == null or not is_instance_valid(selected) or selected.dead:
		selected = null
		return
	var u = selected
	var x := overlay.size.x * 0.5 - 130
	var r := Rect2(x, 72, 260, 62)
	_box(r, Color(0.07, 0.08, 0.11, 0.85))
	var nm: String = u.display_name + ("  (lvl %d)" % u.level if u.kind == "hero" else "")
	_text(Vector2(x + 8, 90), nm, 15, _team_bar_color(u))
	_bar(Rect2(x + 8, 98, 244, 10), u.hp_ratio(), _team_bar_color(u))
	_text(Vector2(x + 8, 108), "%d / %d" % [int(u.hp), int(u.max_hp)], 11, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 244)
	_text(Vector2(x + 8, 128), "AD %d   Armor %d   MR %d" % [int(u.get_ad()), int(u.get_armor()), int(u.get_mr())], 12, Color(0.85, 0.85, 0.85))

## The four ability keys as text, e.g. "1 2 3 4" or "Q W E R".
func _ability_keys() -> String:
	return "%s %s %s %s" % [Global.key_label("ability1"), Global.key_label("ability2"), Global.key_label("ability3"), Global.key_label("ability4")]

func _draw_help() -> void:
	var K := func(a): return Global.key_label(a)
	var lines := [
		"Right-click: move, or attack the red-outlined enemy" if Global.move_mode == 0 else "%s%s%s%s: move   Right-click: move / attack" % [K.call("move_up"), K.call("move_left"), K.call("move_down"), K.call("move_right")],
		"Left-click: attack outlined enemy / attack-move",
		("%s: hold to aim, release to cast" % _ability_keys()) if Global.cast_mode == 0 else ("%s: cast at the cursor" % _ability_keys()),
		"  (left-click casts now, right-click cancels)" if Global.cast_mode == 0 else "  (target skills walk into range first)",
		"Skill point: press the key (Ctrl+key in a fight) or +",
		"%s: %s    %s: %s" % [K.call("spell1"), Hero.SPELLS[game.player.spells[0]]["name"], K.call("spell2"), Hero.SPELLS[game.player.spells[1]]["name"]],
		"River water hurts: cross on the bridges",
		"%s: stop    %s: recall    %s: shop" % [K.call("stop"), K.call("recall"), K.call("shop")],
		"%s: signal (attack / gather / defend)    %s: retreat!" % [K.call("ping"), K.call("ping_retreat")],
		"%s: buy the recommended next item" % K.call("buy"),
		"Tab: scores   %s: camera lock   %s: centre" % [K.call("cam_lock"), K.call("center")],
		"Esc > Settings: change keys and controls",
		"M: sound on/off    Esc: pause    F1: hide help",
	]
	# bottom-right, above the "Next item" card and clear of the kill feed
	var bh := lines.size() * 17.0 + 10.0
	var x := overlay.size.x - 308.0
	var y := overlay.size.y - PANEL_H - 20.0 - bh + 16.0
	# v1.5: in Test Mode, sit to the left of the Test Mode panel instead of hiding under it
	if game.practice != null and game.practice.panel != null and game.practice.panel.visible:
		var pr: Rect2 = game.practice.panel.get_global_rect()
		if pr.end.y > y - 16.0:
			x = pr.position.x - 308.0
	_box(Rect2(x, y - 16, 300, bh), Color(0.05, 0.06, 0.08, 0.55), Color(0.4, 0.36, 0.25, 0.6))
	for l in lines:
		_text(Vector2(x + 6, y), l, 12, Color(0.9, 0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		y += 17.0

func _draw_scoreboard() -> void:
	var w := 860.0
	var h := 420.0
	var pos := (overlay.size - Vector2(w, h)) * 0.5
	_box(Rect2(pos, Vector2(w, h)), Color(0.05, 0.06, 0.09, 0.94))
	_text(pos + Vector2(0, 30), "Scoreboard   %d:%02d" % [int(game.time) / 60, int(game.time) % 60], 20, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, w)
	var y := pos.y + 60
	for t in [0, 1]:
		_text(Vector2(pos.x + 20, y), "%s team   Kills %d   Towers destroyed %d   Drakes %d" % [Global.team_name(t), game.team_kills[t], game.team_towers[t], game.team_drakes[t]], 15, Global.team_color(t))
		y += 22
		_text(Vector2(pos.x + 20, y), "Protector                 Role        Lvl    K / D / A      CS     Items", 13, Color(0.7, 0.7, 0.7))
		y += 20
		for hh in game.heroes:
			if hh.team != t:
				continue
			var nm: String = hh.display_name + (" (You)" if hh == game.player else "")
			_text(Vector2(pos.x + 20, y), nm, 14, Color(1, 1, 1))
			_text(Vector2(pos.x + 205, y), Global.ROLE_INFO[hh.role]["name"], 14, Color(0.9, 0.9, 0.9))
			_text(Vector2(pos.x + 300, y), str(hh.level), 14, Color(1, 0.9, 0.6))
			_text(Vector2(pos.x + 345, y), "%d / %d / %d" % [hh.kills, hh.deaths, hh.assists], 14, Color(1, 1, 1))
			_text(Vector2(pos.x + 455, y), str(hh.cs), 14, Color(1, 1, 1))
			var names: PackedStringArray = []
			for id in hh.items:
				names.append(_initials(Items.LIST[id]["name"]))
			_text(Vector2(pos.x + 510, y), " ".join(names), 13, Color(0.9, 0.85, 0.6))
			y += 21
		y += 18

# ================================================================== shop
func shop_open() -> bool:
	return shop_panel.visible

func toggle_shop() -> void:
	shop_panel.visible = not shop_panel.visible
	if shop_panel.visible:
		if shop_sel == "" or not Items.LIST.has(shop_sel):
			shop_sel = next_item() if next_item() != "" else str(game.player.build()[0])
		_rebuild_shop_items()
		shop_panel.reset_size()
		shop_panel.position = Vector2((overlay.size.x - shop_panel.size.x) * 0.5, 60)
		if game.practice != null:
			shop_panel.position.x = maxf(8.0, overlay.size.x - shop_panel.size.x - game.practice.panel.size.x - 24.0)   # keep clear of the Test Mode panel

# ================================================================== v1.3: HoK-style shop
var shop_sel: String = ""          # item shown in the detail pane
var shop_sel_slot: int = -1        # inventory slot selected for selling (-1 = none)
var shop_tabs: Dictionary = {}
var shop_detail: VBoxContainer
var shop_buy_btn: Button

func _build_shop() -> void:
	shop_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.97)
	sb.border_color = Color(0.78, 0.66, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	shop_panel.add_theme_stylebox_override("panel", sb)
	shop_panel.custom_minimum_size = Vector2(1180, 640)
	shop_panel.visible = false
	shop_panel.theme = UITheme.get_theme()
	add_child(shop_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	shop_panel.add_child(v)
	# header
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "ARMORY"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1, 0.88, 0.5))
	if Global.title_font != null:
		title.add_theme_font_override("font", Global.title_font)
	top.add_child(title)
	var hint := Label.new()
	hint.text = "   Buy the parts as you go: they merge into the finished item and their cost is subtracted."
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	shop_gold = Label.new()
	shop_gold.add_theme_font_size_override("font_size", 22)
	shop_gold.add_theme_color_override("font_color", Color(1, 0.85, 0.25))
	top.add_child(shop_gold)
	var close := Button.new()
	close.text = "  Close (P)  "
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_shop)
	top.add_child(close)
	# body: tabs | items | detail
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	shop_tabs.clear()
	for c in ["recommended"] + Items.CATS:
		var b := Button.new()
		b.text = "Recommended" if c == "recommended" else Items.CAT_NAMES[c]
		b.custom_minimum_size = Vector2(150, 50)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		var cc: String = c
		b.pressed.connect(func():
			shop_cat = cc
			_rebuild_shop_items())
		tabs.add_child(b)
		shop_tabs[c] = b
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 420)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	shop_grid = GridContainer.new()   # one column of tier rows
	shop_grid.columns = 1
	shop_grid.add_theme_constant_override("v_separation", 10)
	shop_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(shop_grid)
	var dp := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.09, 0.1, 0.14, 0.95)
	dsb.border_color = Color(0.45, 0.4, 0.3)
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(8)
	dsb.set_content_margin_all(10)
	dp.add_theme_stylebox_override("panel", dsb)
	dp.custom_minimum_size = Vector2(360, 0)
	body.add_child(dp)
	shop_detail = VBoxContainer.new()
	shop_detail.add_theme_constant_override("separation", 6)
	dp.add_child(shop_detail)
	# footer: message + inventory
	shop_msg = Label.new()
	shop_msg.add_theme_color_override("font_color", Color(1, 0.65, 0.5))
	shop_msg.add_theme_font_size_override("font_size", 15)
	v.add_child(shop_msg)
	var inv_row := HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 8)
	v.add_child(inv_row)
	var inv_label := Label.new()
	inv_label.text = "Your bag (6):  click an item to sell it for 60%"
	inv_label.add_theme_font_size_override("font_size", 14)
	inv_label.custom_minimum_size = Vector2(200, 0)
	inv_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	inv_row.add_child(inv_label)
	shop_inv = HBoxContainer.new()
	shop_inv.add_theme_constant_override("separation", 8)
	inv_row.add_child(shop_inv)

## One item tile: icon, name and price; gold border when affordable, green tick when owned.
func _item_tile(id: String, w := 112.0) -> Button:
	var p: Hero = game.player
	var it: Dictionary = Items.LIST[id]
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, 98)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.set_meta("id", id)
	b.tooltip_text = "%s\n%s" % [it["name"], Items.stat_lines(id)]
	var iv := IconView.new()
	iv.key = "item:" + id
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.position = Vector2((w - 50.0) * 0.5, 6)
	iv.size = Vector2(50, 50)
	b.add_child(iv)
	var nl := Label.new()
	nl.text = it["name"]
	nl.add_theme_font_size_override("font_size", 11)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.position = Vector2(2, 57)
	nl.size = Vector2(w - 4, 16)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nl)
	var pl := Label.new()
	pl.name = "Price"
	pl.add_theme_font_size_override("font_size", 13)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.position = Vector2(2, 75)
	pl.size = Vector2(w - 4, 18)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pl)
	_style_tile(b, id)
	var iid := id
	b.pressed.connect(func():
		shop_sel = iid
		shop_sel_slot = -1
		_refresh_detail())
	b.gui_input.connect(func(e):
		# double-click or right-click buys at once
		if e is InputEventMouseButton and e.pressed and (e.double_click or e.button_index == MOUSE_BUTTON_RIGHT):
			_try_buy(iid))
	return b

func _style_tile(b: Button, id: String) -> void:
	var p: Hero = game.player
	var owned: bool = id in p.items
	var ok: bool = p.can_buy(id) == ""
	var pl: Label = b.get_node("Price")
	pl.text = "OWNED" if owned and Items.tier(id) >= 2 else "%dg" % p.price_of(id)
	pl.add_theme_color_override("font_color", Color(0.5, 1, 0.55) if owned else (Color(1, 0.85, 0.3) if ok else Color(0.65, 0.62, 0.55)))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.11, 0.15) if shop_sel != id else Color(0.2, 0.17, 0.08)
	st.border_color = Color(0.45, 1.0, 0.55) if owned else (Color(1, 0.82, 0.3) if ok else Color(0.3, 0.3, 0.33))
	if shop_sel == id:
		st.border_color = Color(1, 0.95, 0.7)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, st)

func _tier_row(title: String, ids: Array) -> void:
	if ids.is_empty():
		return
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	shop_grid.add_child(l)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_grid.add_child(flow)
	for id in ids:
		flow.add_child(_item_tile(id))

func _rebuild_shop_items() -> void:
	for c in shop_grid.get_children():
		shop_grid.remove_child(c)
		c.queue_free()
	for k in shop_tabs:
		shop_tabs[k].button_pressed = (k == shop_cat)
	var p: Hero = game.player
	shop_grid.set_meta("next", next_item())
	if shop_cat == "recommended":
		var nb := next_item()
		if nb != "":
			_tier_row("Buy next  (5 = quick buy)", [nb])
		_tier_row("%s's build  (finished items, in order)" % p.display_name, p.build())
		var parts: Array = []
		for f in p.build():
			for c in Items.LIST[f].get("from", []):
				if not c in parts:
					parts.append(c)
		_tier_row("Parts of this build", parts)
	else:
		for t in [1, 2, 3]:
			var ids: Array = []
			for id in Items.by_cat(shop_cat):
				if Items.tier(id) == t:
					ids.append(id)
			_tier_row("%s items" % Items.TIER_NAMES[t], ids)
		if shop_cat == "jungle" and not "smite" in p.spells:
			_tier_row("Jungle items need Smite: only Stalkers can buy them.", [])
	_refresh_shop()
	_refresh_detail()

## Detail pane: stats, unique passive, recipe tree and what it builds into, Buy / Sell.
func _refresh_detail() -> void:
	if shop_detail == null:
		return
	for c in shop_detail.get_children():
		shop_detail.remove_child(c)
		c.queue_free()
	var p: Hero = game.player
	if shop_sel == "" or not Items.LIST.has(shop_sel):
		var e := Label.new()
		e.text = "Click an item to see it.\nDouble-click or right-click buys it."
		shop_detail.add_child(e)
		return
	var id := shop_sel
	var it: Dictionary = Items.LIST[id]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	shop_detail.add_child(head)
	var iv := IconView.new()
	iv.key = "item:" + id
	iv.custom_minimum_size = Vector2(64, 64)
	head.add_child(iv)
	var hv := VBoxContainer.new()
	head.add_child(hv)
	var nl := Label.new()
	nl.text = it["name"]
	nl.add_theme_font_size_override("font_size", 20)
	nl.add_theme_color_override("font_color", Color(1, 0.92, 0.7))
	hv.add_child(nl)
	var sub := Label.new()
	sub.text = "%s  -  %s" % [Items.TIER_NAMES[Items.tier(id)], Items.CAT_NAMES[it["cat"]]]
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	hv.add_child(sub)
	var price := p.price_of(id)
	var pr := Label.new()
	pr.text = "%dg" % price if price == int(it["cost"]) else "%dg   (full price %dg, your parts count)" % [price, it["cost"]]
	pr.add_theme_font_size_override("font_size", 15)
	pr.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	hv.add_child(pr)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(330, 0)
	body.add_theme_font_size_override("normal_font_size", 14)
	var txt := ""
	for k in it["stats"]:
		txt += "[color=#cfe3ff]%s[/color]\n" % Items.stat_text(k, it["stats"][k])
	if it.has("passive"):
		txt += "\n[color=#ffcf6a][b]Unique Passive - %s:[/b][/color] %s\n" % [it["passive"]["name"], it["passive"]["desc"]]
		if it["passive"]["id"] == "hunt" and id in p.items:
			txt += "[color=#8fff8f]Stacks: %d / %d%s[/color]\n" % [p.jungle_stacks, Items.MAX_STACKS, "  EVOLVED" if p.jungle_stacks >= Items.MAX_STACKS else ""]
	if it.has("note"):
		txt += "[i]%s[/i]\n" % it["note"]
	body.text = txt
	shop_detail.add_child(body)
	# recipe tree
	if it.has("from"):
		shop_detail.add_child(_small_label("Recipe (parts you own are green):", Color(1, 0.85, 0.5)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		shop_detail.add_child(row)
		var used := p.components_used(id)
		for c in it["from"]:
			var t := _item_tile(c, 100.0)
			if c in used:
				used.erase(c)
				var st := StyleBoxFlat.new()
				st.bg_color = Color(0.08, 0.2, 0.1)
				st.border_color = Color(0.45, 1.0, 0.55)
				st.set_border_width_all(2)
				st.set_corner_radius_all(6)
				for s in ["normal", "hover", "pressed"]:
					t.add_theme_stylebox_override(s, st)
				(t.get_node("Price") as Label).text = "OWNED"
			row.add_child(t)
	var into := Items.builds_into(id)
	if not into.is_empty():
		shop_detail.add_child(_small_label("Builds into:", Color(1, 0.85, 0.5)))
		var row2 := HFlowContainer.new()
		row2.add_theme_constant_override("h_separation", 6)
		shop_detail.add_child(row2)
		for k in into:
			row2.add_child(_item_tile(k, 100.0))
	# actions
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_detail.add_child(sp)
	if shop_sel_slot >= 0 and shop_sel_slot < p.items.size() and p.items[shop_sel_slot] == id:
		var sell := Button.new()
		sell.text = "Sell for %dg" % int(int(it["cost"]) * Items.SELL_RATE)
		sell.custom_minimum_size = Vector2(0, 46)
		sell.focus_mode = Control.FOCUS_NONE
		var slot := shop_sel_slot
		sell.pressed.connect(func():
			if game.order("sell", [slot]):
				shop_msg.text = "Sold %s." % it["name"]
			shop_sel_slot = -1
			_rebuild_shop_items())
		shop_detail.add_child(sell)
	shop_buy_btn = Button.new()
	var why := p.can_buy(id)
	shop_buy_btn.text = "BUY  %dg" % price if why == "" else why
	shop_buy_btn.disabled = why != ""
	shop_buy_btn.custom_minimum_size = Vector2(0, 52)
	shop_buy_btn.focus_mode = Control.FOCUS_NONE
	shop_buy_btn.add_theme_font_size_override("font_size", 19)
	shop_buy_btn.pressed.connect(func(): _try_buy(id))
	shop_detail.add_child(shop_buy_btn)

func _small_label(t: String, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", c)
	return l

## A small Control that paints one vector icon.
class IconView extends Control:
	var key := ""
	func _draw() -> void:
		Icons.draw_icon(self, key, Rect2(Vector2.ZERO, size))

var _btn_styles: Dictionary = {}

## Put an icon on the left of a button and indent its text.
func _icon_button(b: Button, key: String, s: float) -> void:
	var iv := IconView.new()
	iv.key = key
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.position = Vector2(6, 6)
	iv.size = Vector2(s, s)
	b.add_child(iv)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed", "disabled"]:
		var k := "%s_%d" % [st, int(s)]
		if not _btn_styles.has(k):
			var base := UITheme.get_theme().get_stylebox(st, "Button")
			var d: StyleBox = base.duplicate() if base else StyleBoxFlat.new()
			d.content_margin_left = s + 14.0
			_btn_styles[k] = d
		b.add_theme_stylebox_override(st, _btn_styles[k])

func _try_buy(id: String) -> void:
	var p: Hero = game.player
	var reason: String = p.can_buy(id)
	if reason != "":
		shop_msg.text = reason
		return
	var parts := p.components_used(id)
	game.order("buy", [id])
	if parts.is_empty():
		shop_msg.text = "Bought %s!" % Items.LIST[id]["name"]
	else:
		shop_msg.text = "%s completed! (used %d part%s)" % [Items.LIST[id]["name"], parts.size(), "" if parts.size() == 1 else "s"]
	_rebuild_shop_items()

func _refresh_shop() -> void:
	var p: Hero = game.player
	if shop_cat == "recommended" and str(shop_grid.get_meta("next", "")) != next_item():
		_rebuild_shop_items()
		return
	shop_gold.text = "Gold: %d   " % int(p.gold)
	for b in shop_grid.find_children("*", "Button", true, false):
		if b.has_meta("id"):
			_style_tile(b, b.get_meta("id"))
	if shop_buy_btn != null and is_instance_valid(shop_buy_btn) and shop_sel != "":
		var why := p.can_buy(shop_sel)
		shop_buy_btn.disabled = why != ""
		shop_buy_btn.text = "BUY  %dg" % p.price_of(shop_sel) if why == "" else why
	# inventory
	if shop_inv.get_child_count() != Items.MAX_SLOTS or str(shop_inv.get_meta("sig", "")) != str(p.items):
		shop_inv.set_meta("sig", str(p.items))
		for c in shop_inv.get_children():
			shop_inv.remove_child(c)
			c.queue_free()
		for i in Items.MAX_SLOTS:
			if i < p.items.size():
				var id2: String = p.items[i]
				var b2 := Button.new()
				b2.custom_minimum_size = Vector2(150, 56)
				b2.focus_mode = Control.FOCUS_NONE
				b2.add_theme_font_size_override("font_size", 12)
				b2.text = "%s\nsell %dg" % [Items.LIST[id2]["name"], int(int(Items.LIST[id2]["cost"]) * Items.SELL_RATE)]
				b2.tooltip_text = "%s\n%s" % [Items.LIST[id2]["name"], Items.stat_lines(id2)]
				_icon_button(b2, "item:" + id2, 42.0)
				var idx := i
				var sid := id2
				b2.pressed.connect(func():
					shop_sel = sid
					shop_sel_slot = idx
					_refresh_detail())
				shop_inv.add_child(b2)
			else:
				var e := Panel.new()
				e.custom_minimum_size = Vector2(150, 56)
				shop_inv.add_child(e)

# ================================================================== pause / end
func _panel_style() -> StyleBoxFlat:
	return UITheme.panel_style(24)

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", _panel_style())
	pause_panel.visible = false
	pause_panel.theme = UITheme.get_theme()
	add_child(pause_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pause_panel.add_child(v)
	var t := Label.new()
	t.text = "Paused"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 30)
	v.add_child(t)
	var resume := Button.new()
	resume.text = "Resume"
	resume.custom_minimum_size = Vector2(260, 44)
	resume.pressed.connect(toggle_pause)
	v.add_child(resume)
	var sett := Button.new()
	sett.text = "Settings (controls and keys)"
	sett.custom_minimum_size = Vector2(260, 44)
	sett.pressed.connect(_open_settings)
	v.add_child(sett)
	var help := Button.new()
	help.text = "Toggle controls help (F1)"
	help.custom_minimum_size = Vector2(260, 44)
	help.pressed.connect(func(): show_help = not show_help)
	v.add_child(help)
	var surr := Button.new()
	surr.text = "Surrender vote"
	surr.custom_minimum_size = Vector2(260, 44)
	surr.tooltip_text = "After 5:00 your team can vote to give up (3 of 4 votes needed)."
	surr.pressed.connect(_surrender_vote)
	surr.visible = not Global.online   # v1.6: no surrender votes online (yet)
	v.add_child(surr)
	var quit := Button.new()
	quit.text = "Leave Match" if Global.online else "Quit to Main Menu"
	quit.custom_minimum_size = Vector2(260, 44)
	quit.pressed.connect(_to_menu)
	v.add_child(quit)

var settings_panel: SettingsPanel = null

func _open_settings() -> void:
	pause_panel.visible = false
	settings_panel = SettingsPanel.new()
	add_child(settings_panel)
	settings_panel.reset_size.call_deferred()
	(func():
		settings_panel.position = (overlay.size - settings_panel.size) * 0.5).call_deferred()
	settings_panel.closed.connect(func():
		settings_panel.queue_free()
		settings_panel = null
		pause_panel.visible = true)

func toggle_pause() -> void:
	if settings_panel != null:
		return
	if game.game_over:
		return
	pause_panel.visible = not pause_panel.visible
	get_tree().paused = pause_panel.visible and not Global.online   # v1.6: an online match never pauses
	if pause_panel.visible:
		pause_panel.reset_size()
		pause_panel.position = (overlay.size - pause_panel.size) * 0.5

func _to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if Global.online:
		# v1.6: leaving in the middle hands your Protector to a bot; after the end you go back to the room
		if not game.game_over:
			Global.net.leave_room()
		Global.online = false
		if Global.menu_goto != "history":
			Global.menu_goto = "online"
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func show_end(win: bool) -> void:
	shop_panel.visible = false
	# v1.5: record the match (history, honors, mastery), pay coins, then the full match report
	var reward := Global.reward_match(win)
	var m: Dictionary = Records.record_match(game)
	m["coins"] = reward + _honor_coins(m)
	for ms in m.get("missions_done", []):
		m["coins"] = int(m["coins"]) + int(ms[1])
	if Global.practice:
		m["practice_note"] = "Test Mode and Hero Guides are not saved to your history and pay no coins."
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(end_panel)
	var t := UITheme.title("VICTORY" if win else "DEFEAT", 96, Color(1, 0.85, 0.3) if win else Color(0.92, 0.35, 0.35))
	end_panel.add_child(t)
	end_panel.reset_size()
	end_panel.position = (overlay.size - end_panel.size) * 0.5 - Vector2(0, 80)
	end_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(end_panel, "modulate:a", 1.0, 0.4)
	await get_tree().create_timer(2.2).timeout
	if not is_instance_valid(end_panel):
		return
	end_panel.queue_free()
	var rep := MatchReport.make(m, [
		["Back to Room" if Global.online else "Play Again", func():
			Global.menu_goto = "replay"
			_to_menu()],
		["Match History", func():
			Global.menu_goto = "history"
			_to_menu()],
		["Main Menu", _to_menu]])
	add_child(rep)
	end_panel = null

func _honor_coins(m: Dictionary) -> int:
	var n := 0
	for h in m.get("new_honors", []):
		n += int(h[2])
	return n

## The finished build item that `id` is a step toward.
func _build_goal(id: String) -> String:
	for f in game.player.build():
		if f in game.player.items:
			continue
		if f == id or _in_recipe(f, id):
			return f
	return ""

func _in_recipe(f: String, id: String) -> bool:
	for c in Items.LIST[f].get("from", []):
		if c == id or _in_recipe(c, id):
			return true
	return false

# ================================================================== v1.5 signals and death recap
## Your team's pings: rings on the minimap and a marker with its text in the world.
func _draw_pings() -> void:
	var cam: Camera3D = game.camera_rig.cam
	for p in game.pings:
		if int(p["team"]) != game.player.team:
			continue
		var age: float = game.time - float(p["t"])
		var col: Color = game.PING_INFO[p["kind"]][1]
		var a := clampf(4.5 - age, 0.0, 1.0)
		var mp := _to_mm(p["pos"])
		for k in 2:
			var rr := fmod(age * 1.4 + k * 0.5, 1.0)
			overlay.draw_arc(mp, 4.0 + rr * 16.0, 0.0, TAU, 28, Color(col.r, col.g, col.b, (1.0 - rr) * a), 2.0)
		overlay.draw_circle(mp, 4.0, Color(col.r, col.g, col.b, a))
		var wp: Vector3 = p["pos"] + Vector3(0, 3.2, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp) + Vector2(0, sin(age * 5.0) * 4.0)
		var pop := minf(1.0, age * 5.0)
		var rad := 17.0 * (0.6 + 0.4 * pop)
		overlay.draw_circle(sp, rad + 3.0, Color(0, 0, 0, 0.55 * a))
		overlay.draw_circle(sp, rad, Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.95 * a))
		overlay.draw_arc(sp, rad, 0.0, TAU, 32, Color(col.r, col.g, col.b, a), 2.5)
		_ping_glyph(p["kind"], sp, rad * 0.6, Color(col.r, col.g, col.b, a))
		_text(sp + Vector2(-140, -rad - 10), str(p["text"]), 15, Color(col.r, col.g, col.b, a), HORIZONTAL_ALIGNMENT_CENTER, 280)

func _ping_glyph(kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"attack":   # crossed swords
			overlay.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 3.0)
			overlay.draw_line(c + Vector2(s, -s), c + Vector2(-s, s), col, 3.0)
			overlay.draw_line(c + Vector2(-s, s * 0.4), c + Vector2(-s * 0.4, s), col, 2.0)
			overlay.draw_line(c + Vector2(s, s * 0.4), c + Vector2(s * 0.4, s), col, 2.0)
		"defend":   # shield
			overlay.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s), c + Vector2(s, -s), c + Vector2(s * 0.85, s * 0.2), c + Vector2(0, s * 1.1), c + Vector2(-s * 0.85, s * 0.2)]), col)
		"retreat":  # warning sign
			overlay.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.1), c + Vector2(s * 1.1, s * 0.9), c + Vector2(-s * 1.1, s * 0.9)]), col)
			overlay.draw_line(c + Vector2(0, -s * 0.4), c + Vector2(0, s * 0.3), Color(0, 0, 0, col.a), 3.0)
			overlay.draw_circle(c + Vector2(0, s * 0.62), 1.8, Color(0, 0, 0, col.a))
		_:          # gather: a target
			overlay.draw_arc(c, s, 0.0, TAU, 24, col, 2.5)
			overlay.draw_circle(c, s * 0.35, col)

## While you are dead: who killed you and how (the last 15 seconds of damage, by type).
func _draw_recap() -> void:
	var rc: Dictionary = game.player.recap
	if rc.is_empty() or (rc["rows"] as Array).is_empty():
		return
	var rows: Array = rc["rows"]
	var w := 520.0
	var r := Rect2((overlay.size.x - w) * 0.5, overlay.size.y * 0.42 + 56.0, w, 78.0 + rows.size() * 34.0)
	overlay.draw_style_box(_sb(Color(0.05, 0.05, 0.08, 0.9), Color(0.85, 0.3, 0.3, 0.8), 8, 2), r)
	_text(r.position + Vector2(0, 28), "Slain by %s" % rc["killer"], 21, Color(1, 0.62, 0.55), HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(r.position + Vector2(0, 50), "Damage taken in the last 15 s:  %d" % int(rc["total"]), 14, Color(0.78, 0.8, 0.86), HORIZONTAL_ALIGNMENT_CENTER, w)
	var cols := {"phys": Color(1.0, 0.55, 0.3), "magic": Color(0.65, 0.5, 1.0), "true": Color(0.95, 0.95, 0.95)}
	var lx := r.position.x + w - 190.0
	for k in ["phys", "magic", "true"]:
		overlay.draw_rect(Rect2(lx, r.position.y + 60, 9, 9), cols[k])
		_text(Vector2(lx + 12, r.position.y + 69), {"phys": "Physical", "magic": "Magic", "true": "True"}[k], 11, Color(0.8, 0.82, 0.88))
		lx += 62.0
	var top: float = maxf(1.0, float(rows[0]["total"]))
	var y := r.position.y + 78.0
	for row in rows:
		var ir := Rect2(r.position.x + 16, y, 28, 28)
		var pid: String = row["pid"]
		if pid != "" and Protectors.LIST.has(pid):
			var pd: Dictionary = Protectors.LIST[pid]
			Icons.draw_icon(overlay, "ab:" + str(pd["passive"]["name"]), ir, pd.get("color", Color(0.4, 0.4, 0.5)).darkened(0.3))
		else:
			overlay.draw_rect(ir, Color(0.25, 0.25, 0.3))
			_text(ir.position + Vector2(0, 20), str(row["name"]).left(1), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 28)
		overlay.draw_rect(ir, Global.team_color(int(row["team"])), false, 2.0)
		_text(Vector2(r.position.x + 54, y + 20), str(row["name"]), 16, Color(0.95, 0.95, 0.95))
		var bx := r.position.x + 200.0
		var bw := 230.0 * float(row["total"]) / top
		overlay.draw_rect(Rect2(bx, y + 8, 230, 12), Color(0.12, 0.12, 0.16))
		for k in ["phys", "magic", "true"]:
			var segw: float = bw * float(row[k]) / maxf(1.0, float(row["total"]))
			if segw > 0.0:
				overlay.draw_rect(Rect2(bx, y + 8, segw, 12), cols[k])
				bx += segw
		_text(Vector2(r.position.x + w - 76, y + 20), str(int(row["total"])), 16, Color(1, 0.85, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 60)
		y += 34.0

## v1.5 surrender: after 5:00, your allied bots vote - they agree when the team is clearly behind.
var surrender_next := 0.0

func _surrender_vote() -> void:
	toggle_pause()
	if Global.practice:
		announce("No surrender in Test Mode - quit from the pause menu", Color(1, 0.8, 0.5), 2.0)
		return
	if game.time < 300.0:
		announce("You can start a surrender vote after 5:00", Color(1, 0.8, 0.5), 2.0)
		return
	if game.time < surrender_next:
		announce("Next surrender vote in %ds" % int(ceil(surrender_next - game.time)), Color(1, 0.8, 0.5), 2.0)
		return
	surrender_next = game.time + 90.0
	var t: int = game.player.team
	var behind: int = game.behind_score(t)
	var yes := 1
	feed("You voted to surrender", Color(1, 0.75, 0.5))
	var i := 0
	for h in game.heroes:
		if h == game.player or h.team != t:
			continue
		i += 1
		var agree: bool = behind >= 8 or (behind >= 3 and randf() < 0.5)
		yes += 1 if agree else 0
		var hh = h
		game.schedule(0.6 * i, func():
			feed("%s voted %s" % [hh.display_name, "Yes" if agree else "No"], Color(0.6, 1.0, 0.6) if agree else Color(1, 0.55, 0.5)))
	var passed := yes >= 3
	game.schedule(0.6 * i + 0.8, func():
		if game.game_over:
			return
		if passed:
			kill_banner("SURRENDER", "Your team gave up (%d / 4 votes)" % yes, Color(0.9, 0.5, 0.45))
			game.surrendered = t
			game.schedule(2.0, func(): game._end_game(1 - t))
		else:
			announce("Surrender vote failed (%d / 4) - keep fighting!" % yes, Color(1, 0.85, 0.5), 2.5))
