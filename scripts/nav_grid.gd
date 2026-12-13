class_name NavGrid
extends RefCounted
## Grid pathfinding over the map (2x2 unit cells) using Godot's AStarGrid2D.
## Walls and the map border are solid; structures are handled by unit separation instead.

const CELL := 1.5
const HALF := 84.0
var n: int = 112
var astar: AStarGrid2D
var river := PackedByteArray()   # 1 = harmful river water (v0.6): costly to path through

func _init() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, n, n)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + HALF) / CELL)), 0, n - 1), clampi(int(floor((p.z + HALF) / CELL)), 0, n - 1))

func center_of(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL - HALF, 0.0, (c.y + 0.5) * CELL - HALF)

func block_rect(cx: float, cz: float, w: float, d: float, pad: float = 0.8) -> void:
	var c0 := cell_of(Vector3(cx - w * 0.5 - pad, 0, cz - d * 0.5 - pad))
	var c1 := cell_of(Vector3(cx + w * 0.5 + pad, 0, cz + d * 0.5 + pad))
	for x in range(c0.x, c1.x + 1):
		for y in range(c0.y, c1.y + 1):
			astar.set_point_solid(Vector2i(x, y), true)

## Blocks every cell outside the rounded-square play area.
func block_outside() -> void:
	for x in range(n):
		for y in range(n):
			var c := center_of(Vector2i(x, y))
			if not MapData.inside(c.x, c.z):
				astar.set_point_solid(Vector2i(x, y), true)

## v0.6: river water hurts, so paths avoid it and cross on the bridges when they can.
func mark_river() -> void:
	river.resize(n * n)
	river.fill(0)
	for x in range(n):
		for y in range(n):
			var c := center_of(Vector2i(x, y))
			if MapData.in_river(c):
				river[y * n + x] = 1
				astar.set_point_weight_scale(Vector2i(x, y), 9.0)

func is_wet(p: Vector3) -> bool:
	if river.is_empty():
		return false
	var c := cell_of(p)
	return river[c.y * n + c.x] == 1

## Straight line that neither hits a wall nor wades into the river (unless it starts wet).
func dry_los(a: Vector3, b: Vector3) -> bool:
	if not los(a, b):
		return false
	if river.is_empty() or is_wet(a) or is_wet(b):
		return true
	var d := a.distance_to(b)
	var steps := int(d / (CELL * 0.5)) + 1
	for i in range(1, steps):
		if is_wet(a.lerp(b, float(i) / steps)):
			return false
	return true

func is_solid(p: Vector3) -> bool:
	if absf(p.x) >= HALF or absf(p.z) >= HALF:
		return true
	return astar.is_point_solid(cell_of(p))

func los(a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / (CELL * 0.4)) + 1
	for i in range(1, steps + 1):
		if is_solid(a.lerp(b, float(i) / steps)):
			return false
	return true

func nearest_free_cell(c: Vector2i) -> Vector2i:
	if not astar.is_point_solid(c):
		return c
	for r in range(1, 16):
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				var cc := Vector2i(c.x + dx, c.y + dy)
				if astar.is_in_boundsv(cc) and not astar.is_point_solid(cc):
					return cc
		for dy in range(-r + 1, r):
			for dx in [-r, r]:
				var cc := Vector2i(c.x + dx, c.y + dy)
				if astar.is_in_boundsv(cc) and not astar.is_point_solid(cc):
					return cc
	return c

func nearest_free(p: Vector3) -> Vector3:
	if not is_solid(p):
		return p
	return center_of(nearest_free_cell(cell_of(p)))

## Walk from `from` toward `to` and stop before the first wall (used by dashes).
func last_free_along(from: Vector3, to: Vector3) -> Vector3:
	var d := from.distance_to(to)
	var steps := int(d / 0.5) + 1
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		if is_solid(p):
			return last
		last = p
	return to

## Destination for blinks: may cross walls, but must land on free ground.
func blink_target(from: Vector3, to: Vector3) -> Vector3:
	var d := from.distance_to(to)
	var steps := int(d / 0.5) + 1
	for i in range(steps + 1):
		var p := to.lerp(from, float(i) / steps)
		if not is_solid(p):
			return p
	return from

func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not is_solid(to) and dry_los(from, to):
		out.append(to)
		return out
	var fc := nearest_free_cell(cell_of(from))
	var tc := nearest_free_cell(cell_of(to))
	var ids := astar.get_id_path(fc, tc)
	if ids.is_empty():
		out.append(nearest_free(to))
		return out
	var pts: Array = []
	for id in ids:
		pts.append(center_of(id))
	if not is_solid(to):
		pts.append(to)
	# string pulling: skip points that are directly visible
	var cur: Vector3 = from
	var last_ok = null
	for k in range(pts.size()):
		var p: Vector3 = pts[k]
		if dry_los(cur, p):
			last_ok = p
			continue
		if last_ok == null:
			last_ok = p
		out.append(last_ok)
		cur = last_ok
		last_ok = p
	out.append(pts[pts.size() - 1])
	return out
