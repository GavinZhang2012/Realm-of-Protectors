class_name Models
extends RefCounted
## Builds low-poly 3D models out of primitive meshes (no external assets needed).

static var _mats: Dictionary = {}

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

static func fx_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m

static func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, emissive: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c, emissive)
	mi.position = pos
	mi.rotation_degrees = rot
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
	m.rings = 24
	m.ring_segments = 6
	return m

static func team_ring(parent: Node3D, team: int, r: float) -> void:
	var c := Global.team_color(team)
	var mi := part(parent, torus(r * 0.85, r), c, Vector3(0, 0.06, 0), Vector3.ZERO, 0.6)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ heroes
static func hero(pd: Dictionary, team: int) -> Node3D:
	var root := Node3D.new()
	var c: Color = pd["color"]
	var acc: Color = pd["accent"]
	var tc := Global.team_color(team)
	var style: String = pd["style"]
	team_ring(root, team, 1.1)
	var bulk := 1.0
	if style == "tank":
		bulk = 1.3
	elif style == "beast":
		bulk = 1.2
	# legs
	part(root, capsule(0.18 * bulk, 0.9), c.darkened(0.35), Vector3(-0.22 * bulk, 0.45, 0))
	part(root, capsule(0.18 * bulk, 0.9), c.darkened(0.35), Vector3(0.22 * bulk, 0.45, 0))
	# body
	part(root, capsule(0.42 * bulk, 1.3), c, Vector3(0, 1.35, 0))
	# team sash
	part(root, box(Vector3(0.9 * bulk, 0.18, 0.9 * bulk)), tc, Vector3(0, 1.15, 0))
	# head
	part(root, sphere(0.3 * (1.1 if bulk > 1.0 else 1.0)), Color(0.93, 0.8, 0.68) if style != "beast" and style != "tank" else c.lightened(0.2), Vector3(0, 2.25, 0))
	# eyes (face the +Z direction = forward)
	part(root, sphere(0.06, 6), Color(0.1, 0.1, 0.1), Vector3(-0.11, 2.3, 0.26))
	part(root, sphere(0.06, 6), Color(0.1, 0.1, 0.1), Vector3(0.11, 2.3, 0.26))
	# arms
	part(root, capsule(0.13 * bulk, 0.9), c.darkened(0.15), Vector3(-0.55 * bulk, 1.45, 0.1), Vector3(20, 0, 15))
	part(root, capsule(0.13 * bulk, 0.9), c.darkened(0.15), Vector3(0.55 * bulk, 1.45, 0.1), Vector3(20, 0, -15))
	match style:
		"tank":
			part(root, box(Vector3(1.1, 1.4, 0.18)), acc, Vector3(-0.85, 1.4, 0.45))   # big shield
			part(root, sphere(0.25), acc.darkened(0.3), Vector3(-0.85, 1.4, 0.56))
			part(root, box(Vector3(1.2, 0.25, 0.6)), c.darkened(0.2), Vector3(0, 2.0, 0)) # pauldrons
		"fighter":
			part(root, box(Vector3(0.12, 1.6, 0.35)), acc, Vector3(0.75, 1.5, 0.5), Vector3(35, 0, 0)) # greatsword
			part(root, box(Vector3(0.5, 0.1, 0.12)), Color(0.4, 0.3, 0.2), Vector3(0.75, 1.0, 0.2))
			part(root, cyl(0.0, 0.35, 0.5), c.darkened(0.3), Vector3(0, 2.65, 0))
		"witch":
			part(root, cyl(0.0, 0.42, 1.1), c.darkened(0.4), Vector3(0, 2.85, 0))         # pointed hat
			part(root, cyl(0.7, 0.7, 0.05), c.darkened(0.4), Vector3(0, 2.45, 0))         # brim
			part(root, cyl(0.05, 0.05, 2.4), Color(0.35, 0.25, 0.15), Vector3(0.7, 1.4, 0.3))
			part(root, sphere(0.2), acc, Vector3(0.7, 2.65, 0.3), Vector3.ZERO, 2.0)
		"mage":
			part(root, torus(0.32, 0.4), acc, Vector3(0, 2.7, 0), Vector3(0, 0, 0), 1.5)  # halo
			part(root, cyl(0.05, 0.05, 2.2), Color(0.85, 0.85, 0.9), Vector3(0.7, 1.3, 0.3))
			part(root, sphere(0.22), acc, Vector3(0.7, 2.5, 0.3), Vector3.ZERO, 2.5)
			part(root, cyl(0.42, 0.65, 0.8), c.darkened(0.15), Vector3(0, 0.6, 0))        # robe
		"assassin":
			part(root, box(Vector3(0.06, 0.1, 1.1)), acc, Vector3(-0.6, 1.1, 0.5), Vector3(0, 0, 0), 1.0)
			part(root, box(Vector3(0.06, 0.1, 1.1)), acc, Vector3(0.6, 1.1, 0.5), Vector3(0, 0, 0), 1.0)
			part(root, cyl(0.0, 0.34, 0.6), c.darkened(0.3), Vector3(0, 2.55, -0.05))      # hood
			part(root, box(Vector3(0.3, 0.05, 0.05)), acc, Vector3(0, 2.32, 0.29), Vector3.ZERO, 3.0)
		"beast":
			part(root, cyl(0.0, 0.1, 0.6), acc, Vector3(-0.22, 2.6, 0), Vector3(0, 0, 25))  # horns
			part(root, cyl(0.0, 0.1, 0.6), acc, Vector3(0.22, 2.6, 0), Vector3(0, 0, -25))
			part(root, cyl(0.12, 0.2, 1.4), acc, Vector3(0.75, 1.2, 0.4), Vector3(40, 0, 0)) # club
			part(root, sphere(0.25), Color(0.3, 0.6, 0.2), Vector3(0, 1.9, -0.35))         # moss
		"archer":
			part(root, torus(0.75, 0.85), acc, Vector3(-0.7, 1.5, 0.35), Vector3(0, 90, 90))
			part(root, cyl(0.15, 0.15, 0.9), Color(0.45, 0.3, 0.2), Vector3(0.1, 1.6, -0.45), Vector3(15, 0, 0)) # quiver
			part(root, cyl(0.0, 0.32, 0.45), c.darkened(0.25), Vector3(0, 2.6, 0))
		"gunner":
			part(root, box(Vector3(0.18, 0.22, 1.2)), Color(0.25, 0.25, 0.28), Vector3(0.6, 1.4, 0.55))
			part(root, cyl(0.07, 0.07, 0.5), acc, Vector3(0.6, 1.4, 1.25), Vector3(90, 0, 0), 1.0)
			part(root, cyl(0.6, 0.6, 0.06), Color(0.35, 0.25, 0.15), Vector3(0, 2.5, 0))   # hat
			part(root, cyl(0.28, 0.3, 0.35), Color(0.35, 0.25, 0.15), Vector3(0, 2.68, 0))
	return root

# ------------------------------------------------------------------ minions
static func minion(mtype: String, team: int) -> Node3D:
	var root := Node3D.new()
	var tc := Global.team_color(team)
	var dark := tc.darkened(0.45)
	team_ring(root, team, 0.6)
	match mtype:
		"melee":
			part(root, capsule(0.32, 1.1), dark, Vector3(0, 0.75, 0))
			part(root, sphere(0.24), tc, Vector3(0, 1.45, 0))
			part(root, box(Vector3(0.08, 0.8, 0.15)), Color(0.8, 0.8, 0.85), Vector3(0.4, 0.9, 0.3), Vector3(30, 0, 0))
		"caster":
			part(root, capsule(0.28, 1.0), dark, Vector3(0, 0.7, 0))
			part(root, cyl(0.0, 0.28, 0.5), tc, Vector3(0, 1.5, 0))
			part(root, sphere(0.15), tc.lightened(0.4), Vector3(0.35, 1.1, 0.3), Vector3.ZERO, 2.0)
		"cannon":
			part(root, box(Vector3(1.1, 0.6, 1.4)), dark, Vector3(0, 0.6, 0))
			part(root, cyl(0.22, 0.22, 1.2), Color(0.3, 0.3, 0.32), Vector3(0, 1.05, 0.4), Vector3(80, 0, 0))
			part(root, cyl(0.35, 0.35, 0.15), Color(0.35, 0.25, 0.15), Vector3(-0.62, 0.35, -0.3), Vector3(0, 0, 90))
			part(root, cyl(0.35, 0.35, 0.15), Color(0.35, 0.25, 0.15), Vector3(0.62, 0.35, -0.3), Vector3(0, 0, 90))
			part(root, sphere(0.2), tc, Vector3(0, 1.0, -0.4), Vector3.ZERO, 1.5)
	return root

# ------------------------------------------------------------------ structures
static func tower(team: int) -> Node3D:
	var root := Node3D.new()
	var tc := Global.team_color(team)
	var stone := Color(0.62, 0.6, 0.56)
	part(root, cyl(2.0, 2.4, 1.0, 8), stone.darkened(0.2), Vector3(0, 0.5, 0))
	part(root, cyl(1.2, 1.6, 5.0, 8), stone, Vector3(0, 3.5, 0))
	part(root, cyl(1.8, 1.4, 0.8, 8), stone.darkened(0.1), Vector3(0, 6.3, 0))
	var crystal := part(root, sphere(0.8, 8), tc, Vector3(0, 7.6, 0), Vector3.ZERO, 2.5)
	crystal.name = "Crystal"
	return root

static func core(team: int) -> Node3D:
	var root := Node3D.new()
	var tc := Global.team_color(team)
	part(root, cyl(4.2, 4.8, 1.0, 10), Color(0.55, 0.52, 0.5), Vector3(0, 0.5, 0))
	part(root, cyl(3.0, 3.6, 1.0, 10), Color(0.65, 0.62, 0.58), Vector3(0, 1.5, 0))
	var crystal := Node3D.new()
	crystal.name = "Crystal"
	crystal.position = Vector3(0, 5.0, 0)
	root.add_child(crystal)
	part(crystal, box(Vector3(2.2, 2.2, 2.2)), tc, Vector3.ZERO, Vector3(45, 0, 35), 2.0)
	part(crystal, box(Vector3(1.4, 3.6, 1.4)), tc.lightened(0.3), Vector3.ZERO, Vector3(0, 45, 0), 1.5)
	for i in 4:
		var a := i * PI / 2.0
		part(root, cyl(0.3, 0.4, 3.2, 6), Color(0.55, 0.52, 0.5), Vector3(cos(a) * 3.3, 3.0, sin(a) * 3.3))
		part(root, sphere(0.35, 8), tc, Vector3(cos(a) * 3.3, 4.8, sin(a) * 3.3), Vector3.ZERO, 2.0)
	return root

# ------------------------------------------------------------------ monsters
static func monster(shape: String, c: Color, size: float) -> Node3D:
	var root := Node3D.new()
	var s := size
	match shape:
		"wolf":
			part(root, capsule(0.35 * s, 1.5 * s), c, Vector3(0, 0.7 * s, 0), Vector3(90, 0, 0))
			part(root, sphere(0.3 * s), c.lightened(0.1), Vector3(0, 0.95 * s, 0.75 * s))
			part(root, cyl(0.0, 0.1 * s, 0.3 * s), c.darkened(0.2), Vector3(-0.15 * s, 1.25 * s, 0.7 * s))
			part(root, cyl(0.0, 0.1 * s, 0.3 * s), c.darkened(0.2), Vector3(0.15 * s, 1.25 * s, 0.7 * s))
			for x in [-0.25, 0.25]:
				for z in [-0.45, 0.45]:
					part(root, cyl(0.08 * s, 0.08 * s, 0.6 * s), c.darkened(0.3), Vector3(x * s, 0.3 * s, z * s))
			part(root, sphere(0.06 * s, 6), Color(1, 0.9, 0.2), Vector3(-0.12 * s, 1.0 * s, 1.0 * s), Vector3.ZERO, 3.0)
			part(root, sphere(0.06 * s, 6), Color(1, 0.9, 0.2), Vector3(0.12 * s, 1.0 * s, 1.0 * s), Vector3.ZERO, 3.0)
		"golem":
			part(root, sphere(0.9 * s, 10), c, Vector3(0, 1.4 * s, 0))
			part(root, sphere(0.45 * s, 8), c.lightened(0.15), Vector3(0, 2.4 * s, 0.1 * s))
			part(root, capsule(0.3 * s, 1.4 * s), c.darkened(0.2), Vector3(-1.0 * s, 1.2 * s, 0.2 * s), Vector3(0, 0, 15))
			part(root, capsule(0.3 * s, 1.4 * s), c.darkened(0.2), Vector3(1.0 * s, 1.2 * s, 0.2 * s), Vector3(0, 0, -15))
			part(root, capsule(0.3 * s, 0.9 * s), c.darkened(0.3), Vector3(-0.4 * s, 0.4 * s, 0))
			part(root, capsule(0.3 * s, 0.9 * s), c.darkened(0.3), Vector3(0.4 * s, 0.4 * s, 0))
			part(root, sphere(0.35 * s, 8), c.lightened(0.5), Vector3(0, 1.5 * s, 0.75 * s), Vector3.ZERO, 2.5)
		"raptor":
			part(root, capsule(0.3 * s, 1.2 * s), c, Vector3(0, 0.9 * s, 0), Vector3(70, 0, 0))
			part(root, capsule(0.15 * s, 0.7 * s), c, Vector3(0, 1.4 * s, 0.6 * s), Vector3(20, 0, 0))
			part(root, box(Vector3(0.25, 0.25, 0.5) * s), c.lightened(0.15), Vector3(0, 1.75 * s, 0.85 * s))
			part(root, cyl(0.08 * s, 0.06 * s, 0.8 * s), c.darkened(0.3), Vector3(-0.2 * s, 0.4 * s, 0))
			part(root, cyl(0.08 * s, 0.06 * s, 0.8 * s), c.darkened(0.3), Vector3(0.2 * s, 0.4 * s, 0))
			part(root, box(Vector3(0.6, 0.05, 0.4) * s), Color(1, 0.5, 0.2), Vector3(0, 1.2 * s, -0.3 * s), Vector3(-20, 0, 0))
		"drake":
			part(root, capsule(0.8 * s, 3.0 * s), c, Vector3(0, 1.4 * s, 0), Vector3(90, 0, 0))
			part(root, capsule(0.35 * s, 1.4 * s), c, Vector3(0, 2.2 * s, 1.6 * s), Vector3(40, 0, 0))
			part(root, box(Vector3(0.55, 0.45, 0.9) * s), c.lightened(0.1), Vector3(0, 2.75 * s, 2.2 * s))
			part(root, box(Vector3(2.8, 0.08, 1.4) * s), c.lightened(0.3), Vector3(-1.8 * s, 2.0 * s, 0), Vector3(0, 0, 20), 0.6)
			part(root, box(Vector3(2.8, 0.08, 1.4) * s), c.lightened(0.3), Vector3(1.8 * s, 2.0 * s, 0), Vector3(0, 0, -20), 0.6)
			part(root, cyl(0.05 * s, 0.4 * s, 2.0 * s), c.darkened(0.2), Vector3(0, 1.2 * s, -2.1 * s), Vector3(-80, 0, 0))
			part(root, sphere(0.1 * s, 6), Color(0.6, 0.9, 1.0), Vector3(-0.2 * s, 2.9 * s, 2.6 * s), Vector3.ZERO, 3.0)
			part(root, sphere(0.1 * s, 6), Color(0.6, 0.9, 1.0), Vector3(0.2 * s, 2.9 * s, 2.6 * s), Vector3.ZERO, 3.0)
		"colossus":
			part(root, box(Vector3(2.4, 2.6, 1.6) * s), c, Vector3(0, 2.6 * s, 0))
			part(root, box(Vector3(1.0, 0.9, 0.9) * s), c.lightened(0.1), Vector3(0, 4.3 * s, 0.2 * s))
			part(root, box(Vector3(0.6, 2.4, 0.6) * s), c.darkened(0.2), Vector3(-1.6 * s, 2.4 * s, 0.2 * s))
			part(root, box(Vector3(0.6, 2.4, 0.6) * s), c.darkened(0.2), Vector3(1.6 * s, 2.4 * s, 0.2 * s))
			part(root, box(Vector3(0.7, 1.4, 0.7) * s), c.darkened(0.3), Vector3(-0.6 * s, 0.7 * s, 0))
			part(root, box(Vector3(0.7, 1.4, 0.7) * s), c.darkened(0.3), Vector3(0.6 * s, 0.7 * s, 0))
			part(root, box(Vector3(0.8, 0.15, 0.1) * s), Color(0.8, 0.4, 1.0), Vector3(0, 4.4 * s, 0.68 * s), Vector3.ZERO, 3.0)
			part(root, sphere(0.45 * s, 8), Color(0.8, 0.4, 1.0), Vector3(0, 2.8 * s, 0.85 * s), Vector3.ZERO, 2.5)
	return root
