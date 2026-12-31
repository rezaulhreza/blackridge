class_name MeshKit
extends RefCounted
## Procedural mesh builder: one surface per material name. UVs are planar in metres, so tiling runs across joined parts.
## Vertex colour: r = grime allowed, g = height above ground / 4 m, b = exposed to rain.

var surf := {}
var ground := 0.0
var expose := 1.0
var grime := 1.0
var col_faces := PackedVector3Array()
var collide := true

func _s(m: String) -> Dictionary:
	if not surf.has(m): surf[m] = {v = PackedVector3Array(), n = PackedVector3Array(), t = PackedFloat32Array(), u = PackedVector2Array(), c = PackedColorArray(), i = PackedInt32Array()}
	return surf[m]

func _col(p: Vector3) -> Color: return Color(grime, clampf((p.y - ground) / 4.0, 0, 1), expose)

func quad(m: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv := []) -> void:
	# a b c d counter-clockwise seen from outside
	var s := _s(m); var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-12: n = (c - b).cross(a - b)
	n = n.normalized(); var tx := (b - a).normalized(); var k: int = s.v.size(); var w := 1.0
	var q := [a, b, c, d]
	if uv.is_empty():
		var up := Vector3.UP if absf(n.y) < .8 else Vector3.FORWARD
		tx = up.cross(n).normalized(); var ty := n.cross(tx)
		for p in q: uv.append(Vector2(p.dot(tx), -p.dot(ty)))
	for j in 4:
		s.v.append(q[j]); s.n.append(n); s.t.append_array([tx.x, tx.y, tx.z, w]); s.u.append(uv[j]); s.c.append(_col(q[j]))
	s.i.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	if collide: col_faces.append_array([a, c, b, a, d, c])

func box(m: String, x: Transform3D, sz: Vector3, bevel := 0.0, skip := 0) -> void:
	# skip bitmask: 1 +x, 2 -x, 4 +y, 8 -y, 16 +z, 32 -z
	var h := sz * .5; var p := []
	if bevel > 0.0: _bevel_box(m, x, h, minf(bevel, minf(h.x, minf(h.y, h.z)) * .95)); return
	for i in 8: p.append(x * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	if not skip & 1: quad(m, p[5], p[1], p[3], p[7])
	if not skip & 2: quad(m, p[0], p[4], p[6], p[2])
	if not skip & 4: quad(m, p[6], p[7], p[3], p[2])
	if not skip & 8: quad(m, p[0], p[1], p[5], p[4])
	if not skip & 16: quad(m, p[4], p[5], p[7], p[6])
	if not skip & 32: quad(m, p[1], p[0], p[2], p[3])

func _bevel_box(m: String, x: Transform3D, h: Vector3, b: float) -> void:
	var keep := collide; collide = false; var i := h - Vector3.ONE * b
	for ax in 3:
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for sg in [1.0, -1.0]:
			var f := func(a: float, c: float) -> Vector3:
				var r := Vector3.ZERO; r[ax] = h[ax] * sg; r[u] = i[u] * a; r[v] = i[v] * c; return x * r
			if sg > 0: quad(m, f.call(-1., -1.), f.call(1., -1.), f.call(1., 1.), f.call(-1., 1.))
			else: quad(m, f.call(-1., 1.), f.call(1., 1.), f.call(1., -1.), f.call(-1., -1.))
	for ax in 3: # edge bevels along axis ax
		var u := (ax + 1) % 3; var v := (ax + 2) % 3
		for su in [1.0, -1.0]:
			for sv in [1.0, -1.0]:
				var g := func(e: float, onu: bool) -> Vector3:
					var r := Vector3.ZERO; r[ax] = i[ax] * e; r[u] = (h[u] if onu else i[u]) * su; r[v] = (i[v] if onu else h[v]) * sv; return x * r
				var q := [g.call(-1., true), g.call(1., true), g.call(1., false), g.call(-1., false)]
				if su * sv > 0: q = [q[1], q[0], q[3], q[2]]
				quad(m, q[3], q[2], q[1], q[0])
	for sx in [1.0, -1.0]:
		for sy in [1.0, -1.0]:
			for sz in [1.0, -1.0]:
				var a := x * Vector3(h.x * sx, i.y * sy, i.z * sz); var c := x * Vector3(i.x * sx, h.y * sy, i.z * sz); var d := x * Vector3(i.x * sx, i.y * sy, h.z * sz)
				if sx * sy * sz > 0: tri(m, a, c, d)
				else: tri(m, a, d, c)
	collide = keep
	if collide:
		var t := MeshKit.new(); t.box("x", x, h * 2.0); col_faces.append_array(t.col_faces)

func tri(m: String, a: Vector3, b: Vector3, c: Vector3) -> void:
	var s := _s(m); var n := (b - a).cross(c - a).normalized(); var tx := (b - a).normalized(); var k: int = s.v.size()
	var up := Vector3.UP if absf(n.y) < .8 else Vector3.FORWARD; tx = up.cross(n).normalized(); var ty := n.cross(tx)
	for p in [a, b, c]:
		s.v.append(p); s.n.append(n); s.t.append_array([tx.x, tx.y, tx.z, 1.0]); s.u.append(Vector2(p.dot(tx), -p.dot(ty))); s.c.append(_col(p))
	s.i.append_array([k, k + 2, k + 1])
	if collide: col_faces.append_array([a, c, b])

func beam(m: String, a: Vector3, b: Vector3, w: float, t := -1.0) -> void:
	var d := b - a; var z := d.normalized(); var up := Vector3.UP if absf(z.y) < .95 else Vector3.RIGHT
	box(m, Transform3D(Basis.looking_at(z, up), (a + b) * .5), Vector3(w, w if t < 0 else t, d.length()))

## Rings of points swept along a path; smooth normals. rings: Array of PackedVector3Array with equal counts (closed loops).
func loft(m: String, rings: Array, caps := true, smooth := true) -> void:
	var s := _s(m); var n: int = rings[0].size(); var k: int = s.v.size(); var len := 0.0
	if not smooth:
		for r in rings.size() - 1:
			for i in n: var j := (i + 1) % n; quad(m, rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i])
	else:
		for r in rings.size():
			var cen := Vector3.ZERO
			for p in rings[r]: cen += p
			cen /= n; if r > 0: len += rings[r][0].distance_to(rings[r - 1][0])
			var run := 0.0
			for i in n + 1:
				var p: Vector3 = rings[r][i % n]; var e: Vector3 = rings[r][(i + 1) % n] - rings[r][(i - 1 + n) % n]
				var al: Vector3 = rings[mini(r + 1, rings.size() - 1)][i % n] - rings[maxi(r - 1, 0)][i % n]
				var nn := e.cross(al).normalized()
				if nn.length_squared() < .1: nn = (p - cen).normalized()
				if i > 0: run += rings[r][i % n].distance_to(rings[r][i - 1])
				var tt := e.normalized(); s.v.append(p); s.n.append(nn); s.t.append_array([tt.x, tt.y, tt.z, 1.0]); s.u.append(Vector2(run, len)); s.c.append(_col(p))
		for r in rings.size() - 1:
			for i in n:
				var a := k + r * (n + 1) + i; var b := a + n + 1
				s.i.append_array([a, b, a + 1, a + 1, b, b + 1])
				if collide: col_faces.append_array([s.v[a], s.v[b], s.v[a + 1], s.v[a + 1], s.v[b], s.v[b + 1]])
	if caps:
		for e in [0, rings.size() - 1]:
			var c := Vector3.ZERO
			for p in rings[e]: c += p
			c /= n
			for i in n:
				if e == 0: tri(m, c, rings[e][(i + 1) % n], rings[e][i])
				else: tri(m, c, rings[e][i], rings[e][(i + 1) % n])

static func ring(c: Vector3, ax: Vector3, r: float, n: int, r2 := -1.0, up := Vector3.UP) -> PackedVector3Array:
	var z := ax.normalized(); if absf(z.dot(up)) > .95: up = Vector3.RIGHT
	var x := up.cross(z).normalized(); var y := z.cross(x); var o := PackedVector3Array(); if r2 < 0: r2 = r
	for i in n: var a := TAU * i / n; o.append(c + x * cos(a) * r + y * sin(a) * r2)
	return o

func cyl(m: String, a: Vector3, b: Vector3, r: float, n := 12, r2 := -1.0, caps := true) -> void:
	loft(m, [ring(a, b - a, r, n), ring(b, b - a, r if r2 < 0 else r2, n)], caps)

func tube(m: String, pts: Array, r: float, n := 8) -> void:
	var rs := []
	for i in pts.size(): rs.append(ring(pts[i], pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)], r, n))
	loft(m, rs)

## Side profile (x forward = -z, y up) extruded across x with chamfered rims.
func profile(m: String, pts: PackedVector2Array, w: float, bev: float, x := Transform3D()) -> void:
	if Geometry2D.is_polygon_clockwise(pts): pts.reverse()
	var inn := Geometry2D.offset_polygon(pts, -bev, Geometry2D.JOIN_MITER); var q: PackedVector2Array = pts
	var ins := PackedVector2Array(); var n := pts.size()
	for i in n: # inset per vertex so counts match
		var e0 := (pts[i] - pts[(i - 1 + n) % n]).normalized(); var e1 := (pts[(i + 1) % n] - pts[i]).normalized()
		var n0 := Vector2(-e0.y, e0.x); var n1 := Vector2(-e1.y, e1.x); var bi := (n0 + n1).normalized(); ins.append(pts[i] + bi * bev / maxf(.4, bi.dot(n0)))
	var h := w * .5; var f := func(p: Vector2, s: float) -> Vector3: return x * Vector3(s, p.y, -p.x)
	for i in n:
		var j := (i + 1) % n
		quad(m, f.call(q[i], h - bev), f.call(q[j], h - bev), f.call(q[j], -h + bev), f.call(q[i], -h + bev))
		quad(m, f.call(ins[i], h), f.call(ins[j], h), f.call(q[j], h - bev), f.call(q[i], h - bev))
		quad(m, f.call(q[i], -h + bev), f.call(q[j], -h + bev), f.call(ins[j], -h), f.call(ins[i], -h))
	var tr := Geometry2D.triangulate_polygon(ins)
	for i in range(0, tr.size(), 3):
		var a := ins[tr[i]]; var b := ins[tr[i + 1]]; var c := ins[tr[i + 2]]
		if (b - a).cross(c - a) < 0: var t := b; b = c; c = t
		tri(m, f.call(a, -h), f.call(b, -h), f.call(c, -h)); tri(m, f.call(a, h), f.call(c, h), f.call(b, h))

func mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	for k in surf:
		var s: Dictionary = surf[k]; if s.v.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = s.v; a[Mesh.ARRAY_NORMAL] = s.n; a[Mesh.ARRAY_TANGENT] = s.t; a[Mesh.ARRAY_TEX_UV] = s.u; a[Mesh.ARRAY_COLOR] = s.c; a[Mesh.ARRAY_INDEX] = s.i
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); am.surface_set_name(am.get_surface_count() - 1, k); am.surface_set_material(am.get_surface_count() - 1, Mats.get_mat(k))
	return am

func instance(vis_end := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh()
	if vis_end > 0: mi.visibility_range_end = vis_end
	return mi

func body(kind := "concrete", layer := 1) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; b.set_meta("mat", kind)
	var c := CollisionShape3D.new(); var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(col_faces); c.shape = s; b.add_child(c); return b
