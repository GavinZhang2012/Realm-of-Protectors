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
	# v0.8: every lane has its own base tower, so any lane can open the Core
	{"lane": "top", "tier": 3, "pos": Vector3(-63.5, 0, 41)},
	{"lane": "mid", "tier": 3, "pos": Vector3(-47, 0, 47)},
	{"lane": "bot", "tier": 3, "pos": Vector3(-41, 0, 63.5)},
]

## Jungle walls of the blue half: [center_x, center_z, width_x, depth_z]. Mirrored for red.
const WALLS_B := [
	[-53, -8, 4, 12], [-39, 20, 8, 4], [-23, -3, 5, 6], [-39, -27, 8, 3.5], [-51, 14, 3.5, 6.5],
	[8, 53, 12, 4], [-20, 39, 4, 8], [3, 23, 6.5, 5], [27, 39, 3.5, 8], [-14, 51, 6.5, 3.5],
	# v1.5: more rocks to fight around (and for Iskra to climb)
	[-28, 10, 4, 4], [-55, -38, 3, 6], [-42, -12, 5, 3],
	[-9, 32, 4, 4], [40, 55, 6, 3], [18, 42, 3, 5],
	# v1.5: the empty strips between the side lanes and the map edge (mirrored to all four sides)
	[-73, -38, 3, 6], [-73, 5, 3, 7], [-73, 30, 3, 5],
	[-30, 73, 6, 3], [5, 73, 7, 3], [38, 73, 6, 3],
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

# ---------------------------------------------------------------- river (v0.6: a hazard)
## The river runs along the diagonal x = z. Standing in the water hurts Protectors, so cross
## on a bridge: one in the middle (mid lane) and one between mid and each outer lane.
## The boss pits are dry islands and the far ends (where the outer lanes bend) are shallow.
# v0.8: shorter and narrower (it now stops well before the outer lanes)
const RIVER_A := Vector3(-46, 0, -46)
const RIVER_B := Vector3(46, 0, 46)
const RIVER_HALF_WIDTH := 3.6           # hurting part of the water (from the centre line)
const RIVER_SAFE_ENDS := 62.0           # |along| beyond this is shallow (the rounded river ends)
const BRIDGES := [0.0, -24.0, 24.0]     # positions along the river (0 = map centre)
const BRIDGE_HALF := 4.6                # half the bridge's width along the river
const PIT_RADIUS := 8.5

## Distance along the river (from the centre) and across it (perpendicular).
static func river_coords(p: Vector3) -> Vector2:
	return Vector2((p.x + p.z) * 0.70710678, (p.z - p.x) * 0.70710678)

static func bridge_center(along: float) -> Vector3:
	return Vector3(along * 0.70710678, 0, along * 0.70710678)

static func on_bridge(p: Vector3) -> bool:
	var rc := river_coords(p)
	for b in BRIDGES:
		if absf(rc.x - b) <= BRIDGE_HALF and absf(rc.y) <= 10.0:
			return true
	return false

## True where the river water hurts.
static func in_river(p: Vector3) -> bool:
	var rc := river_coords(p)
	if absf(rc.y) > RIVER_HALF_WIDTH or absf(rc.x) > RIVER_SAFE_ENDS:
		return false
	if on_bridge(p):
		return false
	if p.distance_to(DRAKE_POS) < PIT_RADIUS or p.distance_to(COLOSSUS_POS) < PIT_RADIUS:
		return false
	return true

# ---------------------------------------------------------------- brush (v0.6)
## Tall grass you can hide in: [center_x, center_z, size_x, size_z] for the blue half (mirrored for red).
const BRUSH_B := [
	[-56.5, -25.0, 4.0, 9.0],    # top lane, beside the lane
	[25.0, 56.5, 9.0, 4.0],      # bottom lane, beside the lane
	[-1.0, 15.0, 5.0, 5.0],      # flanking mid (river side, bottom jungle)
	[-15.0, 1.0, 5.0, 5.0],      # flanking mid (river side, top jungle)
	[-25.0, -11.5, 4.0, 4.0],    # at the end of the top-side river bridge
	[10.0, 25.0, 4.0, 4.0],      # at the end of the bottom-side river bridge
	[-36.0, 8.0, 4.0, 5.0],      # by the Azure Sentinel camp
	[2.0, 37.0, 5.0, 4.0],       # by the Ember Brute camp
	# v1.5: more brush
	[-45.0, -22.0, 4.0, 5.0],    # top jungle, past the Shadow Wolves
	[24.0, 47.0, 5.0, 4.0],      # bottom jungle, past the Ember Raptors
	[-28.0, 48.0, 4.0, 4.0],     # bottom jungle, near the base wall
	[-58.0, 8.0, 4.0, 7.0],      # beside the top lane
	[-10.0, 58.5, 8.0, 4.0],     # beside the bottom lane
	# v1.5: brush all the way along the strips between the side lanes and the map edge
	# (it only breaks for the rocks there)
	[-72.5, -47.0, 4.0, 10.0], [-72.5, -25.5, 4.0, 17.0], [-72.5, -8.0, 4.0, 18.0],
	[-72.5, 18.0, 4.0, 17.0], [-72.5, 39.0, 4.0, 12.0],
	[-37.0, 72.5, 6.0, 4.0], [-19.5, 72.5, 13.0, 4.0], [-6.5, 72.5, 13.0, 4.0],
	[15.5, 72.5, 12.0, 4.0], [28.0, 72.5, 13.0, 4.0], [47.0, 72.5, 10.0, 4.0],
]

static func all_brush() -> Array:
	var out: Array = []
	for b in BRUSH_B:
		out.append(b)
		out.append([b[1], b[0], b[3], b[2]])
	return out

static var _brush_list: Array = []

## Index of the brush a point is in, or -1.
static func brush_at(p: Vector3) -> int:
	if _brush_list.is_empty():
		_brush_list = all_brush()
	var list := _brush_list
	for i in list.size():
		var b: Array = list[i]
		if absf(p.x - b[0]) <= b[2] * 0.5 and absf(p.z - b[1]) <= b[3] * 0.5:
			return i
	return -1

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
