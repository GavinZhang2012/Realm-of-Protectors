extends Node
## v1.6 debug: an online match between two copies of the game, with no clicks.
##   --nettest=host --nettest-file=<path>   creates a room, writes its code to the file, starts when 2 people are in
##   --nettest=join --nettest-file=<path>   reads the code and joins
##   --server=ws://127.0.0.1:8080          (a local server: cd server && npm start)
## In the match each one sends orders like a player (attack-move, level up, cast at enemies) and
## prints the match checksum every 100 turns. The two logs must match line for line.

var mode := ""
var file := ""
var seconds := 90.0
var _created := false
var _joined := false
var _started := false
var _order_t := 0.0
var _last_hash_turn := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nettest="):
			mode = a.substr(10)
		elif a.begins_with("--nettest-file="):
			file = a.substr(15)
		elif a.begins_with("--nettest-time="):
			seconds = float(a.substr(15))
	Global.net.message.connect(func(t): print("[nettest] message: ", t))
	Global.net.desynced.connect(func(): print("[nettest] DESYNC reported by the server"))
	Global.net.room_changed.connect(func():
		if Global.net.in_room():
			print("[nettest] room: ", Global.net.room["slots"].map(func(s): return "%s:%s:%s" % [s["uid"], s["pid"], s["ready"]])))
	Global.net.connect_to_server()

func _process(delta: float) -> void:
	var net: Net = Global.net
	var game = get_tree().current_scene
	if game != null and game.get("net_match") != null:
		_drive(game, delta)
		return
	if not net.is_online():
		return
	if mode == "host":
		if not _created and not net.in_room():
			_created = true
			net.create_room()
		elif net.in_room():
			if FileAccess.get_file_as_string(file) != str(net.room["code"]):
				var f := FileAccess.open(file, FileAccess.WRITE)
				f.store_string(str(net.room["code"]))
				f.close()
				print("[nettest] room ", net.room["code"])
			_pick(net)
			var slots: Array = net.room["slots"]
			var people := slots.filter(func(s): return str(s["uid"]) != "")
			if not _started and people.size() >= 2 and people.all(func(s): return s["ready"]):
				_started = true
				var bots: Array = []
				var k := 0
				for s in slots:
					if str(s["uid"]) != "":
						bots.append({})
					else:
						var opts: Array = Protectors.for_role(str(s["role"]))
						bots.append({"pid": opts[k % opts.size()], "skin": ""})
						k += 1
				net.send({"t": "room_start", "bots": bots})
				print("[nettest] start")
	elif mode == "join":
		if not _joined:
			var code := FileAccess.get_file_as_string(file).strip_edges()
			if code.length() == 5:
				_joined = true
				net.join_room(code)
				print("[nettest] joining ", code)
		elif net.in_room():
			_pick(net)

func _pick(net: Net) -> void:
	var i := net.my_slot()
	if i < 0 or str(net.room["slots"][i]["pid"]) != "":
		return
	var role := str(net.room["slots"][i]["role"])
	var pid: String = Protectors.for_role_sorted(role)[0]
	net.send({"t": "room_pick", "pid": pid, "skin": "", "spells": Loadout.default_spells(role), "build": [], "auto_level": false})

## In the match: play like a person would, through orders only.
func _drive(game, delta: float) -> void:
	var nm = game.net_match
	if nm.turn_n != _last_hash_turn and nm.turn_n % 100 == 0 and nm.turn_n > 0:
		_last_hash_turn = nm.turn_n
		print("[nettest] turn %d hash %s" % [nm.turn_n, game.sync_hash()])
	if game.time >= seconds or game.game_over:
		print("[nettest] end at %.1f s, turn %d, hash %s" % [game.time, nm.turn_n, game.sync_hash()])
		get_tree().quit()
		return
	_order_t -= delta
	if _order_t > 0.0 or get_tree().paused:
		return
	_order_t = 0.7
	var p = game.player
	if p.dead:
		return
	for s in 4:
		if p.can_level(s):
			game.order("level", [s])
			break
	var foe = game.nearest_enemy(p.flat_pos(), p.team, 12.0, false)
	if foe != null:
		for s in 4:
			if p.can_cast(s):
				game.order("cast", [s, foe.flat_pos(), foe])
				return
		game.order("attack", [foe])
	else:
		game.order("amove", [game.cores[1 - p.team].flat_pos()])
	if Items.LIST.size() > 0 and p.in_shop_range():
		game.order("buy", [p.next_buy()])
