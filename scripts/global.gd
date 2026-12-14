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
		"desc": "Hunts jungle monsters, ambushes lanes and takes objectives. Gets Smite."},
	"ranger": {"name": "Ranger", "lane": "bot", "lane_name": "Gold Lane (bottom)",
		"desc": "Marksmen. Fragile, but deal huge, steady damage once they have items."},
}
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]

var player_role := "arcanist"
var player_protector := "morwen"
var difficulty := 1
var auto_level := false
var shadows := true
var quality := 2           # graphics: 0 Low, 1 Medium, 2 High  (--quality=N)
const QUALITY_NAMES := ["Low (fastest)", "Medium", "High (best looking)"]
var auto_buy := false      # buy the next recommended item automatically
var ui_font: Font          # clean UI font (Segoe UI on Windows)
var title_font: Font       # fantasy serif for titles
var autotest := false
var result := {}
var shot_path := ""        # --shot=<file.png>: save a screenshot after shot_time game-seconds, then quit
var shot_time := 40.0
var shot_at := Vector3.ZERO       # --shot-at=x,z: start the player there (for screenshots)
var shot_at_set := false
var start_now := false     # --play: skip the menu
var debug_lanes := false  # --lanes: print how far each lane has pushed (autotest)
var uitest := false        # --uitest: scripted test of the player controls
var practice := false      # Test Mode (v0.7): your Protector vs. dummies that cannot move  (--practice)
var passivetest := false   # --passivetest: scripted check of every Protector passive (runs in Test Mode)
var sfx: Sfx               # sound effects player (scripts/audio/sfx.gd); --mute silences it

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
	if "--practice" in args:
		practice = true
		start_now = true
	if "--passivetest" in args:
		practice = true
		passivetest = true
		start_now = true
	for a in args:
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
			start_now = true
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
		if a.begins_with("--quality="):
			quality = clampi(int(a.substr(10)), 0, 2)
	shadows = quality >= 1
	_setup_fonts()
	sfx = Sfx.new()
	add_child(sfx)
	if "--mute" in args:
		sfx.muted = true

## Shorthand: Global.sound("hit", pos)
func sound(name: String, pos = null, vol_db := 0.0, pitch_var := 0.07, min_gap_ms := 45) -> void:
	if sfx:
		sfx.play(name, pos, vol_db, pitch_var, min_gap_ms)

func _setup_fonts() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Helvetica", "Arial"])
	f.font_weight = 600
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	ui_font = f
	ThemeDB.fallback_font = f
	var t := SystemFont.new()
	t.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Noto Serif"])
	t.font_weight = 700
	t.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	title_font = t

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
