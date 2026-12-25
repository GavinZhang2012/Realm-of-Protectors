class_name NetMatch
extends Node
## v1.6 online match driver (lockstep). Every game in the match runs the same simulation; the
## server collects everyone's orders and sends them back in turns (one every 50 ms). Each turn:
## carry out its orders, then 3 game ticks of 1/60 s. A game only moves as far as the turns it
## has, so all games stay at the same moment of the match (a slow connection just waits a bit).

const TICKS_PER_TURN := 3
const CATCH_UP := 4          # more turns than this waiting: run them faster to catch up
const MAX_PER_FRAME := 12
const HASH_EVERY := 100      # turns between checksums (5 s)

var game
var queue: Array = []        # turns received, not played yet (each one an Array of orders)
var turn_n := 0
var _acc := 0.0
var _turn_dt := 0.05
var _loaded_sent := false
var _desync_shown := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_turn_dt = float(Global.online_match.get("turn_ms", 50)) / 1000.0
	queue.append_array(Global.net.turn_buffer)   # turns that came while the map was being built
	Global.net.turn_buffer.clear()
	Global.net.turn.connect(_on_turn)
	Global.net.desynced.connect(_on_desync)
	Global.net.room_changed.connect(_on_room_changed)

func _exit_tree() -> void:
	if Global.net.turn.is_connected(_on_turn):
		Global.net.turn.disconnect(_on_turn)
		Global.net.desynced.disconnect(_on_desync)
		Global.net.room_changed.disconnect(_on_room_changed)

func _process(_delta: float) -> void:
	# the map is built and the loading screen is gone: tell the server we're ready for turns
	if not _loaded_sent and not get_tree().paused:
		_loaded_sent = true
		Global.net.send({"t": "loaded"})
	if not Global.net.is_online() and game.hud != null and not game.game_over:
		game.hud.announce("Lost connection to the server...", Color(1, 0.6, 0.5), 0.6)

func _on_turn(_n: int, cmds: Array) -> void:
	queue.append(cmds)

## Called by the game every frame instead of its own simulation step.
func advance(delta: float) -> void:
	_acc += delta
	var runs := 0
	while not queue.is_empty() and (_acc >= _turn_dt or queue.size() > CATCH_UP) and runs < MAX_PER_FRAME:
		_play(queue.pop_front())
		_acc = maxf(0.0, _acc - _turn_dt)
		runs += 1
	if queue.is_empty():
		_acc = minf(_acc, _turn_dt)   # no banking up time while waiting for the server

func _play(cmds: Array) -> void:
	for c in cmds:
		if not (c is Array) or c.size() < 2:
			continue
		var slot := int(c[0])
		if slot < 0 or slot >= game.heroes.size():
			continue
		var h = game.heroes[slot]
		if not h.is_human and str(c[1]) != "left":
			continue   # orders only ever move people's Protectors
		game.exec_order(h, str(c[1]), c.slice(2))
	for i in TICKS_PER_TURN:
		game.sim_step(game.SIM_DT)
	turn_n += 1
	if turn_n % HASH_EVERY == 0:
		Global.net.send({"t": "hash", "n": turn_n, "v": game.sync_hash()})

## Sends your order to the server. Positions go as [x, z] (2 decimals), units as their net_id.
func send(cmd: String, args: Array) -> void:
	var c: Array = [cmd]
	for a in args:
		if a is Vector3:
			c.append([snappedf(a.x, 0.01), snappedf(a.z, 0.01)])
		elif a is Object:
			c.append(a.net_id if is_instance_valid(a) else null)
		else:
			c.append(a)
	Global.net.send({"t": "cmd", "c": c})

func _on_desync() -> void:
	if _desync_shown:
		return
	_desync_shown = true
	game.hud.announce("Out of sync with the other players - what you see may differ from them", Color(1, 0.55, 0.45), 6.0)

func _on_room_changed() -> void:
	if not Global.net.in_room() and not game.game_over:
		game.hud.announce("You left the room", Color(1, 0.6, 0.5), 2.0)
