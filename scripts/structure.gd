class_name Structure
extends Unit
## Towers shoot enemies in range. The Core is the objective: destroy it to win.
## A structure is invulnerable while any structure in `requires` is still standing.

var lane: String = ""
var tier: int = 1
var requires: Array = []
var requires_any: Array = []   # locked until at least one of these is destroyed
var crystal: Node3D
var streak_target = null
var streak: int = 0
var retarget_t: float = 0.0

func init_structure(g, t: int, kind_name: String, lane_name: String, tier_n: int, minutes_scale := true) -> void:
	setup(g, t)
	kind = kind_name
	structure = true
	lane = lane_name
	tier = tier_n
	cc_immune = true
	if kind == "core":
		max_hp = 3500.0
		armor = 50.0
		mr = 50.0
		radius = 4.0
		bar_height = 9.0
		display_name = "Core"
		model = Models.core(t)
	else:
		max_hp = [0.0, 1900.0, 2300.0, 2700.0][tier]
		armor = 40.0
		mr = 40.0
		ad = 175.0 + 20.0 * tier   # v1.5.2 (user): towers hit harder (was 150 + 15 per tier)
		armor_pen = 0.4            # v1.5.2: tower shots ignore 40% of armor, so tanks can't shrug them off
		attack_range = 11.5
		base_as = 0.85
		ranged = true
		radius = 2.0
		bar_height = 9.2
		display_name = ["", "Outer Tower", "Inner Tower", "Base Tower"][tier]
		proj_color = Global.team_color(t).lightened(0.3)
		model = Models.tower(t)
	hp = max_hp
	add_child(model)
	crystal = model.get_node_or_null("Crystal")
	var tc := Global.team_color(t)
	var lp := Props.light_pool(self, Vector3.ZERO, 7.0 if kind == "core" else 3.8, Color(tc.r, tc.g, tc.b, 0.18))
	lp.name = "LightPool"

func attack_bonus(t) -> float:
	if t.kind == "minion":
		# towers shred minions: about 3 shots for a melee minion
		return t.max_hp * (0.45 if t.mtype != "cannon" else 0.16) - get_ad()
	if t.kind == "hero":
		# v1.5.2 (user): every shot in a row on the same Protector hits 40% harder than the first
		# (up to +240% on the 7th), so staying under a tower gets deadly fast.
		if streak_target == t:
			streak = mini(streak + 1, 6)
		else:
			streak_target = t
			streak = 0
		var mins: float = game.time / 60.0
		var late := maxf(0.0, mins - 6.0)
		# v1.2: towers hit much harder in the late game: a steeper damage slope after 6:00.
		# v1.5.2: plus a share of the target's max health from 3:00 (1.5% per minute, up to 10%),
		# so high-health Vanguards can't walk through towers in the mid and late game.
		return get_ad() * 0.4 * streak + mins * 12.0 + late * 25.0 + t.max_hp * minf(0.10, maxf(0.0, mins - 3.0) * 0.015)
	return 0.0

func update(delta: float) -> void:
	update_status(delta)
	var locked := false
	for r in requires:
		if is_instance_valid(r) and not r.dead:
			locked = true
	if not requires_any.is_empty():
		var all_up := true
		for r in requires_any:
			if r.dead:
				all_up = false
		if all_up:
			locked = true
	invulnerable = locked
	if crystal:
		crystal.rotation.y += delta * (0.6 if kind == "core" else 1.2)
		var base_y := 5.6 if kind == "core" else 8.1
		crystal.position.y = base_y + sin(game.time * 1.7 + position.x * 0.1) * 0.25
		# a locked (Protected) structure's crystal glows dimmer
		crystal.scale = crystal.scale.lerp(Vector3.ONE * (0.85 if invulnerable else 1.0), minf(1.0, delta * 4.0))
	if kind == "core":
		return
	if game.practice != null:
		invulnerable = true
		return
	_update_range_ring(delta)
	retarget_t -= delta
	if target != null and (not is_instance_valid(target) or target.dead or edge_dist(target) > get_range()):
		target = null
	if target == null or retarget_t <= 0.0:
		retarget_t = 0.25
		var call = _hero_attacking_ally()
		if call != null:
			if call != target:
				Global.sound("tower", flat_pos(), -6.0)
			target = call
		elif target == null:
			target = _nearest_target()
	attack_tick()

## v0.6: an enemy Protector that hits one of our Protectors who is near this tower draws the
## tower's fire straight away, even when minions are around (like LoL's "tower aggro").
func _hero_attacking_ally():
	var best = null
	var bt := -1.0
	for a in game.heroes:
		if a.team != team or a.dead:
			continue
		var near_me: bool = edge_dist(a) <= get_range() + 3.0
		for h in a.damage_log:
			if not is_instance_valid(h) or h.dead or h.untargetable or h.team == team:
				continue
			var t: float = float(a.damage_log[h])
			if game.time - t > 2.5 or edge_dist(h) > get_range():
				continue
			if not near_me and edge_dist(h) > get_range() - 1.0:
				continue
			if t > bt:
				bt = t
				best = h
	return best

## v0.6: a ring on the ground showing how far the tower shoots. It fades in when the player's
## Protector comes close, and turns red (and pulses) while the tower is shooting at them.
var range_ring: MeshInstance3D
var ring_mat: StandardMaterial3D
var ring_alpha: float = 0.0
static var _ring_mesh: ArrayMesh

static func _make_ring_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 120
	var r_out := 1.0
	var r_in := 0.965
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		# solid outer band + soft inner fade
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p0 * r_out)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p1 * r_out)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p1 * r_in)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p0 * r_out)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p1 * r_in)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p0 * r_in)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p0 * r_in)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p1 * r_in)
		st.set_color(Color(1, 1, 1, 0)); st.add_vertex(p1 * 0.86)
		st.set_color(Color(1, 1, 1, 1)); st.add_vertex(p0 * r_in)
		st.set_color(Color(1, 1, 1, 0)); st.add_vertex(p1 * 0.86)
		st.set_color(Color(1, 1, 1, 0)); st.add_vertex(p0 * 0.86)
	return st.commit()

func _update_range_ring(delta: float) -> void:
	var p = game.player
	if p == null:
		return
	var want := 0.0
	var reach := get_range() + radius + 0.9
	var targeting_player: bool = target == p and not p.dead
	if not p.dead and not dead:
		var d: float = flat_pos().distance_to(p.flat_pos())
		if d < reach + 9.0:
			want = clampf((reach + 9.0 - d) / 6.0, 0.0, 1.0) * (0.75 if team != p.team else 0.3)
	if targeting_player:
		want = 1.0
	ring_alpha = move_toward(ring_alpha, want, delta * 3.0)
	if ring_alpha <= 0.01:
		if range_ring:
			range_ring.visible = false
		return
	if range_ring == null:
		if _ring_mesh == null:
			_ring_mesh = _make_ring_mesh()
		range_ring = MeshInstance3D.new()
		range_ring.mesh = _ring_mesh
		ring_mat = StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.vertex_color_use_as_albedo = true
		ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring_mat.no_depth_test = false
		range_ring.material_override = ring_mat
		range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(range_ring)
		range_ring.position = Vector3(0, 0.14, 0)
	range_ring.visible = true
	range_ring.scale = Vector3(reach, 1, reach)
	var c: Color
	if targeting_player:
		c = Color(1.0, 0.18, 0.12)
		c.a = 0.75 + 0.25 * sin(game.time * 12.0)
	elif team == p.team:
		c = Color(0.55, 0.8, 1.0, 0.45)
	else:
		c = Color(1.0, 0.55, 0.35, 0.8)
	c.a *= ring_alpha
	ring_mat.albedo_color = c

## Is this tower currently shooting (or about to shoot) the given unit?
func is_targeting(u) -> bool:
	return target == u and not dead

func _nearest_target():
	var best = null
	var bd := 1e9
	for u in game.units:
		if u.dead or u.team == team or u.team == Global.NEUTRAL or u.untargetable or u.structure:
			continue
		if u.kind == "hero" and not game.sees(team, u):
			continue
		var d := edge_dist(u)
		if d > get_range():
			continue
		if u.kind == "hero":
			d += 50.0  # minions first
		if d < bd:
			bd = d
			best = u
	return best

# ------------------------------------------------------------------ v1.5: Fortified
## A structure is Fortified against a team that has no minions near it: Protectors alone deal
## only 30% damage (Unit.FORTIFIED_MULT). Bring a minion wave to take towers down.
func has_minion_cover(team: int) -> bool:
	var r := get_range() + 4.0
	var p := flat_pos()
	for u in game.units:
		if u.kind == "minion" and not u.dead and u.team == team and u.flat_pos().distance_to(p) <= r:
			return true
	return false

var _fort_fx_t: float = -10.0

## A blue shield shimmer when a Protector hits a Fortified structure (at most twice a second).
func _fortified_fx() -> void:
	if game.time - _fort_fx_t < 0.5:
		return
	_fort_fx_t = game.time
	var c := Color(0.45, 0.75, 1.0)
	var top := flat_pos() + Vector3(0, 4.0 if kind == "core" else 5.5, 0)
	game.fx.ring(flat_pos(), radius + 1.2, c, 0.45)
	game.fx.flare(top, c, 4.0, 0.25)
	game.fx.sparks(top, c, 8, 3.0, 0.35, 0.16, true)
