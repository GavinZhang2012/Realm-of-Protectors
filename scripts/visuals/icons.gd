class_name Icons
extends RefCounted
## Vector icons for abilities, items and summoner spells, painted with CanvasItem draw calls
## (crisp at any size, no image files). Each icon = coloured rounded background + a glyph
## (sword, flame, shield...) with a soft drop shadow, gradient fill and dark outline.
##   Icons.draw_icon(canvas_item, "ab:Hex Bolt", rect, accent_color)
##   Icons.draw_icon(canvas_item, "item:iron_fang", rect)
##   Icons.draw_icon(canvas_item, "spell:flash", rect)

const STEEL := Color(0.86, 0.89, 0.95)
const GOLD := Color(1.0, 0.8, 0.35)
const WOOD := Color(0.6, 0.4, 0.22)
const LEATHER := Color(0.45, 0.28, 0.16)
const IVORY := Color(0.96, 0.92, 0.8)

## ability name -> [glyph, glyph colour]
const ABILITY := {
	# v1.5 reworked skills
	"Recoil Hop": ["feather", Color(1.0, 0.9, 0.5)], "Wind Step": ["wind", Color(0.55, 1.0, 0.85)], "Piercing Lunge": ["arrow", Color(0.55, 1.0, 0.85)],
	"Skyward Thrust": ["wind", Color(0.55, 1.0, 0.85)], "Rift Step": ["cloak", Color(0.7, 0.45, 1.0)], "Moon Disc": ["moon", Color(0.75, 0.85, 1.0)],
	"Fire Rounds": ["bullet", Color(1.0, 0.5, 0.15)], "Ash Rounds": ["bullet", Color(0.75, 0.7, 0.7)], "Lance Rounds": ["bullet", Color(1.0, 0.85, 0.4)],
	"Dragon Ascent": ["flame", Color(1.0, 0.45, 0.1)],
	"Bedrock": ["mountain", Color(0.8, 0.75, 0.6)], "Third Strike": ["greatsword", Color(1.0, 0.7, 0.5)],
	"Witch's Mark": ["eye", Color(0.6, 1.0, 0.5)], "Astral Charge": ["star", Color(0.6, 0.85, 1.0)],
	"Predator": ["fang", Color(1.0, 0.35, 0.4)], "Oakheart": ["heart", Color(0.55, 0.85, 0.35)],
	"Tailwind": ["wind", Color(0.7, 1.0, 0.95)], "Headshot": ["bullet", Color(1.0, 0.7, 0.3)],
	"Shield Bash": ["tower_shield", STEEL], "Granite Skin": ["shield", Color(0.72, 0.7, 0.64)],
	"Quake": ["quake", Color(0.75, 0.55, 0.35)], "Mountain Fall": ["mountain", Color(0.62, 0.6, 0.58)],
	"Cleave": ["axe", STEEL], "Battle Cry": ["roar", Color(1.0, 0.75, 0.4)],
	"Lunge": ["sword", STEEL], "Executioner": ["skull", IVORY],
	"Hex Bolt": ["orb", Color(0.65, 1.0, 0.45)], "Bog Snare": ["roots", Color(0.45, 0.75, 0.3)],
	"Shadow Step": ["swirl", Color(0.8, 0.6, 1.0)], "Witchfire Storm": ["flame", Color(0.55, 1.0, 0.4)],
	"Starfall": ["star", Color(1.0, 0.92, 0.5)], "Radiant Ward": ["shield", Color(1.0, 0.85, 0.45)],
	"Comet Lance": ["comet", Color(0.6, 0.9, 1.0)], "Supernova": ["burst", Color(1.0, 0.9, 0.55)],
	"Pounce": ["claw", Color(1.0, 0.45, 0.45)], "Bloodlust": ["drop", Color(0.95, 0.15, 0.2)],
	"Shadow Leap": ["cloak", Color(0.45, 0.4, 0.6)], "Hunter's Mark": ["crosshair", Color(1.0, 0.35, 0.3)],
	"Thorn Whip": ["thorn", Color(0.5, 0.8, 0.3)], "Bark Hide": ["leaf", Color(0.5, 0.75, 0.3)],
	"Wild Leap": ["paw", Color(0.75, 0.55, 0.35)], "Primal Roar": ["roar", Color(0.7, 1.0, 0.5)],
	"Piercing Arrow": ["arrow", STEEL], "Rapid Fire": ["arrows", STEEL],
	"Tumble": ["feather", Color(0.85, 0.95, 1.0)], "Arrow Storm": ["arrows_rain", STEEL],
	"Buckshot": ["gun", Color(0.55, 0.55, 0.6)], "Focus": ["eye", Color(1.0, 0.8, 0.3)],
	"Roll": ["wind", Color(0.9, 0.95, 1.0)], "Deadeye": ["bullet", GOLD],
	# v1.4 advanced Protectors
	"Unyielding": ["heart", Color(0.95, 0.5, 0.4)], "Overrun": ["boot", STEEL], "War Banner": ["tower_shield", GOLD],
	"Hurl": ["axe", Color(1.0, 0.7, 0.4)], "Conqueror's Charge": ["greatsword", GOLD],
	"Undertow": ["swirl", Color(0.5, 0.85, 1.0)], "Anchor Guard": ["shield", Color(0.6, 0.85, 1.0)], "Anchor Swing": ["axe", Color(0.6, 0.85, 1.0)],
	"Riptide Leap": ["wind", Color(0.5, 0.85, 1.0)], "Breaker Charge": ["tower_shield", Color(0.6, 0.85, 1.0)], "Tidal Voyage": ["swirl", Color(0.4, 0.75, 1.0)],
	"Shifting Steel": ["sword", Color(1.0, 0.55, 0.65)], "Gale Slash": ["sword", STEEL], "Sundering Blow": ["greatsword", Color(1.0, 0.55, 0.65)],
	"Switch Stance": ["swirl", Color(1.0, 0.55, 0.65)], "Rising Cut": ["wind", Color(1.0, 0.7, 0.8)], "Iron Whirl": ["axe", STEEL],
	"Blade Tempest": ["dagger", Color(1.0, 0.55, 0.65)], "Earthsplitter": ["quake", Color(1.0, 0.55, 0.65)],
	"Checkmate": ["crosshair", Color(0.4, 0.95, 1.0)], "Rune Trap": ["orb", Color(0.4, 0.95, 1.0)], "Castling": ["swirl", Color(0.4, 0.95, 1.0)],
	"Checkline": ["bolt", Color(0.4, 0.95, 1.0)], "Grand Board": ["book", Color(0.4, 0.95, 1.0)],
	"Blossom": ["leaf", Color(1.0, 0.6, 0.75)], "Petal Fan": ["feather", Color(1.0, 0.6, 0.75)], "Dance Step": ["wind", Color(1.0, 0.7, 0.8)],
	"Moonlit Bloom": ["moon", Color(1.0, 0.75, 0.85)], "Petal Storm": ["swirl", Color(1.0, 0.6, 0.75)],
	"Far Sight": ["eye", GOLD], "Needle Ray": ["bolt", GOLD], "Sigil Step": ["cloak", Color(0.45, 0.9, 0.7)],
	"Sigil Return": ["swirl", Color(0.45, 0.9, 0.7)], "Gravity Well": ["orb", Color(0.45, 0.9, 0.7)], "Starpiercer": ["comet", GOLD],
	"Lunar Mark": ["moon", Color(0.75, 0.85, 1.0)], "Crescent Wave": ["moon", Color(0.6, 0.75, 1.0)], "Moon Veil": ["shield", Color(0.75, 0.85, 1.0)],
	"Lunar Step": ["cloak", Color(0.6, 0.7, 1.0)], "Eclipse Rush": ["dagger", Color(0.75, 0.85, 1.0)],
	"Sky Lance": ["arrow", Color(1.0, 0.45, 0.35)], "Spear Vault": ["feather", Color(1.0, 0.75, 0.45)], "Piercing Thrust": ["arrow", STEEL],
	"Sweeping Gale": ["wind", Color(1.0, 0.75, 0.45)], "Whirlwind Spear": ["swirl", Color(1.0, 0.45, 0.35)],
	"Riftcut": ["claw", Color(0.7, 0.45, 1.0)], "Phase Cut": ["dagger", Color(0.7, 0.45, 1.0)], "Shadow Ward": ["cloak", Color(0.6, 0.4, 0.9)],
	"Crescent Kick": ["paw", Color(0.7, 0.45, 1.0)], "Thousand Cuts": ["sword", Color(0.75, 0.5, 1.0)],
	"Dragon Fury": ["flame", Color(1.0, 0.55, 0.2)], "Scorch Bolt": ["comet", Color(1.0, 0.55, 0.2)], "Wing Gust": ["feather", Color(1.0, 0.7, 0.4)],
	"Ember Barrage": ["arrows", Color(1.0, 0.55, 0.2)], "Ascend": ["flame", GOLD],
	"Loaded Round": ["bullet", Color(1.0, 0.6, 0.3)], "Flip Shot": ["wind", Color(0.6, 0.75, 1.0)], "Sticky Bomb": ["burst", Color(1.0, 0.6, 0.3)],
	"Bolas": ["roots", Color(0.8, 0.65, 0.45)], "Siege Cannon": ["gun", GOLD],
	"Wallwing": ["feather", Color(1.0, 0.75, 0.35)], "Talon Dive": ["claw", Color(1.0, 0.75, 0.35)], "Sky Dive": ["claw", Color(1.0, 0.85, 0.55)],
	"Wall Climb": ["mountain", Color(1.0, 0.75, 0.35)], "Wall Flight": ["wind", Color(1.0, 0.85, 0.55)], "Shadow Talon": ["fang", Color(1.0, 0.7, 0.3)],
	"Wall Drop": ["comet", Color(1.0, 0.85, 0.55)], "Thousand Talons": ["feather", Color(1.0, 0.65, 0.25)],
	"Twin Craft": ["leaf", Color(0.85, 1.0, 0.6)], "Split Arrow": ["arrow", Color(0.85, 1.0, 0.6)], "Reaping Dash": ["dagger", Color(0.85, 1.0, 0.6)],
	"Shift": ["swirl", Color(0.85, 1.0, 0.6)], "Thorn Trap": ["thorn", Color(0.6, 0.9, 0.4)], "Whirling Blades": ["axe", Color(0.85, 1.0, 0.6)],
	"Verdant Volley": ["arrows_rain", Color(0.7, 1.0, 0.5)], "Wild Hunt": ["claw", Color(0.85, 1.0, 0.6)],
}

## item id -> [glyph, glyph colour]
const ITEM := {
	# attack
	"iron_fang": ["fang", IVORY], "quick_dagger": ["dagger", STEEL], "lucky_coin": ["star", GOLD],
	"vampire_tooth": ["fang", Color(1.0, 0.4, 0.4)], "serrated_blade": ["sword", Color(0.8, 0.8, 0.85)],
	"gale_bow": ["bow", Color(0.75, 0.95, 0.85)], "blood_axe": ["axe", Color(0.9, 0.35, 0.35)],
	"storm_blade": ["sword", Color(0.6, 0.85, 1.0)], "crimson_reaver": ["axe", Color(1.0, 0.45, 0.4)],
	"viper_edge": ["dagger", Color(0.55, 1.0, 0.5)], "sunforged": ["greatsword", GOLD],
	"warlord_axe": ["axe", STEEL], "doombringer": ["greatsword", Color(0.6, 0.3, 0.7)],
	# magic
	"ember_shard": ["gem", Color(1.0, 0.5, 0.25)], "sapphire_vial": ["potion", Color(0.35, 0.6, 1.0)],
	"rune_ring": ["orb", Color(0.6, 0.75, 1.0)], "sage_lantern": ["lantern", Color(1.0, 0.85, 0.4)],
	"mystic_tome": ["book", Color(0.45, 0.6, 1.0)], "witch_moon": ["moon", Color(0.85, 0.8, 1.0)],
	"void_codex": ["book", Color(0.55, 0.35, 0.85)], "starweave": ["staff", Color(0.7, 0.85, 1.0)],
	"soul_lantern": ["lantern", Color(0.45, 1.0, 0.9)], "grimoire": ["flame", Color(1.0, 0.5, 0.2)],
	"frost_orb": ["orb", Color(0.6, 0.95, 1.0)],
	# defense
	"vital_gem": ["heart", Color(1.0, 0.3, 0.35)], "oak_plate": ["chest", Color(0.65, 0.48, 0.3)],
	"mistcloak": ["cloak", Color(0.55, 0.7, 0.85)], "chain_vest": ["chest", Color(0.7, 0.72, 0.78)],
	"ward_cloak": ["cloak", Color(0.6, 0.55, 0.95)], "giant_belt": ["heart", Color(1.0, 0.55, 0.45)],
	"heart_mountain": ["mountain", Color(0.7, 0.65, 0.6)], "titan_aegis": ["tower_shield", GOLD],
	"bramble_mail": ["thorn", Color(0.55, 0.75, 0.3)], "glacial_plate": ["shield", Color(0.65, 0.9, 1.0)],
	"unbroken_will": ["heart", Color(0.75, 0.85, 1.0)], "phoenix_plume": ["feather", Color(1.0, 0.55, 0.25)],
	# boots
	"swift_boots": ["boot", Color(0.65, 0.45, 0.28)], "warrior_treads": ["boot", Color(0.75, 0.78, 0.85)],
	"arcane_slippers": ["boot", Color(0.7, 0.5, 1.0)], "swiftstrike_greaves": ["boot", Color(1.0, 0.5, 0.4)],
	"mystic_steps": ["boot", Color(0.5, 0.75, 1.0)],
	# jungle
	"hunters_talon": ["claw", Color(0.95, 0.8, 0.5)], "bloodfang_talon": ["claw", Color(1.0, 0.4, 0.35)],
	"ironbark_talon": ["paw", Color(0.75, 0.6, 0.4)], "moonfire_talon": ["claw", Color(0.65, 0.6, 1.0)],
}
const CAT_BG := {"attack": Color(0.55, 0.18, 0.15), "magic": Color(0.35, 0.2, 0.6), "defense": Color(0.18, 0.42, 0.28), "boots": Color(0.45, 0.36, 0.18), "jungle": Color(0.2, 0.4, 0.15)}
const SPELL := {"flash": ["bolt", Color(1.0, 0.95, 0.45), Color(0.6, 0.5, 0.1)],
	"heal": ["cross", Color(0.6, 1.0, 0.6), Color(0.15, 0.45, 0.2)],
	"smite": ["burst", Color(1.0, 0.65, 0.25), Color(0.55, 0.25, 0.08)],
	"teleport": ["swirl", Color(0.75, 0.6, 1.0), Color(0.28, 0.16, 0.5)],
	"barrier": ["shield", Color(1.0, 0.88, 0.5), Color(0.5, 0.38, 0.12)],
	"purify": ["drop", Color(0.75, 0.95, 1.0), Color(0.15, 0.35, 0.5)],
	"sprint": ["feather", Color(0.6, 1.0, 0.85), Color(0.12, 0.42, 0.35)],
	"scorch": ["flame", Color(1.0, 0.55, 0.25), Color(0.5, 0.15, 0.08)],
	"frostbite": ["wind", Color(0.65, 0.88, 1.0), Color(0.15, 0.25, 0.5)]}

static var _ci: CanvasItem
static var _r: Rect2
static var _sh := false
static var _rot := 0.0
static var _sc := 1.0
static var _off := Vector2.ZERO
static var _bgc := Color.BLACK
static var _sb: Dictionary = {}

## Draw an icon into `r`. `bg` overrides the background colour (abilities use the hero's accent).
static func draw_icon(ci: CanvasItem, key: String, r: Rect2, bg := Color(0, 0, 0, 0), dim := false) -> void:
	var glyph := "orb"
	var gc := STEEL
	var bgc := Color(0.25, 0.25, 0.3)
	var parts := key.split(":", true, 1)
	var kind := parts[0]
	var id := parts[1] if parts.size() > 1 else ""
	if kind == "ab" and ABILITY.has(id):
		glyph = ABILITY[id][0]
		gc = ABILITY[id][1]
	elif kind == "item" and ITEM.has(id):
		glyph = ITEM[id][0]
		gc = ITEM[id][1]
		bgc = CAT_BG.get(Items.LIST[id]["cat"], bgc) if Items.LIST.has(id) else bgc
	elif kind == "spell" and SPELL.has(id):
		glyph = SPELL[id][0]
		gc = SPELL[id][1]
		bgc = SPELL[id][2]
	elif kind == "glyph":
		# v1.5: any glyph by name, "glyph:book,#ffd070" (menus)
		var gp := id.split(",")
		glyph = gp[0]
		if gp.size() > 1:
			gc = Color(gp[1])
	if bg.a > 0.0:
		bgc = bg
	_ci = ci
	_r = r
	_bgc = bgc.darkened(0.25)
	_background(bgc)
	_sh = true
	_glyph(glyph, gc)
	_sh = false
	_glyph(glyph, gc)
	_pose()
	if dim:
		ci.draw_style_box(_box(Color(0.05, 0.05, 0.08, 0.68), r.size.x), r)

static func has_icon(key: String) -> bool:
	var parts := key.split(":", true, 1)
	if parts.size() < 2:
		return false
	return (parts[0] == "ab" and ABILITY.has(parts[1])) or (parts[0] == "item" and ITEM.has(parts[1])) or (parts[0] == "spell" and SPELL.has(parts[1]))

# ------------------------------------------------------------------ painter primitives
static func _box(c: Color, size: float) -> StyleBoxFlat:
	var rad := int(size * 0.16)
	var key := "%s_%d" % [c.to_html(), rad]
	if not _sb.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(rad)
		s.anti_aliasing = true
		_sb[key] = s
	return _sb[key]

static func _background(c: Color) -> void:
	var s := _r.size.x
	_ci.draw_style_box(_box(c.darkened(0.45), s), _r)
	var ctr := _r.get_center()
	# fake radial gradient: stacked translucent discs
	for k in 5:
		var f := 1.0 - k * 0.17
		_ci.draw_circle(ctr, s * 0.48 * f, Color(c.r, c.g, c.b, 0.28), true, -1.0, true)
	_ci.draw_circle(ctr, s * 0.2, Color(c.lightened(0.4).r, c.lightened(0.4).g, c.lightened(0.4).b, 0.25), true, -1.0, true)
	# glossy top
	var top := Rect2(_r.position + Vector2(s * 0.06, s * 0.04), Vector2(s * 0.88, s * 0.34))
	_ci.draw_style_box(_box(Color(1, 1, 1, 0.07), s * 0.8), top)

static func _pose(rot_deg := 0.0, sc := 1.0, off := Vector2.ZERO) -> void:
	_rot = deg_to_rad(rot_deg)
	_sc = sc
	_off = off

static func _tf(x: float, y: float) -> Vector2:
	var q := (Vector2(x, y) - Vector2(0.5, 0.5)) * _sc
	q = q.rotated(_rot) + Vector2(0.5, 0.5) + _off
	if _sh:
		q += Vector2(0.03, 0.045)
	return _r.position + q * _r.size

static func _w(w: float) -> float:
	return maxf(1.0, w * _r.size.x * _sc)

## Filled polygon from a flat [x,y,x,y,...] list in 0..1 icon space, with a top-light gradient.
static func _p(flat: Array, c: Color, outline := true) -> void:
	var pts := PackedVector2Array()
	var y0 := 1e9
	var y1 := -1e9
	for i in range(0, flat.size(), 2):
		pts.append(_tf(flat[i], flat[i + 1]))
		y0 = minf(y0, flat[i + 1])
		y1 = maxf(y1, flat[i + 1])
	if _sh:
		_ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.42))
		return
	var cols := PackedColorArray()
	for i in range(0, flat.size(), 2):
		var t := (float(flat[i + 1]) - y0) / maxf(0.001, y1 - y0)
		cols.append(c.lightened(0.38).lerp(c.darkened(0.22), t))
	_ci.draw_polygon(pts, cols)
	if outline:
		var loop := pts.duplicate()
		loop.append(pts[0])
		_ci.draw_polyline(loop, Color(c.darkened(0.7).r, c.darkened(0.7).g, c.darkened(0.7).b, 0.9), maxf(1.0, _r.size.x * 0.022), true)

static func _circle(cx: float, cy: float, rad: float, c: Color, outline := true, segs := 22) -> void:
	var flat := []
	for i in segs:
		var a := TAU * i / segs
		flat.append(cx + cos(a) * rad)
		flat.append(cy + sin(a) * rad)
	_p(flat, c, outline)

static func _line(ax: float, ay: float, bx: float, by: float, w: float, c: Color) -> void:
	var a := _tf(ax, ay)
	var b := _tf(bx, by)
	if _sh:
		_ci.draw_line(a, b, Color(0, 0, 0, 0.42), _w(w), true)
		return
	_ci.draw_line(a, b, c.darkened(0.7), _w(w) + maxf(1.5, _r.size.x * 0.03), true)
	_ci.draw_line(a, b, c, _w(w), true)

static func _poly_line(flat: Array, w: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		pts.append(_tf(flat[i], flat[i + 1]))
	if _sh:
		_ci.draw_polyline(pts, Color(0, 0, 0, 0.42), _w(w), true)
		return
	_ci.draw_polyline(pts, c.darkened(0.7), _w(w) + maxf(1.5, _r.size.x * 0.03), true)
	_ci.draw_polyline(pts, c, _w(w), true)

static func _arc(cx: float, cy: float, rad: float, a0: float, a1: float, w: float, c: Color) -> void:
	var flat := []
	var n := 18
	for i in n + 1:
		var a := a0 + (a1 - a0) * i / n
		flat.append(cx + cos(a) * rad)
		flat.append(cy + sin(a) * rad)
	_poly_line(flat, w, c)

static func _star(cx: float, cy: float, ro: float, ri: float, n: int, c: Color, start := -PI * 0.5) -> void:
	var flat := []
	for i in n * 2:
		var a := start + PI * i / n
		var rr := ro if i % 2 == 0 else ri
		flat.append(cx + cos(a) * rr)
		flat.append(cy + sin(a) * rr)
	_p(flat, c)

static func _glint(cx: float, cy: float, s: float) -> void:
	if _sh:
		return
	_star(cx, cy, s, s * 0.25, 4, Color(1, 1, 1, 0.95))

# ------------------------------------------------------------------ glyphs
static func _glyph(g: String, c: Color) -> void:
	_pose()
	match g:
		"sword":
			_pose(45)
			_p([0.5, 0.06, 0.565, 0.17, 0.565, 0.64, 0.435, 0.64, 0.435, 0.17], c)
			_line(0.5, 0.16, 0.5, 0.6, 0.018, c.darkened(0.3))
			_p([0.3, 0.64, 0.7, 0.64, 0.7, 0.71, 0.3, 0.71], GOLD)
			_p([0.465, 0.71, 0.535, 0.71, 0.535, 0.86, 0.465, 0.86], LEATHER)
			_circle(0.5, 0.895, 0.045, GOLD)
			_pose()
			_glint(0.66, 0.3, 0.08)
		"greatsword":
			_pose(45)
			_p([0.5, 0.03, 0.6, 0.15, 0.6, 0.63, 0.4, 0.63, 0.4, 0.15], c)
			_line(0.5, 0.14, 0.5, 0.58, 0.025, c.darkened(0.35))
			_p([0.22, 0.62, 0.78, 0.62, 0.74, 0.7, 0.26, 0.7], GOLD)
			_p([0.46, 0.7, 0.54, 0.7, 0.54, 0.88, 0.46, 0.88], LEATHER)
			_circle(0.5, 0.92, 0.05, GOLD)
			_pose()
			_glint(0.7, 0.27, 0.09)
		"dagger":
			_pose(35)
			_p([0.5, 0.14, 0.565, 0.27, 0.565, 0.6, 0.435, 0.6, 0.435, 0.27], c)
			_p([0.34, 0.6, 0.66, 0.6, 0.66, 0.66, 0.34, 0.66], GOLD)
			_p([0.465, 0.66, 0.535, 0.66, 0.535, 0.8, 0.465, 0.8], LEATHER)
			_circle(0.5, 0.83, 0.04, GOLD)
		"fang":
			_p([0.34, 0.16, 0.66, 0.16, 0.64, 0.38, 0.54, 0.86, 0.47, 0.6, 0.38, 0.4], c)
			_p([0.3, 0.12, 0.7, 0.12, 0.7, 0.22, 0.3, 0.22], Color(0.6, 0.3, 0.25))
		"axe":
			_line(0.3, 0.88, 0.6, 0.14, 0.06, WOOD)
			_p([0.5, 0.2, 0.74, 0.1, 0.88, 0.3, 0.84, 0.52, 0.58, 0.42], c)
			_line(0.56, 0.24, 0.66, 0.4, 0.02, c.darkened(0.3))
			_glint(0.8, 0.22, 0.07)
		"bow":
			_arc(0.66, 0.5, 0.4, PI * 0.62, PI * 1.38, 0.07, c)
			var a0 := PI * 0.62
			var a1 := PI * 1.38
			_line(0.66 + cos(a0) * 0.4, 0.5 + sin(a0) * 0.4, 0.66 + cos(a1) * 0.4, 0.5 + sin(a1) * 0.4, 0.012, IVORY)
			_line(0.18, 0.5, 0.82, 0.5, 0.03, WOOD)
			_p([0.8, 0.44, 0.94, 0.5, 0.8, 0.56], STEEL)
			_p([0.18, 0.5, 0.1, 0.42, 0.16, 0.42, 0.24, 0.5], Color(0.9, 0.3, 0.3))
			_p([0.18, 0.5, 0.24, 0.5, 0.16, 0.58, 0.1, 0.58], Color(0.9, 0.3, 0.3))
		"arrow":
			_pose(45)
			_arrow(c)
		"arrows":
			for k in [-1, 0, 1]:
				_pose(45 + k * 18, 0.82, Vector2(k * 0.08, 0.04))
				_arrow(c)
		"arrows_rain":
			for k in [-1, 0, 1]:
				_pose(200, 0.62, Vector2(k * 0.22, -0.08 + absf(k) * 0.1))
				_arrow(c)
			_pose()
			_p([0.08, 0.84, 0.92, 0.84, 0.92, 0.92, 0.08, 0.92], Color(0.5, 0.38, 0.25))
		"gun":
			_p([0.18, 0.34, 0.8, 0.34, 0.8, 0.47, 0.18, 0.47], c)
			_p([0.76, 0.3, 0.84, 0.3, 0.84, 0.36, 0.76, 0.36], c.darkened(0.2))
			_p([0.18, 0.47, 0.46, 0.47, 0.42, 0.58, 0.34, 0.86, 0.16, 0.84, 0.25, 0.56], WOOD)
			_arc(0.47, 0.56, 0.08, 0.0, PI, 0.025, c)
			_star(0.88, 0.405, 0.11, 0.04, 6, Color(1.0, 0.75, 0.3))
		"bullet":
			_pose(45)
			_p([0.42, 0.46, 0.42, 0.36, 0.5, 0.18, 0.58, 0.36, 0.58, 0.46], Color(0.85, 0.55, 0.35))
			_p([0.42, 0.46, 0.58, 0.46, 0.58, 0.8, 0.42, 0.8], c)
			_p([0.4, 0.76, 0.6, 0.76, 0.6, 0.82, 0.4, 0.82], c.darkened(0.3))
			for k in [-1, 1]:
				_line(0.5 + k * 0.14, 0.62, 0.5 + k * 0.14, 0.92, 0.02, Color(1, 1, 1, 0.8))
		"shield":
			_p([0.2, 0.14, 0.8, 0.14, 0.79, 0.5, 0.67, 0.72, 0.5, 0.89, 0.33, 0.72, 0.21, 0.5], c)
			_p([0.3, 0.22, 0.7, 0.22, 0.69, 0.48, 0.6, 0.65, 0.5, 0.77, 0.4, 0.65, 0.31, 0.48], c.darkened(0.25), false)
			_star(0.5, 0.46, 0.13, 0.055, 4, GOLD)
		"tower_shield":
			_p([0.24, 0.1, 0.76, 0.1, 0.78, 0.76, 0.5, 0.92, 0.22, 0.76], c)
			_line(0.24, 0.32, 0.76, 0.32, 0.03, c.darkened(0.35))
			_line(0.24, 0.62, 0.76, 0.62, 0.03, c.darkened(0.35))
			_circle(0.5, 0.47, 0.09, GOLD)
		"boot":
			_p([0.32, 0.12, 0.58, 0.12, 0.58, 0.56, 0.82, 0.64, 0.86, 0.8, 0.3, 0.8], c)
			_p([0.28, 0.8, 0.88, 0.8, 0.88, 0.88, 0.28, 0.88], c.darkened(0.5))
			_p([0.3, 0.12, 0.6, 0.12, 0.6, 0.22, 0.3, 0.22], GOLD)
			_p([0.3, 0.3, 0.16, 0.22, 0.12, 0.3, 0.3, 0.4], Color(1, 1, 1, 0.9))
			_p([0.3, 0.42, 0.14, 0.38, 0.12, 0.46, 0.3, 0.5], Color(1, 1, 1, 0.9))
		"gem":
			_p([0.3, 0.2, 0.7, 0.2, 0.86, 0.38, 0.5, 0.9, 0.14, 0.38], c)
			_p([0.3, 0.2, 0.7, 0.2, 0.58, 0.38, 0.42, 0.38], c.lightened(0.35), false)
			_line(0.14, 0.38, 0.86, 0.38, 0.012, c.darkened(0.4))
			_line(0.42, 0.38, 0.5, 0.88, 0.012, c.darkened(0.4))
			_line(0.58, 0.38, 0.5, 0.88, 0.012, c.darkened(0.4))
			_glint(0.36, 0.28, 0.09)
		"orb":
			_arc(0.5, 0.5, 0.38, 0.2, 2.2, 0.035, c.lightened(0.2))
			_arc(0.5, 0.5, 0.38, 3.34, 5.34, 0.035, c.lightened(0.2))
			_circle(0.5, 0.5, 0.26, c)
			_circle(0.43, 0.42, 0.08, Color(1, 1, 1, 0.75), false)
			_glint(0.76, 0.22, 0.07)
		"staff":
			_line(0.26, 0.92, 0.6, 0.32, 0.055, WOOD)
			_arc(0.66, 0.26, 0.16, -0.6, 3.6, 0.03, GOLD)
			_p([0.66, 0.08, 0.76, 0.24, 0.66, 0.4, 0.56, 0.24], c)
			_glint(0.66, 0.24, 0.1)
		"flame":
			_p([0.5, 0.05, 0.62, 0.26, 0.74, 0.3, 0.8, 0.52, 0.74, 0.76, 0.6, 0.88, 0.4, 0.88, 0.26, 0.76, 0.2, 0.54, 0.3, 0.34, 0.38, 0.42, 0.42, 0.24], c)
			_p([0.5, 0.4, 0.61, 0.58, 0.6, 0.75, 0.5, 0.84, 0.4, 0.75, 0.39, 0.58], c.lightened(0.6), false)
		"star":
			_star(0.5, 0.53, 0.4, 0.17, 5, c)
			_glint(0.8, 0.2, 0.08)
			_glint(0.2, 0.25, 0.06)
		"comet":
			_p([0.56, 0.22, 0.78, 0.44, 0.14, 0.86], Color(c.r, c.g, c.b, 0.85))
			_circle(0.67, 0.33, 0.15, c)
			_circle(0.63, 0.29, 0.05, Color(1, 1, 1, 0.8), false)
		"burst":
			_star(0.5, 0.5, 0.44, 0.2, 8, c, -PI * 0.5 + PI / 8.0)
			_circle(0.5, 0.5, 0.16, c.lightened(0.5))
		"skull":
			_circle(0.5, 0.42, 0.28, c)
			_p([0.36, 0.56, 0.64, 0.56, 0.62, 0.8, 0.38, 0.8], c)
			_circle(0.4, 0.45, 0.075, Color(0.1, 0.05, 0.05), false)
			_circle(0.6, 0.45, 0.075, Color(0.1, 0.05, 0.05), false)
			_p([0.5, 0.53, 0.54, 0.62, 0.46, 0.62], Color(0.1, 0.05, 0.05), false)
			for k in 3:
				_line(0.44 + k * 0.06, 0.68, 0.44 + k * 0.06, 0.79, 0.012, Color(0.2, 0.15, 0.1))
		"claw":
			for k in 3:
				var dx := k * 0.18 - 0.18
				_p([0.42 + dx, 0.1, 0.5 + dx, 0.12, 0.44 + dx, 0.5, 0.3 + dx, 0.9, 0.36 + dx, 0.5], c)
		"drop":
			var flat := [0.5, 0.08]
			for i in 15:
				var a := -0.45 + (PI + 0.9) * i / 14.0
				flat.append(0.5 + cos(a) * 0.26)
				flat.append(0.62 + sin(a) * 0.26)
			_p(flat, c)
			_circle(0.42, 0.6, 0.06, Color(1, 1, 1, 0.6), false)
		"quake":
			_p([0.06, 0.62, 0.94, 0.62, 0.94, 0.92, 0.06, 0.92], c)
			_poly_line([0.5, 0.62, 0.44, 0.72, 0.52, 0.8, 0.46, 0.92], 0.03, Color(0.15, 0.1, 0.05))
			_poly_line([0.28, 0.62, 0.22, 0.76, 0.26, 0.86], 0.025, Color(0.15, 0.1, 0.05))
			_poly_line([0.72, 0.62, 0.78, 0.74, 0.74, 0.86], 0.025, Color(0.15, 0.1, 0.05))
			_p([0.3, 0.3, 0.4, 0.26, 0.42, 0.38, 0.32, 0.4], c.lightened(0.1))
			_p([0.58, 0.18, 0.68, 0.2, 0.66, 0.3, 0.56, 0.28], c.lightened(0.1))
			_p([0.72, 0.4, 0.8, 0.42, 0.76, 0.5], c.lightened(0.1))
			_arc(0.5, 0.62, 0.3, PI * 1.15, PI * 1.85, 0.02, Color(1, 0.95, 0.8))
		"mountain":
			_p([0.04, 0.86, 0.38, 0.22, 0.52, 0.44, 0.64, 0.3, 0.96, 0.86], c)
			_p([0.38, 0.22, 0.46, 0.36, 0.38, 0.33, 0.3, 0.37], Color(1, 1, 1), false)
			_p([0.64, 0.3, 0.71, 0.42, 0.64, 0.39, 0.58, 0.41], Color(1, 1, 1), false)
		"bolt":
			_p([0.58, 0.05, 0.25, 0.54, 0.46, 0.54, 0.38, 0.95, 0.77, 0.4, 0.55, 0.4, 0.67, 0.05], c)
		"cross":
			_p([0.4, 0.14, 0.6, 0.14, 0.6, 0.4, 0.86, 0.4, 0.86, 0.6, 0.6, 0.6, 0.6, 0.86, 0.4, 0.86, 0.4, 0.6, 0.14, 0.6, 0.14, 0.4, 0.4, 0.4], c)
			_glint(0.74, 0.24, 0.08)
		"crosshair":
			_arc(0.5, 0.5, 0.3, 0.0, TAU, 0.05, c)
			for d in [[0.5, 0.06, 0.5, 0.26], [0.5, 0.74, 0.5, 0.94], [0.06, 0.5, 0.26, 0.5], [0.74, 0.5, 0.94, 0.5]]:
				_line(d[0], d[1], d[2], d[3], 0.045, c)
			_circle(0.5, 0.5, 0.06, c.lightened(0.3))
		"eye":
			var flat2 := []
			for i in 11:
				flat2.append(0.1 + 0.8 * i / 10.0)
				flat2.append(0.5 - 0.26 * sin(PI * i / 10.0))
			for i in range(9, 0, -1):
				flat2.append(0.1 + 0.8 * i / 10.0)
				flat2.append(0.5 + 0.26 * sin(PI * i / 10.0))
			_p(flat2, IVORY)
			_circle(0.5, 0.5, 0.17, c, false)
			_circle(0.5, 0.5, 0.075, Color(0.05, 0.05, 0.05), false)
			_circle(0.46, 0.45, 0.035, Color(1, 1, 1, 0.9), false)
		"heart":
			var flat3 := []
			for i in 28:
				var t := TAU * i / 28.0
				var x := 16.0 * pow(sin(t), 3)
				var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				flat3.append(0.5 + x * 0.022)
				flat3.append(0.47 - y * 0.022)
			_p(flat3, c)
			_circle(0.36, 0.36, 0.06, Color(1, 1, 1, 0.6), false)
		"moon":
			_circle(0.5, 0.5, 0.34, c)
			if not _sh:
				_circle(0.64, 0.4, 0.29, _bgc, false)
			_glint(0.74, 0.7, 0.07)
		"book":
			_p([0.2, 0.16, 0.74, 0.12, 0.8, 0.82, 0.26, 0.88], c)
			_p([0.74, 0.12, 0.8, 0.16, 0.85, 0.84, 0.8, 0.82], IVORY)
			_line(0.26, 0.17, 0.31, 0.86, 0.03, c.darkened(0.4))
			_arc(0.53, 0.5, 0.14, 0.0, TAU, 0.025, GOLD)
			_star(0.53, 0.5, 0.09, 0.035, 4, GOLD)
		"lantern":
			_arc(0.5, 0.18, 0.08, PI, TAU, 0.03, GOLD)
			_p([0.36, 0.2, 0.64, 0.2, 0.7, 0.3, 0.3, 0.3], Color(0.35, 0.3, 0.3))
			_p([0.32, 0.3, 0.68, 0.3, 0.68, 0.72, 0.32, 0.72], c)
			_p([0.5, 0.38, 0.57, 0.52, 0.54, 0.64, 0.46, 0.64, 0.43, 0.52], c.lightened(0.7), false)
			_line(0.32, 0.3, 0.32, 0.72, 0.025, Color(0.35, 0.3, 0.3))
			_line(0.68, 0.3, 0.68, 0.72, 0.025, Color(0.35, 0.3, 0.3))
			_p([0.28, 0.72, 0.72, 0.72, 0.66, 0.82, 0.34, 0.82], Color(0.35, 0.3, 0.3))
		"thorn":
			var flat4 := []
			for i in 13:
				var t := i / 12.0
				flat4.append(0.12 + 0.76 * t)
				flat4.append(0.86 - 0.72 * t + sin(t * TAU * 1.2) * 0.08)
			_poly_line(flat4, 0.06, c)
			for i in [2, 5, 8, 11]:
				var tx: float = flat4[i * 2]
				var ty: float = flat4[i * 2 + 1]
				var s := 1.0 if i % 2 == 0 else -1.0
				_p([tx - 0.035, ty, tx + 0.035, ty, tx + s * 0.06, ty - 0.11], c.lightened(0.15))
		"roots":
			_p([0.06, 0.82, 0.94, 0.82, 0.94, 0.92, 0.06, 0.92], Color(0.35, 0.28, 0.2))
			for k in [[0.24, 0.36], [0.5, 0.14], [0.76, 0.34]]:
				_p([k[0] - 0.08, 0.84, k[0] + 0.03, k[1], k[0] + 0.08, 0.84], c)
				_p([k[0] - 0.02, 0.6, k[0] - 0.12, 0.5, k[0] - 0.04, 0.66], c.lightened(0.1))
		"leaf":
			_p([0.5, 0.06, 0.72, 0.28, 0.77, 0.55, 0.62, 0.8, 0.5, 0.9, 0.38, 0.8, 0.23, 0.55, 0.28, 0.28], c)
			_line(0.5, 0.12, 0.5, 0.94, 0.025, c.darkened(0.4))
			for k in 3:
				var y := 0.32 + k * 0.16
				_line(0.5, y + 0.06, 0.34, y - 0.04, 0.015, c.darkened(0.3))
				_line(0.5, y + 0.06, 0.66, y - 0.04, 0.015, c.darkened(0.3))
		"paw":
			_circle(0.5, 0.65, 0.2, c)
			for t in [[0.25, 0.42], [0.39, 0.25], [0.61, 0.25], [0.75, 0.42]]:
				_circle(t[0], t[1], 0.09, c)
		"feather":
			_pose(35)
			_p([0.5, 0.05, 0.65, 0.24, 0.67, 0.56, 0.55, 0.82, 0.5, 0.84, 0.44, 0.8, 0.35, 0.56, 0.37, 0.26], c)
			_line(0.5, 0.12, 0.5, 0.95, 0.025, c.darkened(0.45))
			for k in 4:
				var y := 0.3 + k * 0.12
				_line(0.5, y + 0.06, 0.62, y - 0.02, 0.012, c.darkened(0.25))
				_line(0.5, y + 0.06, 0.39, y - 0.02, 0.012, c.darkened(0.25))
		"swirl":
			var flat5 := []
			for i in 44:
				var a := i * 0.33
				var rr := 0.03 + i * 0.0085
				flat5.append(0.5 + cos(a) * rr)
				flat5.append(0.5 + sin(a) * rr)
			_poly_line(flat5, 0.06, c)
			_glint(0.78, 0.22, 0.08)
		"wind":
			_arc(0.62, 0.32, 0.12, PI * 0.5, PI * 2.2, 0.045, c)
			_line(0.08, 0.44, 0.62, 0.44, 0.045, c)
			_arc(0.7, 0.62, 0.1, -PI * 0.5, -PI * 2.2, 0.045, c)
			_line(0.16, 0.52, 0.7, 0.52, 0.045, c)
			_line(0.22, 0.72, 0.56, 0.72, 0.04, c)
		"roar":
			_star(0.28, 0.5, 0.18, 0.08, 6, c.lightened(0.2))
			for k in 3:
				_arc(0.28, 0.5, 0.26 + k * 0.13, -0.75, 0.75, 0.05 - k * 0.01, c)
		"potion":
			_p([0.43, 0.14, 0.57, 0.14, 0.57, 0.38, 0.43, 0.38], Color(0.85, 0.9, 0.95))
			_circle(0.5, 0.62, 0.26, c)
			_p([0.4, 0.08, 0.6, 0.08, 0.6, 0.16, 0.4, 0.16], WOOD)
			_circle(0.41, 0.55, 0.06, Color(1, 1, 1, 0.65), false)
		"cloak":
			_p([0.5, 0.08, 0.66, 0.18, 0.7, 0.36, 0.86, 0.88, 0.62, 0.8, 0.5, 0.9, 0.38, 0.8, 0.14, 0.88, 0.3, 0.36, 0.34, 0.18], c)
			_circle(0.5, 0.32, 0.1, Color(0.05, 0.05, 0.08), false)
			if not _sh:
				_circle(0.46, 0.32, 0.018, Color(1, 0.9, 0.5), false, 8)
				_circle(0.54, 0.32, 0.018, Color(1, 0.9, 0.5), false, 8)
		"chest":
			_p([0.24, 0.16, 0.4, 0.12, 0.5, 0.2, 0.6, 0.12, 0.76, 0.16, 0.84, 0.4, 0.72, 0.48, 0.72, 0.86, 0.28, 0.86, 0.28, 0.48, 0.16, 0.4], c)
			_line(0.5, 0.24, 0.5, 0.82, 0.02, c.darkened(0.4))
			for k in 3:
				_circle(0.38, 0.4 + k * 0.15, 0.025, GOLD, false, 8)
				_circle(0.62, 0.4 + k * 0.15, 0.025, GOLD, false, 8)
		_:
			_circle(0.5, 0.5, 0.3, c)

static func _arrow(c: Color) -> void:
	_line(0.5, 0.86, 0.5, 0.22, 0.035, WOOD)
	_p([0.5, 0.05, 0.6, 0.25, 0.4, 0.25], c)
	_p([0.5, 0.72, 0.6, 0.84, 0.6, 0.95, 0.5, 0.84], Color(0.9, 0.3, 0.3))
	_p([0.5, 0.72, 0.5, 0.84, 0.4, 0.95, 0.4, 0.84], Color(0.9, 0.3, 0.3))
