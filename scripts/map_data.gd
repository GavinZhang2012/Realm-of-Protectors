class_name MapData
extends RefCounted
## Layout of the battlefield. Azure (blue) base is bottom-left, Crimson (red) top-right.
## The map is symmetric: the red side is the blue side with x and z swapped.
## v0.2: shrunk to ~65% (for ~8 minute games) with rounded corners and bevelled lane bends.

const MAP_LIMIT := 77.0        # playable half-size
const CORNER_R := 20.0         # rounded corner radius of the playable area
const CORE_B := Vector3(-60, 0, 60)
const FOUNTAIN_B := Vector3(-68, 0, 68)
const FOUNTAIN_RADIUS := 9.0

const LANES := {
	"top": [Vector3(-60, 0, 60), Vector3(-65, 0, 47), Vector3(-65, 0, -50), Vector3(-50, 0, -65), Vector3(47, 0, -65), Vector3(60, 0, -60)],
	"mid": [Vector3(-60, 0, 60), Vector3(60, 0, -60)],
	"bot": [Vector3(-60, 0, 60), Vector3(-47, 0, 65), Vector3(50, 0, 65), Vector3(65, 0, 50), Vector3(65, 0, -47), Vector3(60, 0, -60)],
}

## Towers of the blue team; red towers are mirrored.
const TOWERS_B := [
	{"lane": "top", "tier": 1, "pos": Vector3(-62, 0, -14)},
	{"lane": "top", "tier": 2, "pos": Vector3(-62, 0, 22)},
	{"lane": "mid", "tier": 1, "pos": Vector3(-18, 0, 21)},
	{"lane": "mid", "tier": 2, "pos": Vector3(-34, 0, 38)},
	{"lane": "bot", "tier": 1, "pos": Vector3(14, 0, 62)},
	{"lane": "bot", "tier": 2, "pos": Vector3(-22, 0, 62)},
	{"lane": "base", "tier": 3, "pos": Vector3(-49, 0, 53)},
]

## Jungle walls of the blue half: [center_x, center_z, width_x, depth_z]. Mirrored for red.
const WALLS_B := [
	[-53, -8, 4, 12], [-40, 20, 10, 4], [-23, -3, 5, 6], [-39, -27, 8, 3.5], [-51, 14, 3.5, 6.5],
	[8, 53, 12, 4], [-20, 40, 4, 10], [3, 23, 6.5, 5], [27, 39, 3.5, 8], [-14, 51, 6.5, 3.5],
	# base walls (gaps for the three lanes)
	[-53, 40, 9, 3], [-40, 53, 3, 9],
]

## Jungle camps (blue side); mirrored for red.
const CAMPS_B := [
	{"type": "azure", "pos": Vector3(-45, 0, 5)},
	{"type": "wolves", "pos": Vector3(-32, 0, -14)},
	{"type": "ember", "pos": Vector3(-5, 0, 45)},
	{"type": "raptors", "pos": Vector3(14, 0, 32)},
]
const DRAKE_POS := Vector3(34, 0, 34)
const COLOSSUS_POS := Vector3(-34, 0, -34)

static func mirror(p: Vector3) -> Vector3:
	return Vector3(p.z, p.y, p.x)

static func for_team(p: Vector3, team: int) -> Vector3:
	return p if team == 0 else mirror(p)

static func core_pos(team: int) -> Vector3:
	return for_team(CORE_B, team)

static func fountain_pos(team: int) -> Vector3:
	return for_team(FOUNTAIN_B, team)

## True when a point is inside the rounded-square play area (shrunk by `margin`).
static func inside(x: float, z: float, margin := 0.0) -> bool:
	var lim := MAP_LIMIT - margin
	var r := CORNER_R
	var ax := absf(x)
	var az := absf(z)
	if ax > lim or az > lim:
		return false
	var cx := lim - r
	if ax > cx and az > cx:
		return Vector2(ax - cx, az - cx).length() <= r
	return true

static func all_walls() -> Array:
	var out: Array = []
	for w in WALLS_B:
		out.append(w)
		out.append([w[1], w[0], w[3], w[2]])
	return out

## Lane points ordered from this team's core toward the enemy core.
static func lane_points(lane: String, team: int) -> Array:
	var pts: Array = LANES[lane].duplicate()
	if team == 1:
		pts.reverse()
	return pts
