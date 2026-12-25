class_name OnlineScreen
extends Control
## v1.6 Online: your UID, friends, and custom rooms where friends play together (empty slots are
## bots). Built by the menu (menu.gd _online_screen) with the menu's own buttons and panels.
## It follows Global.net (scripts/net/net.gd) and redraws its lists when something changes.

var menu                      # the main menu (for its _btn, _label, _inset, _heading, _panel helpers)
var _status: Label
var _uid_label: Label
var _body: Control            # the friends + rooms page, or the room page
var _page := ""               # "lobby" or "room"
var _friends_box: VBoxContainer
var _room_box: VBoxContainer
var _toast: Label
var _toast_t := 0.0
var _pick_role := ""          # the role your Protector list was made for

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var net: Net = Global.net
	net.changed.connect(_refresh)
	net.room_changed.connect(_refresh)
	net.message.connect(_show_toast)
	net.connect_to_server()
	_build()
	_refresh()

func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)

# ------------------------------------------------------------------ frame
func _build() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	var outer: PanelContainer = menu._panel(v)
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(outer)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	var head: Label = menu._heading("ONLINE", 48)
	top.add_child(head)
	var idbox := VBoxContainer.new()
	idbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(idbox)
	_status = menu._label("", 16, Color(0.8, 0.85, 0.95))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	idbox.add_child(_status)
	var idrow := HBoxContainer.new()
	idrow.add_theme_constant_override("separation", 10)
	idbox.add_child(idrow)
	_uid_label = menu._label("", 22, UITheme.GOLD_BRIGHT)
	idrow.add_child(_uid_label)
	var copy: Button = menu._btn("Copy", Vector2(80, 34), 15)
	copy.tooltip_text = "Copy your UID to send it to a friend"
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(Global.net.uid)
		_show_toast("UID copied"))
	idrow.add_child(copy)
	# your name (what friends and room-mates see)
	var namerow := HBoxContainer.new()
	namerow.add_theme_constant_override("separation", 8)
	namerow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(namerow)
	namerow.add_child(menu._label("Name", 16, Color(0.8, 0.85, 0.95)))
	var name_edit := LineEdit.new()
	name_edit.text = Records.player_name()
	name_edit.max_length = 16
	name_edit.custom_minimum_size = Vector2(200, 36)
	name_edit.tooltip_text = "3 to 16 letters or numbers. Only friends and players in your room see it."
	namerow.add_child(name_edit)
	var save: Button = menu._btn("Save", Vector2(80, 36), 15)
	save.pressed.connect(func():
		Global.net.set_player_name(name_edit.text)
		name_edit.text = Records.player_name()
		_show_toast("Name saved"))
	namerow.add_child(save)
	_toast = menu._label("", 18, Color(1.0, 0.9, 0.6))
	_toast.modulate.a = 0.0
	v.add_child(_toast)
	_body = Control.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	v.add_child(bottom)
	var back: Button = menu._btn("Back", Vector2(160, 46), 18)
	back.pressed.connect(func():
		if Global.net.in_room():
			Global.net.leave_room()
		Global.net.disconnect_from_server()
		menu._main_screen())
	bottom.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp)
	bottom.add_child(menu._label("Server", 14, Color(0.7, 0.74, 0.82)))
	var srv := LineEdit.new()
	srv.text = Global.net.server_url
	srv.custom_minimum_size = Vector2(380, 32)
	srv.add_theme_font_size_override("font_size", 14)
	srv.tooltip_text = "Only change this if you run your own server (see server/README.md)."
	bottom.add_child(srv)
	var setb: Button = menu._btn("Use", Vector2(64, 32), 14)
	setb.pressed.connect(func(): Global.net.set_server(srv.text))
	bottom.add_child(setb)

func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_t = 3.5
	_toast.modulate.a = 1.0

func _refresh() -> void:
	if not is_instance_valid(_status):
		return
	var net: Net = Global.net
	match net.state:
		"online":
			_status.text = "Online" + ("  -  ping %d ms" % net.ping_ms if net.ping_ms >= 0 else "")
		"offline":
			_status.text = "Offline - trying again in a few seconds (the server can take 30 s to wake up)"
		_:
			_status.text = "Connecting..."
	_uid_label.text = "Your UID:  " + (_spaced(net.uid) if net.uid != "" else "...")
	var want := "room" if net.in_room() else "lobby"
	if want != _page:
		_page = want
		for c in _body.get_children():
			c.queue_free()
		if want == "room":
			_build_room_page()
		else:
			_build_lobby_page()
	if _page == "room":
		_fill_room()
	else:
		_fill_friends()

static func _spaced(u: String) -> String:
	return u.substr(0, 3) + " " + u.substr(3, 3) + " " + u.substr(6) if u.length() == 9 else u

# ------------------------------------------------------------------ friends + rooms page
func _build_lobby_page() -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 18)
	_body.add_child(cols)
	# left: friends
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	var fcard: PanelContainer = menu._inset(fv)
	fcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fcard.size_flags_stretch_ratio = 1.4
	cols.add_child(fcard)
	fv.add_child(UITheme.title("Friends", 30))
	var addrow := HBoxContainer.new()
	addrow.add_theme_constant_override("separation", 8)
	fv.add_child(addrow)
	var uid_edit := LineEdit.new()
	uid_edit.placeholder_text = "Friend's UID (9 digits)"
	uid_edit.max_length = 11
	uid_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uid_edit.custom_minimum_size = Vector2(0, 38)
	addrow.add_child(uid_edit)
	var addb: Button = menu._btn("Add Friend", Vector2(140, 38), 16)
	var add_fn := func(_t = ""):
		var err: String = Global.net.add_friend(uid_edit.text)
		if err != "":
			_show_toast(err)
		else:
			_show_toast("Friend request sent")
			uid_edit.text = ""
	addb.pressed.connect(add_fn)
	uid_edit.text_submitted.connect(add_fn)
	addrow.add_child(addb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fv.add_child(scroll)
	_friends_box = VBoxContainer.new()
	_friends_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friends_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_friends_box)
	# right: rooms
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	var rcard: PanelContainer = menu._inset(rv)
	rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rcard)
	rv.add_child(UITheme.title("Custom Room", 30))
	var info: Label = menu._label("Play with friends: up to 8 people, 4 vs 4. Empty places are filled with bots.", 16, Color(0.86, 0.9, 1.0))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(info)
	var create: Button = menu._btn("Create Room", Vector2(300, 56), 22)
	create.pressed.connect(func():
		if not Global.net.is_online():
			_show_toast("Not connected yet")
			return
		Global.net.create_room())
	var cc := CenterContainer.new()
	cc.add_child(create)
	rv.add_child(cc)
	rv.add_child(menu._label("or join a friend's room with its code", 16, Color(0.8, 0.85, 0.95)))
	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 8)
	jrow.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_child(jrow)
	var code_edit := LineEdit.new()
	code_edit.placeholder_text = "CODE"
	code_edit.max_length = 5
	code_edit.custom_minimum_size = Vector2(140, 44)
	code_edit.add_theme_font_size_override("font_size", 22)
	code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	jrow.add_child(code_edit)
	var joinb: Button = menu._btn("Join", Vector2(110, 44), 20)
	var join_fn := func(_t = ""):
		if code_edit.text.strip_edges().length() != 5:
			_show_toast("A room code has 5 letters")
			return
		Global.net.join_room(code_edit.text)
	joinb.pressed.connect(join_fn)
	code_edit.text_submitted.connect(join_fn)
	jrow.add_child(joinb)
	var note: Label = menu._label("There is no chat. Players only see your name and UID. Only add people you know.", 14, Color(0.7, 0.74, 0.82))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	rv.add_child(note)

func _fill_friends() -> void:
	if not is_instance_valid(_friends_box):
		return
	for c in _friends_box.get_children():
		c.queue_free()
	var net: Net = Global.net
	for f in net.incoming:
		_friends_box.add_child(_row("%s wants to be friends" % net.incoming[f], _spaced(f), Color(1.0, 0.85, 0.5), [
			["Accept", func(): net.accept(f)], ["No", func(): net.decline(f)]]))
	for inv in net.invites:
		var code: String = inv["code"]
		_friends_box.add_child(_row("%s invited you" % inv["name"], "Room " + code, Color(0.6, 0.9, 1.0), [
			["Join", func(): net.join_room(code)]]))
	var ids: Array = net.friends.keys()
	# online friends first, then by name
	ids.sort_custom(func(a, b):
		var oa: bool = net.presence.get(a, {}).get("online", false)
		var ob: bool = net.presence.get(b, {}).get("online", false)
		if oa != ob:
			return oa
		return str(net.friends[a]).nocasecmp_to(str(net.friends[b])) < 0)
	for f in ids:
		var pr: Dictionary = net.presence.get(f, {})
		var on: bool = pr.get("online", false)
		var sub := "Offline"
		if on:
			sub = "In a match" if pr.get("in_match", false) else ("In a room" if str(pr.get("room", "")) != "" else "Online")
		var acts: Array = []
		var room_code := str(pr.get("room", ""))
		if on and room_code != "" and not pr.get("in_match", false):
			acts.append(["Join", func(): net.join_room(room_code)])
		acts.append(["Remove", func(): _confirm_remove(f)])
		_friends_box.add_child(_row(str(net.friends[f]), _spaced(f) + "  -  " + sub, Color(0.5, 1.0, 0.6) if on else Color(0.6, 0.62, 0.68), acts))
	for f in net.outgoing:
		_friends_box.add_child(_row("Request sent", _spaced(f) + "  -  waiting for them to accept", Color(0.75, 0.78, 0.85), [
			["Cancel", func(): net.cancel_request(f)]]))
	if _friends_box.get_child_count() == 0:
		var l: Label = menu._label("No friends yet. Send your UID to a friend, or type theirs above.", 16, Color(0.75, 0.78, 0.85))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_friends_box.add_child(l)

func _confirm_remove(f: String) -> void:
	var d := ConfirmationDialog.new()
	d.dialog_text = "Remove %s from your friends?" % str(Global.net.friends.get(f, f))
	d.ok_button_text = "Remove"
	d.confirmed.connect(func(): Global.net.remove_friend(f))
	add_child(d)
	d.popup_centered()

## One line in a list: a coloured dot, a name, a smaller line under it, and buttons.
func _row(title: String, sub: String, dot: Color, actions: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var d := ColorRect.new()
	d.color = dot
	d.custom_minimum_size = Vector2(10, 10)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	var t: Label = menu._label(title, 18)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(t)
	var s: Label = menu._label(sub, 13, Color(0.72, 0.76, 0.84))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tv.add_child(s)
	h.add_child(tv)
	for a in actions:
		var b: Button = menu._btn(a[0], Vector2(86, 34), 15)
		b.pressed.connect(a[1])
		h.add_child(b)
	return h

# ------------------------------------------------------------------ room page
var _pick_box: HBoxContainer
var _pick_opt: OptionButton
var _diff_box: HBoxContainer
var _start_btn: Button
var _invite_box: VBoxContainer
var _code_label: Label

func _build_room_page() -> void:
	_pick_role = ""
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 12)
	_body.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	_code_label = UITheme.title("", 36)
	top.add_child(_code_label)
	var copy: Button = menu._btn("Copy code", Vector2(130, 38), 16)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(str(Global.net.room.get("code", "")))
		_show_toast("Room code copied"))
	top.add_child(copy)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(menu._label("Bots:", 18, Color(0.86, 0.9, 1.0)))
	_diff_box = HBoxContainer.new()
	_diff_box.add_theme_constant_override("separation", 6)
	top.add_child(_diff_box)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 16)
	v.add_child(mid)
	_room_box = VBoxContainer.new()
	_room_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_box.size_flags_stretch_ratio = 2.2
	_room_box.add_theme_constant_override("separation", 10)
	mid.add_child(_room_box)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	var icard: PanelContainer = menu._inset(iv)
	icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(icard)
	iv.add_child(UITheme.title("Invite friends", 24))
	var isc := ScrollContainer.new()
	isc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	isc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	iv.add_child(isc)
	_invite_box = VBoxContainer.new()
	_invite_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	isc.add_child(_invite_box)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)
	var leave: Button = menu._btn("Leave Room", Vector2(170, 52), 18)
	leave.pressed.connect(func(): Global.net.leave_room())
	bottom.add_child(leave)
	_pick_box = HBoxContainer.new()
	_pick_box.add_theme_constant_override("separation", 8)
	_pick_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_child(_pick_box)
	_pick_box.add_child(menu._label("Your Protector:", 18, Color(0.86, 0.9, 1.0)))
	_pick_opt = OptionButton.new()
	_pick_opt.custom_minimum_size = Vector2(240, 44)
	_pick_opt.add_theme_font_size_override("font_size", 18)
	_pick_opt.item_selected.connect(func(i): _send_pick(str(_pick_opt.get_item_metadata(i))))
	_pick_box.add_child(_pick_opt)
	_start_btn = menu._btn("START MATCH", Vector2(240, 52), 22)
	_start_btn.pressed.connect(_start_pressed)
	bottom.add_child(_start_btn)

func _fill_room() -> void:
	var net: Net = Global.net
	var r: Dictionary = net.room
	if r.is_empty() or not is_instance_valid(_room_box):
		return
	_code_label.text = "Room  " + str(r["code"])
	var slots: Array = r["slots"]
	var me := net.my_slot()
	var host := net.is_host()
	# the two teams side by side
	for c in _room_box.get_children():
		c.queue_free()
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 14)
	teams.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_room_box.add_child(teams)
	for t in [0, 1]:
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 8)
		var card: PanelContainer = menu._card_frame(tv, Global.team_color(t))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		teams.add_child(card)
		tv.add_child(UITheme.title(Global.team_name(t) + " team", 26, Global.team_color(t).lightened(0.3)))
		for i in slots.size():
			var s: Dictionary = slots[i]
			if int(s["team"]) != t:
				continue
			tv.add_child(_slot_row(i, s, me, host, str(r["host"])))
	# bot level: the host chooses
	for c in _diff_box.get_children():
		c.queue_free()
	for d in Global.DIFFICULTY_NAMES.size():
		var b: Button = menu._btn(Global.DIFFICULTY_NAMES[d], Vector2(96, 36), 15)
		b.toggle_mode = true
		b.button_pressed = int(r.get("difficulty", 1)) == d
		b.disabled = not host
		var dd: int = d
		b.pressed.connect(func(): net.send({"t": "room_difficulty", "difficulty": dd}))
		_diff_box.add_child(b)
	# your Protector list (for your slot's role); pick one straight away so you're ready
	if me >= 0:
		var role := str(slots[me]["role"])
		var mine := str(slots[me]["pid"])
		if role != _pick_role:
			_pick_role = role
			_pick_opt.clear()
			for id in Protectors.for_role_sorted(role):
				_pick_opt.add_item(str(Protectors.LIST[id]["name"]))
				_pick_opt.set_item_metadata(_pick_opt.item_count - 1, id)
			var want: String = Global.player_protector if Protectors.LIST.has(Global.player_protector) and role in Protectors.roles_of(Global.player_protector) else Protectors.for_role_sorted(role)[0]
			if mine == "" or not role in Protectors.roles_of(mine):
				_send_pick(want)
				mine = want
		for i in _pick_opt.item_count:
			if str(_pick_opt.get_item_metadata(i)) == mine:
				_pick_opt.select(i)
	# start: only the host, once everyone has a Protector
	var all_ready := true
	for s in slots:
		if str(s["uid"]) != "" and not s["ready"]:
			all_ready = false
	_start_btn.visible = host
	_start_btn.disabled = not all_ready
	_start_btn.tooltip_text = "" if all_ready else "Waiting for everyone to pick a Protector"
	# invite list: online friends who aren't here
	for c in _invite_box.get_children():
		c.queue_free()
	var here: Array = slots.map(func(s): return str(s["uid"]))
	var any := false
	for f in net.friends:
		var pr: Dictionary = net.presence.get(f, {})
		if not pr.get("online", false) or f in here:
			continue
		any = true
		var ff: String = f
		_invite_box.add_child(_row(str(net.friends[f]), "Online", Color(0.5, 1.0, 0.6), [["Invite", func(): net.invite(ff)]]))
	if not any:
		var l: Label = menu._label("No friends online right now. Share the room code instead.", 15, Color(0.75, 0.78, 0.85))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_invite_box.add_child(l)

func _slot_row(i: int, s: Dictionary, me: int, host: bool, host_uid: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.custom_minimum_size = Vector2(0, 52)
	var role: Label = menu._label(str(Global.ROLE_INFO[s["role"]]["name"]), 16, Color(0.8, 0.84, 0.92))
	role.custom_minimum_size = Vector2(96, 0)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(role)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	h.add_child(tv)
	var uid := str(s["uid"])
	if uid == "":
		var bot: Label = menu._label("Bot", 18, Color(0.6, 0.63, 0.7))
		bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(bot)
		var move: Button = menu._btn("Move here", Vector2(110, 34), 14)
		move.pressed.connect(func(): Global.net.send({"t": "room_slot", "slot": i}))
		h.add_child(move)
	else:
		var nm := str(s["name"]) + ("  (you)" if i == me else "") + ("  - host" if uid == host_uid else "")
		var n: Label = menu._label(nm, 18, UITheme.GOLD_BRIGHT if i == me else Color(1, 1, 1))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(n)
		var pid := str(s["pid"])
		var pk: Label = menu._label(str(Protectors.LIST[pid]["name"]) if Protectors.LIST.has(pid) else "picking...", 14, Color(0.72, 0.76, 0.84))
		pk.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(pk)
		if host and i != me:
			var kick: Button = menu._btn("Remove", Vector2(90, 34), 14)
			kick.pressed.connect(func(): Global.net.send({"t": "room_kick", "slot": i}))
			h.add_child(kick)
	return h

func _send_pick(pid: String) -> void:
	var role := _pick_role
	Global.player_protector = pid
	Global.net.send({"t": "room_pick", "pid": pid, "skin": Global.equipped_skin(pid),
		"spells": Loadout.spells_for(pid, role), "build": Loadout.build_for(pid, role), "auto_level": Global.auto_level})

## The host picks the bots for the empty places (no Protector twice on a team) and starts.
func _start_pressed() -> void:
	var slots: Array = Global.net.room.get("slots", [])
	var used := [[], []]
	for s in slots:
		if str(s["uid"]) != "":
			used[int(s["team"])].append(str(s["pid"]))
	var bots: Array = []
	for s in slots:
		if str(s["uid"]) != "":
			bots.append({})
			continue
		var t := int(s["team"])
		var options: Array = Protectors.for_role(str(s["role"])).filter(func(id): return not id in used[t])
		if options.is_empty():
			options = Protectors.for_role(str(s["role"]))
		var pid: String = options[randi() % options.size()]
		used[t].append(pid)
		var sk := ""
		if randf() < 0.25:
			sk = str(Skins.for_hero(pid).get("id", ""))
		bots.append({"pid": pid, "skin": sk})
	Global.net.send({"t": "room_start", "bots": bots})
