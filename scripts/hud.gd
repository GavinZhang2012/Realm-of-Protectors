extends CanvasLayer
## Everything on screen: health bars, ability bar, minimap, team panels, kill feed,
## shop, scoreboard (Tab), pause menu (Esc) and the end screen.

var game
var overlay: Control
var font: Font
var announcements: Array = []
var feed_list: Array = []
var selected = null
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
	font = ThemeDB.fallback_font
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	_build_shop()
	_build_pause()
	if Global.autotest:
		show_help = false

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
	_item_reminder(rd)
	if shop_panel.visible:
		shop_refresh_t -= rd
		if shop_refresh_t <= 0.0:
			shop_refresh_t = 0.3
			_refresh_shop()
	overlay.queue_redraw()

# ================================================================== public API
var _remind_t: float = 0.0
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
		quick_buy()
		return
	_remind_t -= rd
	if id != _reminded_id or _remind_t <= 0.0:
		_reminded_id = id
		_remind_t = 25.0
		announce("You can buy %s!  Press 5" % Items.LIST[id]["name"], Color(1, 0.85, 0.3), 2.5)

func announce(text: String, c: Color, dur: float) -> void:
	announcements.append({"text": text, "color": c, "t": dur})
	if announcements.size() > 3:
		announcements.remove_at(0)

func feed(text: String, c: Color) -> void:
	feed_list.append({"text": text, "color": c, "t": 10.0})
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

## The next item from your role's recommended build that you can still buy ("" when done).
func next_item() -> String:
	var p: Hero = game.player
	for id in Items.BUILDS[p.role]:
		if id in p.items:
			continue
		var why: String = p.can_buy(id)
		if why.begins_with("You can only carry") or why.begins_with("You already"):
			continue
		return id
	return ""

func quick_buy() -> void:
	var p: Hero = game.player
	var id := next_item()
	if id == "":
		announce("Your build is complete - press P to browse the shop", Color(0.9, 0.9, 0.9), 1.5)
		return
	var why: String = p.can_buy(id)
	if why == "":
		p.buy(id)
		announce("Bought %s!" % Items.LIST[id]["name"], Color(1, 0.85, 0.3), 1.6)
		game.fx.number(p.position + Vector3(0, 4.5, 0), "+ " + Items.LIST[id]["name"], Color(1, 0.85, 0.3))
		if shop_panel.visible:
			_rebuild_shop_items()
	else:
		announce(why, Color(1, 0.7, 0.4), 1.2)

func is_over_ui(mp: Vector2) -> bool:
	if _panel_rect().has_point(mp) or _stats_rect().has_point(mp) or _mm_rect().has_point(mp) or quick_buy_rect().has_point(mp):
		return true
	if shop_panel.visible and shop_panel.get_global_rect().has_point(mp):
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

func _bar(r: Rect2, ratio: float, c: Color, bg := Color(0, 0, 0, 0.75)) -> void:
	overlay.draw_rect(r.grow(1.0), bg)
	overlay.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), c)

func _box(r: Rect2, c: Color, border := Color(0.75, 0.65, 0.4, 0.9)) -> void:
	overlay.draw_rect(r, c)
	overlay.draw_rect(r, border, false, 2.0)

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
	_draw_world_bars()
	_draw_numbers()
	_draw_top()
	_draw_team_panels()
	_draw_feed()
	_draw_minimap()
	_draw_bottom()
	_draw_next_item()
	_draw_selected()
	_draw_announcements()
	if show_help:
		_draw_help()
	if game.player.dead and not game.game_over:
		overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color(0.1, 0.1, 0.15, 0.35))
		_text(Vector2(0, overlay.size.y * 0.42), "Respawning in %d" % int(ceil(game.player.respawn_t)), 40, Color(1, 0.85, 0.85), HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x)
		_text(Vector2(0, overlay.size.y * 0.42 + 32), "You can shop while dead (P)", 18, Color(0.9, 0.9, 0.9), HORIZONTAL_ALIGNMENT_CENTER, overlay.size.x)
	if Input.is_key_pressed(KEY_TAB) and not game.game_over:
		_draw_scoreboard()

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
			if u.stun_t > 0.0:
				status = "STUNNED"
			elif u.root_t > 0.0:
				status = "ROOTED"
			elif u.slow_amount() > 0.0:
				status = "slowed"
			if status != "":
				_text(Vector2(r.position.x - 20, r.end.y + 20), status, 13, Color(1, 0.8, 0.3), HORIZONTAL_ALIGNMENT_CENTER, w + 40)
			if u.recall_t > 0.0:
				_bar(Rect2(r.position.x, r.end.y + 24, w, 4), 1.0 - u.recall_t / 6.0, Color(0.5, 0.8, 1.0))
		elif u.structure:
			if u.invulnerable:
				_text(Vector2(r.position.x, r.position.y - 4), "Protected", 12, Color(0.8, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER, w)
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
	_box(r.grow(3), Color(0.05, 0.1, 0.05, 0.95))
	# rounded play area
	var lim := MapData.MAP_LIMIT
	var cr := MapData.CORNER_R
	var grass := Color(0.13, 0.24, 0.12)
	var a0 := _to_mm(Vector3(-lim, 0, -(lim - cr)))
	var a1 := _to_mm(Vector3(lim, 0, lim - cr))
	overlay.draw_rect(Rect2(a0, a1 - a0), grass)
	var b0 := _to_mm(Vector3(-(lim - cr), 0, -lim))
	var b1 := _to_mm(Vector3(lim - cr, 0, lim))
	overlay.draw_rect(Rect2(b0, b1 - b0), grass)
	var crad: float = cr / (MM_WORLD * 2.0) * r.size.x
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			overlay.draw_circle(_to_mm(Vector3(sx * (lim - cr), 0, sz * (lim - cr))), crad, grass)
	# river
	overlay.draw_line(_to_mm(Vector3(-55, 0, -55)), _to_mm(Vector3(55, 0, 55)), Color(0.2, 0.4, 0.55), 9.0)
	for lane in MapData.LANES:
		var pts: Array = MapData.LANES[lane]
		for i in range(pts.size() - 1):
			overlay.draw_line(_to_mm(pts[i]), _to_mm(pts[i + 1]), Color(0.6, 0.52, 0.38), 6.0)
	for w in MapData.all_walls():
		var a := _to_mm(Vector3(w[0] - w[2] * 0.5, 0, w[1] - w[3] * 0.5))
		var bb := _to_mm(Vector3(w[0] + w[2] * 0.5, 0, w[1] + w[3] * 0.5))
		overlay.draw_rect(Rect2(a, bb - a), Color(0.3, 0.3, 0.28))
	for t in [0, 1]:
		overlay.draw_circle(_to_mm(MapData.fountain_pos(t)), 9, Global.team_color(t).darkened(0.4))
	for camp in game.camps:
		if not camp["alive"].is_empty():
			var big: bool = camp["type"] in ["drake", "colossus"]
			overlay.draw_circle(_to_mm(camp["pos"]), 5.0 if big else 3.0, Color(1, 0.8, 0.3) if not big else Color(0.8, 0.5, 1.0))
	for u in game.units:
		if u.dead or not u.visible:
			continue
		if u.kind == "minion":
			overlay.draw_rect(Rect2(_to_mm(u.position) - Vector2(1.5, 1.5), Vector2(3, 3)), Global.team_color(u.team).lightened(0.2))
	for s in game.structures:
		var c := Global.team_color(s.team) if not s.dead else Color(0.25, 0.25, 0.25)
		var sz := 7.0 if s.kind == "tower" else 11.0
		overlay.draw_rect(Rect2(_to_mm(s.position) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
		overlay.draw_rect(Rect2(_to_mm(s.position) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(0, 0, 0, 0.7), false, 1.0)
	for h in game.heroes:
		if h.dead or not h.visible:
			continue
		var p := _to_mm(h.position)
		overlay.draw_circle(p, 7.0, Color(0, 0, 0, 0.8))
		overlay.draw_circle(p, 5.5, Global.team_color(h.team))
		if h == game.player:
			overlay.draw_arc(p, 8.5, 0, TAU, 20, Color(1, 1, 0.4), 2.0)
	# camera view
	var vs := overlay.size
	var corners := [Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(0, vs.y), Vector2(0, 0)]
	var poly := PackedVector2Array()
	for c2 in corners:
		var g: Vector3 = game.camera_rig.ground_at(c2)
		var mp := _to_mm(g)
		poly.append(Vector2(clampf(mp.x, r.position.x, r.end.x), clampf(mp.y, r.position.y, r.end.y)))
	overlay.draw_polyline(poly, Color(1, 1, 1, 0.7), 1.0)

func _ability_rect(i: int) -> Rect2:
	var r := _panel_rect()
	return Rect2(r.position.x + 140.0 + i * 70.0, r.position.y + 18.0, 62.0, 62.0)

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
	# abilities
	var mp := overlay.get_local_mouse_position()
	var hover := -1
	for i in 4:
		var ar := _ability_rect(i)
		var a: Dictionary = p.abilities[i]
		var rank: int = p.ability_ranks[i]
		var col: Color = p.pdata["accent"].darkened(0.35) if rank > 0 else Color(0.2, 0.2, 0.22)
		_box(ar, col, Color(1, 0.9, 0.5) if flash_t[i] > 0.0 else Color(0.75, 0.65, 0.4))
		if not (rank > 0 and p.ability_cd[i] > 0.0):
			_text(Vector2(ar.position.x, ar.position.y + 40), _initials(a["name"]), 22, Color(1, 1, 1) if rank > 0 else Color(0.5, 0.5, 0.5), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x)
		_text(ar.position + Vector2(4, 15), SLOT_KEYS[i], 13, Color(1, 0.9, 0.6))
		if rank > 0 and p.ability_cd[i] > 0.0:
			var a_cd := p.ability_cooldown(i, rank)
			var frac := clampf(p.ability_cd[i] / maxf(0.1, a_cd), 0.0, 1.0)
			overlay.draw_rect(Rect2(ar.position.x, ar.position.y + ar.size.y * (1.0 - frac), ar.size.x, ar.size.y * frac), Color(0, 0, 0, 0.65))
			_text(Vector2(ar.position.x, ar.position.y + 42), "%d" % int(ceil(p.ability_cd[i])), 24, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x)
		elif rank > 0 and p.mana < p.ability_mana(i):
			overlay.draw_rect(ar, Color(0.1, 0.2, 0.6, 0.5))
		# rank pips
		for k in p.max_rank(i):
			var pip := Rect2(ar.position.x + 4 + k * 14.0, ar.end.y + 3, 11, 4)
			overlay.draw_rect(pip, Color(1, 0.85, 0.3) if k < rank else Color(0.3, 0.3, 0.3))
		if p.can_level(i):
			_text(Vector2(ar.position.x, ar.position.y - 4), "+ Ctrl+" + SLOT_KEYS[i], 13, Color(1, 0.95, 0.3), HORIZONTAL_ALIGNMENT_CENTER, ar.size.x)
		if ar.has_point(mp):
			hover = i
	# summoner spells
	for i in 2:
		var sr := _spell_rect(i)
		var sp: String = p.spells[i]
		var sc: Color = {"flash": Color(0.85, 0.75, 0.2), "heal": Color(0.3, 0.75, 0.35), "smite": Color(0.85, 0.5, 0.15)}[sp]
		_box(sr, sc.darkened(0.3))
		if p.spell_cd[i] <= 0.0:
			_text(Vector2(sr.position.x, sr.position.y + 30), Hero.SPELLS[sp]["name"].substr(0, 5), 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
		_text(sr.position + Vector2(3, 13), "D" if i == 0 else "F", 12, Color(1, 0.9, 0.6))
		if p.spell_cd[i] > 0.0:
			overlay.draw_rect(sr, Color(0, 0, 0, 0.6))
			_text(Vector2(sr.position.x, sr.position.y + 30), str(int(ceil(p.spell_cd[i]))), 18, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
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
			var cc: Color = {"attack": Color(0.6, 0.25, 0.2), "magic": Color(0.4, 0.25, 0.6), "defense": Color(0.25, 0.45, 0.3), "boots": Color(0.45, 0.4, 0.25)}[cat]
			_box(ir, cc)
			_text(Vector2(ir.position.x, ir.position.y + 29), _initials(Items.LIST[id]["name"]), 15, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, ir.size.x)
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
	if p.skill_points > 0:
		_text(Vector2(r.position.x + 140, r.position.y - 26), "%d skill point%s - press Ctrl+1/2/3/4" % [p.skill_points, "s" if p.skill_points > 1 else ""], 15, Color(1, 0.95, 0.3))
	var bx := r.position.x
	for bf in p.buffs:
		var txt := "%s %ds" % [bf["name"], int(ceil(bf["t"]))]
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

const CAT_COLORS := {"attack": Color(0.6, 0.25, 0.2), "magic": Color(0.4, 0.25, 0.6), "defense": Color(0.25, 0.45, 0.3), "boots": Color(0.45, 0.4, 0.25)}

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
	_text(Vector2(r.position.x + 8, r.position.y + 16), "NEXT ITEM", 12, Color(1, 0.88, 0.5))
	var ic := Rect2(r.position.x + 8, r.position.y + 24, 46, 46)
	_box(ic, CAT_COLORS[it["cat"]])
	_text(Vector2(ic.position.x, ic.position.y + 30), _initials(it["name"]), 16, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, ic.size.x)
	_text(Vector2(r.position.x + 60, r.position.y + 40), it["name"], 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64)
	_text(Vector2(r.position.x + 60, r.position.y + 60), "%dg" % price, 14, Color(1, 0.85, 0.25))
	_bar(Rect2(r.position.x + 8, r.position.y + 80, r.size.x - 16, 10), p.gold / maxf(1.0, price), Color(1, 0.8, 0.2) if ok else Color(0.7, 0.55, 0.2))
	if ok:
		_text(Vector2(r.position.x, r.position.y + 112), "CLICK or press 5 to BUY", 14, Color(1, 0.95, 0.5).lerp(Color(1, 1, 1), pulse), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		_text(Vector2(r.position.x, r.position.y + 112), "Need %dg more" % maxi(0, price - int(p.gold)), 13, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(Vector2(r.position.x, r.position.y + 132), "P = full shop", 11, Color(0.65, 0.65, 0.65), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if r.has_point(overlay.get_local_mouse_position()):
		_tooltip(r.position, it["name"], Items.stat_lines(id))

func _ability_tooltip(i: int) -> void:
	var p: Hero = game.player
	var a: Dictionary = p.abilities[i]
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

func _draw_help() -> void:
	var lines := [
		"Left-click: basic attack (auto-locks)",
		"Right-click: move / attack",
		"1 2 3 4: abilities at the mouse",
		"Ctrl+1/2/3/4: level up an ability",
		"D: Flash    F: Heal / Smite",
		"S: stop    B: recall    P: shop (anywhere)",
		"5: buy the recommended next item",
		"Tab: scores   Y: camera lock   Space: centre",
		"Hold left-click on minimap: look there",
		"Esc: pause    F1: hide this help",
	]
	# bottom-right, above the "Next item" card and clear of the kill feed
	var bh := lines.size() * 17.0 + 10.0
	var x := overlay.size.x - 308.0
	var y := overlay.size.y - PANEL_H - 20.0 - bh + 16.0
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
		_rebuild_shop_items()
		_refresh_shop()
		shop_panel.reset_size()
		shop_panel.position = Vector2((overlay.size.x - shop_panel.size.x) * 0.5, 90)

func _build_shop() -> void:
	shop_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.1, 0.96)
	sb.border_color = Color(0.75, 0.65, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	shop_panel.add_theme_stylebox_override("panel", sb)
	shop_panel.custom_minimum_size = Vector2(780, 520)
	shop_panel.visible = false
	add_child(shop_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	shop_panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "Armory - Equipment Shop"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.88, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	shop_gold = Label.new()
	shop_gold.add_theme_font_size_override("font_size", 18)
	shop_gold.add_theme_color_override("font_color", Color(1, 0.85, 0.25))
	top.add_child(shop_gold)
	var close := Button.new()
	close.text = "  Close (P)  "
	close.pressed.connect(toggle_shop)
	top.add_child(close)
	var cats := HBoxContainer.new()
	v.add_child(cats)
	for c in ["recommended"] + Items.CATS:
		var b := Button.new()
		b.text = "Recommended" if c == "recommended" else Items.CAT_NAMES[c]
		b.toggle_mode = false
		var cc: String = c
		var on_cat := func():
			shop_cat = cc
			_rebuild_shop_items()
		b.pressed.connect(on_cat)
		cats.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(750, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	shop_grid = GridContainer.new()
	shop_grid.columns = 4
	shop_grid.add_theme_constant_override("h_separation", 8)
	shop_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(shop_grid)
	shop_msg = Label.new()
	shop_msg.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
	v.add_child(shop_msg)
	var inv_label := Label.new()
	inv_label.text = "Your items (click to sell for 70%):"
	v.add_child(inv_label)
	shop_inv = HBoxContainer.new()
	v.add_child(shop_inv)

func _rebuild_shop_items() -> void:
	for c in shop_grid.get_children():
		c.queue_free()
	var p: Hero = game.player
	var ids: Array = []
	if shop_cat == "recommended":
		ids = Items.BUILDS[p.role]
	else:
		for id in Items.LIST:
			if Items.LIST[id]["cat"] == shop_cat:
				ids.append(id)
	for id in ids:
		var it: Dictionary = Items.LIST[id]
		var b := Button.new()
		b.custom_minimum_size = Vector2(178, 62)
		b.text = "%s\n%dg" % [it["name"], p.price_of(id)]
		b.tooltip_text = "%s (%dg)\n%s" % [it["name"], it["cost"], Items.stat_lines(id)]
		b.set_meta("id", id)
		var iid: String = id
		b.pressed.connect(func(): _try_buy(iid))
		shop_grid.add_child(b)
	_refresh_shop()

func _try_buy(id: String) -> void:
	var p: Hero = game.player
	var reason: String = p.can_buy(id)
	if reason != "":
		shop_msg.text = reason
		return
	p.buy(id)
	shop_msg.text = "Bought %s!" % Items.LIST[id]["name"]
	_rebuild_shop_items()

func _refresh_shop() -> void:
	var p: Hero = game.player
	shop_gold.text = "Gold: %d   " % int(p.gold)
	if not p.in_shop_range():
		shop_msg.text = "You can only buy in your base (at the fountain) or while dead."
	elif shop_msg.text.begins_with("You can only buy"):
		shop_msg.text = ""
	for b in shop_grid.get_children():
		if not b.has_meta("id"):
			continue
		var id: String = b.get_meta("id")
		var owned: bool = id in p.items
		b.text = "%s\n%s" % [Items.LIST[id]["name"], "OWNED" if owned else "%dg" % p.price_of(id)]
		b.modulate = Color(1, 1, 1) if p.can_buy(id) == "" else Color(0.6, 0.6, 0.6)
	# inventory
	if shop_inv.get_child_count() != p.items.size():
		for c in shop_inv.get_children():
			shop_inv.remove_child(c)
			c.queue_free()
		for i in p.items.size():
			var id2: String = p.items[i]
			var b2 := Button.new()
			b2.text = "%s\n+%dg" % [Items.LIST[id2]["name"], int(Items.LIST[id2]["cost"] * 0.7)]
			b2.custom_minimum_size = Vector2(120, 48)
			b2.add_theme_font_size_override("font_size", 11)
			var idx := i
			var on_sell := func():
				if game.player.sell(idx):
					shop_msg.text = "Sold."
				else:
					shop_msg.text = "Could not sell that item."
				for c in shop_inv.get_children():
					shop_inv.remove_child(c)
					c.queue_free()
				_rebuild_shop_items()
			b2.pressed.connect(on_sell)
			shop_inv.add_child(b2)

# ================================================================== pause / end
func _panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.1, 0.96)
	sb.border_color = Color(0.75, 0.65, 0.4)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	return sb

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", _panel_style())
	pause_panel.visible = false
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
	var help := Button.new()
	help.text = "Toggle controls help (F1)"
	help.custom_minimum_size = Vector2(260, 44)
	help.pressed.connect(func(): show_help = not show_help)
	v.add_child(help)
	var quit := Button.new()
	quit.text = "Quit to Main Menu"
	quit.custom_minimum_size = Vector2(260, 44)
	quit.pressed.connect(_to_menu)
	v.add_child(quit)

func toggle_pause() -> void:
	if game.game_over:
		return
	pause_panel.visible = not pause_panel.visible
	get_tree().paused = pause_panel.visible
	if pause_panel.visible:
		pause_panel.reset_size()
		pause_panel.position = (overlay.size - pause_panel.size) * 0.5

func _to_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func show_end(win: bool) -> void:
	shop_panel.visible = false
	end_panel = PanelContainer.new()
	end_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(end_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	end_panel.add_child(v)
	var t := Label.new()
	t.text = "VICTORY" if win else "DEFEAT"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 54)
	t.add_theme_color_override("font_color", Color(1, 0.85, 0.3) if win else Color(0.9, 0.35, 0.35))
	v.add_child(t)
	var p: Hero = game.player
	var s := Label.new()
	s.text = "Match length %d:%02d\nYou played %s %s (%s)\nK/D/A %d / %d / %d    CS %d    Level %d\nTeam kills %d - %d" % [
		int(game.time) / 60, int(game.time) % 60, p.display_name, p.pdata["title"], Global.ROLE_INFO[p.role]["name"],
		p.kills, p.deaths, p.assists, p.cs, p.level, game.team_kills[p.team], game.team_kills[1 - p.team]]
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.add_theme_font_size_override("font_size", 18)
	v.add_child(s)
	var b := Button.new()
	b.text = "Back to Main Menu"
	b.custom_minimum_size = Vector2(300, 48)
	b.pressed.connect(_to_menu)
	v.add_child(b)
	end_panel.reset_size()
	end_panel.position = (overlay.size - end_panel.size) * 0.5 + Vector2(0, 60)
