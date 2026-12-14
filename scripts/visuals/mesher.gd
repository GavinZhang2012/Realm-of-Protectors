class_name Mesher
extends RefCounted
## Merges many primitive meshes into ONE ArrayMesh with vertex colours, so a whole model is
## a single draw call. Options per part: flat (faceted low-poly) shading, a bottom-to-top colour
## gradient, a glow amount (stored in vertex alpha, read by unit.gdshader) and "rock" jitter.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()

static func hash3(p: Vector3) -> float:
	var h := sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453
	return h - floor(h)

## mesh: any PrimitiveMesh or ArrayMesh.  xf: where to put it.  c: sRGB colour.
## top: optional colour at the top of the part (gradient), alpha 0 = none.
## emissive: 0 = normal, up to 8 = strong glow.  jitter: random bumps (fraction of size) for rocks.
func add(mesh: Mesh, xf: Transform3D, c: Color, flat := false, emissive := 0.0, jitter := 0.0, top := Color(0, 0, 0, 0)) -> void:
	var arr: Array = mesh.get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx := PackedInt32Array()
	if arr[Mesh.ARRAY_INDEX] != null:
		idx = arr[Mesh.ARRAY_INDEX]
	var alpha := 1.0 - clampf(emissive / 8.0, 0.0, 0.98)
	var lc := c.srgb_to_linear()
	lc.a = alpha
	var use_top := top.a > 0.0
	var lt := top.srgb_to_linear()
	lt.a = alpha
	var ymin := 1e9
	var ymax := -1e9
	if use_top:
		for p in v:
			ymin = minf(ymin, p.y)
			ymax = maxf(ymax, p.y)
	# meshes that already carry vertex colours (props built by Mesher) are tinted by `c`
	var src_cols := PackedColorArray()
	if arr[Mesh.ARRAY_COLOR] != null and (arr[Mesh.ARRAY_COLOR] as PackedColorArray).size() == v.size():
		src_cols = arr[Mesh.ARRAY_COLOR]
	var nb := xf.basis.inverse().transposed()
	var size := xf.basis.get_scale().length() * 0.577
	var tv := PackedVector3Array()
	tv.resize(v.size())
	var tc := PackedColorArray()
	tc.resize(v.size())
	for i in v.size():
		var p := xf * v[i]
		if jitter > 0.0:
			var key := v[i].snapped(Vector3.ONE * 0.001)
			var h := hash3(key + xf.origin * 0.37)
			var dir := (p - xf.origin)
			if dir.length_squared() > 1e-6:
				p += dir.normalized() * (h - 0.5) * jitter * size * 2.0
		tv[i] = p
		if not src_cols.is_empty():
			var sc := src_cols[i]
			tc[i] = Color(sc.r * lc.r, sc.g * lc.g, sc.b * lc.b, minf(sc.a, alpha))
		elif use_top:
			tc[i] = lc.lerp(lt, clampf((v[i].y - ymin) / maxf(0.0001, ymax - ymin), 0.0, 1.0))
		else:
			tc[i] = lc
	var count := idx.size() if idx.size() > 0 else v.size()
	for t in range(0, count - 2, 3):
		var i0 := idx[t] if idx.size() > 0 else t
		var i1 := idx[t + 1] if idx.size() > 0 else t + 1
		var i2 := idx[t + 2] if idx.size() > 0 else t + 2
		var a := tv[i0]
		var b := tv[i1]
		var cc := tv[i2]
		if flat:
			var fn := (b - a).cross(cc - a)
			if fn.length_squared() < 1e-12:
				continue
			fn = fn.normalized()
			var avg := nb * (n[i0] + n[i1] + n[i2])
			# Godot front faces are clockwise, so for a correctly wound triangle this cross
			# product points INTO the mesh (against the source normals).
			if fn.dot(avg) > 0.0:
				# v1.0: rock jitter folded this thin triangle inside out. Flip its winding as
				# well, or back-face culling leaves a dark hole in the rock.
				var tb := b
				b = cc
				cc = tb
				var ti := i1
				i1 = i2
				i2 = ti
			else:
				fn = -fn
			norms.append(fn)
			norms.append(fn)
			norms.append(fn)
		else:
			norms.append((nb * n[i0]).normalized())
			norms.append((nb * n[i1]).normalized())
			norms.append((nb * n[i2]).normalized())
		verts.append(a)
		verts.append(b)
		verts.append(cc)
		cols.append(tc[i0])
		cols.append(tc[i1])
		cols.append(tc[i2])

## Raw triangles (already in final space). Colours are sRGB.
func add_tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, n := Vector3.UP) -> void:
	verts.append(a)
	verts.append(b)
	verts.append(c)
	for col in [ca, cb, cc]:
		cols.append((col as Color).srgb_to_linear())
	norms.append(n)
	norms.append(n)
	norms.append(n)

func is_empty() -> bool:
	return verts.is_empty()

func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
