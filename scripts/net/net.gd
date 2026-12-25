class_name Net
extends Node
## v1.6 online: the connection to the Realm of Protectors server (server/server.js).
## Your UID, your friends, custom rooms, and the turns of an online match.
##
## Identity: the game makes a long random key once and keeps it in user://online.cfg. The server
## turns it into your 9-digit UID, so the UID stays the same as long as this file is kept.
## Friends are kept in the same file and sent to the server each time you connect.
## No text chat: other players only ever see your name and UID.

signal changed                       # anything the Online screen shows (status, friends, requests, invites)
signal room_changed                  # the room you are in changed (or you left it)
signal match_started(info: Dictionary)
signal turn(n: int, cmds: Array)
signal message(text: String)         # short notices for the screen ("No room with that code.")
signal desynced

const PROTOCOL := 1
const DEFAULT_SERVER := "wss://realm-of-protectors.onrender.com"
const CFG := "user://online.cfg"
var _cfg := CFG

var server_url := DEFAULT_SERVER
var key := ""
var uid := ""
var state := "offline"               # offline, connecting, online
var friends: Dictionary = {}         # uid -> name (as you saved it)
var presence: Dictionary = {}        # uid -> {online, name, room, in_match}
var outgoing: Array = []             # friend requests you sent that are not answered yet
var incoming: Dictionary = {}        # uid -> name: requests to you
var invites: Array = []              # [{from, name, code}]
var room: Dictionary = {}            # the room you are in ({} = none), as the server sent it
var ping_ms := -1
var turn_buffer: Array = []          # turns that came before the match scene was ready

var _ws: WebSocketPeer = null
var _want := false                   # stay connected (reconnect after a drop)
var _retry_t := 0.0
var _ping_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--net-profile="):
			_cfg = "user://online_%s.cfg" % a.substr(14).validate_filename()   # tests: a second identity
	_load()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--server="):
			server_url = a.substr(9)   # not saved

# ------------------------------------------------------------------ saved data
func _load() -> void:
	var c := ConfigFile.new()
	c.load(_cfg)
	key = str(c.get_value("id", "key", ""))
	if key.length() < 32:
		var bytes := Crypto.new().generate_random_bytes(24)
		key = Marshalls.raw_to_base64(bytes)
	server_url = str(c.get_value("id", "server", DEFAULT_SERVER))
	friends = c.get_value("friends", "list", {})
	outgoing = c.get_value("friends", "outgoing", [])
	_save()

func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("id", "key", key)
	c.set_value("id", "server", server_url)
	c.set_value("friends", "list", friends)
	c.set_value("friends", "outgoing", outgoing)
	c.save(_cfg)

func set_server(url: String) -> void:
	url = url.strip_edges()
	if url == "":
		url = DEFAULT_SERVER
	if not (url.begins_with("ws://") or url.begins_with("wss://")):
		url = "wss://" + url
	server_url = url
	_save()
	if _want:
		disconnect_from_server()
		connect_to_server()

static func clean_name(n: String) -> String:
	var out := ""
	for ch in n:
		if ch.is_valid_identifier() or ch.is_valid_int() or ch in " -_":
			out += ch
	out = out.strip_edges().left(16)
	return out if out.length() >= 3 else "Protector"

# ------------------------------------------------------------------ connection
func connect_to_server() -> void:
	_want = true
	if _ws != null:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	if _ws.connect_to_url(server_url) != OK:
		_ws = null
		_retry_t = 5.0
		state = "offline"
		message.emit("Can't reach the server.")
	else:
		state = "connecting"
	changed.emit()

func disconnect_from_server() -> void:
	_want = false
	if _ws != null:
		_ws.close()
	_ws = null
	_set_offline()

func _set_offline() -> void:
	state = "offline"   # (uid stays: the screen keeps showing it)
	presence.clear()
	invites.clear()
	var had_room := not room.is_empty()
	room = {}
	changed.emit()
	if had_room:
		room_changed.emit()

func is_online() -> bool:
	return state == "online"

func send(msg: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))

func _process(delta: float) -> void:
	if _ws == null:
		if _want:
			_retry_t -= delta
			if _retry_t <= 0.0:
				connect_to_server()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if state == "connecting":
				state = "handshake"
				send({"t": "hello", "protocol": PROTOCOL, "key": key, "name": clean_name(Records.player_name()),
					"platform": "web" if Global.is_web else OS.get_name()})
			while _ws.get_available_packet_count() > 0:
				var txt := _ws.get_packet().get_string_from_utf8()
				var m = JSON.parse_string(txt)
				if m is Dictionary and m.has("t"):
					_on_message(m)
			_ping_t -= delta
			if _ping_t <= 0.0 and state == "online":
				_ping_t = 5.0
				send({"t": "ping", "c": Time.get_ticks_msec()})
		WebSocketPeer.STATE_CLOSED:
			var why := _ws.get_close_reason()
			_ws = null
			_set_offline()
			_retry_t = 5.0
			if why != "":
				message.emit(why)

# ------------------------------------------------------------------ incoming
func _on_message(m: Dictionary) -> void:
	match str(m["t"]):
		"welcome":
			uid = str(m["uid"])
			state = "online"
			send({"t": "friends", "list": friends.keys()})
			for u in outgoing:
				send({"t": "friend_req", "to": u})   # the server may have restarted: ask again
			changed.emit()
		"error":
			message.emit(str(m.get("msg", "Something went wrong.")))
			if m.get("fatal", false):
				disconnect_from_server()
		"presence":
			var u := str(m["uid"])
			presence[u] = m
			if m.get("online", false) and friends.has(u) and str(m.get("name", "")) != "":
				friends[u] = str(m["name"])   # keep the name they use now
			changed.emit()
		"friend_req":
			var f := str(m["from"])
			if friends.has(f):
				send({"t": "friend_ok", "to": f})   # already friends (they lost their list): just say yes
			elif outgoing.has(f):
				_add_friend(f, str(m["name"]))       # we both asked: that's a yes
				send({"t": "friend_ok", "to": f})
			else:
				incoming[f] = str(m["name"])
				message.emit("%s wants to be friends" % str(m["name"]))
			changed.emit()
		"friend_ok":
			var f2 := str(m["from"])
			if outgoing.has(f2) or friends.has(f2):
				_add_friend(f2, str(m["name"]))
				message.emit("%s accepted your friend request" % str(m["name"]))
		"friend_rm":
			var f3 := str(m["from"])
			friends.erase(f3)
			presence.erase(f3)
			_save()
			send({"t": "friends", "list": friends.keys()})
			changed.emit()
		"invite":
			var code := str(m["code"])
			invites = invites.filter(func(i): return i["code"] != code)
			invites.append({"from": str(m["from"]), "name": str(m["name"]), "code": code})
			message.emit("%s invited you to a room" % str(m["name"]))
			changed.emit()
		"room":
			room = m
			invites = invites.filter(func(i): return i["code"] != str(m["code"]))
			room_changed.emit()
			changed.emit()
		"room_left":
			room = {}
			if str(m.get("why", "")) != "":
				message.emit(str(m["why"]))
			room_changed.emit()
			changed.emit()
		"match_start":
			turn_buffer.clear()
			match_started.emit(m)
		"turn":
			if turn.get_connections().is_empty():
				turn_buffer.append(m["c"])   # the match scene is still loading: keep it for NetMatch
			else:
				turn.emit(int(m["n"]), m["c"])
		"desync":
			desynced.emit()
		"pong":
			ping_ms = Time.get_ticks_msec() - int(m["c"])

func _add_friend(f: String, name: String) -> void:
	friends[f] = name
	outgoing.erase(f)
	incoming.erase(f)
	_save()
	send({"t": "friends", "list": friends.keys()})
	changed.emit()

# ------------------------------------------------------------------ friends
func add_friend(to: String) -> String:
	to = to.replace(" ", "").strip_edges()
	if not (to.length() == 9 and to.is_valid_int()):
		return "A UID has 9 digits."
	if to == uid:
		return "That's your own UID."
	if friends.has(to):
		return "You're already friends."
	if incoming.has(to):
		accept(to)
		return ""
	if not outgoing.has(to):
		outgoing.append(to)
		_save()
	send({"t": "friend_req", "to": to})
	return ""

func accept(f: String) -> void:
	var name := str(incoming.get(f, "Protector"))
	send({"t": "friend_ok", "to": f})
	_add_friend(f, name)

func decline(f: String) -> void:
	incoming.erase(f)
	send({"t": "friend_no", "to": f})
	changed.emit()

func cancel_request(f: String) -> void:
	outgoing.erase(f)
	_save()
	changed.emit()

func remove_friend(f: String) -> void:
	friends.erase(f)
	presence.erase(f)
	_save()
	send({"t": "friend_rm", "to": f})
	send({"t": "friends", "list": friends.keys()})
	changed.emit()

func set_player_name(n: String) -> void:
	Records.set_player_name(clean_name(n))
	send({"t": "name", "name": clean_name(n)})
	changed.emit()

# ------------------------------------------------------------------ rooms
func in_room() -> bool:
	return not room.is_empty()

func is_host() -> bool:
	return in_room() and str(room.get("host", "")) == uid

func my_slot() -> int:
	var slots: Array = room.get("slots", [])
	for i in slots.size():
		if str(slots[i].get("uid", "")) == uid:
			return i
	return -1

func create_room() -> void:
	send({"t": "room_create"})

func join_room(code: String) -> void:
	send({"t": "room_join", "code": code.strip_edges().to_upper()})

func leave_room() -> void:
	send({"t": "room_leave"})

func invite(f: String) -> void:
	send({"t": "invite", "to": f})
	message.emit("Invite sent to %s" % str(friends.get(f, f)))
