extends Node
## Test Mode (v0.7): your Protector alone in mid lane against enemy dummies that cannot move -
## one Protector of each role plus a minion wave. A panel on the right sets your level, turns
## off cooldowns, lets the dummies hit back, swaps them, and shows a damage meter.
## Towers sleep, no minion waves spawn and nobody else plays.

var game
var fight_back: bool = false     # dummies attack whatever is in their range
var no_cd: bool = false          # no cooldowns + infinite mana for you
var auto_heal: bool = true       # dummies heal to full 4 s after they were last hit
var dummy_set: int = 0           # which Protector of each role the dummies use
var phase_min: float = -1.0      # pins the role curves to this minute (-1 = real game time)
var phase_btn: Button
var dummies: Array = []
var minions: Array = []
var minion_respawn_t: float = -1.0

const CENTER := Vector3(-24, 0, 24)          # blue mid lane, between the outer and inner tower
var dir_fwd: Vector3 = Vector3(1, 0, -1).normalized()   # toward the red base
var dir_side: Vector3 = Vector3(1, 0, 1).normalized()

# damage meter
var dmg_log: Array = []        # [time, amount] of your damage
var total: float = 0.0
var burst: float = 0.0
var last_player_hit: float = -100.0
var last_amount: float = 0.0
var last_hit_on: Dictionary = {}

var layer: CanvasLayer
var panel: PanelContainer
var level_label: Label
var meter: Label
var meter_t: float = 0.0
var guide = null               # v1.1: Hero Guide node while a guide is playing
var guide_saved_fb: bool = false
var skin_btn: Button
var body: VBoxContainer   # v1.5: everything under the title (folds away)

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var p: Hero = game.player
	p.teleport(game.nav.nearest_free(CENTER - dir_fwd * 11.0))
	p.face(dir_fwd)
	game.camera_rig.snap_to(p.flat_pos())
	p.gold += 20000.0
	set_level(6)
	_spawn_dummies()
	_spawn_minions()
	if Global.effects_lab:
		# v1.2 admin Effects Lab: max level, no cooldowns, so every effect can be fired right away
		set_level(Hero.MAX_LEVEL)
		no_cd = true
	game.hud.show_help = false
	_build_panel()
	if Global.guide != "":
		start_guide()

# ------------------------------------------------------------------ dummies
func _spawn_dummies() -> void:
	var offs := [-9.0, -3.0, 3.0, 9.0]
	var i := 0
	for role in Global.ROLES:
		var ids: Array = Protectors.for_role(role)
		var pid: String = ids[dummy_set % ids.size()]
		var h := Hero.new()
		h.init_hero(game, 1, pid, "mid", "", role)
		h.dummy = true
		h.home = game.nav.nearest_free(CENTER + dir_side * float(offs[i]) + dir_fwd * 1.5)
		h.position = h.home
		h.face(-dir_fwd)
		game.add_unit(h)
		game.heroes.append(h)
		dummies.append(h)
		i += 1
	_sync_levels(true)

func _remove_dummies() -> void:
	for h in dummies:
		if is_instance_valid(h):
			game.units.erase(h)
			game.heroes.erase(h)
			h.queue_free()
	dummies.clear()
	var p: Hero = game.player
	if p.target != null and not is_instance_valid(p.target):
		p.target = null

func _spawn_minions() -> void:
	var types := ["melee", "melee", "melee", "caster", "caster", "cannon"]
	for k in types.size():
		var m := Minion.new()
		m.init_minion(game, 1, types[k], "mid", 0.0)
		m.frozen = true
		var row: int = k / 3
		var col: int = k % 3
		m.position = game.nav.nearest_free(CENTER + dir_fwd * (8.0 + row * 2.2) + dir_side * ((col - 1) * 2.2))
		m.face(-dir_fwd)
		game.add_unit(m)
		minions.append(m)

## Dummies use your level (so the numbers are realistic).
func _sync_levels(force := false) -> void:
	var lv: int = game.player.level
	for h in dummies:
		if not is_instance_valid(h):
			continue
		if h.level != lv or force:
			h.level = lv
			h.xp = 0.0
			h.ability_ranks = [0, 0, 0, 0]
			h.skill_points = lv
			h.auto_level()
			h.recalc(true)
			h.hp = h.max_hp
			h.mana = h.max_mana

func set_level(n: int) -> void:
	var p: Hero = game.player
	p.level = clampi(n, 1, Hero.MAX_LEVEL)
	p.xp = 0.0
	p.ability_ranks = [0, 0, 0, 0]
	p.skill_points = p.level
	p.auto_level()
	p.recalc(true)
	p.hp = p.max_hp
	p.mana = p.max_mana
	if level_label:
		level_label.text = "Level %d" % p.level
	_sync_levels()

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	var p: Hero = game.player
	if no_cd and not p.dead:
		for i in 4:
			p.ability_cd[i] = 0.0
		for i in 2:
			p.spell_cd[i] = 0.0
		p.mana = p.max_mana
	if auto_heal:
		for u in dummies + minions:
			if is_instance_valid(u) and not u.dead and u.hp < u.max_hp and game.time - float(last_hit_on.get(u, -100.0)) > 4.0:
				u.hp = u.max_hp
				u.shields.clear()
				game.fx.ring(u.flat_pos(), 1.4, Color(0.4, 1.0, 0.5), 0.4)
	# minion pack comes back 4 s after the last one dies
	var alive := 0
	for m in minions:
		if is_instance_valid(m) and not m.dead:
			alive += 1
	if alive == 0:
		if minion_respawn_t < 0.0:
			minion_respawn_t = 4.0
		minion_respawn_t -= delta
		if minion_respawn_t <= 0.0:
			minion_respawn_t = -1.0
			minions.clear()
			_spawn_minions()
	meter_t -= delta
	if meter_t <= 0.0:
		meter_t = 0.2
		_update_meter()

func on_damage(target, source, amount: float) -> void:
	last_hit_on[target] = game.time
	if source == null or source != game.player or target.team == game.player.team:
		return
	dmg_log.append([game.time, amount])
	total += amount
	if game.time - last_player_hit > 3.0:
		burst = 0.0
	burst += amount
	last_player_hit = game.time
	last_amount = amount

func _update_meter() -> void:
	if meter == null:
		return
	while not dmg_log.is_empty() and game.time - float(dmg_log[0][0]) > 5.0:
		dmg_log.pop_front()
	var recent := 0.0
	for e in dmg_log:
		recent += float(e[1])
	var p: Hero = game.player
	meter.text = "DPS (5 s)  %d     Combo  %d\nLast hit  %d     Total  %d\nAD %d   AP %d   Atk spd %.2f\nArmor %d   MR %d   CDR %d%%" % [
		int(recent / 5.0), int(burst), int(last_amount), int(total),
		int(p.get_ad()), int(p.get_ap()), p.get_as(), int(p.get_armor()), int(p.get_mr()), int(p.get_cdr() * 100.0)]

# ------------------------------------------------------------------ panel
func _build_panel() -> void:
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	# v1.5: a compact two-column panel that sits under the enemy list and always ends above the
	# Quick Buy box (it used to run down over it). The arrow folds it away.
	panel = PanelContainer.new()
	panel.theme = UITheme.get_theme()
	var sb: StyleBoxFlat = UITheme.panel_style(10)
	sb.bg_color.a = 0.88
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(310, 0)
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "EFFECTS LAB" if Global.effects_lab else "TEST MODE"
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	v.add_child(body)
	var fold := _small_btn("Hide", func(): pass)
	fold.custom_minimum_size = Vector2(64, 26)
	fold.pressed.connect(func():
		body.visible = not body.visible
		fold.text = "Hide" if body.visible else "Show"
		_place_panel())
	head.add_child(fold)
	# level row
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 4)
	body.add_child(lr)
	lr.add_child(_small_btn("-", func(): set_level(game.player.level - 1)))
	level_label = Label.new()
	level_label.text = "Level %d" % game.player.level
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lr.add_child(level_label)
	lr.add_child(_small_btn("+", func(): set_level(game.player.level + 1)))
	lr.add_child(_small_btn("Max", func(): set_level(Hero.MAX_LEVEL)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	body.add_child(grid)
	grid.add_child(_btn("Hero Guide", start_guide))
	# v1.2: switch skins on the spot (owned skins only; the admin copy owns them all)
	skin_btn = _btn(_skin_text(), func():
		_cycle_skin()
		skin_btn.text = _skin_text())
	skin_btn.clip_text = true
	grid.add_child(skin_btn)
	phase_btn = _btn("Phase: Live", _cycle_phase)
	phase_btn.tooltip_text = "Which part of the game your role's power curve uses: the live clock, or early / mid / late game."
	grid.add_child(phase_btn)
	var checks := GridContainer.new()
	checks.columns = 2
	checks.add_theme_constant_override("h_separation", 5)
	checks.add_theme_constant_override("v_separation", 5)
	body.add_child(checks)
	var c1 := _check("No cooldowns", no_cd, func(on): no_cd = on)
	c1.tooltip_text = "No cooldowns and infinite mana"
	checks.add_child(c1)
	checks.add_child(_check("Dummies hit back", fight_back, func(on): fight_back = on))
	var c3 := _check("Dummies heal", auto_heal, func(on): auto_heal = on)
	c3.tooltip_text = "Dummies heal back to full 4 s after you stop hitting them"
	checks.add_child(c3)
	grid.add_child(_btn("Refill HP & mana", func():
		var p: Hero = game.player
		if p.dead:
			p.respawn()
			p.teleport(game.nav.nearest_free(CENTER - dir_fwd * 11.0))
			game.camera_rig.snap_to(p.flat_pos())
		p.hp = p.max_hp
		p.mana = p.max_mana))
	grid.add_child(_btn("Reset cooldowns", func():
		for i in 4:
			game.player.ability_cd[i] = 0.0
		for i in 2:
			game.player.spell_cd[i] = 0.0))
	var gold_b := _btn("+10000 gold", func(): game.player.gold += 10000.0)
	gold_b.tooltip_text = "Then press P to open the shop."
	grid.add_child(gold_b)
	grid.add_child(_btn("Swap dummies", func():
		dummy_set += 1
		_remove_dummies()
		_spawn_dummies()))
	grid.add_child(_btn("Reset dummies", func():
		_remove_dummies()
		_spawn_dummies()
		for m in minions:
			if is_instance_valid(m) and not m.dead:
				m.hp = m.max_hp
		dmg_log.clear()
		total = 0.0
		burst = 0.0
		last_amount = 0.0))
	meter = Label.new()
	meter.add_theme_font_size_override("font_size", 14)
	meter.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	var mp := PanelContainer.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0, 0, 0, 0.35)
	msb.set_corner_radius_all(6)
	msb.set_content_margin_all(6)
	mp.add_theme_stylebox_override("panel", msb)
	mp.add_child(meter)
	body.add_child(mp)
	_update_meter()
	_place_panel()

## Top-right, under the enemy list; moved up if needed so it never reaches the Quick Buy box.
func _place_panel() -> void:
	if panel == null:
		return
	panel.reset_size()
	var vs: Vector2 = game.hud.overlay.size
	var h: float = panel.get_combined_minimum_size().y
	var y := minf(206.0, vs.y - 190.0 - h)
	panel.position = Vector2(vs.x - panel.get_combined_minimum_size().x - 10.0, maxf(8.0, y))

## Cycles the role-curve phase: live -> early (2:00) -> mid (5:00) -> late (9:00).
func _cycle_phase() -> void:
	var opts := [-1.0, 2.0, 5.0, 9.0]
	var names := ["Phase: Live", "Phase: Early", "Phase: Mid", "Phase: Late"]
	var i: int = (opts.find(phase_min) + 1) % opts.size()
	phase_min = opts[i]
	phase_btn.text = names[i]
	for h in game.heroes:
		h.curve_t = 0.0

func _btn(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 30)
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Global.sound("click", null, -6.0, 0.0)
		fn.call())
	return b

func _small_btn(text: String, fn: Callable) -> Button:
	var b := _btn(text, fn)
	b.custom_minimum_size = Vector2(44, 28)
	return b

func _check(text: String, on: bool, fn: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.custom_minimum_size = Vector2(150, 0)
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 14)
	c.toggled.connect(fn)
	return c

func is_over(mp: Vector2) -> bool:
	if guide != null and guide.is_over(mp):
		return true
	return panel != null and panel.visible and panel.get_global_rect().has_point(mp)

## v1.1: play the Hero Guide for your Protector (guide.gd). Test Mode tools hide meanwhile.
func start_guide() -> void:
	if guide != null:
		return
	set_level(9)
	guide_saved_fb = fight_back
	fight_back = false   # the guide needs dummies that stand still and take hits
	panel.visible = false
	guide = load("res://scripts/guide.gd").new()
	guide.game = game
	guide.practice = self
	add_child(guide)

func end_guide() -> void:
	if guide != null:
		guide.queue_free()
		guide = null
	panel.visible = true
	fight_back = guide_saved_fb


# ------------------------------------------------------------------ skins (v1.2)
func _skin_text() -> String:
	var p: Hero = game.player
	return "Skin: %s" % (str(p.skin["name"]) if not p.skin.is_empty() else "Default")

## Default <-> the hero's skin (if owned). Also equips it, so it stays on for real matches.
func _cycle_skin() -> void:
	var p: Hero = game.player
	var sk: Dictionary = Skins.for_hero(p.pid)
	if sk.is_empty():
		return
	if not Global.owns_skin(sk["id"]):
		game.hud.announce("Buy %s in the Skin Shop first (%d coins)" % [sk["name"], sk["price"]], Color(1, 0.8, 0.4), 2.5)
		return
	var nid: String = "" if p.skin_id_now() == sk["id"] else str(sk["id"])
	p.set_skin(nid)
	Global.equip_skin(p.pid, nid)
	game.fx.energy_pillar(p.flat_pos(), 1.2, 7.0, p.fx_col(), 0.6)
	game.fx.rune(p.flat_pos(), 2.5, p.fx_col(), 0.8)
