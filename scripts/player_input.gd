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
var _wasd_sent := Vector3.ZERO   # v1.6 online: the last WASD direction sent
var _wasd_t := 0.0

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
	if game.game_over or Global.autotest or _guided():
		return
	_update_hover()
	var wd := _wasd()
	if game.net_match == null:
		game.player.wasd_dir = wd
		if wd != Vector3.ZERO:
			game.player.cancel_recall()
	else:
		# v1.6 online: send the WASD direction when it changes (and again while a recall is on)
		_wasd_t -= delta
		if wd != _wasd_sent or (wd != Vector3.ZERO and game.player.recall_t > 0.0 and _wasd_t <= 0.0):
			_wasd_sent = wd
			_wasd_t = 0.25
			game.order("wasd", [wd])
	if wd != Vector3.ZERO:
		right_held = false
	# holding right mouse keeps updating the move order (like LoL)
	if right_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold_t -= delta / maxf(0.01, Engine.time_scale)
		if hold_t <= 0.0:
			hold_t = 0.12
			var mp := get_viewport().get_mouse_position()
			if not game.hud.is_over_ui(mp):
				if hovered != null:
					if game.player.target != hovered:
						game.order("attack", [hovered])
				else:
					# only re-path when the cursor really moved (no stutter from constant re-pathing)
					var g := _mouse_ground()
					var p: Hero = game.player
					var last: Vector3 = p.path[p.path.size() - 1] if p.path.size() > 0 else Vector3(1e9, 0, 0)
					if p.target != null or not p.has_path() or last.distance_to(g) > 0.6:
						game.order("move", [g])
	else:
		right_held = false
	game.camera_rig.hold_center = Input.is_key_pressed(Global.binds.get("center", KEY_SPACE))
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
		game.order("attack", [u])
		game.hud.selected = u
		game.fx.click_marker(u.flat_pos(), true)
	else:
		game.order("amove", [g])
		game.fx.click_marker(g, true)

func _unhandled_input(event: InputEvent) -> void:
	if game.game_over or Global.autotest:
		return
	if _guided():
		# a Hero Guide is driving your Protector: only Esc (pause menu) works
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			game.hud.toggle_pause()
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
			game.camera_rig.zoom = clampf(game.camera_rig.zoom - 0.08, 0.6, Global.role_zoom_max(game.player.role))
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			game.camera_rig.zoom = clampf(game.camera_rig.zoom + 0.08, 0.6, Global.role_zoom_max(game.player.role))
			return
		# minimap
		var mm = game.hud.minimap_world(mp)
		if mm != null:
			if event.button_index == MOUSE_BUTTON_LEFT:
				game.camera_rig.peek = mm
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				game.order("move", [mm])
				game.fx.click_marker(mm, false)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var ls: int = game.hud.levelup_slot_at(mp)
			if ls != -1:
				if game.order("level", [ls]):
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
				game.order("attack", [u])
				game.hud.selected = u
				game.fx.click_marker(u.flat_pos(), true)
			else:
				var g := _mouse_ground()
				game.order("move", [g])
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
			# v0.8: the key alone levels the skill when you have a point and are out of
			# combat (or the skill is not learned yet). In a fight it casts; Ctrl+key always levels.
			if event.ctrl_pressed or (p.can_level(slot) and (p.ability_ranks[slot] == 0 or not _in_combat())):
				if game.order("level", [slot]):
					game.hud.flash_slot(slot)
					Global.sound("levelup", null, -8.0, 0.0)
				elif not event.ctrl_pressed:
					_start_aim(slot)
			else:
				_start_aim(slot)
			return
		# v1.0: keys come from Settings (Global.binds)
		match Global.action_of(k):
			"spell1":
				game.order("spell", [0, _spell_aim()])
				return
			"spell2":
				game.order("spell", [1, _spell_aim()])
				return
			"attack_move":
				attack_move_armed = true
				return
			"stop":
				game.order("stop")
				attack_move_armed = false
				return
			"recall":
				game.order("recall")
				return
			"shop":
				game.hud.toggle_shop()
				return
			"buy":
				game.hud.quick_buy()
				return
			"ping":
				_ping(false)
				return
			"ping_retreat":
				_ping(true)
				return
			"cam_lock":
				game.camera_rig.locked = not game.camera_rig.locked
				game.hud.announce("Camera " + ("locked" if game.camera_rig.locked else "unlocked (move mouse to screen edge)"), Color(0.8, 0.9, 1), 1.2)
				return
		match k:
			KEY_KP_5:
				game.hud.quick_buy()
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

## v1.1: true while a Hero Guide is playing (it controls the Protector).
func _guided() -> bool:
	return game.practice != null and game.practice.guide != null

## Fighting right now? (took damage, attacked or cast in the last 4 seconds)
func _in_combat() -> bool:
	var p: Hero = game.player
	return game.time - p.last_hurt_t < 4.0 or game.time - p.reveal_t < 4.0

func _slot_of(k: int) -> int:
	var a := Global.action_of(k)
	if a.begins_with("ability"):
		return int(a.substr(7)) - 1
	if Global.binds.get("ability1", KEY_1) == KEY_1:
		match k:
			KEY_KP_1: return 0
			KEY_KP_2: return 1
			KEY_KP_3: return 2
			KEY_KP_4: return 3
	return -1

## Where an ability aims: the enemy under the cursor if there is one (its feet, not the ground
## behind its body), otherwise the ground under the cursor.
## v1.5 signals: G pings what is under the cursor (enemy = Attack, your tower = Defend, ground = Gather),
## T pings Retreat. Works on the minimap too. Allied bots nearby answer and come to help.
func _ping(retreat: bool) -> void:
	var mp := get_viewport().get_mouse_position()
	var pos = game.hud.minimap_world(mp)
	var tgt = null
	if pos == null:
		pos = _mouse_ground()
		if hovered != null and is_instance_valid(hovered) and not hovered.dead:
			tgt = hovered
			pos = hovered.flat_pos()
	var kind := "gather"
	if retreat:
		kind = "retreat"
	elif tgt != null:
		kind = "attack"
	else:
		for st in game.structures:
			if not st.dead and st.team == game.player.team and st.flat_pos().distance_to(pos) < 5.0:
				kind = "defend"
				tgt = st
				pos = st.flat_pos()
				break
	game.ping(kind, pos, game.player, tgt)

func aim_point() -> Vector3:
	if hovered != null and is_instance_valid(hovered) and not hovered.dead:
		return hovered.flat_pos()
	return _mouse_ground()

## v1.0 WASD movement (screen up = -z, screen right = +x).
func _wasd() -> Vector3:
	if Global.move_mode != 1 or game.hud.shop_open() or get_tree().paused:
		return Vector3.ZERO
	var d := Vector3.ZERO
	if Input.is_key_pressed(Global.binds["move_up"]): d.z -= 1.0
	if Input.is_key_pressed(Global.binds["move_down"]): d.z += 1.0
	if Input.is_key_pressed(Global.binds["move_left"]): d.x -= 1.0
	if Input.is_key_pressed(Global.binds["move_right"]): d.x += 1.0
	return d.normalized() if d != Vector3.ZERO else d

## Key pressed: check the ability can be used, then show its aim indicator until the key is released.
func _start_aim(slot: int) -> void:
	var p: Hero = game.player
	aiming = -1
	if p.dead:
		return
	if p.ability_ranks[slot] == 0:
		game.hud.announce("Ability not learned yet - click the + above it (or Ctrl+%s)" % Global.key_label("ability%d" % (slot + 1)), Color(1, 0.7, 0.4), 1.5)
		return
	if p.ability_cd[slot] > 0.0:
		Global.sound("error", null, -8.0, 0.0, 250)
		return
	if p.mana < p.ability_mana(slot):
		game.hud.announce("Not enough mana", Color(0.5, 0.7, 1.0), 0.8)
		return
	var t: String = p.ability(slot)["type"]
	if t in ["buff", "aoe_self", "stance", "transform", "return_mark", "ammo"] or Global.cast_mode == 1:
		_cast(slot)
		return
	aiming = slot

func _cast(slot: int) -> void:
	var p: Hero = game.player
	if p.dead:
		return
	if p.ability_ranks[slot] == 0:
		game.hud.announce("Ability not learned yet - press Ctrl+%s to level it up" % Global.key_label("ability%d" % (slot + 1)), Color(1, 0.7, 0.4), 1.5)
		return
	if p.ability_cd[slot] > 0.0:
		return
	if p.mana < p.ability_mana(slot):
		game.hud.announce("Not enough mana", Color(0.5, 0.7, 1.0), 0.8)
		return
	var mp := get_viewport().get_mouse_position()
	_update_hover()
	var tgt = hovered if hovered != null else game.unit_at_screen(mp, p.team, 10.0)
	var a: Dictionary = p.ability(slot)
	# v1.0: target abilities on an enemy out of range: walk there, then cast (like a normal attack)
	if a["type"] in ["target", "target_dash", "flurry"] and tgt != null and is_instance_valid(tgt) and not tgt.structure \
			and (not a.get("heroes_only", false) or tgt.kind == "hero") and p.edge_dist(tgt) > float(a.get("range", 0.0)):
		game.order("qcast", [slot, tgt])
		game.fx.click_marker(tgt.flat_pos(), true)
		return
	if not game.order("cast", [slot, aim_point(), tgt]):
		if a["type"] in ["target", "target_dash", "flurry"]:
			game.hud.announce("Aim it on an enemy", Color(1, 0.7, 0.4), 0.8)
