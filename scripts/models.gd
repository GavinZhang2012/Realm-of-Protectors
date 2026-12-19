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
const WOOD := Color(0.42, 0.28, 0.16)
const IVORY_C := Color(0.95, 0.9, 0.8)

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

static var no_ring := false   # v1.5: key art builds heroes without the team ring under their feet

static func team_ring(parent: Node3D, team: int, r: float) -> void:
	if no_ring:
		return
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

# ------------------------------------------------------------------ heroes (v1.2: animated rig + skins)
static var _rig_cache: Dictionary = {}

## A Protector built from parts so it can animate:
##   "Body"                          torso, head, cape, hat... (one merged mesh)
##   "LegL" "LegR" "ArmL" "ArmR"     Node3D pivots at the hip / shoulder, each with a "Mesh" child.
##                                   An arm carries its hand and whatever it holds (sword, staff, bow...).
##   "Spin"                          optional skin parts that move on their own (rings, wings, stars).
##   "Tip" / "TipBase" (and "TipL")  markers on the weapon for swing trails; "Muzzle" for guns.
## `skin` is an entry from Skins.LIST, or {} for the default look. Meshes are cached per look.
static func hero(pd: Dictionary, team: int, skin: Dictionary = {}) -> Node3D:
	var key := "rig_%s_%d_%s%s" % [pd["name"], team, str(skin.get("id", "")), "_nr" if no_ring else ""]
	if not _rig_cache.has(key):
		_rig_cache[key] = _build_rig(pd, team, skin)
	var data: Dictionary = _rig_cache[key]
	var root := Node3D.new()
	root.set_meta("extra", str(skin.get("extra", "")))
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = data["Body"]
	body.material_override = Props.unit_material()
	root.add_child(body)
	for pn in ["LegL", "LegR", "ArmL", "ArmR", "Spin"]:
		if not data.has(pn):
			continue
		var p := Node3D.new()
		p.name = pn
		p.position = data[pn + "_pos"]
		root.add_child(p)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = data[pn]
		mi.material_override = Props.unit_material()
		p.add_child(mi)
	var tips: Dictionary = data["tips"]
	for tn in tips:
		var t: Array = tips[tn]
		var arm: Node3D = root.get_node(str(t[0]))
		for k in 2:
			var mk := Node3D.new()
			mk.name = str(tn) + ("" if k == 0 else "Base")
			mk.position = (t[1] if k == 0 else t[2]) - arm.position
			arm.add_child(mk)
	return root

static func _build_rig(pd: Dictionary, team: int, skin: Dictionary) -> Dictionary:
	var style: String = pd["style"]
	var b := 1.3 if style == "tank" else (1.2 if style == "beast" else 1.0)
	var pivots := {"LegL": Vector3(-0.22 * b, 1.0, 0), "LegR": Vector3(0.22 * b, 1.0, 0),
		"ArmL": Vector3(-0.5 * b, 1.88, 0.05), "ArmR": Vector3(0.5 * b, 1.88, 0.05), "Spin": Vector3(0, 2.25, 0)}
	var g := {}
	for n in ["Body", "LegL", "LegR", "ArmL", "ArmR", "Spin"]:
		g[n] = Node3D.new()
	var body: Node3D = g["Body"]
	var arm_l: Node3D = g["ArmL"]
	var arm_r: Node3D = g["ArmR"]
	var spin: Node3D = g["Spin"]
	var c: Color = skin.get("color", pd["color"])
	var acc: Color = skin.get("accent", pd["accent"])
	var extra: String = str(skin.get("extra", ""))
	var tc := Global.team_color(team)
	var tips := {}
	team_ring(body, team, 1.1)
	var face := Color(0.95, 0.8, 0.68) if style != "beast" and style != "tank" else c.lightened(0.2)
	# legs (boots + leg) on their hip pivots
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var leg: Node3D = g["LegL" if i == 0 else "LegR"]
		part(leg, cyl(0.19 * b, 0.23 * b, 0.38, 10), LEATHER, Vector3(sx * 0.22 * b, 0.19, 0.05))
		part(leg, capsule(0.17 * b, 0.85), c.darkened(0.38), Vector3(sx * 0.22 * b, 0.68, 0))
	# torso, tabard in team colour, belt with a gold buckle
	part(body, capsule(0.42 * b, 1.3), c, Vector3(0, 1.36, 0))
	part(body, box(Vector3(0.5 * b, 0.95, 0.08)), tc.darkened(0.1), Vector3(0, 1.2, 0.4 * b))
	part(body, box(Vector3(0.5 * b, 0.08, 0.09)), GOLD, Vector3(0, 1.65, 0.41 * b), Vector3.ZERO, 0.3)
	part(body, cyl(0.45 * b, 0.45 * b, 0.15, 16), LEATHER, Vector3(0, 0.98, 0))
	part(body, box(Vector3(0.17, 0.13, 0.07)), GOLD, Vector3(0, 0.98, 0.46 * b), Vector3.ZERO, 0.5)
	for sx in [-1.0, 1.0]:
		part(body, sphere(0.23 * b, 12), acc.darkened(0.1), Vector3(sx * 0.5 * b, 1.86, 0), Vector3.ZERO, 0.0, Vector3(1.2, 0.7, 1.1))
	part(body, box(Vector3(0.82 * b, 1.4, 0.05)), tc.darkened(0.4), Vector3(0, 1.32, -0.44 * b), Vector3(-9, 0, 0))
	part(body, sphere(0.3 * (1.1 if b > 1.0 else 1.0), 16), face, Vector3(0, 2.25, 0))
	for sx in [-1.0, 1.0]:
		part(body, sphere(0.07, 8), Color(0.08, 0.08, 0.1), Vector3(sx * 0.115, 2.3, 0.262), Vector3.ZERO, 0.0, Vector3(1, 1.25, 1))
		part(body, sphere(0.025, 6), Color(1, 1, 1), Vector3(sx * 0.115 + 0.022, 2.33, 0.318), Vector3.ZERO, 1.0)
	# arms and hands
	var hand := face if style != "tank" else c.darkened(0.3)
	part(arm_l, capsule(0.13 * b, 0.9), c.darkened(0.15), Vector3(-0.56 * b, 1.45, 0.1), Vector3(20, 0, 15))
	part(arm_r, capsule(0.13 * b, 0.9), c.darkened(0.15), Vector3(0.56 * b, 1.45, 0.1), Vector3(20, 0, -15))
	part(arm_l, sphere(0.13 * b, 10), hand, Vector3(-0.68 * b, 1.04, 0.26))
	part(arm_r, sphere(0.13 * b, 10), hand, Vector3(0.68 * b, 1.04, 0.26))
	match str(pd.get("look", style)):
		"tank":
			var shield_c := c.darkened(0.1) if extra == "magma" else acc
			part(arm_l, box(Vector3(1.1, 1.45, 0.18)), shield_c, Vector3(-0.88, 1.4, 0.45))
			part(arm_l, box(Vector3(1.2, 0.12, 0.2)), GOLD if extra == "" else acc, Vector3(-0.88, 2.08, 0.46), Vector3.ZERO, 0.0 if extra == "" else 2.0)
			part(arm_l, box(Vector3(1.2, 0.12, 0.2)), GOLD if extra == "" else acc, Vector3(-0.88, 0.72, 0.46), Vector3.ZERO, 0.0 if extra == "" else 2.0)
			part(arm_l, sphere(0.25), tc if extra == "" else acc, Vector3(-0.88, 1.4, 0.58), Vector3.ZERO, 1.2 if extra == "" else 3.5)
			part(body, box(Vector3(1.25, 0.26, 0.62)), c.darkened(0.2), Vector3(0, 2.0, 0))
			part(body, cyl(0.32, 0.36, 0.35, 12), c.darkened(0.25), Vector3(0, 2.45, 0))
			part(body, box(Vector3(0.5, 0.08, 0.08)), Color(0.1, 0.1, 0.1) if extra == "" else acc, Vector3(0, 2.33, 0.33), Vector3.ZERO, 0.0 if extra == "" else 4.0)
			tips["Tip"] = ["ArmL", Vector3(-0.88, 2.1, 0.5), Vector3(-0.88, 0.7, 0.5)]
		"fighter":
			part(arm_r, box(Vector3(0.12, 1.7, 0.36)), acc.lightened(0.2), Vector3(0.78, 1.55, 0.5), Vector3(35, 0, 0), 0.4 if extra == "" else 2.2)
			part(arm_r, box(Vector3(0.55, 0.1, 0.14)), GOLD, Vector3(0.78, 1.0, 0.2), Vector3(35, 0, 0))
			part(body, cyl(0.0, 0.36, 0.55, 12), c.darkened(0.3), Vector3(0, 2.68, 0))
			part(body, cyl(0.02, 0.06, 0.5, 6), tc.lightened(0.3) if extra == "" else acc, Vector3(0, 3.0, -0.1), Vector3(-30, 0, 0), 0.0 if extra == "" else 2.0)
			tips["Tip"] = ["ArmR", Vector3(0.78, 2.25, 0.99), Vector3(0.78, 1.05, 0.25)]
		"witch":
			part(body, cyl(0.0, 0.44, 1.15, 14), c.darkened(0.4), Vector3(0, 2.9, -0.05), Vector3(-8, 0, 0))
			part(body, cyl(0.72, 0.72, 0.05, 20), c.darkened(0.4), Vector3(0, 2.46, 0))
			part(body, cyl(0.46, 0.46, 0.1, 14), acc, Vector3(0, 2.52, 0), Vector3.ZERO, 0.6)
			part(arm_r, cyl(0.05, 0.05, 2.4), Color(0.35, 0.25, 0.15) if extra == "" else Color(0.75, 0.9, 1.0), Vector3(0.72, 1.4, 0.3))
			if extra == "ice":
				part(arm_r, gem(0.26), acc, Vector3(0.72, 2.72, 0.3), Vector3.ZERO, 3.0, Vector3(1, 1.8, 1))
			else:
				part(arm_r, sphere(0.22), acc, Vector3(0.72, 2.68, 0.3), Vector3.ZERO, 3.0)
			part(body, cyl(0.45, 0.68, 0.85, 14), c.darkened(0.2), Vector3(0, 0.62, 0))
			tips["Tip"] = ["ArmR", Vector3(0.72, 2.68, 0.3), Vector3(0.72, 2.0, 0.3)]
		"mage":
			if extra == "":
				part(body, torus(0.32, 0.4), acc, Vector3(0, 2.72, 0), Vector3.ZERO, 2.5)
			part(arm_r, cyl(0.05, 0.05, 2.3), Color(0.88, 0.86, 0.92) if extra == "" else Color(0.2, 0.15, 0.25), Vector3(0.72, 1.35, 0.3))
			if extra == "eclipse":
				part(arm_r, sphere(0.24, 14), Color(0.05, 0.03, 0.08), Vector3(0.72, 2.62, 0.3))
				part(arm_r, torus(0.27, 0.34), acc, Vector3(0.72, 2.62, 0.3), Vector3(90, 0, 0), 4.0)
			else:
				part(arm_r, gem(0.24), acc, Vector3(0.72, 2.6, 0.3), Vector3.ZERO, 3.5, Vector3(1, 1.5, 1))
			part(body, cyl(0.42, 0.7, 0.9, 16), c.darkened(0.15), Vector3(0, 0.62, 0))
			part(body, cyl(0.7, 0.7, 0.08, 16), GOLD if extra == "" else acc, Vector3(0, 0.2, 0), Vector3.ZERO, 0.0 if extra == "" else 1.5)
			tips["Tip"] = ["ArmR", Vector3(0.72, 2.6, 0.3), Vector3(0.72, 2.0, 0.3)]
		"assassin":
			var bem := 1.5 if extra == "" else 3.5
			part(arm_l, box(Vector3(0.06, 0.1, 1.15)), acc, Vector3(-0.62, 1.1, 0.5), Vector3.ZERO, bem)
			part(arm_r, box(Vector3(0.06, 0.1, 1.15)), acc, Vector3(0.62, 1.1, 0.5), Vector3.ZERO, bem)
			part(body, cyl(0.0, 0.36, 0.65, 12), c.darkened(0.3), Vector3(0, 2.57, -0.06))
			part(body, sphere(0.34, 12), c.darkened(0.3), Vector3(0, 2.3, -0.06), Vector3.ZERO, 0.0, Vector3(1, 1, 0.9))
			part(body, box(Vector3(0.32 if extra == "" else 0.46, 0.05 if extra == "" else 0.09, 0.05)), acc, Vector3(0, 2.32, 0.3), Vector3.ZERO, 4.0)
			part(body, box(Vector3(0.34, 0.16, 0.06)), Color(0.12, 0.12, 0.14), Vector3(0, 2.17, 0.27))
			tips["Tip"] = ["ArmR", Vector3(0.62, 1.1, 1.08), Vector3(0.62, 1.1, 0.15)]
			tips["TipL"] = ["ArmL", Vector3(-0.62, 1.1, 1.08), Vector3(-0.62, 1.1, 0.15)]
		"beast":
			if extra != "antlers":
				part(body, cyl(0.0, 0.1, 0.65, 8), acc.lightened(0.3), Vector3(-0.22, 2.62, 0), Vector3(0, 0, 28))
				part(body, cyl(0.0, 0.1, 0.65, 8), acc.lightened(0.3), Vector3(0.22, 2.62, 0), Vector3(0, 0, -28))
			part(arm_r, cyl(0.13, 0.22, 1.45, 10), acc if extra == "" else c.darkened(0.2), Vector3(0.78, 1.2, 0.4), Vector3(40, 0, 0))
			for k in 4:
				part(arm_r, cyl(0.0, 0.06, 0.18, 5), Color(0.85, 0.85, 0.8) if extra == "" else acc, Vector3(0.78, 1.55 + k * 0.12, 0.7 + k * 0.1), Vector3(40, k * 90, 90), 0.0 if extra == "" else 1.5)
			part(body, sphere(0.28), Color(0.3, 0.55, 0.2) if extra == "" else acc, Vector3(0, 1.9, -0.36))
			tips["Tip"] = ["ArmR", Vector3(0.78, 1.76, 0.87), Vector3(0.78, 0.7, -0.05)]
		"archer":
			part(arm_l, torus(0.78, 0.86), acc, Vector3(-0.72, 1.5, 0.35), Vector3(0, 90, 90), 0.0 if extra == "" else 2.5)
			part(arm_l, box(Vector3(0.02, 1.5, 0.02)), Color(0.95, 0.95, 0.9), Vector3(-0.72, 1.5, 0.35), Vector3.ZERO, 0.5 if extra == "" else 3.0)
			part(body, cyl(0.15, 0.15, 0.9), Color(0.45, 0.3, 0.2), Vector3(0.1, 1.6, -0.45), Vector3(15, 0, 0))
			for k in 3:
				part(body, cyl(0.0, 0.05, 0.16, 4), Color(0.95, 0.9, 0.8) if extra == "" else acc, Vector3(0.02 + k * 0.08, 2.1, -0.38), Vector3(15, 0, 0), 0.0 if extra == "" else 2.0)
			part(body, cyl(0.0, 0.33, 0.5, 12), c.darkened(0.25), Vector3(0, 2.62, 0))
			part(body, cyl(0.02, 0.04, 0.6, 6), acc, Vector3(0.12, 2.75, -0.2), Vector3(-50, 0, 0))
			tips["Muzzle"] = ["ArmL", Vector3(-0.72, 1.5, 0.6), Vector3(-0.72, 1.5, 0.35)]
		"gunner":
			var gun_c := Color(0.25, 0.25, 0.28) if extra == "" else GOLD
			part(arm_r, box(Vector3(0.2, 0.24, 1.25)), gun_c, Vector3(0.6, 1.4, 0.55), Vector3.ZERO, 0.0 if extra == "" else 0.8)
			part(arm_r, cyl(0.08, 0.08, 0.55), GOLD if extra == "" else Color(1.0, 0.88, 0.5), Vector3(0.6, 1.4, 1.27), Vector3(90, 0, 0), 0.0 if extra == "" else 1.2)
			part(arm_r, sphere(0.09, 8), acc, Vector3(0.6, 1.4, 1.56), Vector3.ZERO, 3.0)
			var hat := Color(0.35, 0.25, 0.15) if extra == "" else Color(0.12, 0.1, 0.1)
			part(body, cyl(0.62, 0.62, 0.06, 20), hat, Vector3(0, 2.5, 0))
			part(body, cyl(0.28, 0.31, 0.36, 14), hat, Vector3(0, 2.68, 0))
			part(body, cyl(0.31, 0.31, 0.07, 14), tc if extra == "" else GOLD, Vector3(0, 2.56, 0), Vector3.ZERO, 0.0 if extra == "" else 1.5)
			tips["Muzzle"] = ["ArmR", Vector3(0.6, 1.4, 1.62), Vector3(0.6, 1.4, 1.0)]
		# ---------------------------------------------------------- v1.4 advanced Protectors
		"halberd":
			var em_h := 0.6 if extra == "" else 2.5
			part(arm_r, cyl(0.05, 0.05, 3.3), WOOD, Vector3(0.72, 1.7, 0.35))
			part(arm_r, box(Vector3(0.08, 0.65, 0.6)), acc.lightened(0.15), Vector3(0.72, 2.95, 0.62), Vector3.ZERO, em_h)
			part(arm_r, cyl(0.0, 0.08, 0.45, 6), Color(0.85, 0.87, 0.92), Vector3(0.72, 3.5, 0.35))
			part(body, sphere(0.34, 14), c.darkened(0.3), Vector3(0, 2.36, 0), Vector3.ZERO, 0.0, Vector3(1, 0.85, 1))
			for sx in [-1.0, 1.0]:
				part(body, cyl(0.0, 0.08, 0.65, 6), IVORY_C, Vector3(sx * 0.36, 2.65, 0), Vector3(0, 0, -sx * 35))
			part(body, box(Vector3(0.36, 0.06, 0.05)), acc, Vector3(0, 2.28, 0.3), Vector3.ZERO, 3.0)
			tips["Tip"] = ["ArmR", Vector3(0.72, 3.2, 0.65), Vector3(0.72, 1.6, 0.35)]
		"anchor":
			var em_a := 0.4 if extra == "" else 2.2
			part(arm_r, cyl(0.07, 0.07, 2.4), Color(0.35, 0.38, 0.42), Vector3(0.74, 1.4, 0.45), Vector3(25, 0, 0))
			part(arm_r, box(Vector3(0.8, 0.1, 0.1)), Color(0.35, 0.38, 0.42), Vector3(0.74, 2.3, 0.9), Vector3(25, 0, 0))
			part(arm_r, torus(0.45, 0.55), acc, Vector3(0.74, 0.55, 0.05), Vector3(25, 90, 0), em_a, Vector3(1, 1, 0.6))
			part(arm_r, torus(0.1, 0.16), GOLD, Vector3(0.74, 2.55, 1.0), Vector3(25, 90, 0))
			part(body, cyl(0.62, 0.62, 0.06, 3), Color(0.12, 0.12, 0.16), Vector3(0, 2.5, 0), Vector3(0, 60, 0))
			part(body, cyl(0.28, 0.31, 0.3, 12), Color(0.12, 0.12, 0.16), Vector3(0, 2.66, 0))
			part(body, box(Vector3(0.5, 0.06, 0.06)), acc, Vector3(0, 2.55, 0.3), Vector3.ZERO, 2.0)
			tips["Tip"] = ["ArmR", Vector3(0.74, 0.5, 0.05), Vector3(0.74, 2.2, 0.85)]
		"twin":
			part(arm_r, box(Vector3(0.08, 1.5, 0.22)), Color(0.9, 0.92, 0.98), Vector3(0.78, 1.5, 0.5), Vector3(35, 0, 0), 0.6 if extra == "" else 2.5)
			part(arm_r, box(Vector3(0.45, 0.08, 0.12)), acc, Vector3(0.78, 1.0, 0.2), Vector3(35, 0, 0), 1.5)
			part(body, box(Vector3(0.18, 2.0, 0.5)), Color(0.55, 0.58, 0.66), Vector3(0.1, 1.7, -0.55), Vector3(0, 0, 35), 0.3)
			part(body, box(Vector3(0.6, 0.1, 0.14)), acc, Vector3(-0.3, 1.1, -0.52), Vector3(0, 0, 35), 1.5)
			part(body, capsule(0.1, 0.9), acc.darkened(0.3), Vector3(0, 2.1, -0.35), Vector3(-25, 0, 0))
			part(body, sphere(0.12, 8), acc, Vector3(0, 2.5, -0.22), Vector3.ZERO, 2.0)
			tips["Tip"] = ["ArmR", Vector3(0.78, 2.15, 0.95), Vector3(0.78, 1.05, 0.25)]
		"cubes":
			part(arm_r, cyl(0.05, 0.05, 2.3), Color(0.85, 0.85, 0.95), Vector3(0.72, 1.35, 0.3))
			part(arm_r, box(Vector3(0.36, 0.36, 0.36)), acc, Vector3(0.72, 2.62, 0.3), Vector3(45, 45, 0), 3.5)
			for k in 4:
				var ang := k * TAU / 4.0
				part(spin, box(Vector3(0.2, 0.2, 0.2)), acc if k % 2 == 0 else c.lightened(0.3), Vector3(cos(ang) * 0.85, 2.2, sin(ang) * 0.85), Vector3(45, 45, 0), 3.0 if k % 2 == 0 else 1.0)
			part(body, cyl(0.42, 0.7, 0.9, 4), c.darkened(0.15), Vector3(0, 0.62, 0), Vector3(0, 45, 0))
			part(body, box(Vector3(0.7, 0.08, 0.7)), acc, Vector3(0, 2.52, 0), Vector3(0, 45, 0), 2.0)
			tips["Tip"] = ["ArmR", Vector3(0.72, 2.62, 0.3), Vector3(0.72, 2.0, 0.3)]
		"fans":
			for side in [arm_l, arm_r]:
				var sx := -1.0 if side == arm_l else 1.0
				part(side, cyl(0.6, 0.6, 0.04, 10), acc, Vector3(sx * 0.75, 1.35, 0.4), Vector3(90, 0, sx * 20), 0.8 if extra == "" else 2.5, Vector3(1, 1, 0.55))
				part(side, cyl(0.05, 0.05, 0.55), WOOD, Vector3(sx * 0.72, 1.05, 0.3))
			part(body, sphere(0.2, 10), c.darkened(0.3), Vector3(0, 2.55, -0.12))
			for k in 5:
				var ang := k * TAU / 5.0
				part(body, sphere(0.07, 6), acc.lightened(0.2), Vector3(cos(ang) * 0.13, 2.6 + sin(ang) * 0.13, -0.3), Vector3.ZERO, 2.0)
			part(body, cyl(0.45, 0.72, 0.9, 16), c.darkened(0.15), Vector3(0, 0.62, 0))
			tips["Tip"] = ["ArmR", Vector3(1.0, 1.35, 0.6), Vector3(0.6, 1.35, 0.3)]
			tips["TipL"] = ["ArmL", Vector3(-1.0, 1.35, 0.6), Vector3(-0.6, 1.35, 0.3)]
		"eye":
			part(arm_r, cyl(0.05, 0.05, 2.8), Color(0.3, 0.25, 0.2), Vector3(0.72, 1.6, 0.3))
			part(arm_r, torus(0.2, 0.28), GOLD, Vector3(0.72, 3.0, 0.3), Vector3(90, 0, 0), 0.5)
			part(arm_r, sphere(0.17, 12), Color(0.95, 0.95, 0.9), Vector3(0.72, 3.0, 0.3), Vector3.ZERO, 0.8)
			part(arm_r, sphere(0.08, 8), acc, Vector3(0.72, 3.0, 0.43), Vector3.ZERO, 4.0)
			part(body, cyl(0.1, 0.42, 0.7, 14), c.darkened(0.35), Vector3(0, 2.45, -0.05))
			part(body, cyl(0.42, 0.7, 0.9, 16), c.darkened(0.15), Vector3(0, 0.62, 0))
			part(body, sphere(0.06, 6), acc, Vector3(0, 2.45, 0.29), Vector3.ZERO, 4.0)
			tips["Tip"] = ["ArmR", Vector3(0.72, 3.0, 0.3), Vector3(0.72, 2.2, 0.3)]
		"crescent":
			var em_c := 1.5 if extra == "" else 3.5
			part(arm_r, torus(0.55, 0.65), acc, Vector3(0.7, 1.25, 0.55), Vector3(0, 90, 0), em_c, Vector3(1, 1, 0.5))
			part(arm_l, box(Vector3(0.06, 0.1, 0.8)), acc, Vector3(-0.62, 1.1, 0.4), Vector3.ZERO, em_c)
			part(body, cyl(0.0, 0.36, 0.6, 12), c.darkened(0.3), Vector3(0, 2.55, -0.06))
			part(body, torus(0.16, 0.22), acc, Vector3(0, 2.62, 0.2), Vector3(0, 0, 0), 4.0, Vector3(1, 1, 0.4))
			part(body, box(Vector3(0.34, 0.16, 0.06)), Color(0.12, 0.12, 0.16), Vector3(0, 2.17, 0.27))
			tips["Tip"] = ["ArmR", Vector3(0.7, 1.85, 0.55), Vector3(0.7, 0.7, 0.55)]
		"spear":
			part(arm_r, cyl(0.045, 0.045, 3.6), WOOD, Vector3(0.75, 1.4, 0.5), Vector3(60, 0, 0))
			part(arm_r, cyl(0.0, 0.12, 0.55, 6), Color(0.88, 0.9, 0.95), Vector3(0.75, 2.3, 2.1), Vector3(60, 0, 0), 0.6 if extra == "" else 2.5)
			part(arm_r, cyl(0.06, 0.1, 0.25, 8), acc, Vector3(0.75, 2.12, 1.8), Vector3(60, 0, 0), 1.0)
			part(body, sphere(0.33, 14), c.darkened(0.2), Vector3(0, 2.36, 0), Vector3.ZERO, 0.0, Vector3(1, 0.85, 1))
			part(body, cyl(0.02, 0.12, 0.5, 8), acc, Vector3(0, 2.75, -0.1), Vector3(-25, 0, 0), 1.0)
			part(body, cyl(0.025, 0.025, 1.6), WOOD, Vector3(0.25, 2.2, -0.5))
			part(body, box(Vector3(0.5, 0.7, 0.03)), acc, Vector3(0.5, 2.6, -0.5), Vector3.ZERO, 0.8)
			tips["Tip"] = ["ArmR", Vector3(0.75, 2.35, 2.2), Vector3(0.75, 1.3, 0.4)]
		"katana":
			part(arm_r, box(Vector3(0.05, 0.1, 1.9)), Color(0.88, 0.9, 1.0), Vector3(0.62, 1.15, 0.9), Vector3.ZERO, 0.8 if extra == "" else 3.0)
			part(arm_r, box(Vector3(0.07, 0.12, 0.08)), acc, Vector3(0.62, 1.15, 1.9), Vector3.ZERO, 4.0)
			part(arm_r, cyl(0.12, 0.12, 0.04, 10), GOLD, Vector3(0.62, 1.15, 0.0), Vector3(90, 0, 0))
			part(body, box(Vector3(0.08, 0.1, 1.3)), Color(0.12, 0.1, 0.14), Vector3(-0.45, 1.0, -0.1), Vector3(0, 30, 20))
			part(body, cyl(0.0, 0.36, 0.6, 12), c.darkened(0.3), Vector3(0, 2.55, -0.06))
			part(body, box(Vector3(0.42, 0.18, 0.06)), Color(0.1, 0.1, 0.12), Vector3(0, 2.17, 0.27))
			part(body, box(Vector3(0.3, 0.04, 0.05)), acc, Vector3(0, 2.3, 0.3), Vector3.ZERO, 4.0)
			tips["Tip"] = ["ArmR", Vector3(0.62, 1.15, 1.85), Vector3(0.62, 1.15, 0.15)]
		"dragon":
			part(arm_l, torus(0.72, 0.82), acc.darkened(0.2), Vector3(-0.72, 1.5, 0.35), Vector3(0, 90, 90), 0.5 if extra == "" else 2.5)
			part(arm_l, box(Vector3(0.02, 1.4, 0.02)), Color(1.0, 0.8, 0.5), Vector3(-0.72, 1.5, 0.35), Vector3.ZERO, 2.0)
			for sx in [-1.0, 1.0]:
				part(body, cyl(0.0, 0.09, 0.6, 6), IVORY_C, Vector3(sx * 0.2, 2.6, -0.08), Vector3(-35, 0, -sx * 20))
				for k in 3:
					var ln := 1.2 - k * 0.25
					part(body, box(Vector3(ln, 0.06, 0.4)), c.darkened(0.15 + k * 0.1), Vector3(sx * (0.3 + ln * 0.45), 1.95 + k * 0.12, -0.55), Vector3(0, 0, sx * (30 + k * 15)))
			part(body, cyl(0.04, 0.16, 1.1, 8), c.darkened(0.2), Vector3(0, 0.6, -0.7), Vector3(-60, 0, 0))
			part(body, sphere(0.06, 6), acc, Vector3(0, 2.32, 0.27), Vector3.ZERO, 3.0)
			tips["Muzzle"] = ["ArmL", Vector3(-0.72, 1.5, 0.6), Vector3(-0.72, 1.5, 0.35)]
		"cannon":
			var gun_k := Color(0.3, 0.32, 0.38) if extra == "" else GOLD
			part(arm_r, cyl(0.22, 0.26, 1.5, 14), gun_k, Vector3(0.62, 1.5, 0.55), Vector3(90, 0, 0), 0.0 if extra == "" else 0.8)
			part(arm_r, torus(0.2, 0.3), acc, Vector3(0.62, 1.5, 1.3), Vector3(90, 0, 0), 2.0)
			part(arm_r, sphere(0.1, 8), acc, Vector3(0.62, 1.5, 1.35), Vector3.ZERO, 3.0)
			for sx in [-1.0, 1.0]:
				part(body, cyl(0.09, 0.09, 0.06, 12), acc, Vector3(sx * 0.12, 2.4, 0.26), Vector3(90, 0, 0), 2.5)
			part(body, box(Vector3(0.62, 0.06, 0.06)), Color(0.25, 0.2, 0.15), Vector3(0, 2.4, 0.22))
			part(body, sphere(0.31, 14), Color(0.55, 0.35, 0.2), Vector3(0, 2.38, -0.04), Vector3.ZERO, 0.0, Vector3(1.05, 0.7, 1.05))
			tips["Muzzle"] = ["ArmR", Vector3(0.62, 1.5, 1.4), Vector3(0.62, 1.5, 0.8)]
		"wallwing":
			# v1.5 Iskra: hooded huntress with two hand crossbows and bat-like wings (they flap on the Spin pivot)
			for side in [arm_l, arm_r]:
				var sx := -1.0 if side == arm_l else 1.0
				part(side, box(Vector3(0.09, 0.1, 0.75)), WOOD, Vector3(sx * 0.68, 1.06, 0.5))
				part(side, box(Vector3(0.75, 0.05, 0.07)), acc.darkened(0.15), Vector3(sx * 0.68, 1.1, 0.82), Vector3(0, 0, 0), 0.4 if extra == "" else 2.5)
				part(side, box(Vector3(0.02, 0.02, 0.5)), Color(0.9, 0.85, 0.75), Vector3(sx * 0.68, 1.14, 0.75), Vector3.ZERO, 1.2)
			part(body, cyl(0.0, 0.38, 0.62, 12), c.darkened(0.3), Vector3(0, 2.56, -0.06))
			part(body, box(Vector3(0.44, 0.1, 0.06)), acc, Vector3(0, 2.3, 0.28), Vector3.ZERO, 3.0)
			part(body, box(Vector3(0.6, 1.1, 0.06)), c.darkened(0.45), Vector3(0, 1.25, -0.46), Vector3(-8, 0, 0))
			pivots["Spin"] = Vector3(0, 1.95, -0.45)
			# v1.5b: feathered hawk wings - a fan of 6 feathers per side (longer toward the outside),
			# warm brown shading to his accent colour at the glowing tips, over a bony leading edge
			var feather := c.lerp(Color(0.5, 0.38, 0.27), 0.65)
			for sx in [-1.0, 1.0]:
				# leading edge (the wing's "arm")
				var la := deg_to_rad(62.0)
				part(spin, box(Vector3(1.05, 0.11, 0.08)), feather.darkened(0.25), Vector3(sx * (0.16 + cos(la) * 0.52), 2.02 + sin(la) * 0.52, -0.5), Vector3(-18, 0, sx * 62.0))
				for k in 6:
					var ang := 78.0 - k * 15.0
					var ln := 0.72 + k * 0.11
					var d := Vector2(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)))
					var base := Vector3(sx * 0.16, 1.98 - k * 0.03, -0.54 - k * 0.012)
					var mid := base + Vector3(sx * d.x * ln * 0.5, d.y * ln * 0.5, 0)
					var tip := base + Vector3(sx * d.x * (ln - 0.1), d.y * (ln - 0.1), -0.01)
					part(spin, box(Vector3(ln, 0.26 - k * 0.01, 0.03)), feather.lightened(0.04 * k), mid, Vector3(-18, 0, sx * ang))
					part(spin, box(Vector3(0.2, 0.22, 0.04)), acc, tip, Vector3(-18, 0, sx * ang), 1.2 if extra == "" else 3.0)
			tips["Muzzle"] = ["ArmR", Vector3(0.68, 1.1, 0.9), Vector3(0.68, 1.06, 0.4)]
		"shiftbow":
			part(arm_l, torus(0.78, 0.86), acc.darkened(0.1), Vector3(-0.72, 1.5, 0.35), Vector3(0, 90, 90), 0.5 if extra == "" else 2.5)
			part(arm_l, box(Vector3(0.02, 1.5, 0.02)), Color(0.95, 1.0, 0.85), Vector3(-0.72, 1.5, 0.35), Vector3.ZERO, 1.5)
			for sy in [-1.0, 1.0]:
				part(arm_l, box(Vector3(0.05, 0.6, 0.15)), Color(0.88, 0.95, 0.85), Vector3(-0.72, 1.5 + sy * 1.0, 0.35), Vector3.ZERO, 1.2)
			part(body, cyl(0.0, 0.36, 0.55, 12), c.darkened(0.3), Vector3(0, 2.6, -0.04))
			for k in 4:
				part(body, gem(0.08), acc, Vector3(-0.2 + k * 0.13, 2.65 + (k % 2) * 0.08, -0.25), Vector3(0, 0, 30 * k), 1.5, Vector3(1.6, 0.6, 1))
			tips["Muzzle"] = ["ArmL", Vector3(-0.72, 1.5, 0.6), Vector3(-0.72, 1.5, 0.35)]
	_skin_extras(extra, b, c, acc, body, arm_l, arm_r, spin, pivots)
	_chibi_head(body)
	# merge every group into one mesh around its pivot
	var data := {"tips": tips}
	for n in g:
		var node: Node3D = g[n]
		if node.get_child_count() == 0:
			node.free()
			continue
		var off: Vector3 = pivots.get(n, Vector3.ZERO)
		var m := Mesher.new()
		for ch in node.get_children():
			if ch is MeshInstance3D:
				var mi: MeshInstance3D = ch
				var col := Color.WHITE
				var em := 0.0
				var sm = mi.material_override
				if sm is StandardMaterial3D:
					col = sm.albedo_color
					if sm.emission_enabled:
						em = sm.emission_energy_multiplier
				var xf := mi.transform
				xf.origin -= off
				m.add(mi.mesh, xf, col, false, em)
		data[n] = m.commit()
		data[n + "_pos"] = off
		node.free()
	return data

## v1.5.3: chibi proportions. The head and everything on it (eyes, mask, hood, hat, horns, crown)
## grow together around the neck, so a hat still sits on the head. Parts out to the side
## (wings, banners, quivers) are left alone.
const HEAD_SCALE := 1.28
const NECK := Vector3(0, 2.0, 0)

static func _chibi_head(body: Node3D) -> void:
	for ch in body.get_children():
		if not ch is MeshInstance3D:
			continue
		var mi: MeshInstance3D = ch
		if mi.position.y <= NECK.y or Vector2(mi.position.x, mi.position.z).length() > 0.75:
			continue
		mi.position = NECK + (mi.position - NECK) * HEAD_SCALE
		mi.scale *= HEAD_SCALE

## Themed parts each skin adds on top of the recolour.
static func _skin_extras(extra: String, b: float, c: Color, acc: Color, body: Node3D, arm_l: Node3D, arm_r: Node3D, spin: Node3D, pivots: Dictionary) -> void:
	match extra:
		"magma":
			# lava cracks down the chest and glowing vents on the pauldrons
			for k in 5:
				var y := 0.85 + k * 0.24
				part(body, box(Vector3(0.06, 0.26, 0.04)), acc, Vector3((0.12 if k % 2 == 0 else -0.1) * b, y, 0.45 * b), Vector3(0, 0, 25 if k % 2 == 0 else -25), 4.0)
			for sx in [-1.0, 1.0]:
				for k in 3:
					part(body, cyl(0.0, 0.09, 0.3, 6), acc, Vector3(sx * (0.35 + k * 0.17) * b, 2.2, -0.05 + k * 0.08), Vector3(0, 0, -sx * 20), 3.0)
		"wings":
			# wings of light: they sit on the "Spin" pivot (moved to the back) and flap gently
			pivots["Spin"] = Vector3(0, 1.85, -0.45)
			for sx in [-1.0, 1.0]:
				for k in 4:
					var ln := 1.5 - k * 0.25
					var ang := 25.0 + k * 16.0
					part(spin, box(Vector3(ln, 0.1, 0.05)), acc.lightened(0.3 - k * 0.05), Vector3(sx * (0.15 + ln * 0.45), 1.9 + k * 0.08 - ln * 0.08, -0.5), Vector3(0, 0, sx * ang), 2.2)
		"ice":
			for k in 6:
				var a := k * TAU / 6.0
				part(body, gem(0.12), acc, Vector3(cos(a) * 0.62, 2.62, sin(a) * 0.62), Vector3(0, 0, 0), 2.5, Vector3(1, 2.2, 1))
			for sx in [-1.0, 1.0]:
				part(body, gem(0.14), acc, Vector3(sx * 0.6, 2.05, 0), Vector3(0, 0, sx * -30), 2.0, Vector3(1, 2.4, 1))
		"eclipse":
			# two tilted rings orbit the head (the Spin pivot turns them)
			part(spin, torus(0.55, 0.6), acc, Vector3(0, 2.7, 0), Vector3(70, 0, 0), 4.0)
			part(spin, torus(0.68, 0.72), acc.lightened(0.2), Vector3(0, 2.7, 0), Vector3(70, 60, 0), 3.0)
			part(spin, sphere(0.09, 8), acc, Vector3(0.62, 2.7, 0), Vector3.ZERO, 5.0)
			part(body, torus(0.32, 0.4), Color(0.05, 0.03, 0.08), Vector3(0, 2.72, 0))
			part(body, torus(0.4, 0.45), acc, Vector3(0, 2.72, 0), Vector3.ZERO, 3.5)
		"neon":
			for sx in [-1.0, 1.0]:
				part(body, box(Vector3(0.04, 0.9, 0.04)), acc, Vector3(sx * 0.2, 1.35, 0.43), Vector3.ZERO, 4.0)
			part(arm_l, box(Vector3(0.04, 0.6, 0.04)), acc, Vector3(-0.6, 1.45, 0.24), Vector3(20, 0, 15), 4.0)
			part(arm_r, box(Vector3(0.04, 0.6, 0.04)), acc, Vector3(0.6, 1.45, 0.24), Vector3(20, 0, -15), 4.0)
		"antlers":
			for sx in [-1.0, 1.0]:
				part(body, cyl(0.04, 0.08, 0.8, 6), Color(0.45, 0.3, 0.18), Vector3(sx * 0.3, 2.75, 0), Vector3(0, 0, -sx * 30))
				part(body, cyl(0.03, 0.05, 0.5, 6), Color(0.45, 0.3, 0.18), Vector3(sx * 0.55, 3.05, 0.05), Vector3(0, 0, -sx * 65))
				part(body, cyl(0.03, 0.05, 0.45, 6), Color(0.45, 0.3, 0.18), Vector3(sx * 0.42, 3.15, -0.05), Vector3(0, 0, -sx * 5))
				for k in 3:
					part(body, gem(0.1), acc.lerp(Color(0.9, 0.25, 0.1), k * 0.35), Vector3(sx * (0.45 + k * 0.12), 3.0 + k * 0.12, 0.05), Vector3(0, 0, k * 40), 0.8, Vector3(1.5, 0.6, 1))
		"stars":
			for k in 3:
				var a := k * TAU / 3.0
				part(spin, gem(0.1), acc, Vector3(cos(a) * 0.65, 2.8, sin(a) * 0.65), Vector3.ZERO, 5.0, Vector3(1, 1.6, 1))
			for k in 5:
				part(body, gem(0.06), acc, Vector3(randf_range(-0.3, 0.3), 1.0 + k * 0.18, -0.47), Vector3.ZERO, 4.0)
		"gold":
			part(body, box(Vector3(0.44, 0.14, 0.06)), Color(0.75, 0.12, 0.12), Vector3(0, 2.13, 0.27))   # bandana
			part(body, cyl(0.46, 0.46, 0.08, 16), GOLD, Vector3(0, 0.98, 0), Vector3.ZERO, 1.2)
		"petals":
			# v1.4: pink petals orbit the head and a flower sits in the hair
			for k in 6:
				var a := k * TAU / 6.0
				part(spin, gem(0.09), acc, Vector3(cos(a) * 0.8, 2.3 + sin(a * 2.0) * 0.15, sin(a) * 0.8), Vector3(0, 0, 60), 3.0, Vector3(1.6, 0.4, 1))
			for k in 5:
				var a2 := k * TAU / 5.0
				part(body, sphere(0.08, 6), acc, Vector3(0.22 + cos(a2) * 0.1, 2.5 + sin(a2) * 0.1, 0.12), Vector3.ZERO, 2.5)
		"crown":
			# v1.4: a glowing crown of spikes
			part(body, cyl(0.3, 0.32, 0.12, 14), GOLD, Vector3(0, 2.55, 0), Vector3.ZERO, 1.0)
			for k in 7:
				var a := k * TAU / 7.0
				part(body, cyl(0.0, 0.06, 0.3, 5), acc, Vector3(cos(a) * 0.3, 2.74, sin(a) * 0.3), Vector3.ZERO, 3.0)
			part(spin, torus(0.62, 0.66), acc, Vector3(0, 2.2, 0), Vector3(80, 0, 0), 3.0)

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
			# v1.5 redesign: readable from the game camera - shoulder hump, fur ridge, long snout, bushy tail
			s *= 1.2
			var belly := c.lightened(0.35)
			var dark := c.darkened(0.35)
			part(root, capsule(0.38 * s, 1.55 * s), c, Vector3(0, 0.78 * s, -0.05 * s), Vector3(90, 0, 0))
			part(root, sphere(0.5 * s, 12), c.lightened(0.05), Vector3(0, 0.95 * s, 0.4 * s), Vector3.ZERO, 0.0, Vector3(1.0, 0.95, 1.1))   # shoulders
			part(root, sphere(0.32 * s, 10), belly, Vector3(0, 0.62 * s, 0.25 * s), Vector3.ZERO, 0.0, Vector3(1.1, 0.7, 1.6))           # pale chest/belly
			for k in 6:
				part(root, cyl(0.0, 0.09 * s, 0.32 * s, 5), dark, Vector3(0, (1.32 - k * 0.04) * s, (0.55 - k * 0.22) * s), Vector3(-35, 0, 0))   # fur ridge
			# head
			part(root, sphere(0.3 * s, 12), c.lightened(0.1), Vector3(0, 1.08 * s, 0.98 * s), Vector3.ZERO, 0.0, Vector3(1.0, 0.9, 1.05))
			part(root, box(Vector3(0.24, 0.2, 0.42) * s), c.lightened(0.15), Vector3(0, 0.98 * s, 1.32 * s), Vector3(8, 0, 0))   # snout
			part(root, box(Vector3(0.2, 0.08, 0.36) * s), belly, Vector3(0, 0.86 * s, 1.28 * s), Vector3(14, 0, 0))              # jaw
			part(root, sphere(0.06 * s, 6), Color(0.08, 0.08, 0.1), Vector3(0, 1.03 * s, 1.54 * s))                               # nose
			for sx in [-1.0, 1.0]:
				part(root, cyl(0.0, 0.11 * s, 0.34 * s, 4), dark, Vector3(sx * 0.15 * s, 1.38 * s, 0.9 * s), Vector3(-10, 0, sx * -12))   # ears
				part(root, sphere(0.055 * s, 6), Color(1, 0.85, 0.2), Vector3(sx * 0.12 * s, 1.14 * s, 1.18 * s), Vector3.ZERO, 5.0)  # eyes
			# legs with paws
			for lx in [-0.24, 0.24]:
				for lz in [-0.5, 0.42]:
					part(root, cyl(0.07 * s, 0.11 * s, 0.62 * s, 6), dark, Vector3(lx * s, 0.34 * s, lz * s))
					part(root, box(Vector3(0.14, 0.07, 0.2) * s), dark.darkened(0.2), Vector3(lx * s, 0.04 * s, (lz + 0.05) * s))
			# bushy tail with a pale tip
			part(root, capsule(0.14 * s, 0.75 * s), c, Vector3(0, 0.98 * s, -0.98 * s), Vector3(-50, 0, 0))
			part(root, sphere(0.13 * s, 8), belly, Vector3(0, 1.22 * s, -1.25 * s))
		"golem":
			# v1.5 redesign: a hulking pile of boulders with big fists and a glowing core.
			# Blue ones grow crystals (Azure Sentinel), warm ones have lava cracks and flames (Ember Brute).
			var icy: bool = c.b > c.r
			var glow: Color = Color(0.5, 0.85, 1.0) if icy else Color(1.0, 0.55, 0.15)
			var rock: Color = c.darkened(0.3).lerp(Color(0.42, 0.42, 0.46), 0.75)
			part(root, sphere(0.95 * s, 10), rock, Vector3(0, 1.45 * s, 0), Vector3(0, 20, 0), 0.0, Vector3(1.15, 0.9, 0.95))           # torso
			part(root, sphere(0.55 * s, 8), rock.lightened(0.08), Vector3(0, 2.25 * s, -0.15 * s), Vector3.ZERO, 0.0, Vector3(1.6, 0.8, 1.0))  # shoulders
			part(root, sphere(0.36 * s, 8), rock.lightened(0.12), Vector3(0, 2.5 * s, 0.45 * s), Vector3.ZERO, 0.0, Vector3(1.0, 0.85, 1.0))  # head
			for sx in [-1.0, 1.0]:
				part(root, sphere(0.07 * s, 6), glow, Vector3(sx * 0.14 * s, 2.55 * s, 0.76 * s), Vector3.ZERO, 6.0)      # eyes
				part(root, capsule(0.28 * s, 1.1 * s), rock.darkened(0.1), Vector3(sx * 1.25 * s, 1.75 * s, 0.1 * s), Vector3(20, 0, sx * -25))  # upper arm
				part(root, sphere(0.45 * s, 8), rock, Vector3(sx * 1.5 * s, 0.85 * s, 0.35 * s), Vector3.ZERO, 0.0, Vector3(1.0, 0.85, 1.1))  # fist
				part(root, capsule(0.3 * s, 0.8 * s), rock.darkened(0.2), Vector3(sx * 0.5 * s, 0.4 * s, 0))               # legs
			part(root, sphere(0.32 * s, 8), glow, Vector3(0, 1.55 * s, 0.78 * s), Vector3.ZERO, 4.0)                       # core
			if icy:
				for k in 6:
					var a := -0.9 + k * 0.36
					part(root, gem(0.2 * s), glow.lightened(0.2), Vector3(sin(a) * 0.75 * s, (2.45 + 0.15 * cos(a * 2.0)) * s, -0.45 * s), Vector3(-25, 0, rad_to_deg(-a) * 0.6), 2.5, Vector3(1, 2.2, 1))
			else:
				for k in 5:
					var a2 := -0.8 + k * 0.4
					part(root, box(Vector3(0.08, 0.55, 0.05) * s), glow, Vector3(sin(a2) * 0.9 * s, 1.4 * s, cos(a2) * 0.7 * s), Vector3(0, rad_to_deg(a2), 15 - k * 8), 3.5)   # lava cracks
					part(root, cyl(0.0, 0.14 * s, 0.5 * s, 5), Color(1.0, 0.75, 0.25), Vector3(sin(a2) * 0.55 * s, 2.7 * s, -0.25 * s), Vector3(-15, 0, 0), 4.0)              # flames
		"raptor":
			# v1.5 redesign: a proper raptor - level body, long tail, strong legs, jaws and a feather crest
			s *= 1.25
			var stripe := c.darkened(0.4)
			var under := c.lightened(0.35)
			part(root, capsule(0.3 * s, 1.15 * s), c, Vector3(0, 1.0 * s, 0), Vector3(90, 0, 0))
			part(root, sphere(0.26 * s, 10), under, Vector3(0, 0.88 * s, 0.15 * s), Vector3.ZERO, 0.0, Vector3(1.0, 0.8, 1.6))
			part(root, capsule(0.14 * s, 0.75 * s), c, Vector3(0, 1.35 * s, 0.62 * s), Vector3(35, 0, 0))                     # neck
			part(root, box(Vector3(0.26, 0.24, 0.5) * s), c.lightened(0.1), Vector3(0, 1.7 * s, 0.92 * s))                    # head
			part(root, box(Vector3(0.22, 0.08, 0.42) * s), under, Vector3(0, 1.55 * s, 0.95 * s), Vector3(12, 0, 0))          # jaw
			for sx in [-1.0, 1.0]:
				part(root, sphere(0.05 * s, 6), Color(1, 0.85, 0.2), Vector3(sx * 0.14 * s, 1.76 * s, 1.0 * s), Vector3.ZERO, 5.0)
				# legs: thigh, shin, foot with a sickle claw
				part(root, capsule(0.12 * s, 0.55 * s), c.darkened(0.1), Vector3(sx * 0.2 * s, 0.75 * s, -0.05 * s), Vector3(-25, 0, 0))
				part(root, cyl(0.05 * s, 0.07 * s, 0.5 * s, 6), stripe, Vector3(sx * 0.2 * s, 0.3 * s, -0.12 * s), Vector3(20, 0, 0))
				part(root, box(Vector3(0.12, 0.05, 0.3) * s), stripe, Vector3(sx * 0.2 * s, 0.03 * s, 0.02 * s))
				part(root, cyl(0.0, 0.04 * s, 0.16 * s, 4), Color(0.95, 0.9, 0.8), Vector3(sx * 0.2 * s, 0.1 * s, 0.18 * s), Vector3(60, 0, 0))
				part(root, capsule(0.04 * s, 0.3 * s), c, Vector3(sx * 0.17 * s, 1.05 * s, 0.55 * s), Vector3(60, 0, 0))     # little arms
			# long tail
			part(root, capsule(0.18 * s, 0.9 * s), c, Vector3(0, 1.05 * s, -0.85 * s), Vector3(100, 0, 0))
			part(root, capsule(0.09 * s, 0.8 * s), c, Vector3(0, 1.12 * s, -1.5 * s), Vector3(95, 0, 0))
			# back stripes and a fan of crest feathers
			for k in 4:
				part(root, box(Vector3(0.5, 0.04, 0.08) * s), stripe, Vector3(0, 1.3 * s, (0.3 - k * 0.3) * s), Vector3(0, 0, 0))
			for k in 5:
				var a := -0.6 + k * 0.3
				part(root, cyl(0.0, 0.05 * s, 0.45 * s, 4), Color(1.0, 0.55, 0.2), Vector3(sin(a) * 0.12 * s, 1.95 * s, 0.75 * s), Vector3(-40, 0, rad_to_deg(a) * 0.8), 1.5)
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
