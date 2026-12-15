class_name Records
## v1.5: your player records - match history, lifetime stats, honors (achievements) and
## Protector mastery. Saved in user://records.cfg (the admin copy uses its own file).
## A finished real match (not Test Mode, guides or bot tests) is added by Records.record_match.

const MAX_HISTORY := 50

## Honors: [id, name, description, coins]. Unlocked by `_check_honors` after each match.
const HONORS := [
	["first_win", "First Victory", "Win your first match.", 50],
	["games_25", "Regular", "Play 25 matches.", 100],
	["wins_10", "Seasoned Protector", "Win 10 matches.", 100],
	["wins_50", "Champion of the Realm", "Win 50 matches.", 300],
	["mvp_1", "Most Valuable", "Be the MVP of a match.", 50],
	["mvp_10", "Shining Star", "Be the MVP 10 times.", 200],
	["first_blood", "First Blood", "Draw first blood in a match.", 30],
	["double", "Double Trouble", "Get a Double Kill.", 30],
	["triple", "Triple Threat", "Get a Triple Kill.", 80],
	["quadra", "Quadra Kill", "Defeat all 4 enemies within moments of each other.", 150],
	["ace", "Clean Sweep", "Your team wipes out the whole enemy team (Ace).", 60],
	["legendary", "Legendary", "Get 7 kills in a row without dying.", 150],
	["deathless", "Untouchable", "Win a match without dying.", 100],
	["heavy_hitter", "Heavy Hitter", "Deal 20,000 damage to Protectors in one match.", 100],
	["treasure", "Treasure Hunter", "Earn 10,000 gold in one match.", 80],
	["quick_win", "Lightning Strike", "Win a match in under 8 minutes.", 100],
	["hard_win", "Against the Odds", "Win a match on Hard.", 150],
	["all_roles", "Jack of All Roles", "Win a match in every role.", 150],
	["devoted", "Devoted", "Play 10 matches with one Protector.", 80],
	["siege", "Siege Master", "Your teams destroy 50 towers in total.", 100],
]

## Protector mastery tiers: [name, matches needed, wins needed, colour].
const MASTERY := [
	["Novice", 0, 0, Color(0.6, 0.62, 0.68)],
	["Bronze", 3, 0, Color(0.8, 0.5, 0.3)],
	["Silver", 5, 3, Color(0.78, 0.82, 0.9)],
	["Gold", 10, 8, Color(1.0, 0.82, 0.35)],
	["Legend", 20, 15, Color(1.0, 0.45, 0.85)],
]

static var data: Dictionary = {}

static func path() -> String:
	return "user://records_admin.cfg" if Global.admin else "user://records.cfg"

static func _blank() -> Dictionary:
	return {"name": "Protector", "history": [], "honors": {}, "stats": {}, "mastery": {}}

static func load_records() -> void:
	data = _blank()
	var c := ConfigFile.new()
	if c.load(path()) == OK:
		for k in data:
			data[k] = c.get_value("records", k, data[k])

static func save_records() -> void:
	if (Global.autotest and not (Global.record_test and Global.admin)) or Global.passivetest or Global.uitest:
		return   # tests never touch your records
	var c := ConfigFile.new()
	for k in data:
		c.set_value("records", k, data[k])
	c.save(path())

static func ensure() -> void:
	if data.is_empty():
		load_records()

static func stat(key: String) -> int:
	ensure()
	return int(data["stats"].get(key, 0))

static func _add(key: String, n := 1) -> void:
	data["stats"][key] = stat(key) + n

static func history() -> Array:
	ensure()
	return data["history"]

static func has_honor(id: String) -> bool:
	ensure()
	return data["honors"].has(id)

static func player_name() -> String:
	ensure()
	return str(data.get("name", "Protector"))

static func set_player_name(n: String) -> void:
	ensure()
	n = n.strip_edges().left(18)
	data["name"] = n if n != "" else "Protector"
	save_records()

## Account level from experience: every match gives 100 XP (+60 for a win, +40 for MVP).
static func level() -> int:
	return 1 + int(sqrt(stat("xp") / 150.0))

static func level_progress() -> float:
	var l := level() - 1
	var lo := l * l * 150.0
	var hi := (l + 1) * (l + 1) * 150.0
	return clampf((stat("xp") - lo) / (hi - lo), 0.0, 1.0)

static func mastery_of(pid: String) -> Dictionary:
	ensure()
	return data["mastery"].get(pid, {"games": 0, "wins": 0})

static func mastery_tier(pid: String) -> int:
	var m := mastery_of(pid)
	var tier := 0
	for i in MASTERY.size():
		if int(m["games"]) >= int(MASTERY[i][1]) and int(m["wins"]) >= int(MASTERY[i][2]):
			tier = i
	return tier

## A performance score (about 2 to 15) for one player row of a match, and MVP picks.
static func score_row(r: Dictionary, team_tot: Dictionary, team_kills: int, won: bool) -> float:
	var kp := float(r["k"] + r["a"]) / maxf(1.0, team_kills)
	var s := 3.0 + kp * 4.0 + float(r["k"]) * 0.35 - float(r["d"]) * 0.45
	s += float(r["dmg"]) / maxf(1.0, team_tot["dmg"]) * 5.0
	s += float(r["gold"]) / maxf(1.0, team_tot["gold"]) * 2.0
	s += float(r["taken"]) / maxf(1.0, team_tot["taken"]) * 2.0
	s += float(r["tower"]) / maxf(1.0, team_tot["tower"]) * 1.5
	if won:
		s += 1.0
	return clampf(s, 1.0, 16.0)

## Builds the match summary from a finished game (also used for the result screen).
static func summarize(g) -> Dictionary:
	var p = g.player
	var won: bool = g.winner == p.team
	var rows: Array = []
	var tot := [{"dmg": 0.0, "gold": 0.0, "taken": 0.0, "tower": 0.0}, {"dmg": 0.0, "gold": 0.0, "taken": 0.0, "tower": 0.0}]
	for h in g.heroes:
		var r := {"pid": h.pid, "name": h.display_name, "team": h.team, "role": h.role, "skin": str(h.skin.get("id", "")),
			"player": h == p, "lvl": h.level, "k": h.kills, "d": h.deaths, "a": h.assists, "cs": h.cs,
			"gold": int(h.total_gold), "dmg": int(h.st_hero), "taken": int(h.st_taken), "tower": int(h.st_struct),
			"items": h.items.duplicate(), "multi": h.best_multi, "streak": h.best_streak, "fb": h.got_first_blood}
		rows.append(r)
		for k in ["dmg", "gold", "taken", "tower"]:
			tot[h.team][k] += float(r[k])
	var mvp := [-1, -1]
	var best := [-1.0, -1.0]
	for i in rows.size():
		var r: Dictionary = rows[i]
		var t: int = r["team"]
		r["score"] = snappedf(score_row(r, tot[t], g.team_kills[t], g.winner == t), 0.1)
		if r["score"] > best[t]:
			best[t] = r["score"]
			mvp[t] = i
	for i in rows.size():
		rows[i]["mvp"] = i == mvp[g.winner] if g.winner >= 0 else false
		rows[i]["svp"] = g.winner >= 0 and i == mvp[1 - g.winner]   # best on the losing team
	var me: Dictionary = {}
	for r in rows:
		if r["player"]:
			me = r
	return {"date": Time.get_datetime_string_from_system(false, true), "time": g.time, "win": won,
		"team": p.team, "difficulty": Global.difficulty, "kills": g.team_kills.duplicate(), "towers": g.team_towers.duplicate(),
		"aces": g.team_aces.duplicate(), "pid": p.pid, "role": p.role, "rows": rows, "me": me, "surrender": g.surrendered}

## Records a finished real match. Returns the summary plus "new_honors" (each [id, name, coins])
## and "xp" gained. Test Mode, guides and bot tests are not recorded (only summarised).
static func record_match(g) -> Dictionary:
	ensure()
	var m := summarize(g)
	m["new_honors"] = []
	m["xp"] = 0
	m["missions_done"] = []
	if Global.practice or (Global.autotest and not (Global.record_test and Global.admin)) or Global.passivetest or g.player == null:
		return m
	var me: Dictionary = m["me"]
	var won: bool = m["win"]
	_add("games")
	if won:
		_add("wins")
		_add("wins_" + str(m["role"]))
	if me.get("mvp", false):
		_add("mvp")
	for k in ["k", "d", "a"]:
		_add("total_" + k, int(me[k]))
	_add("total_gold", int(me["gold"]))
	_add("total_dmg", int(me["dmg"]))
	_add("towers_team", int(m["towers"][m["team"]]))
	_add("games_" + str(m["role"]))
	var xp := 100 + (60 if won else 0) + (40 if me.get("mvp", false) else 0)
	_add("xp", xp)
	m["xp"] = xp
	var ms: Dictionary = mastery_of(str(m["pid"])).duplicate()
	ms["games"] = int(ms["games"]) + 1
	ms["wins"] = int(ms["wins"]) + (1 if won else 0)
	data["mastery"][m["pid"]] = ms
	if Global.ranked:
		m["ranked"] = true
		m["rank"] = _ranked_result(m)
	m["missions_done"] = _progress_missions(m)
	var hist: Array = data["history"]
	var stored := m.duplicate(true)
	stored.erase("new_honors")
	hist.push_front(stored)
	while hist.size() > MAX_HISTORY:
		hist.pop_back()
	m["new_honors"] = _check_honors(m)
	save_records()
	return m

static func _check_honors(m: Dictionary) -> Array:
	var me: Dictionary = m["me"]
	var won: bool = m["win"]
	var most := 0
	for pid in data["mastery"]:
		most = maxi(most, int(data["mastery"][pid]["games"]))
	var all_roles := true
	for r in Global.ROLES:
		if stat("wins_" + r) == 0:
			all_roles = false
	var cond := {
		"first_win": stat("wins") >= 1, "games_25": stat("games") >= 25, "wins_10": stat("wins") >= 10,
		"wins_50": stat("wins") >= 50, "mvp_1": stat("mvp") >= 1, "mvp_10": stat("mvp") >= 10,
		"first_blood": me.get("fb", false), "double": int(me["multi"]) >= 2, "triple": int(me["multi"]) >= 3,
		"quadra": int(me["multi"]) >= 4, "ace": int(m["aces"][m["team"]]) >= 1, "legendary": int(me["streak"]) >= 7,
		"deathless": won and int(me["d"]) == 0, "heavy_hitter": int(me["dmg"]) >= 20000, "treasure": int(me["gold"]) >= 10000,
		"quick_win": won and float(m["time"]) < 480.0, "hard_win": won and int(m["difficulty"]) == 2,
		"all_roles": all_roles, "devoted": most >= 10, "siege": stat("towers_team") >= 50}
	var out: Array = []
	for h in HONORS:
		if not has_honor(h[0]) and cond.get(h[0], false):
			data["honors"][h[0]] = m["date"]
			out.append([h[0], h[1], h[3]])
			if not Global.admin:
				Global.coins += int(h[3])
	if not out.is_empty():
		Global.save_profile()
	return out

# ------------------------------------------------------------------ v1.5 ranked
## Ranked: 5 stars per tier (Mythic has no cap). Win +1 star (+1 more as MVP); lose -1 star,
## unless you were the SVP (star protected). Bot difficulty follows your tier.
const RANKS := [
	["Bronze", Color(0.8, 0.5, 0.3)], ["Silver", Color(0.78, 0.82, 0.9)], ["Gold", Color(1.0, 0.82, 0.35)],
	["Platinum", Color(0.45, 0.9, 0.85)], ["Diamond", Color(0.55, 0.7, 1.0)], ["Master", Color(0.8, 0.5, 1.0)],
	["Mythic", Color(1.0, 0.4, 0.5)],
]
const STARS_PER_TIER := 5

static func rank_stars() -> int:
	return stat("rank_stars")

static func rank_tier(stars := -1) -> int:
	if stars < 0:
		stars = rank_stars()
	return mini(stars / STARS_PER_TIER, RANKS.size() - 1)

static func rank_text(stars := -1) -> String:
	if stars < 0:
		stars = rank_stars()
	var t := rank_tier(stars)
	if t == RANKS.size() - 1:
		return "%s  %d stars" % [RANKS[t][0], stars - t * STARS_PER_TIER]
	var s := stars - t * STARS_PER_TIER
	return "%s  %s" % [RANKS[t][0], "★".repeat(s) + "☆".repeat(STARS_PER_TIER - s)]

static func rank_color(stars := -1) -> Color:
	return RANKS[rank_tier(stars)][1]

## Easy for Bronze / Silver, Normal for Gold / Platinum, Hard from Diamond up.
static func ranked_difficulty() -> int:
	var t := rank_tier()
	return 0 if t <= 1 else (1 if t <= 3 else 2)

static func _ranked_result(m: Dictionary) -> Dictionary:
	var me: Dictionary = m["me"]
	var before := rank_stars()
	var delta := 0
	var note := ""
	if m["win"]:
		delta = 1
		if me.get("mvp", false):
			delta = 2
			note = "MVP bonus star"
		_add("ranked_wins")
	elif me.get("svp", false):
		note = "Star protected (SVP)"
	else:
		delta = -1 if before > 0 else 0
	_add("ranked_games")
	data["stats"]["rank_stars"] = maxi(0, before + delta)
	data["stats"]["best_rank"] = maxi(stat("best_rank"), rank_stars())
	var promo := ""
	if rank_tier(rank_stars()) > rank_tier(before):
		promo = "Promoted to %s!" % RANKS[rank_tier(rank_stars())][0]
	elif rank_tier(rank_stars()) < rank_tier(before):
		promo = "Dropped to %s" % RANKS[rank_tier(rank_stars())][0]
	return {"before": before, "after": rank_stars(), "delta": delta, "note": note, "promo": promo}

# ------------------------------------------------------------------ v1.5 daily missions
## [id, text, what it counts, goal, coins]. Three are picked each day (the same three all day).
const MISSIONS := [
	["play2", "Play 2 matches", "games", 2, 40],
	["win1", "Win a match", "wins", 1, 50],
	["kills8", "Get 8 kills", "k", 8, 40],
	["assists10", "Get 10 assists", "a", 10, 40],
	["dmg15k", "Deal 15,000 damage to Protectors", "dmg", 15000, 50],
	["gold12k", "Earn 12,000 gold", "gold", 12000, 40],
	["cs100", "Last-hit 100 minions or monsters", "cs", 100, 40],
	["towers3", "Your team destroys 3 towers", "towers", 3, 40],
	["mvp1", "Be the MVP of a match", "mvp", 1, 60],
	["ranked1", "Win a Ranked match", "ranked_win", 1, 70],
]

static func _mission(id: String) -> Array:
	for ms in MISSIONS:
		if ms[0] == id:
			return ms
	return []

## Today's missions (picked fresh when the date changes).
static func daily() -> Dictionary:
	ensure()
	var today := Time.get_date_string_from_system()
	var d: Dictionary = data.get("daily", {})
	if d.get("date", "") != today:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(today)
		var ids: Array = []
		for ms in MISSIONS:
			ids.append(ms[0])
		var pick: Array = []
		while pick.size() < 3:
			var id: String = ids[rng.randi() % ids.size()]
			if not id in pick:
				pick.append(id)
		d = {"date": today, "ids": pick, "prog": {}, "done": []}
		data["daily"] = d
	return d

## [{id, text, goal, prog, coins, done}] for the UI.
static func daily_list() -> Array:
	var d := daily()
	var out: Array = []
	for id in d["ids"]:
		var ms := _mission(id)
		if ms.is_empty():
			continue
		out.append({"id": id, "text": ms[1], "goal": int(ms[3]), "prog": mini(int(d["prog"].get(id, 0)), int(ms[3])),
			"coins": int(ms[4]), "done": id in d["done"]})
	return out

static func _progress_missions(m: Dictionary) -> Array:
	var d := daily()
	var me: Dictionary = m["me"]
	var vals := {"games": 1, "wins": 1 if m["win"] else 0, "k": int(me["k"]), "a": int(me["a"]), "dmg": int(me["dmg"]),
		"gold": int(me["gold"]), "cs": int(me["cs"]), "towers": int(m["towers"][m["team"]]), "mvp": 1 if me.get("mvp", false) else 0,
		"ranked_win": 1 if (m.get("ranked", false) and m["win"]) else 0}
	var out: Array = []
	for id in d["ids"]:
		if id in d["done"]:
			continue
		var ms := _mission(id)
		if ms.is_empty():
			continue
		var p: int = int(d["prog"].get(id, 0)) + int(vals.get(ms[2], 0))
		d["prog"][id] = p
		if p >= int(ms[3]):
			d["done"].append(id)
			out.append([ms[1], int(ms[4])])
			if not Global.admin:
				Global.coins += int(ms[4])
	if not out.is_empty():
		Global.save_profile()
	return out
