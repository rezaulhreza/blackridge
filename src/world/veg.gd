class_name Veg
extends RefCounted
## Conifers from bough cards and grass clumps. Vertex colour: r = flutter, g = baked shade.

static func tree(type: int, lod: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 100 + type; var k := MeshKit.new(); k.grime = 0; k.collide = false
	var h := 19.0 if type == 0 else 16.5; var rings := []; var seg := 9 if lod == 0 else 5; var hs := 7 if lod == 0 else 3
	for i in hs + 1:
		var f := float(i) / hs; var rad := lerpf(.24, .03, pow(f, .85)) * (1.0 + .55 * exp(-f * h * 2.6) * .7)
		rings.append(MeshKit.ring(Vector3(sin(f * 3.0) * .16, f * h, cos(f * 2.3) * .14 - .14), Vector3.UP, rad, seg))
	k.loft("bark", rings, false)
	if type == 0 and lod == 0: # dead stubs on the bare trunk
		for i in 11: var y := r.randf_range(2.6, 9.0); var a := r.randf() * TAU; var d := Vector3(cos(a), r.randf_range(-.1, .3), sin(a)); k.cyl("bark", Vector3(0, y, 0) + d * .1, Vector3(0, y, 0) + d * r.randf_range(.4, 1.3), .028, 4, .008, false)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	var y0 := h * (.50 if type == 0 else .09); var cnt: int = [96, 40][lod] if type == 0 else [128, 52][lod]
	for i in cnt:
		var f := (i + r.randf() * .7) / cnt; var y := lerpf(y0, h - .5, pow(f, .92)); var a := i * 2.39996 + r.randf_range(-.4, .4); var t := (y - y0) / (h - y0)
		var L: float
		if type == 0: L = lerpf(2.6, 3.5, sin(minf(t * 2.4, 1.57))) * (1.0 - pow(t, 2.2) * .78) * r.randf_range(.75, 1.15)
		else: L = lerpf(3.5, .55, pow(t, .82)) * r.randf_range(.82, 1.12)
		if lod == 1: L *= 1.12
		var droop := r.randf_range(-.05, .38) - t * .2 if type == 0 else lerpf(-.42, .28, t) + r.randf_range(-.08, .08)
		if type == 0: droop = lerpf(-.05, .75, t) + r.randf_range(-.12, .16)
		var dir := Vector3(cos(a), droop, sin(a)).normalized(); var side := dir.cross(Vector3.UP).normalized().rotated(dir, r.randf_range(-.55, .55)); var w := L * (.40 if lod == 0 else .56)
		var o := Vector3(0, y, 0); var cell := r.randi() % 2 + type * 2; var uv0 := Vector2(cell % 2, cell / 2) * .5
		var lift := side.cross(dir).normalized(); var planes := 2 if lod == 0 else 1
		for pl in planes:
			var sd := side if pl == 0 else side.rotated(dir, 1.25); var b := v.size(); var sag := -lift * L * .10 * (1 if type == 1 else 0)
			for q in 3:
				var fq := q * .5; var mid := o + dir * L * fq + sag * fq * fq * 1.6; var ww := w
				for e in [-1.0, 1.0]:
					var p: Vector3 = mid + sd * e * ww * (.55 if q == 0 else 1.0); v.append(p); n.append((p - Vector3(0, y - 1.2, 0)).normalized())
					u.append(uv0 + Vector2(.25 + e * (.245 if q else .135), .497 - fq * .494)); c.append(Color(fq * fq, lerpf(.42, 1.0, clampf(fq * .8 + t * .25, 0, 1)), float(type)))
			for q in 2: var s := b + q * 2; ix.append_array([s, s + 1, s + 2, s + 1, s + 3, s + 2])
	var am := k.mesh(); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = v; arr[1] = n; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(am.get_surface_count() - 1, needles("res://assets/gen/boughs.png", Color(1, 1, 1)))
	return am

static var _nm := {}
static func needles(p: String, tint: Color, cut := .42, sway := 1.0) -> ShaderMaterial:
	if _nm.has(p): return _nm[p]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/needles.gdshader"); m.set_shader_parameter("tint", tint); m.set_shader_parameter("cut", cut); m.set_shader_parameter("sway", sway)
	if ResourceLoader.exists(p): m.set_shader_parameter("tex", load(p))
	_nm[p] = m; return m

static func impostor(type: int) -> ArrayMesh:
	var h := 20.0 if type == 0 else 17.5; var w := h * .5; var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for k in 2:
		var d := Vector3(w * .5, 0, 0).rotated(Vector3.UP, k * PI * .5 + .3); var f := d.cross(Vector3.UP).normalized(); var b := v.size()
		for p in [[-1, 0], [1, 0], [1, 1], [-1, 1]]: v.append(d * p[0] + Vector3(0, p[1] * h, 0)); n.append((d.normalized() * p[0] * .7 + Vector3(0, .5, 0)).normalized()); u.append(Vector2(.5 + p[0] * .5, 1 - p[1])); c.append(Color(0, .95, float(type)))
		ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = v; arr[1] = n; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(0, needles("res://assets/gen/imp%d.png" % type, Color(1, 1, 1), .35)); return am

static func grass(blades: int, seed: int, fat := 1.0) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = seed; var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for i in blades:
		var a := r.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * sqrt(r.randf()) * .62; var yaw := r.randf() * TAU; var s := Vector3(cos(yaw), 0, sin(yaw)); var f := s.cross(Vector3.UP); var h := r.randf_range(.16, .50) * (.7 + .6 * r.randf()); var w := r.randf_range(.005, .011) * fat; var lean := r.randf_range(.08, .42) * h; var b := v.size(); var t := r.randf()
		for q in 3:
			var fq := q * .5; var p := o + f * lean * fq * fq * 1.6 + Vector3(0, h * fq * (1.0 - .12 * fq), 0); var ww := w * (1.0 - fq * .45)
			if q == 2: v.append(p); n.append(f); u.append(Vector2(.5, 1)); c.append(Color(t, 0, 0))
			else:
				for e in [-1.0, 1.0]: v.append(p + s * e * ww); n.append(f); u.append(Vector2(e * .5 + .5, fq)); c.append(Color(t, 0, 0))
		ix.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[0] = v; arr[1] = n; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/grass.gdshader"); m.set_shader_parameter("noise_t", load("res://assets/gen/noise.png")); am.surface_set_material(0, m); return am
