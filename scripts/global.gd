extends Node
## Autoload "Global": settings chosen in the menu, shared constants.

const BLUE := 0
const RED := 1
const NEUTRAL := 2

const ROLES := ["vanguard", "arcanist", "stalker", "ranger"]
const ROLE_INFO := {
	"vanguard": {"name": "Vanguard", "lane": "top", "lane_name": "Clash Lane (top)",
		"desc": "Fighters and tanks. Stands at the front, soaks damage and starts fights."},
	"arcanist": {"name": "Arcanist", "lane": "mid", "lane_name": "Mid Lane",
		"desc": "Witches and mages. Big spell damage from a safe distance."},
	"stalker": {"name": "Stalker", "lane": "jungle", "lane_name": "Jungle",
		"desc": "Hunts jungle monsters, ambushes lanes and takes objectives. Gets Smite and moves faster in the jungle."},
	"ranger": {"name": "Ranger", "lane": "bot", "lane_name": "Gold Lane (bottom)",
		"desc": "Marksmen. Fragile, but deal huge, steady damage once they have items."},
}
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]

var player_role := "vanguard"
var player_protector := "brakka"
var difficulty := 1
var auto_level := false
var shadows := true
# v1.6: the browser version (Web export). It has no threads, no Quit, starts in the page (a browser
# only allows fullscreen after a click or key press) and starts on Medium graphics.
var is_web := OS.has_feature("web")
var quality := 1 if is_web else 2   # graphics: 0 Low, 1 Medium, 2 High  (--quality=N)
const QUALITY_NAMES := ["Low (fastest)", "Medium", "High (best looking)"]
# v1.5 publishing: how the window shows (F11 switches). Fullscreen by default in the released game.
const DISPLAY_NAMES := ["Windowed", "Fullscreen"]
var display_mode := 0 if (OS.is_debug_build() or OS.has_feature("web")) else 1
var auto_buy := false      # buy the next recommended item automatically
var show_range := true     # v1.5: a ring under your Protector showing basic attack range
var ui_font: Font          # clean UI font (Segoe UI on Windows)
var title_font: Font       # fantasy serif for titles
var autotest := false
var result := {}
var lineup: Array = []          # v1.5: both teams picked on the menu (see Protectors.pick_lineup)
var net: Net                    # v1.6: the online server connection (scripts/net/net.gd)
var online := false             # v1.6: this match is an online custom-room match
var online_match: Dictionary = {}   # v1.6: the server's match_start message (seed, lineup, difficulty)
var menu_goto := ""             # v1.5: what the menu opens after a match ("replay", "history")
var ranked := false            # v1.5: Ranked match (stars, difficulty from your rank)
var end_at := 0.0
var endshot := ""
var record_test := false
var shot_path := ""        # --shot=<file.png>: save a screenshot after shot_time game-seconds, then quit
var shot_time := 40.0
var shot_at := Vector3.ZERO       # --shot-at=x,z: start the player there (for screenshots)
var shot_at_set := false
var start_now := false     # --play: skip the menu
var debug_lanes := false  # --lanes: print how far each lane has pushed (autotest)
var uitest := false        # --uitest: scripted test of the player controls
var practice := false      # Test Mode (v0.7): your Protector vs. dummies that cannot move  (--practice)
var guide_step: int = 0   # v1.5: start the guide at this chapter (--guide-step=N, for screenshots)
var guide := ""          # v1.1: Hero Guide for this Protector id (Test Mode plays it)  (--guide=id)
var passivetest := false   # --passivetest: scripted check of every Protector passive (runs in Test Mode)
var sfx: Sfx               # sound effects player (scripts/audio/sfx.gd); --mute silences it
var music: Music        # v1.5: background music (music/menu.ogg|mp3|wav, not in git)

# ------------------------------------------------------------------ v1.0 control settings
## Saved in user://settings.cfg. Movement: 0 = mouse (right-click), 1 = WASD keys (right-click still works).
## Ability keys preset: 0 = 1 2 3 4, 1 = Q W E R, 2 = Z X C V. Cast mode: 0 = hold to aim, release to cast;
## 1 = quick cast (casts on key press at the cursor).
var move_mode := 0
var key_preset := 0
var cast_mode := 0
var binds: Dictionary = {}
const KEY_PRESET_NAMES := ["1 2 3 4", "Q W E R", "Z X C V"]
const MOVE_MODE_NAMES := ["Mouse (right-click to move)", "WASD keys (+ right-click)"]
const CAST_MODE_NAMES := ["Hold to aim, release to cast", "Quick cast (cast on key press)"]
const ACTION_NAMES := {
	"ability1": "Ability 1", "ability2": "Ability 2", "ability3": "Ability 3", "ability4": "Ultimate",
	"spell1": "Summoner spell 1", "spell2": "Summoner spell 2",
	"move_up": "Move up (WASD mode)", "move_down": "Move down (WASD mode)",
	"move_left": "Move left (WASD mode)", "move_right": "Move right (WASD mode)",
	"attack_move": "Attack-move", "stop": "Stop", "recall": "Recall", "shop": "Shop",
	"buy": "Buy next item", "cam_lock": "Camera lock", "center": "Centre camera (hold)",
	"ping": "Signal (attack / gather / defend at the cursor)", "ping_retreat": "Signal: Retreat!",
}
const ACTION_ORDER := ["ability1", "ability2", "ability3", "ability4", "spell1", "spell2",
	"move_up", "move_left", "move_down", "move_right", "attack_move", "stop", "recall", "shop", "buy", "cam_lock", "center", "ping", "ping_retreat"]

## The default keys for a movement mode + ability-key preset, with clashes sorted out.
static func default_binds(mm: int, kp: int) -> Dictionary:
	var ab: Array = [[KEY_1, KEY_2, KEY_3, KEY_4], [KEY_Q, KEY_W, KEY_E, KEY_R], [KEY_Z, KEY_X, KEY_C, KEY_V]][kp]
	var d := {"spell1": KEY_D, "spell2": KEY_F, "attack_move": KEY_A, "stop": KEY_S,
		"move_up": KEY_W, "move_left": KEY_A, "move_down": KEY_S, "move_right": KEY_D,
		"recall": KEY_B, "shop": KEY_P, "buy": KEY_5, "cam_lock": KEY_Y, "center": KEY_SPACE,
		"ping": KEY_G, "ping_retreat": KEY_T}
	if mm == 1:
		# W A S D walk, so attack-move and stop move off them (left-click already attack-moves)
		d["attack_move"] = KEY_NONE
		d["stop"] = KEY_H
		if kp == 1:
			ab = [KEY_Q, KEY_E, KEY_R, KEY_F]     # W is "move up"
			d["spell1"] = KEY_1
			d["spell2"] = KEY_2
		else:
			d["spell1"] = KEY_Q
			d["spell2"] = KEY_E
	for i in 4:
		d["ability%d" % (i + 1)] = ab[i]
	return d

func reset_binds() -> void:
	binds = default_binds(move_mode, key_preset)

## Which action a key does right now ("" = none). Movement keys only count in WASD mode.
func action_of(k: int) -> String:
	if k == KEY_NONE:
		return ""
	for a in ACTION_ORDER:
		if binds.get(a, KEY_NONE) == k:
			if a.begins_with("move_") and move_mode != 1:
				continue
			return a
	return ""

func key_label(action: String) -> String:
	var k: int = binds.get(action, KEY_NONE)
	if k == KEY_NONE:
		return "-"
	if k == KEY_SPACE:
		return "Space"
	return OS.get_keycode_string(k)

## Assign a key; whichever action had it before gets this action's old key (no duplicates).
func rebind(action: String, k: int) -> void:
	var old: int = binds.get(action, KEY_NONE)
	for a in binds:
		if a != action and binds[a] == k:
			binds[a] = old
	binds[action] = k
	save_settings()

const SETTINGS_PATH := "user://settings.cfg"

func save_settings() -> void:
	if autotest or uitest or passivetest:
		return
	var c := ConfigFile.new()
	c.set_value("controls", "move_mode", move_mode)
	c.set_value("controls", "key_preset", key_preset)
	c.set_value("controls", "cast_mode", cast_mode)
	for a in binds:
		c.set_value("binds", a, binds[a])
	c.set_value("game", "quality", quality)
	c.set_value("game", "show_range", show_range)
	c.set_value("game", "display", display_mode)
	c.set_value("game", "volume", sfx.volume if sfx else 0.8)
	c.set_value("game", "music", music.level if music else 0.6)
	c.save(SETTINGS_PATH)

func load_settings() -> void:
	reset_binds()
	if autotest or uitest or passivetest or shot_path != "":
		return   # tests always use the default controls
	var c := ConfigFile.new()
	if c.load(SETTINGS_PATH) != OK:
		set_display(display_mode)   # first start: the default window mode
		return
	move_mode = int(c.get_value("controls", "move_mode", 0))
	key_preset = int(c.get_value("controls", "key_preset", 0))
	cast_mode = int(c.get_value("controls", "cast_mode", 0))
	reset_binds()
	for a in binds.keys():
		binds[a] = int(c.get_value("binds", a, binds[a]))
	var q_arg := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			q_arg = true
	if not q_arg:
		set_quality(int(c.get_value("game", "quality", quality)))
	show_range = bool(c.get_value("game", "show_range", true))
	if not (autotest or uitest or passivetest or shot_path != ""):
		set_display(int(c.get_value("game", "display", display_mode)))
	if sfx:
		sfx.volume = float(c.get_value("game", "volume", sfx.volume))
	if music:
		music.level = float(c.get_value("game", "music", music.level))

# ------------------------------------------------------------------ profile: coins and skins (v1.2)
## Coins are earned by winning matches and spent on skins in the Skin Shop. The admin copy of the
## game (run_game_admin.bat, --admin) has infinite coins, owns every skin and saves to its own file,
## so testing there never touches the real profile.
var admin := false
var coins: int = 0
var owned_skins: Array = []
var equipped_skins: Dictionary = {}   # protector id -> skin id ("" = default look)
var loadouts: Dictionary = {}       # v1.5: "pid@role" -> {spells, build} (see Loadout)
var cli_skin := ""
var effects_lab := false      # admin Effects Lab: Test Mode at max level with no cooldowns
var last_reward: int = 0              # coins from the last match (shown on the result screen)
const WIN_REWARD := [80, 120, 160]    # by difficulty (easy / normal / hard)

func profile_path() -> String:
	return "user://profile_admin.cfg" if admin else "user://profile.cfg"

func load_profile() -> void:
	coins = 0
	owned_skins = []
	equipped_skins = {}
	loadouts = {}
	if autotest or uitest or passivetest:
		return
	var c := ConfigFile.new()
	if c.load(profile_path()) == OK:
		coins = int(c.get_value("profile", "coins", 0))
		owned_skins = c.get_value("profile", "owned", [])
		equipped_skins = c.get_value("profile", "equipped", {})
		loadouts = c.get_value("profile", "loadouts", {})

func save_profile() -> void:
	if autotest or uitest or passivetest:
		return
	var c := ConfigFile.new()
	c.set_value("profile", "coins", coins)
	c.set_value("profile", "owned", owned_skins)
	c.set_value("profile", "equipped", equipped_skins)
	c.set_value("profile", "loadouts", loadouts)
	c.save(profile_path())

func owns_skin(id: String) -> bool:
	return id == "" or admin or id in owned_skins

func coins_text() -> String:
	return "Infinite" if admin else str(coins)

## Spend coins on a skin. Returns true when bought (or already owned).
func buy_skin(id: String) -> bool:
	if owns_skin(id):
		return true
	var sk := Skins.by_id(id)
	if sk.is_empty() or coins < int(sk["price"]):
		return false
	coins -= int(sk["price"])
	owned_skins.append(id)
	save_profile()
	return true

func equip_skin(pid: String, id: String) -> void:
	if not owns_skin(id):
		return
	equipped_skins[pid] = id
	save_profile()

func equipped_skin(pid: String) -> String:
	var id: String = equipped_skins.get(pid, "")
	return id if owns_skin(id) else ""

## Called when a real match ends. Only wins pay; Test Mode, guides and bot tests pay nothing.
func reward_match(won: bool) -> int:
	last_reward = 0
	if won and not practice and not autotest:
		last_reward = WIN_REWARD[clampi(difficulty, 0, 2)]
		if not admin:
			coins += last_reward
			save_profile()
	return last_reward

## v1.0: default camera zoom per role. Rangers and Arcanists see a bit further.
static func role_zoom(role: String) -> float:
	return 1.18 if role in ["ranger", "arcanist"] else 1.0

static func role_zoom_max(role: String) -> float:
	return 1.5 if role in ["ranger", "arcanist"] else 1.3

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		autotest = true
	if "--lanes" in args:
		debug_lanes = true
	if "--play" in args:
		start_now = true
	if "--uitest" in args:
		uitest = true
		start_now = true
		player_role = "arcanist"     # the UI test is written around Morwen (Heal on F, skillshot on 1)
		player_protector = "morwen"
	if "--admin" in args and OS.is_debug_build():
		admin = true   # v1.5: never in the published (release) game, so nobody gets free coins and skins
	if "--practice" in args:
		practice = true
		start_now = true
	if "--lab" in args:
		practice = true
		effects_lab = true
		start_now = true
	if "--passivetest" in args:
		practice = true
		passivetest = true
		start_now = true
	for a in args:
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
			start_now = true
		if a.begins_with("--end-at="):
			end_at = float(a.substr(9))      # v1.5 debug: end the match at this time (your team wins)
		if a.begins_with("--endshot="):
			endshot = a.substr(10)           # v1.5 debug: screenshot the match report, then quit
		if a == "--ranked":
			ranked = true                      # v1.5 debug: play a Ranked match
		if a == "--replay":
			menu_goto = "replay"              # v1.5 debug: start a match straight from the menu (loading screen)
		if a == "--record-test":
			record_test = true               # v1.5 debug: bot-test matches are recorded (admin file only)
		if a.begins_with("--shot-time="):
			shot_time = float(a.substr(12))
		if a.begins_with("--shot-at="):
			var xz := a.substr(10).split(",")
			shot_at = Vector3(float(xz[0]), 0, float(xz[1]))
			shot_at_set = true
		if a.begins_with("--role="):
			player_role = a.substr(7)
		if a.begins_with("--protector="):
			player_protector = a.substr(12)
		if a.begins_with("--skin="):
			cli_skin = a.substr(7)   # screenshots / testing: wear this skin without owning it
		if a.begins_with("--guide="):
			guide = a.substr(8)
			if Protectors.LIST.has(guide):
				practice = true
				start_now = true
				player_protector = guide
				player_role = Protectors.LIST[guide]["role"]
		if a.begins_with("--guide-step="):
			guide_step = int(a.substr(13))
		if a.begins_with("--quality="):
			quality = clampi(int(a.substr(10)), 0, 2)
	shadows = quality >= 1
	_setup_fonts()
	sfx = Sfx.new()
	add_child(sfx)
	music = Music.new()
	add_child(music)
	net = Net.new()   # v1.6 online (connects only when you open the Online screen)
	add_child(net)
	for a in args:
		if a.begins_with("--nettest="):
			add_child(load("res://scripts/net/net_test.gd").new())   # v1.6 debug: scripted online match
	load_settings()
	load_profile()
	if cli_skin != "":
		for sp in Skins.LIST:
			if Skins.LIST[sp]["id"] == cli_skin:
				equipped_skins[sp] = cli_skin
				if not owned_skins.has(cli_skin):
					owned_skins.append(cli_skin)
	if admin:
		DisplayServer.window_set_title("Realm of Protectors  -  ADMIN (infinite coins)")
	if "--mute" in args:
		sfx.muted = true

## Shorthand: Global.sound("hit", pos)
func sound(name: String, pos = null, vol_db := 0.0, pitch_var := 0.07, min_gap_ms := 45) -> void:
	if sfx:
		sfx.play(name, pos, vol_db, pitch_var, min_gap_ms)

func _setup_fonts() -> void:
	# v1.6: a browser can't use the PC's fonts, so symbols (rank stars, check marks) come from a
	# bundled font (Noto Sans Symbols 2, SIL Open Font License, fonts/OFL.txt)
	var symbols: Font = load("res://fonts/NotoSansSymbols2-Regular.ttf")
	var f := SystemFont.new()
	f.fallbacks = [symbols]
	f.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Helvetica", "Arial"])
	f.font_weight = 600
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	ui_font = f
	ThemeDB.fallback_font = f
	var t := SystemFont.new()
	t.fallbacks = [symbols]
	t.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Noto Serif"])
	t.font_weight = 700
	t.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	title_font = t

## v1.5: Windowed or Fullscreen.
func set_display(m: int) -> void:
	display_mode = clampi(m, 0, 1)
	if DisplayServer.get_name() == "headless":
		return
	if display_mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		_fit_window()

## v1.5b: a windowed game must fit the screen it is on (title bar and taskbar included), or the
## bottom of every menu falls off small or scaled screens. 16:9, as big as fits, centred.
func _fit_window() -> void:
	if is_web:
		return   # the game fills the browser page: the page sets the size
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot=") or a.begins_with("--menushot=") or a.begins_with("--wallpaper=") or a == "--uitest":
			return   # screenshots and tests ask for an exact size (--resolution)
	if "--write-movie" in OS.get_cmdline_args():
		return   # recording a video (Godot Movie Maker) at an exact --resolution
	var scr := DisplayServer.window_get_current_screen()
	var r := DisplayServer.screen_get_usable_rect(scr)
	var title_bar := 40
	var k := minf(r.size.x * 0.94 / 1600.0, (r.size.y - title_bar) * 0.94 / 900.0)
	var s := Vector2i(int(1600.0 * k), int(900.0 * k))
	DisplayServer.window_set_min_size(Vector2i(960, 540).min(s))
	DisplayServer.window_set_size(s)
	DisplayServer.window_set_position(r.position + Vector2i((r.size.x - s.x) / 2, title_bar + (r.size.y - title_bar - s.y) / 2))

## F11 switches Windowed / Fullscreen anywhere in the game.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		set_display(1 - display_mode)
		save_settings()

func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	shadows = quality >= 1

func team_name(t: int) -> String:
	return "Azure" if t == BLUE else ("Crimson" if t == RED else "Neutral")

func team_color(t: int) -> Color:
	if t == BLUE:
		return Color(0.25, 0.55, 1.0)
	if t == RED:
		return Color(1.0, 0.3, 0.3)
	return Color(0.9, 0.8, 0.3)
