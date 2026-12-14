extends Node
## Scripted test of the player's controls (run with:  -- --uitest).
## Sends real keyboard/mouse events through Godot's input system and checks the results.

var game
var step: int = 0
var t: float = 0.0
var fails: Array = []
var _enemy = null
var _want: String = ""
var _tower = null
var _foe = null
var _foe_ctrl = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _key(k: Key, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.ctrl_pressed = ctrl
	e.pressed = true
	Input.parse_input_event(e)
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)

## Press or release a mouse button at a canvas position.
func _mouse(canvas_pos: Vector2, button: MouseButton, pressed: bool) -> void:
	# input events are in window pixels; the UI/camera use stretched canvas coordinates
	var pos: Vector2 = get_viewport().get_final_transform() * canvas_pos
	get_viewport().warp_mouse(canvas_pos)
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	Input.parse_input_event(e)

func _click(canvas_pos: Vector2, button: MouseButton) -> void:
	_mouse(canvas_pos, button, true)
	_mouse(canvas_pos, button, false)

func _check(ok: bool, what: String) -> void:
	print("[uitest] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		fails.append(what)

func _screen_of(p: Vector3) -> Vector2:
	return game.camera_rig.cam.unproject_position(p)

func _process(delta: float) -> void:
	t += delta / maxf(0.01, Engine.time_scale)
	if t < 0.5:
		return
	t = 0.0
	var p: Hero = game.player
	step += 1
	match step:
		1:
			p.gold = 2000.0
			p.teleport(Vector3(-20, 0, 20))   # far from base: shopping must still work
			_key(KEY_P)
		2:
			_check(game.hud.shop_open(), "P opens the shop")
			game.hud._try_buy("ember_shard")
			game.hud._try_buy("swift_boots")
			_check(p.items == ["ember_shard", "swift_boots"], "buying two items away from base (%s)" % str(p.items))
			_check(absf(p.gold - 1050.0) < 5.0, "gold was spent (%d left)" % int(p.gold))
			p.gold += 600
			game.hud._try_buy("arcane_slippers")
			_check("arcane_slippers" in p.items and not "swift_boots" in p.items, "boots upgrade replaces Swift Boots")
			_check(p.sell(0), "selling an item")
			_key(KEY_ESCAPE)
		3:
			_check(not game.hud.shop_open(), "Esc closes the shop")
			# quick-buy: key 5 buys the next recommended item
			_want = game.hud.next_item()
			p.gold += 5000
			_key(KEY_5)
			step = 100
		101:
			_check(_want != "" and _want in p.items, "5 buys the recommended next item (%s)" % _want)
			_want = game.hud.next_item()
			_click(game.hud.quick_buy_rect().get_center(), MOUSE_BUTTON_LEFT)
		102:
			_check(_want != "" and _want in p.items, "clicking the Next item card buys it (%s)" % _want)
			step = 3   # continue with step 4
			p.teleport(MapData.fountain_pos(p.team))
			_key(KEY_1, true)
		4:
			_check(p.ability_ranks[0] == 1, "Ctrl+1 learns ability 1")
			_click(_screen_of(Vector3(-45, 0, 45)), MOUSE_BUTTON_RIGHT)
		5:
			_check(p.has_path() or p.flat_pos().distance_to(Vector3(-45, 0, 45)) < 3.0, "right-click gives a move order")
			_key(KEY_S)
		6:
			_check(not p.has_path(), "S stops")
			p.teleport(Vector3(-28, 0, 28))
			game.camera_rig.snap_to(p.flat_pos())
			p.mana = p.max_mana
			_mouse(_screen_of(Vector3(-20, 0, 20)), MOUSE_BUTTON_MIDDLE, false)  # moves the mouse
			_key(KEY_1)
		7:
			_check(p.ability_cd[0] > 0.0, "1 casts a skillshot (cd %.1f)" % p.ability_cd[0])
			_key(KEY_D)
		8:
			_check(p.spell_cd[0] > 0.0, "D casts Flash")
			_key(KEY_F)
		9:
			_check(p.spell_cd[1] > 0.0 or p.spells[1] == "smite", "F casts Heal")
			_key(KEY_B)
		10:
			_check(p.recall_t > 0.0, "B starts recall")
			_key(KEY_Y)
		11:
			_check(not game.camera_rig.locked, "Y unlocks the camera")
			_key(KEY_Y)
			var mm: Rect2 = game.hud._mm_rect()
			_click(mm.position + mm.size * 0.5, MOUSE_BUTTON_RIGHT)
		12:
			_check(p.has_path(), "right-click on the minimap moves")
			var mm2: Rect2 = game.hud._mm_rect()
			_mouse(mm2.position + mm2.size * Vector2(0.85, 0.15), MOUSE_BUTTON_LEFT, true)
		13:
			var cr = game.camera_rig
			_check(cr.peek != null and cr.focus.distance_to(p.flat_pos()) > 25.0, "holding left on the minimap looks there")
			var mm3: Rect2 = game.hud._mm_rect()
			_mouse(mm3.position + mm3.size * Vector2(0.85, 0.15), MOUSE_BUTTON_LEFT, false)
		14:
			_check(game.camera_rig.peek == null, "releasing the minimap returns the camera to you")
			_key(KEY_ESCAPE)
		15:
			_check(get_tree().paused, "Esc pauses the game")
			game.hud.toggle_pause()
		16:
			_check(not get_tree().paused, "resume unpauses")
			game.time = maxf(game.time, game.FIRST_WAVE - 1.0)
		17, 18, 19, 20, 21, 22, 23, 24, 25:
			# wait for an enemy minion that has walked out to the middle of the map
			for u in game.units:
				if u.kind == "minion" and u.team != p.team and not u.dead and u.flat_pos().length() < 35.0:
					_enemy = u
					break
			if _enemy == null:
				step -= 1
			else:
				p.teleport(_enemy.flat_pos() + Vector3(-6, 0, 6))
				game.camera_rig.snap_to(p.flat_pos())
				step = 25
				t = -0.3
		26:
			if _enemy != null and is_instance_valid(_enemy):
				_click(_screen_of(_enemy.position + Vector3(0, 1, 0)), MOUSE_BUTTON_RIGHT)
		27:
			_check(p.target != null and is_instance_valid(p.target) and p.target.team != p.team, "right-click on an enemy targets it")
			p.cmd_stop()
			p.acquire_t = 5.0   # stop idle auto-lock for this check
			# left-click on the ground NEAR (not on) the enemy: auto-lock should still pick it
			if _enemy != null and is_instance_valid(_enemy):
				_click(_screen_of(_enemy.flat_pos() + Vector3(2.5, 0, 0)), MOUSE_BUTTON_LEFT)
		28:
			print("[uitest] info: player alive=%s hp=%d" % [not p.dead, int(p.hp)])
			_check(p.target != null and is_instance_valid(p.target) and p.target.team != p.team, "left-click near an enemy attacks it (auto-lock)")
			p.cmd_stop()
			p.acquire_t = 0.0
		29:
			_check(p.target != null and is_instance_valid(p.target) and p.target.team != p.team, "standing still next to an enemy auto-attacks it")
			game.hud.select_at(_screen_of(p.position + Vector3(0, 1, 0)))
			_check(game.hud.selected == p, "clicking a unit selects it")
		30:
			# v0.6: the "+" button above an ability levels it up
			if p.dead:
				p.respawn()
			p.hp = p.max_hp
			p.teleport(MapData.fountain_pos(p.team))
			game.camera_rig.snap_to(p.flat_pos())
			p.skill_points += 1
			_click(game.hud.levelup_rect(1).get_center(), MOUSE_BUTTON_LEFT)
		31:
			_check(p.ability_ranks[1] == 1, "clicking + above ability 2 levels it up")
			# tower aggro: an allied minion is tanking, then we hit an enemy Protector under its tower
			for st in game.structures:
				if st.team != p.team and st.kind == "tower" and st.lane == "mid" and st.tier == 1:
					_tower = st
			for h in game.heroes:
				if h.team != p.team:
					_foe = h
					break
			if _foe.dead:
				_foe.respawn()
			var tp: Vector3 = _tower.flat_pos()
			var m := Minion.new()
			m.init_minion(game, p.team, "melee", "mid", 0.0)
			m.position = tp + Vector3(-3, 0, 3)
			game.add_unit(m)
			_foe.teleport(tp + Vector3(3, 0, -3))
			_foe.stun_t = 2.0
			p.teleport(tp + Vector3(-6, 0, 6))
			p.cmd_stop()
			p.invulnerable = true
			_tower.target = m
		32:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_foe.take_damage(5.0, "phys", p)
		33:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_check(_tower.target == p, "tower switches to a Protector who hits an enemy Protector under it (even with minions)")
			p.invulnerable = false
			p.teleport(Vector3(-8, 0, -8))   # river, away from the bridges
			p.cmd_stop()
			p.hp = p.max_hp
		34:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_check(p.hp < p.max_hp - 5.0, "standing in the river hurts (%d/%d)" % [int(p.hp), int(p.max_hp)])
			p.teleport(MapData.bridge_center(-24.0))
			p.cmd_stop()
			p.hp = p.max_hp
		35:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_check(p.hp >= p.max_hp - 1.0, "the new side bridge is safe")
			# brush: an enemy hiding in tall grass is invisible until you step in
			var b: Array = MapData.all_brush()[0]
			_foe_ctrl = _foe.controller
			_foe.controller = null
			_foe.cmd_stop()
			_foe.teleport(Vector3(b[0], 0, b[1]))
			_foe.reveal_t = -100.0
			p.teleport(Vector3(b[0], 0, b[1] + b[3] * 0.5 + 6.0))
			p.cmd_stop()
		36:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_check(not _foe.visible, "an enemy in brush is hidden")
			var b2: Array = MapData.all_brush()[0]
			p.teleport(Vector3(b2[0], 0, b2[1] + b2[3] * 0.5 - 1.0))
			p.cmd_stop()
		37:
			if p.dead:
				p.respawn()
				print("[uitest] info: player had died")
			_check(_foe.visible, "stepping into the same brush reveals them")
			_foe.controller = _foe_ctrl
		38:
			if p.dead:
				p.respawn()
			p.level = maxi(p.level, 6)
			p.skill_points += 1
			p.last_hurt_t = -100.0
			p.reveal_t = -100.0
			_want = str(p.ability_ranks[2])
			_key(KEY_3)
		39:
			_check(p.ability_ranks[2] == int(_want) + 1, "pressing 3 alone (out of combat) levels ability 3")
		40:
			# v1.0 settings: Q W E R ability keys
			Global.move_mode = 0
			Global.key_preset = 1
			Global.reset_binds()
			p.skill_points += 1
			p.last_hurt_t = -100.0
			p.reveal_t = -100.0
			_want = str(p.ability_ranks[0])
			_key(KEY_Q)
		41:
			_check(p.ability_ranks[0] == int(_want) + 1, "with QWER keys, Q levels ability 1")
			# v1.0 settings: WASD movement
			Global.move_mode = 1
			Global.reset_binds()
			_check(Global.action_of(KEY_E) == "ability2" and Global.action_of(KEY_W) == "move_up", "WASD + QWER moves ability 2 to E")
			p.teleport(Vector3(-28, 0, 28))
			p.cmd_stop()
			game.camera_rig.snap_to(p.flat_pos())
			_want = str(p.position.z)
			var e := InputEventKey.new()
			e.keycode = KEY_W
			e.physical_keycode = KEY_W
			e.pressed = true
			Input.parse_input_event(e)
		42:
			_check(p.position.z < float(_want) - 1.5, "holding W walks up the screen (z %.1f -> %.1f)" % [float(_want), p.position.z])
			var e2 := InputEventKey.new()
			e2.keycode = KEY_W
			e2.physical_keycode = KEY_W
			e2.pressed = false
			Input.parse_input_event(e2)
		43:
			_want = str(p.position.z)
			step = 199
		200:
			_check(absf(p.position.z - float(_want)) < 0.3, "releasing W stops")
			Global.move_mode = 0
			Global.key_preset = 0
			Global.reset_binds()
			step = 43
		44:
			print("[uitest] done, %d failure(s)" % fails.size())
			get_tree().quit()
