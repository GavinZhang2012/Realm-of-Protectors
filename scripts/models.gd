class_name Models
extends RefCounted
## Builds the low-poly 3D models out of primitive meshes (no external assets needed).
## Each model is assembled from parts, then merged by Mesher into ONE mesh ("Body") that uses the
## shared unit shader, and cached, so e.g. hundreds of minions cost one mesh each.
## Animated pieces (tower/core crystals) stay as separate child nodes.

static var _mats: Dictionary = {}
static var _mesh_cache: Dictionary = {}

const GOLD := Color(0.9, 0.74, 0.38)
const LEATHER := Color(0.28, 0.19, 0.12)

static func mat(c: Color, emissive: float = 0.0, rough: float = 0.8) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), emissive, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m

## Material for short-lived effects. additive = glowing light-like blend.
static func fx_mat(c: Color, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, emissive: float = 0.0, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, emissive)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m

static func sphere(r: float, segs: int = 12) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = segs / 2
	return m

static func gem(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 4
	m.rings = 2
	return m

static func capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m

static func cyl(top: float, bottom: float, h: float, segs: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m

static func torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 32
	m.ring_segments = 6
	return m

static func team_ring(parent: Node3D, team: int, r: float) -> void:
	var c := Global.team_color(team)
	part(parent, torus(r * 0.86, r), c, Vector3(0, 0.06, 0), Vector3.ZERO, 1.2)

# ------------------------------------------------------------------ merging / caching
static func _from_cache(key: String) -> Node3D:
	if not _mesh_cache.has(key):
		return null
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh_cache[key]
	body.material_override = Props.unit_material()
	root.add_child(body)
	return root

## Merge every direct MeshInstance3D child of `root` into one "Body" mesh.
static func _finish(root: Node3D, key: String, flat := false) -> Node3D:
	var m := Mesher.new()
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			var col := Color.WHITE
			var em := 0.0
			var sm = mi.material_override
			if sm is StandardMaterial3D:
				col = sm.albedo_color
				if sm.emission_enabled:
					em = sm.emission_energy_multiplier
			m.add(mi.mesh, mi.transform, col, flat, em)
			root.remove_child(mi)
			mi.free()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = m.commit()
	body.material_override = Props.unit_material()
	root.add_child(body)
	root.move_child(body, 0)
	if key != "":
		_mesh_cache[key] = body.mesh
	return root

# ------------------------------------------------------------------ heroes
static func hero(pd: Dictionary, team: int) -> Node3D:
	var key := "hero_%s_%d" % [pd["name"], team]
	var cached := _from_cache(key)
	if cached != null:
		return cached
	var root := Node3D.new()
	var c: Color = pd["color"]
	var acc: Color = pd["accent"]
	var tc := Global.team_color(team)
	var style: String = pd["style"]
	team_ring(root, team, 1.1)
	var b := 1.0
	if style == "tank":
		b = 1.3
	elif style == "beast":
		b = 1.2
	var skin := Color(0.95, 0.8, 0.68) if style != "beast" and style != "tank" else c.lightened(0.2)
	# boots and legs
	for sx in [-1.0, 1.0]:
		part(root, cyl(0.19 * b, 0.23 * b, 0.38, 10), LEATHER, Vector3(sx * 0.22 * b, 0.19, 0.05))
		part(root, capsule(0.17 * b, 0.85), c.darkened(0.38), Vector3(sx * 0.22 * b, 0.68, 0))
	# torso, tabard in team colour, belt with a gold buckle
	part(root, capsule(0.42 * b, 1.3), c, Vector3(0, 1.36, 0))
	part(root, box(Vector3(0.5 * b, 0.95, 0.08)), tc.darkened(0.1), Vector3(0, 1.2, 0.4 * b))
	part(root, box(Vector3(0.5 * b, 0.08, 0.09)), GOLD, Vector3(0, 1.65, 0.41 * b), Vector3.ZERO, 0.3)
	part(root, cyl(0.45 * b, 0.45 * b, 0.15, 16), LEATHER, Vector3(0, 0.98, 0))
	part(root, box(Vector3(0.17, 0.13, 0.07)), GOLD, Vector3(0, 0.98, 0.46 * b), Vector3.ZERO, 0.5)
	# shoulder pads and cape
	for sx in [-1.0, 1.0]:
		part(root, sphere(0.23 * b, 12), acc.darkened(0.1), Vector3(sx * 0.5 * b, 1.86, 0), Vector3.ZERO, 0.0, Vector3(1.2, 0.7, 1.1))
	part(root, box(Vector3(0.82 * b, 1.4, 0.05)), tc.darkened(0.4), Vector3(0, 1.32, -0.44 * b), Vector3(-9, 0, 0))
	# head and face
	part(root, sphere(0.3 * (1.1 if b > 1.0 else 1.0), 16), skin, Vector3(0, 2.25, 0))
	for sx in [-1.0, 1.0]:
		part(root, sphere(0.058, 8), Color(0.08, 0.08, 0.1), Vector3(sx * 0.11, 2.3, 0.265))
		part(root, sphere(0.02, 6), Color(1, 1, 1), Vector3(sx * 0.11 + 0.02, 2.32, 0.31), Vector3.ZERO, 1.0)
	# arms and hands
	part(root, capsule(0.13 * b, 0.9), c.darkened(0.15), Vector3(-0.56 * b, 1.45, 0.1), Vector3(20, 0, 15))
	part(root, capsule(0.13 * b, 0.9), c.darkened(0.15), Vector3(0.56 * b, 1.45, 0.1), Vector3(20, 0, -15))
	part(root, sphere(0.13 * b, 10), skin if style != "tank" else c.darkened(0.3), Vector3(-0.68 * b, 1.04, 0.26))
	part(root, sphere(0.13 * b, 10), skin if style != "tank" else c.darkened(0.3), Vector3(0.68 * b, 1.04, 0.26))
	match style:
		"tank":
			part(root, box(Vector3(1.1, 1.45, 0.18)), acc, Vector3(-0.88, 1.4, 0.45))   # tower shield
			part(root, box(Vector3(1.2, 0.12, 0.2)), GOLD, Vector3(-0.88, 2.08, 0.46))
			part(root, box(Vector3(1.2, 0.12, 0.2)), GOLD, Vector3(-0.88, 0.72, 0.46))
			part(root, sphere(0.25), tc, Vector3(-0.88, 1.4, 0.58), Vector3.ZERO, 1.2)
			part(root, box(Vector3(1.25, 0.26, 0.62)), c.darkened(0.2), Vector3(0, 2.0, 0))  # pauldrons
			part(root, cyl(0.32, 0.36, 0.35, 12), c.darkened(0.25), Vector3(0, 2.45, 0))   # helmet
			part(root, box(Vector3(0.5, 0.08, 0.08)), Color(0.1, 0.1, 0.1), Vector3(0, 2.33, 0.33))
		"fighter":
			part(root, box(Vector3(0.12, 1.7, 0.36)), acc.lightened(0.2), Vector3(0.78, 1.55, 0.5), Vector3(35, 0, 0), 0.4)  # greatsword
			part(root, box(Vector3(0.55, 0.1, 0.14)), GOLD, Vector3(0.78, 1.0, 0.2), Vector3(35, 0, 0))
			part(root, cyl(0.0, 0.36, 0.55, 12), c.darkened(0.3), Vector3(0, 2.68, 0))
			part(root, cyl(0.02, 0.06, 0.5, 6), tc.lightened(0.3), Vector3(0, 3.0, -0.1), Vector3(-30, 0, 0))   # plume
		"witch":
			part(root, cyl(0.0, 0.44, 1.15, 14), c.darkened(0.4), Vector3(0, 2.9, -0.05), Vector3(-8, 0, 0))  # pointed hat
			part(root, cyl(0.72, 0.72, 0.05, 20), c.darkened(0.4), Vector3(0, 2.46, 0))
			part(root, cyl(0.46, 0.46, 0.1, 14), acc, Vector3(0, 2.52, 0), Vector3.ZERO, 0.6)
			part(root, cyl(0.05, 0.05, 2.4), Color(0.35, 0.25, 0.15), Vector3(0.72, 1.4, 0.3))
			part(root, sphere(0.22), acc, Vector3(0.72, 2.68, 0.3), Vector3.ZERO, 3.0)
			part(root, cyl(0.45, 0.68, 0.85, 14), c.darkened(0.2), Vector3(0, 0.62, 0))    # skirt
		"mage":
			part(root, torus(0.32, 0.4), acc, Vector3(0, 2.72, 0), Vector3(0, 0, 0), 2.5)  # halo
			part(root, cyl(0.05, 0.05, 2.3), Color(0.88, 0.86, 0.92), Vector3(0.72, 1.35, 0.3))
			part(root, gem(0.24), acc, Vector3(0.72, 2.6, 0.3), Vector3.ZERO, 3.5, Vector3(1, 1.5, 1))
			part(root, cyl(0.42, 0.7, 0.9, 16), c.darkened(0.15), Vector3(0, 0.62, 0))      # robe
			part(root, cyl(0.7, 0.7, 0.08, 16), GOLD, Vector3(0, 0.2, 0))
		"assassin":
			part(root, box(Vector3(0.06, 0.1, 1.15)), acc, Vector3(-0.62, 1.1, 0.5), Vector3(0, 0, 0), 1.5)
			part(root, box(Vector3(0.06, 0.1, 1.15)), acc, Vector3(0.62, 1.1, 0.5), Vector3(0, 0, 0), 1.5)
			part(root, cyl(0.0, 0.36, 0.65, 12), c.darkened(0.3), Vector3(0, 2.57, -0.06))   # hood
			part(root, sphere(0.34, 12), c.darkened(0.3), Vector3(0, 2.3, -0.06), Vector3.ZERO, 0.0, Vector3(1, 1, 0.9))
			part(root, box(Vector3(0.32, 0.05, 0.05)), acc, Vector3(0, 2.32, 0.3), Vector3.ZERO, 4.0)  # glowing eyes
			part(root, box(Vector3(0.34, 0.16, 0.06)), Color(0.12, 0.12, 0.14), Vector3(0, 2.17, 0.27))  # mask
		"beast":
			part(root, cyl(0.0, 0.1, 0.65, 8), acc.lightened(0.3), Vector3(-0.22, 2.62, 0), Vector3(0, 0, 28))  # horns
			part(root, cyl(0.0, 0.1, 0.65, 8), acc.lightened(0.3), Vector3(0.22, 2.62, 0), Vector3(0, 0, -28))
			part(root, cyl(0.13, 0.22, 1.45, 10), acc, Vector3(0.78, 1.2, 0.4), Vector3(40, 0, 0))  # club
			for k in 4:
				part(root, cyl(0.0, 0.06, 0.18, 5), Color(0.85, 0.85, 0.8), Vector3(0.78, 1.55 + k * 0.12, 0.7 + k * 0.1), Vector3(40, k * 90, 90))
			part(root, sphere(0.28), Color(0.3, 0.55, 0.2), Vector3(0, 1.9, -0.36))          # moss
		"archer":
			part(root, torus(0.78, 0.86), acc, Vector3(-0.72, 1.5, 0.35), Vector3(0, 90, 90))
			part(root, box(Vector3(0.02, 1.5, 0.02)), Color(0.95, 0.95, 0.9), Vector3(-0.72, 1.5, 0.35), Vector3.ZERO, 0.5)
			part(root, cyl(0.15, 0.15, 0.9), Color(0.45, 0.3, 0.2), Vector3(0.1, 1.6, -0.45), Vector3(15, 0, 0))  # quiver
			for k in 3:
				part(root, cyl(0.0, 0.05, 0.16, 4), Color(0.95, 0.9, 0.8), Vector3(0.02 + k * 0.08, 2.1, -0.38), Vector3(15, 0, 0))
			part(root, cyl(0.0, 0.33, 0.5, 12), c.darkened(0.25), Vector3(0, 2.62, 0))
			part(root, cyl(0.02, 0.04, 0.6, 6), acc, Vector3(0.12, 2.75, -0.2), Vector3(-50, 0, 0))  # feather
		"gunner":
			part(root, box(Vector3(0.2, 0.24, 1.25)), Color(0.25, 0.25, 0.28), Vector3(0.6, 1.4, 0.55))
			part(root, cyl(0.08, 0.08, 0.55), GOLD, Vector3(0.6, 1.4, 1.27), Vector3(90, 0, 0))
			part(root, sphere(0.09, 8), acc, Vector3(0.6, 1.4, 1.56), Vector3.ZERO, 3.0)
			part(root, cyl(0.62, 0.62, 0.06, 20), Color(0.35, 0.25, 0.15), Vector3(0, 2.5, 0))   # hat
			part(root, cyl(0.28, 0.31, 0.36, 14), Color(0.35, 0.25, 0.15), Vector3(0, 2.68, 0))
			part(root, cyl(0.31, 0.31, 0.07, 14), tc, Vector3(0, 2.56, 0))
	return _finish(root, key)

# ------------------------------------------------------------------ minions
static func minion(mtype: String, team: int) -> Node3D:
	var key := "minion_%s_%d" % [mtype, team]
	var cached := _from_cache(key)
	if cached != null:
		return cached
	var root := Node3D.new()
	var tc := Global.team_color(team)
	var dark := tc.darkened(0.5)
	team_ring(root, team, 0.6)
	match mtype:
		"melee":
			part(root, capsule(0.32, 1.1), dark, Vector3(0, 0.75, 0))
			part(root, sphere(0.24, 12), Color(0.85, 0.8, 0.72), Vector3(0, 1.45, 0))
			part(root, cyl(0.15, 0.29, 0.3, 10), tc, Vector3(0, 1.6, 0))            # helmet
			part(root, box(Vector3(0.26, 0.05, 0.05)), Color(0.1, 0.1, 0.1), Vector3(0, 1.45, 0.22))
			part(root, box(Vector3(0.08, 0.85, 0.15)), Color(0.85, 0.85, 0.9), Vector3(0.42, 0.95, 0.3), Vector3(30, 0, 0))
			part(root, cyl(0.3, 0.3, 0.07, 12), tc.darkened(0.15), Vector3(-0.38, 0.9, 0.22), Vector3(90, -30, 0))  # shield
			part(root, sphere(0.08, 8), GOLD, Vector3(-0.41, 0.9, 0.28))
		"caster":
			part(root, cyl(0.18, 0.42, 1.0, 12), dark, Vector3(0, 0.55, 0))
			part(root, sphere(0.22, 12), Color(0.85, 0.8, 0.72), Vector3(0, 1.25, 0))
			part(root, cyl(0.0, 0.3, 0.55, 12), tc, Vector3(0, 1.55, -0.03))        # hood
			part(root, cyl(0.03, 0.03, 1.1, 6), Color(0.4, 0.28, 0.18), Vector3(0.35, 0.75, 0.2))
			part(root, sphere(0.15, 10), tc.lightened(0.5), Vector3(0.35, 1.35, 0.2), Vector3.ZERO, 3.0)
		"cannon":
			part(root, box(Vector3(1.1, 0.6, 1.4)), dark, Vector3(0, 0.6, 0))
			part(root, box(Vector3(1.16, 0.12, 1.46)), GOLD, Vector3(0, 0.92, 0))
			part(root, cyl(0.22, 0.26, 1.2, 12), Color(0.3, 0.3, 0.33), Vector3(0, 1.05, 0.4), Vector3(80, 0, 0))
			part(root, torus(0.2, 0.3), GOLD, Vector3(0, 1.15, 0.98), Vector3(80, 0, 0))
			for sx in [-0.62, 0.62]:
				for sz in [-0.35, 0.45]:
					part(root, cyl(0.33, 0.33, 0.15, 12), Color(0.35, 0.25, 0.15), Vector3(sx, 0.33, sz), Vector3(0, 0, 90))
			part(root, sphere(0.2), tc, Vector3(0, 1.05, -0.45), Vector3.ZERO, 2.5)
			part(root, cyl(0.02, 0.02, 1.0, 4), Color(0.3, 0.2, 0.12), Vector3(-0.4, 1.4, -0.5))
			part(root, box(Vector3(0.04, 0.35, 0.5)), tc, Vector3(-0.4, 1.7, -0.28))   # pennant
	return _finish(root, key)

# ------------------------------------------------------------------ structures
static func tower(team: int) -> Node3D:
	var tc := Global.team_color(team)
	var key := "tower_%d" % team
	var root := _from_cache(key)
	if root == null:
		root = Node3D.new()
		var stone := Color(0.64, 0.62, 0.58)
		var dark := stone.darkened(0.25)
		var trim := tc.darkened(0.2)
		part(root, cyl(2.3, 2.65, 0.6, 8), dark, Vector3(0, 0.3, 0))
		part(root, cyl(1.95, 2.25, 0.5, 8), stone.darkened(0.12), Vector3(0, 0.85, 0))
		part(root, cyl(1.15, 1.5, 4.6, 8), stone, Vector3(0, 3.3, 0))
		part(root, cyl(1.42, 1.42, 0.26, 8), trim, Vector3(0, 2.0, 0))
		part(root, cyl(1.27, 1.27, 0.26, 8), GOLD, Vector3(0, 4.4, 0))
		part(root, cyl(1.95, 1.35, 0.75, 8), stone.lightened(0.08), Vector3(0, 5.95, 0))
		for i in 8:
			var a := i * TAU / 8.0 + TAU / 16.0
			part(root, box(Vector3(0.55, 0.62, 0.55)), stone.lightened(0.05), Vector3(cos(a) * 1.68, 6.6, sin(a) * 1.68), Vector3(0, -rad_to_deg(a), 0))
		part(root, cyl(0.95, 0.5, 0.55, 10), Color(0.32, 0.3, 0.3), Vector3(0, 6.55, 0))  # brazier bowl
		part(root, cyl(0.85, 0.85, 0.05, 10), tc.lightened(0.3), Vector3(0, 6.8, 0), Vector3.ZERO, 2.0)
		for sz in [-1.0, 1.0]:
			part(root, box(Vector3(0.95, 1.9, 0.07)), trim, Vector3(0, 4.0, sz * 1.38), Vector3(sz * 6.0, 0, 0))
			part(root, box(Vector3(0.95, 0.13, 0.09)), GOLD, Vector3(0, 3.05, sz * 1.43))
			part(root, sphere(0.16, 8), GOLD, Vector3(0, 4.2, sz * 1.44), Vector3.ZERO, 0.6)
		_finish(root, key, true)
	var crystal := Node3D.new()
	crystal.name = "Crystal"
	crystal.position = Vector3(0, 8.1, 0)
	root.add_child(crystal)
	var cm := Mesher.new()
	cm.add(gem(0.75), Transform3D(Basis().scaled(Vector3(1, 1.6, 1)), Vector3.ZERO), tc.lightened(0.05), true, 1.6)
	for sx in [-1.0, 1.0]:
		cm.add(gem(0.22), Transform3D(Basis().scaled(Vector3(1, 1.6, 1)), Vector3(sx * 1.15, -0.2, 0)), tc.lightened(0.15), true, 2.0)
	var cmi := MeshInstance3D.new()
	cmi.mesh = cm.commit()
	cmi.material_override = Props.unit_material()
	crystal.add_child(cmi)
	Props.halo(crystal, Vector3.ZERO, 3.6, Color(tc.r, tc.g, tc.b, 0.18))
	return root

static func core(team: int) -> Node3D:
	var tc := Global.team_color(team)
	var key := "core_%d" % team
	var root := _from_cache(key)
	if root == null:
		root = Node3D.new()
		var stone := Color(0.62, 0.6, 0.57)
		part(root, cyl(5.3, 5.7, 0.6, 6), stone.darkened(0.25), Vector3(0, 0.3, 0))
		part(root, cyl(4.4, 4.8, 0.6, 6), stone.darkened(0.1), Vector3(0, 0.9, 0))
		part(root, cyl(3.5, 3.9, 0.6, 6), stone, Vector3(0, 1.5, 0))
		part(root, torus(3.3, 3.55), GOLD, Vector3(0, 1.82, 0), Vector3.ZERO, 0.3)
		for i in 6:
			var a := i * TAU / 6.0 + TAU / 12.0
			var p := Vector3(cos(a) * 4.7, 0, sin(a) * 4.7)
			part(root, cyl(0.3, 0.4, 3.6, 6), stone.lightened(0.05), p + Vector3(0, 2.4, 0))
			part(root, box(Vector3(0.75, 0.3, 0.75)), stone.darkened(0.1), p + Vector3(0, 4.3, 0))
			part(root, gem(0.32), tc.lightened(0.2), p + Vector3(0, 4.85, 0), Vector3.ZERO, 1.5, Vector3(1, 1.5, 1))
		_finish(root, key, true)
	var crystal := Node3D.new()
	crystal.name = "Crystal"
	crystal.position = Vector3(0, 5.6, 0)
	root.add_child(crystal)
	var cm := Mesher.new()
	cm.add(gem(1.5), Transform3D(Basis().scaled(Vector3(1, 1.75, 1)), Vector3.ZERO), tc, true, 1.4)
	for i in 3:
		var a := i * TAU / 3.0
		var b := Basis(Vector3.UP, a) * Basis(Vector3(0, 0, 1), 0.45)
		cm.add(gem(0.6), Transform3D(b.scaled(Vector3(1, 1.7, 1)), Vector3(cos(a) * 1.3, -1.0, sin(a) * 1.3)), tc.lightened(0.1), true, 1.6)
	cm.add(torus(2.25, 2.45), Transform3D(Basis(Vector3(1, 0, 0), 1.2), Vector3.ZERO), tc.lightened(0.2), false, 1.6)
	var cmi := MeshInstance3D.new()
	cmi.mesh = cm.commit()
	cmi.material_override = Props.unit_material()
	crystal.add_child(cmi)
	Props.halo(crystal, Vector3.ZERO, 8.0, Color(tc.r, tc.g, tc.b, 0.16))
	return root

## Broken stones left where a structure fell.
static func rubble(team: int) -> Node3D:
	var root := Node3D.new()
	var m := Mesher.new()
	for i in 9:
		var s := randf_range(0.5, 1.1)
		var p := Vector3(randf_range(-2.4, 2.4), s * 0.3, randf_range(-2.4, 2.4))
		m.add(Props.rock(i % 2), Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s * 0.7, s)), p), Color(1.05, 1.0, 0.95), true)
	m.add(cyl(1.6, 2.1, 0.7, 8), Transform3D(Basis(), Vector3(0, 0.35, 0)), Color(0.45, 0.43, 0.4), true)
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	mi.material_override = Props.prop_material()
	root.add_child(mi)
	return root

# ------------------------------------------------------------------ monsters
static func monster(shape: String, c: Color, size: float) -> Node3D:
	var key := "mon_%s_%s_%.2f" % [shape, c.to_html(), size]
	var cached := _from_cache(key)
	if cached != null:
		return cached
	var root := Node3D.new()
	var s := size
	match shape:
		"wolf":
			part(root, capsule(0.35 * s, 1.5 * s), c, Vector3(0, 0.7 * s, 0), Vector3(90, 0, 0))
			part(root, sphere(0.32 * s, 12), c.lightened(0.1), Vector3(0, 0.95 * s, 0.75 * s))
			part(root, box(Vector3(0.22, 0.2, 0.35) * s), c.lightened(0.2), Vector3(0, 0.88 * s, 1.05 * s))  # snout
			part(root, cyl(0.0, 0.1 * s, 0.32 * s, 6), c.darkened(0.2), Vector3(-0.15 * s, 1.27 * s, 0.7 * s))
			part(root, cyl(0.0, 0.1 * s, 0.32 * s, 6), c.darkened(0.2), Vector3(0.15 * s, 1.27 * s, 0.7 * s))
			part(root, cyl(0.03 * s, 0.12 * s, 0.7 * s, 6), c.darkened(0.15), Vector3(0, 0.85 * s, -0.85 * s), Vector3(-55, 0, 0))  # tail
			for x in [-0.25, 0.25]:
				for z in [-0.45, 0.45]:
					part(root, cyl(0.08 * s, 0.08 * s, 0.6 * s), c.darkened(0.3), Vector3(x * s, 0.3 * s, z * s))
			part(root, sphere(0.06 * s, 6), Color(1, 0.9, 0.2), Vector3(-0.12 * s, 1.02 * s, 1.0 * s), Vector3.ZERO, 4.0)
			part(root, sphere(0.06 * s, 6), Color(1, 0.9, 0.2), Vector3(0.12 * s, 1.02 * s, 1.0 * s), Vector3.ZERO, 4.0)
		"golem":
			part(root, sphere(0.9 * s, 12), c, Vector3(0, 1.4 * s, 0))
			part(root, sphere(0.45 * s, 10), c.lightened(0.15), Vector3(0, 2.4 * s, 0.1 * s))
			part(root, capsule(0.3 * s, 1.4 * s), c.darkened(0.2), Vector3(-1.0 * s, 1.2 * s, 0.2 * s), Vector3(0, 0, 15))
			part(root, capsule(0.3 * s, 1.4 * s), c.darkened(0.2), Vector3(1.0 * s, 1.2 * s, 0.2 * s), Vector3(0, 0, -15))
			part(root, capsule(0.3 * s, 0.9 * s), c.darkened(0.3), Vector3(-0.4 * s, 0.4 * s, 0))
			part(root, capsule(0.3 * s, 0.9 * s), c.darkened(0.3), Vector3(0.4 * s, 0.4 * s, 0))
			for k in 4:
				var a := k * 1.6
				part(root, gem(0.18 * s), c.lightened(0.5), Vector3(cos(a) * 0.7 * s, (1.8 + k * 0.1) * s, sin(a) * 0.5 * s - 0.3 * s), Vector3(20, 0, 20), 2.0, Vector3(1, 1.6, 1))
			part(root, sphere(0.35 * s, 8), c.lightened(0.5), Vector3(0, 1.5 * s, 0.75 * s), Vector3.ZERO, 3.0)
		"raptor":
			part(root, capsule(0.3 * s, 1.2 * s), c, Vector3(0, 0.9 * s, 0), Vector3(70, 0, 0))
			part(root, capsule(0.15 * s, 0.7 * s), c, Vector3(0, 1.4 * s, 0.6 * s), Vector3(20, 0, 0))
			part(root, box(Vector3(0.25, 0.25, 0.5) * s), c.lightened(0.15), Vector3(0, 1.75 * s, 0.85 * s))
			part(root, cyl(0.08 * s, 0.06 * s, 0.8 * s), c.darkened(0.3), Vector3(-0.2 * s, 0.4 * s, 0))
			part(root, cyl(0.08 * s, 0.06 * s, 0.8 * s), c.darkened(0.3), Vector3(0.2 * s, 0.4 * s, 0))
			part(root, box(Vector3(0.6, 0.05, 0.4) * s), Color(1, 0.5, 0.2), Vector3(0, 1.2 * s, -0.3 * s), Vector3(-20, 0, 0), 1.2)
			part(root, sphere(0.05 * s, 6), Color(1, 0.8, 0.2), Vector3(0.1 * s, 1.82 * s, 1.05 * s), Vector3.ZERO, 4.0)
		"drake":
			part(root, capsule(0.8 * s, 3.0 * s), c, Vector3(0, 1.4 * s, 0), Vector3(90, 0, 0))
			part(root, capsule(0.35 * s, 1.4 * s), c, Vector3(0, 2.2 * s, 1.6 * s), Vector3(40, 0, 0))
			part(root, box(Vector3(0.55, 0.45, 0.9) * s), c.lightened(0.1), Vector3(0, 2.75 * s, 2.2 * s))
			part(root, box(Vector3(2.8, 0.08, 1.4) * s), c.lightened(0.3), Vector3(-1.8 * s, 2.0 * s, 0), Vector3(0, 0, 20), 1.0)
			part(root, box(Vector3(2.8, 0.08, 1.4) * s), c.lightened(0.3), Vector3(1.8 * s, 2.0 * s, 0), Vector3(0, 0, -20), 1.0)
			part(root, cyl(0.05 * s, 0.4 * s, 2.0 * s), c.darkened(0.2), Vector3(0, 1.2 * s, -2.1 * s), Vector3(-80, 0, 0))
			for k in 5:
				part(root, cyl(0.0, 0.12 * s, 0.35 * s, 5), c.lightened(0.4), Vector3(0, 2.2 * s, (1.0 - k * 0.5) * s), Vector3.ZERO, 1.5)
			part(root, sphere(0.1 * s, 6), Color(0.6, 0.9, 1.0), Vector3(-0.2 * s, 2.9 * s, 2.6 * s), Vector3.ZERO, 4.0)
			part(root, sphere(0.1 * s, 6), Color(0.6, 0.9, 1.0), Vector3(0.2 * s, 2.9 * s, 2.6 * s), Vector3.ZERO, 4.0)
		"colossus":
			part(root, box(Vector3(2.4, 2.6, 1.6) * s), c, Vector3(0, 2.6 * s, 0))
			part(root, box(Vector3(1.0, 0.9, 0.9) * s), c.lightened(0.1), Vector3(0, 4.3 * s, 0.2 * s))
			part(root, box(Vector3(0.6, 2.4, 0.6) * s), c.darkened(0.2), Vector3(-1.6 * s, 2.4 * s, 0.2 * s))
			part(root, box(Vector3(0.6, 2.4, 0.6) * s), c.darkened(0.2), Vector3(1.6 * s, 2.4 * s, 0.2 * s))
			part(root, box(Vector3(0.7, 1.4, 0.7) * s), c.darkened(0.3), Vector3(-0.6 * s, 0.7 * s, 0))
			part(root, box(Vector3(0.7, 1.4, 0.7) * s), c.darkened(0.3), Vector3(0.6 * s, 0.7 * s, 0))
			for sx in [-1.0, 1.0]:
				part(root, gem(0.35 * s), Color(0.8, 0.4, 1.0), Vector3(sx * 1.25 * s, 4.0 * s, 0), Vector3.ZERO, 2.5, Vector3(1, 1.8, 1))
			part(root, box(Vector3(0.8, 0.15, 0.1) * s), Color(0.8, 0.4, 1.0), Vector3(0, 4.4 * s, 0.68 * s), Vector3.ZERO, 4.0)
			part(root, sphere(0.45 * s, 8), Color(0.8, 0.4, 1.0), Vector3(0, 2.8 * s, 0.85 * s), Vector3.ZERO, 3.5)
	return _finish(root, key, shape == "colossus" or shape == "golem")
