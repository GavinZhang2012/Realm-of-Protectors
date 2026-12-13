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
var auto_buy := false      # buy the next recommended item automatically
var autotest := false
var result := {}
var shot_path := ""        # --shot=<file.png>: save a screenshot after shot_time game-seconds, then quit
var shot_time := 40.0
var start_now := false     # --play: skip the menu
var debug_lanes := false  # --lanes: print how far each lane has pushed (autotest)
var uitest := false        # --uitest: scripted test of the player controls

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
	for a in args:
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
			start_now = true
		if a.begins_with("--shot-time="):
			shot_time = float(a.substr(12))
		if a.begins_with("--role="):
			player_role = a.substr(7)
		if a.begins_with("--protector="):
			player_protector = a.substr(12)

func team_name(t: int) -> String:
	return "Azure" if t == BLUE else ("Crimson" if t == RED else "Neutral")

func team_color(t: int) -> Color:
	if t == BLUE:
		return Color(0.25, 0.55, 1.0)
	if t == RED:
		return Color(1.0, 0.3, 0.3)
	return Color(0.9, 0.8, 0.3)
