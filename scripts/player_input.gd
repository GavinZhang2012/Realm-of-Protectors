extends Node
## Mouse & keyboard controls for the player's Protector.
## v0.6 (LoL-style): the enemy under the cursor is outlined in red.
## Right-click: attack the outlined enemy, otherwise move (hold to keep moving).
## Left-click: attack the outlined enemy, otherwise attack-move toward the cursor
## (you walk there and hit the first enemy that comes into range).
## 1 2 3 4: hold to aim (an indicator shows the shape and range), release to cast at the cursor.
##   Left-click while aiming casts at once, right-click cancels. Self-casts (buffs) fire on press.
##   Target skills must be aimed ON an enemy (no auto-lock).  Ctrl+1/2/3/4 or the "+" buttons: level up.
## D / F: summoner spells.  A + left-click: attack-move.  S: stop.  B: recall.
## P: shop.  5 (or click the "Next item" card): buy the recommended item.  Tab: scoreboard.  Y: camera lock.  Space: centre camera.  Esc: pause.

var game
var attack_move_armed: bool = false
var right_held: bool = false
var hold_t: float = 0.0
var hovered = null         # enemy under the cursor (outlined by the HUD)
var aiming: int = -1       # ability slot being aimed (key held), -1 = none

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _mouse_ground() -> Vector3:
	return game.camera_rig.ground_at(get_viewport().get_mouse_position())

## Spells aim at the cursor; Teleport can also be aimed on the minimap.
func _spell_aim() -> Vector3:
	var mm = game.hud.minimap_world(get_viewport().get_mouse_position())
	if mm != null:
		return mm
	return _mouse_ground()

func _process(delta: float) -> void:
	if game.game_over or Global.autotest:
		return
	_update_hover()
	# holding right mouse keeps updating the move order (like LoL)
	if right_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold_t -= delta / maxf(0.01, Engine.time_scale)
		if hold_t <= 0.0:
			hold_t = 0.15
			var mp := get_viewport().get_mouse_position()
			if not game.hud.is_over_ui(mp):
				if hovered != null:
					if game.player.target != hovered:
						game.player.cmd_attack(hovered)
				else:
					game.player.cmd_move(_mouse_ground())
	else:
		right_held = false
	game.camera_rig.hold_center = Input.is_key_pressed(KEY_SPACE)
	# minimap peek: follow the mouse while the left button is held on the minimap
	if game.camera_rig.peek != null:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var mm = game.hud.minimap_world(get_viewport().get_mouse_position())
			if mm != null:
				game.camera_rig.peek = mm
		else:
			game.camera_rig.peek = null

## The enemy under the cursor (generous pick radius); shown with a red outline.
func _update_hover() -> void:
	var mp := get_viewport().get_mouse_position()
	hovered = null
	if game.player.dead or game.hud.is_over_ui(mp):
		game.hud.hovered = null
		return
	var u = game.unit_at_screen(mp, game.player.team, 10.0)
	if u != null and not u.invulnerable:
		hovered = u
	game.hud.hovered = hovered

## Left-click = attack the outlined enemy. Nothing outlined: an enemy already in your attack
## range close to the cursor, else attack-move toward the cursor.
func _left_attack(mp: Vector2) -> void:
	var p: Hero = game.player
	var any = game.unit_at_screen(mp, -99, 6.0)
	if any != null and any.team == p.team:
		game.hud.selected = any
		return
	var g := _mouse_ground()
	var u = game.unit_at_screen(mp, p.team, 10.0)
	if u != null and u.invulnerable:
		u = null
	if u == null:
		# only things you can already hit, nearest the cursor (no surprise long chases)
		var best = null
		var bd := 6.0
		for e in game.units:
			if e.dead or e.team == p.team or e.untargetable or e.invulnerable or not e.visible:
				continue
			if p.edge_dist(e) > p.get_range() + 0.5:
				continue
			var d: float = e.flat_pos().distance_to(g) - (2.0 if e.kind == "hero" else 0.0)
			if d < bd:
				bd = d
				best = e
		u = best
	if u != null:
		p.cmd_attack(u)
		game.hud.selected = u
		game.fx.click_marker(u.flat_pos(), true)
	else:
		p.cmd_attack_move(g)
		game.fx.click_marker(g, true)

func _unhandled_input(event: InputEvent) -> void:
	if game.game_over or Global.autotest:
		return
	var p: Hero = game.player
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		game.camera_rig.peek = null
		return
	# releasing an ability key casts it where the cursor is
	if event is InputEventKey and not event.pressed and aiming != -1:
		if _slot_of(event.keycode) == aiming:
			var s := aiming
			aiming = -1
			_cast(s)
		return
	if event is InputEventMouseButton and event.pressed and aiming != -1:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var s2 := aiming
			aiming = -1
			_cast(s2)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			aiming = -1
			return
	if event is InputEventMouseButton and event.pressed:
		var mp: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			game.camera_rig.zoom = clampf(game.camera_rig.zoom - 0.08, 0.6, 1.45)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			game.camera_rig.zoom = clampf(game.camera_rig.zoom + 0.08, 0.6, 1.45)
			return
		# minimap
		var mm = game.hud.minimap_world(mp)
		if mm != null:
			if event.button_index == MOUSE_BUTTON_LEFT:
				game.camera_rig.peek = mm
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				p.cmd_move(mm)
				game.fx.click_marker(mm, false)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var ls: int = game.hud.levelup_slot_at(mp)
			if ls != -1:
				if p.level_ability(ls):
					game.hud.flash_slot(ls)
					Global.sound("levelup", null, -8.0, 0.0)
				return
		if event.button_index == MOUSE_BUTTON_LEFT and game.hud.quick_buy_rect().has_point(mp):
			game.hud.quick_buy()
			return
		if game.hud.is_over_ui(mp):
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			attack_move_armed = false
			var u = game.unit_at_screen(mp, p.team, 10.0)
			if u != null and not u.invulnerable:
				p.cmd_attack(u)
				game.hud.selected = u
				game.fx.click_marker(u.flat_pos(), true)
			else:
				var g := _mouse_ground()
				p.cmd_move(g)
				game.fx.click_marker(g, false)
				right_held = true
				hold_t = 0.2
		elif event.button_index == MOUSE_BUTTON_LEFT:
			attack_move_armed = false
			_left_attack(mp)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		var slot := _slot_of(k)
		if slot != -1:
			# v0.8: the number alone levels the skill when you have a point and are out of
			# combat (or the skill is not learned yet). In a fight it casts; Ctrl+number always levels.
			if event.ctrl_pressed or (p.can_level(slot) and (p.ability_ranks[slot] == 0 or not _in_combat())):
				if p.level_ability(slot):
					game.hud.flash_slot(slot)
					Global.sound("levelup", null, -8.0, 0.0)
				elif not event.ctrl_pressed:
					_start_aim(slot)
			else:
				_start_aim(slot)
			return
		match k:
			KEY_D:
				p.cmd_spell(0, _spell_aim())
			KEY_F:
				p.cmd_spell(1, _spell_aim())
			KEY_A:
				attack_move_armed = true
			KEY_S:
				p.cmd_stop()
				attack_move_armed = false
			KEY_B:
				p.cmd_recall()
			KEY_P:
				game.hud.toggle_shop()
			KEY_5, KEY_KP_5:
				game.hud.quick_buy()
			KEY_Y:
				game.camera_rig.locked = not game.camera_rig.locked
				game.hud.announce("Camera " + ("locked" if game.camera_rig.locked else "unlocked (move mouse to screen edge)"), Color(0.8, 0.9, 1), 1.2)
			KEY_M:
				if Global.sfx:
					Global.sfx.muted = not Global.sfx.muted
					game.hud.announce("Sound " + ("off" if Global.sfx.muted else "on"), Color(0.8, 0.9, 1), 1.0)
			KEY_F1:
				game.hud.show_help = not game.hud.show_help
			KEY_F12:
				var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
				var path := dir.path_join("RealmOfProtectors_%d.png" % Time.get_unix_time_from_system())
				get_viewport().get_texture().get_image().save_png(path)
				game.hud.announce("Screenshot saved to Pictures", Color(0.8, 1, 0.8), 1.5)
			KEY_ESCAPE:
				if game.hud.shop_open():
					game.hud.toggle_shop()
				else:
					game.hud.toggle_pause()

## Fighting right now? (took damage, attacked or cast in the last 4 seconds)
func _in_combat() -> bool:
	var p: Hero = game.player
	return game.time - p.last_hurt_t < 4.0 or game.time - p.reveal_t < 4.0

func _slot_of(k: int) -> int:
	match k:
		KEY_1, KEY_KP_1: return 0
		KEY_2, KEY_KP_2: return 1
		KEY_3, KEY_KP_3: return 2
		KEY_4, KEY_KP_4: return 3
	return -1

## Key pressed: check the ability can be used, then show its aim indicator until the key is released.
func _start_aim(slot: int) -> void:
	var p: Hero = game.player
	aiming = -1
	if p.dead:
		return
	if p.ability_ranks[slot] == 0:
		game.hud.announce("Ability not learned yet - click the + above it (or Ctrl+%d)" % (slot + 1), Color(1, 0.7, 0.4), 1.5)
		return
	if p.ability_cd[slot] > 0.0:
		Global.sound("error", null, -8.0, 0.0, 250)
		return
	if p.mana < p.ability_mana(slot):
		game.hud.announce("Not enough mana", Color(0.5, 0.7, 1.0), 0.8)
		return
	var t: String = p.ability(slot)["type"]
	if t in ["buff", "aoe_self"]:
		_cast(slot)
		return
	aiming = slot

func _cast(slot: int) -> void:
	var p: Hero = game.player
	if p.dead:
		return
	if p.ability_ranks[slot] == 0:
		game.hud.announce("Ability not learned yet - press Ctrl+%d to level it up" % (slot + 1), Color(1, 0.7, 0.4), 1.5)
		return
	if p.ability_cd[slot] > 0.0:
		return
	if p.mana < p.ability_mana(slot):
		game.hud.announce("Not enough mana", Color(0.5, 0.7, 1.0), 0.8)
		return
	var mp := get_viewport().get_mouse_position()
	var tgt = game.unit_at_screen(mp, p.team, 10.0)
	if not p.cmd_cast(slot, _mouse_ground(), tgt):
		var a: Dictionary = p.ability(slot)
		if a["type"] in ["target", "target_dash"]:
			game.hud.announce("Aim it on an enemy in range", Color(1, 0.7, 0.4), 0.8)
