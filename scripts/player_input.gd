extends Node
## Mouse & keyboard controls for the player's Protector.
## Left-click: basic attack (auto-locks the nearest enemy).  Right-click: move / attack.
## 1 2 3 4: abilities at cursor.  Ctrl+1/2/3/4: level up.
## D / F: summoner spells.  A + left-click: attack-move.  S: stop.  B: recall.
## P: shop.  5 (or click the "Next item" card): buy the recommended item.  Tab: scoreboard.  Y: camera lock.  Space: centre camera.  Esc: pause.

var game
var attack_move_armed: bool = false
var right_held: bool = false
var hold_t: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _mouse_ground() -> Vector3:
	return game.camera_rig.ground_at(get_viewport().get_mouse_position())

func _process(delta: float) -> void:
	if game.game_over or Global.autotest:
		return
	# holding right mouse keeps updating the move order (like LoL)
	if right_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold_t -= delta / maxf(0.01, Engine.time_scale)
		if hold_t <= 0.0:
			hold_t = 0.15
			var mp := get_viewport().get_mouse_position()
			if not game.hud.is_over_ui(mp):
				var u = game.unit_at_screen(mp, game.player.team)
				if u == null:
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

## Left-click = basic attack with auto-lock: the enemy under the cursor, else the best
## enemy near the cursor, else the best enemy near you. Nothing near: attack-move there.
func _left_attack(mp: Vector2) -> void:
	var p: Hero = game.player
	var u = game.unit_at_screen(mp, p.team)
	if u != null and u.team == p.team:
		game.hud.select_at(mp)
		return
	var g := _mouse_ground()
	if u == null or u.invulnerable:
		u = game.auto_target(p, 7.0, g, true)
	if u == null:
		u = game.auto_target(p, p.get_range() + 5.0, p.flat_pos(), true)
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
		if event.button_index == MOUSE_BUTTON_LEFT and game.hud.quick_buy_rect().has_point(mp):
			game.hud.quick_buy()
			return
		if game.hud.is_over_ui(mp):
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			attack_move_armed = false
			var u = game.unit_at_screen(mp, p.team)
			if u != null and not u.invulnerable:
				p.cmd_attack(u)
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
		var slot := -1
		match k:
			KEY_1, KEY_KP_1: slot = 0
			KEY_2, KEY_KP_2: slot = 1
			KEY_3, KEY_KP_3: slot = 2
			KEY_4, KEY_KP_4: slot = 3
		if slot != -1:
			if event.ctrl_pressed:
				if p.level_ability(slot):
					game.hud.flash_slot(slot)
			else:
				_cast(slot)
			return
		match k:
			KEY_D:
				p.cmd_spell(0, _mouse_ground())
			KEY_F:
				p.cmd_spell(1, _mouse_ground())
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
	var tgt = game.unit_at_screen(mp, p.team)
	if not p.cmd_cast(slot, _mouse_ground(), tgt):
		var a: Dictionary = p.ability(slot)
		if a["type"] in ["target", "target_dash"]:
			game.hud.announce("No valid target in range", Color(1, 0.7, 0.4), 0.8)
