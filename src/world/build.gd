class_name Build
extends RefCounted
## Buildings and structures assembled from wall segments with real openings, reveals, frames, roofs and damage.

const T := .28
var w: Node3D
var r := RandomNumberGenerator.new()
func _init(world: Node3D): w = world

const RUN := 3.4 # length of a stair flight
## Wall in plan from a to b (outside on the right of a->b). holes: [centre, width, sill, height]
func wall(k: MeshKit, a: Vector2, b: Vector2, y0: float, h: float, t: float, mo: String, mi: String, holes := []) -> void:
	var L := a.distance_to(b); var d := (b - a) / L; var n := Vector2(-d.y, d.x) # n points into the building
	var P := func(s: float, y: float, o: float) -> Vector3: var p := a + d * s + n * o * t * .5; return Vector3(p.x, y, p.y)
	var face := func(s0: float, s1: float, ya: float, yb: float):
		if s1 - s0 < .005 or yb - ya < .005: return
		var e0 := s0 - (t * .5 if s0 <= 0 and mo != mi else 0.0); var e1 := s1 + (t * .5 if s1 >= L and mo != mi else 0.0) # outer faces meet at the corner
		k.expose = 1.0; k.quad(mo, P.call(e1, ya, -1), P.call(e0, ya, -1), P.call(e0, yb, -1), P.call(e1, yb, -1))
		var e := k.expose; k.expose = 0.0; k.quad(mi, P.call(s0, ya, 1), P.call(s1, ya, 1), P.call(s1, yb, 1), P.call(s0, yb, 1)); k.expose = e
	holes.sort_custom(func(x, y): return x[0] < y[0]); var cur := 0.0; var edge := 0.0; var caps := []
	for q in holes:
		var s0: float = q[0] - q[1] * .5; var s1: float = q[0] + q[1] * .5; var ya: float = y0 + q[2]; var yb: float = ya + q[3]
		face.call(cur, s0, y0, y0 + h); face.call(s0, s1, y0, ya); face.call(s0, s1, yb, y0 + h); cur = s1; k.expose = .3
		k.quad(mo, P.call(s0, ya, 1), P.call(s0, ya, -1), P.call(s0, yb, -1), P.call(s0, yb, 1)); k.quad(mo, P.call(s1, ya, -1), P.call(s1, ya, 1), P.call(s1, yb, 1), P.call(s1, yb, -1))
		if yb < y0 + h - .01: k.quad(mo, P.call(s0, yb, 1), P.call(s0, yb, -1), P.call(s1, yb, -1), P.call(s1, yb, 1))
		else: caps.append([edge, s0]); edge = s1
		if q[2] > .01: k.quad(mo, P.call(s0, ya, -1), P.call(s0, ya, 1), P.call(s1, ya, 1), P.call(s1, ya, -1))
	face.call(cur, L, y0, y0 + h); k.expose = 1.0
	k.quad(mo, P.call(0, y0, 1), P.call(0, y0, -1), P.call(0, y0 + h, -1), P.call(0, y0 + h, 1)); k.quad(mo, P.call(L, y0, -1), P.call(L, y0, 1), P.call(L, y0 + h, 1), P.call(L, y0 + h, -1))
	caps.append([edge, L])
	for q in caps: k.quad(mo, P.call(q[1], y0 + h, 1), P.call(q[0], y0 + h, 1), P.call(q[0], y0 + h, -1), P.call(q[1], y0 + h, -1))

func at(a: Vector2, b: Vector2, s: float, y: float) -> Transform3D: # local frame on a wall: +z out, x along
	var d := (b - a).normalized(); var p := a + d * s; var n := Vector3(d.y, 0, -d.x); return Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(p.x, y, p.y))

func window(root: Node3D, k: MeshKit, x: Transform3D, ww: float, wh: float, state: int, frame := "paint_wood") -> void:
	# state 0 glazed, 1 broken, 2 boarded
	k.collide = false
	var f := .055
	for s in [-1, 1]: k.box(frame, x * Transform3D(Basis(), Vector3(s * (ww * .5 - f * .5), wh * .5, 0)), Vector3(f, wh, .09), .006); k.box(frame, x * Transform3D(Basis(), Vector3(0, wh * .5 + s * (wh * .5 - f * .5), 0)), Vector3(ww - f * 2, f, .09), .006)
	k.box(frame, x * Transform3D(Basis(), Vector3(0, wh * .5, 0)), Vector3(.045, wh - f * 2, .06), .005); k.box(frame, x * Transform3D(Basis(), Vector3(0, wh * .68, 0)), Vector3(ww - f * 2, .04, .055), .005)
	k.box("concrete", x * Transform3D(Basis(Vector3.RIGHT, .08), Vector3(0, -.03, T * .5 + .05)), Vector3(ww + .16, .05, .20), .008); k.box(frame, x * Transform3D(Basis(), Vector3(0, .0, -T * .5 - .06)), Vector3(ww + .10, .035, .18), .006)
	k.collide = true
	if state == 0: var g := Glass.make(Vector2(ww - f * 2, wh - f * 2)); g.transform = x * Transform3D(Basis(), Vector3(0, wh * .5, .0)); root.add_child(g)
	elif state == 1:
		k.collide = false
		for i in 7:
			var e := r.randi() % 4; var s := r.randf_range(-.42, .42); var c := Vector3(s * ww, f, 0) if e == 0 else (Vector3(s * ww, wh - f, 0) if e == 1 else Vector3((ww * .5 - f) * (1 if e == 2 else -1), wh * (.5 + s), 0)); var up := Vector3(0, wh * .5, 0) - c; up = up.normalized(); var sd := up.cross(Vector3.BACK) * r.randf_range(.05, .11); var tip := c + up * r.randf_range(.10, .30)
			k.tri("glass", x * (c - sd), x * (c + sd), x * tip)
		k.collide = true
	else:
		for i in 4: k.box("planks", x * Transform3D(Basis(Vector3.BACK, r.randf_range(-.09, .09)), Vector3(r.randf_range(-.04, .04), wh * (.14 + i * .25), T * .5 + .025)), Vector3(ww + .3, .17, .03), .004)

func finish(root: Node3D, k: MeshKit, kind := "concrete", vis := 0.0) -> StaticBody3D:
	var mi := k.instance(vis); root.add_child(mi); var b := k.body(kind); root.add_child(b); w.nav_geo.append([k.col_faces, root.transform]); return b

func probe(root: Node3D, c: Vector3, s: Vector3, amb := Color(.10, .105, .11), e := 1.0) -> void:
	var p := ReflectionProbe.new(); p.position = c; p.size = s; p.interior = true; p.box_projection = true; p.ambient_mode = ReflectionProbe.AMBIENT_COLOR; p.ambient_color = amb; p.ambient_color_energy = e; p.update_mode = ReflectionProbe.UPDATE_ONCE; p.max_distance = 60; p.blend_distance = .08; p.cull_mask = 1; p.enable_shadows = true; root.add_child(p); w.probes.append(p)

## c: pos, rot, size, floors, ext, int, roof, seed, front openings are generated
func house(c: Dictionary) -> Node3D:
	r.seed = c.seed; var root := Node3D.new(); var W: float = c.w; var D: float = c.d; var fl: int = c.get("floors", 1); var FH := 2.85; var y: float = w.pad_height(c.pos, maxf(W, D) * .5); root.position = Vector3(c.pos.x, y + .28, c.pos.y); root.rotation.y = c.rot; w.add_child(root)
	var k := MeshKit.new(); k.ground = -.28; var ext: String = c.ext; var hx := W * .5; var hz := D * .5; var dmg: Vector2 = c.get("hole", Vector2(99, 99)); var broken: float = c.get("broken", .5)
	k.box("concrete", Transform3D(Basis(), Vector3(0, -.62, 0)), Vector3(W + .12, 1.2, D + .12)); var fm: String = c.get("floor", "wood_floor"); k.expose = 0; k.quad(fm, Vector3(-hx, .012, hz), Vector3(hx, .012, hz), Vector3(hx, .012, -hz), Vector3(-hx, .012, -hz)); k.expose = 1
	var cor := [Vector2(-hx, hz), Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz)] # left, back, right, front with outside on the right
	var doorx: float = c.get("door", .5); var stair := fl > 1; var px: float = W * c.get("part", .5) - hx
	var nd := int(W / 3.1); var dc := hx - W * (clampi(int((1.0 - doorx) * nd), 0, nd - 1) + .5) / nd # keep the partition clear of the front door
	if absf(px - dc) < 1.0: px = dc + (1.3 if px >= dc else -1.3)
	var doors: Array[Vector3] = []
	for f in fl:
		var y0 := f * FH
		for s in 4:
			var a: Vector2 = cor[s]; var b: Vector2 = cor[(s + 1) % 4]; var L := a.distance_to(b); var holes := []; var wins := []; var n := int(L / 3.1); var im: String = c.int; var lit := false
			for i in n:
				var q := L * (i + .5) / n
				if f == 0 and s == 3 and i == clampi(int((1.0 - doorx) * n), 0, n - 1): holes.append([q, 1.20, 0.0, 2.12]); wins.append([q, -1]); continue
				if f == 0 and s == 1 and i == n - 1 and c.get("back", true): holes.append([q, 1.20, 0.0, 2.12]); wins.append([q, -1]); continue
				if stair and s == 1 and i < n - 1 and f == 0: continue
				if s in [0, 2] and i == n - 1 and n > 1 and r.randf() < .3: continue
				holes.append([q, 1.15, .92, 1.32]); wins.append([q, (1 if r.randf() < broken else (2 if r.randf() < .3 else 0))])
			wall(k, a, b, y0, FH, T, ext, im, holes)
			for q in wins:
				if q[1] >= 0:
					window(root, k, at(a, b, q[0], y0 + .92), 1.15, 1.32, q[1])
					if q[1] < 2 and not lit: lit = true; w.window_light(root, at(a, b, q[0], y0 + .92))
				else:
					var x := at(a, b, q[0], 0); k.collide = false; doors.append(x.origin)
					for e in [-1, 1]: k.box("paint_wood", x * Transform3D(Basis(), Vector3(e * .57, 1.06, 0)), Vector3(.06, 2.12, T + .05), .006)
					k.box("paint_wood", x * Transform3D(Basis(), Vector3(0, 2.10, 0)), Vector3(1.20, .05, T + .05), .006); k.collide = true
					k.box("concrete", x * Transform3D(Basis(), Vector3(0, -.10, T * .5 + .34)), Vector3(1.5, .20, .66), .015); k.box("concrete", x * Transform3D(Basis(), Vector3(0, -.36, T * .5 + .62)), Vector3(1.7, .40, 1.0), .015)
					k.collide = false; k.box("corr_rust", x * Transform3D(Basis(Vector3.RIGHT, .32), Vector3(0, 2.42, T * .5 + .42)), Vector3(1.6, .025, 1.0)); k.beam("planks", x * Vector3(-.7, 1.98, T * .5), x * Vector3(-.7, 2.34, T * .5 + .8), .05); k.beam("planks", x * Vector3(.7, 1.98, T * .5), x * Vector3(.7, 2.34, T * .5 + .8), .05); k.collide = true
					for e in 3: k.box("concrete", x * Transform3D(Basis(), Vector3(0, -.62 - e * .2, T * .5 + .95 + e * .3)), Vector3(1.8 + e * .1, .52, 1.0), .015) # further steps show where the ground falls away
					var dr := Door.make(1.08, 2.06); dr.transform = x * Transform3D(Basis(), Vector3(-.54, .015, 0)); root.add_child(dr)
					if r.randf() < .3: dr.basis = dr.basis.rotated(Vector3.UP, -1.4)
		# partitions
		var pm: String = c.int; var gap := D * (.36 if f == 0 else .62); wall(k, Vector2(px, hz - T * .5), Vector2(px, -hz + T * .5), y0, FH - .12, .12, pm, pm, [[gap, 1.1, 0.0, 2.1]]); doors.append(Vector3(px, y0, hz - T * .5 - gap))
		if W > 8 and not (stair and px > 0): doors.append(Vector3(-hx + T * .5 + (px + hx) * .62, y0, -.2))
		if W > 8 and not (stair and px > 0): wall(k, Vector2(-hx + T * .5, -.2), Vector2(px - .06, -.2), y0, FH - .12, .12, pm, pm, [[(px + hx) * .62, 1.20, 0.0, 2.1]])
		k.collide = false
		for e in [-1, 1]: k.box("planks", Transform3D(Basis(), Vector3(px, y0 + 1.05, hz - T * .5 - gap + e * .58)), Vector3(.17, 2.1, .06), .005)
		k.collide = true
		# ceiling / slab above, leaving the stairwell open
		var cy := y0 + FH; var top := f == fl - 1; var sx0 := -hx + T * .5 + .05; var sx1 := sx0 + 4.5; var sz0 := -hz + T * .5; var sz1 := sz0 + 1.12; var bits := []
		if stair and not top: bits = [Rect2(-hx, sz1, W, hz - sz1), Rect2(sx1, sz0, hx - sx1, 1.12), Rect2(-hx, sz0, sx1 - RUN + hx, 1.12)]
		else: bits = [Rect2(-hx, -hz, W, D)]
		k.expose = 0
		if top: # plaster tiles so shell damage can open the roof space
			var nx := int(W / .8); var nz := int(D / .8)
			for i in nx:
				for j in nz:
					var cc := Vector2(-hx + (i + .5) * W / nx, -hz + (j + .5) * D / nz)
					if cc.distance_to(dmg) < 1.55 + .5 * sin(i * 2.7 + j * 1.9): continue
					k.collide = false; k.quad("ceiling", Vector3(cc.x - W / nx * .5, cy - .06, cc.y - D / nz * .5), Vector3(cc.x + W / nx * .5, cy - .06, cc.y - D / nz * .5), Vector3(cc.x + W / nx * .5, cy - .06, cc.y + D / nz * .5), Vector3(cc.x - W / nx * .5, cy - .06, cc.y + D / nz * .5)); k.collide = true
			for i in int(W / .9): k.collide = false; k.box("planks", Transform3D(Basis(), Vector3(-hx + .45 + i * .9, cy + .02, 0)), Vector3(.07, .15, D)); k.collide = true
		else:
			for q: Rect2 in bits:
				k.quad(fm, Vector3(q.position.x, cy + .012, q.end.y), Vector3(q.end.x, cy + .012, q.end.y), Vector3(q.end.x, cy + .012, q.position.y), Vector3(q.position.x, cy + .012, q.position.y))
				k.quad("ceiling", Vector3(q.position.x, cy - .12, q.position.y), Vector3(q.end.x, cy - .12, q.position.y), Vector3(q.end.x, cy - .12, q.end.y), Vector3(q.position.x, cy - .12, q.end.y))
			k.quad("planks", Vector3(sx1, cy - .12, sz1), Vector3(sx0, cy - .12, sz1), Vector3(sx0, cy + .01, sz1), Vector3(sx1, cy + .01, sz1)) ; k.quad("planks", Vector3(sx1, cy - .12, sz0), Vector3(sx1, cy - .12, sz1), Vector3(sx1, cy + .01, sz1), Vector3(sx1, cy + .01, sz0))
		if stair and not top:
			var ns := 15; k.collide = false; k.quad("planks", Vector3(sx1 - RUN, cy - .12, sz0), Vector3(sx1 - RUN, cy - .12, sz1), Vector3(sx1 - RUN, cy + .01, sz1), Vector3(sx1 - RUN, cy + .01, sz0))
			for i in ns: # rises toward -x
				var xx := sx1 - .12 - i * RUN / ns; k.box("planks", Transform3D(Basis(), Vector3(xx, y0 + (i + 1) * FH / ns - .02, (sz0 + sz1) * .5)), Vector3(RUN / ns + .03, .04, 1.04), .006); k.box("planks", Transform3D(Basis(), Vector3(xx + RUN * .5 / ns, y0 + (i + .5) * FH / ns, (sz0 + sz1) * .5)), Vector3(.02, FH / ns, 1.02))
			k.beam("planks", Vector3(sx1 + .1, y0 + .06, sz1 - .04), Vector3(sx1 - RUN - .05, y0 + FH - .02, sz1 - .04), .05, .26)
			for i in 6: k.box("planks", Transform3D(Basis(), Vector3(sx1 - .3 - i * .58, y0 + .6 + (.18 + i * .58) * FH / RUN, sz1 - .04)), Vector3(.045, .95, .045), .004)
			k.beam("planks", Vector3(sx1 - .1, y0 + 1.05, sz1 - .04), Vector3(sx1 - RUN + .1, y0 + 1.05 + (RUN - .2) * FH / RUN, sz1 - .04), .06, .05); k.collide = true
			var up := y0 + FH; k.collide = true; var q := k.surf.duplicate(); var tmp := MeshKit.new(); tmp.quad("x", Vector3(sx1 + .12, y0, sz1 - .02), Vector3(sx1 + .12, y0, sz0), Vector3(sx1 - RUN + .02, up, sz0), Vector3(sx1 - RUN + .02, up, sz1 - .02)); var rail := [Vector3(sx1 + .02, y0, sz1 - .04), Vector3(sx1 - RUN + .3, up - .25, sz1 - .04), Vector3(sx1 - RUN + .3, up + .9, sz1 - .04), Vector3(sx1 + .02, y0 + 1.1, sz1 - .04)] # solid handrail, or heads catch the floor above
			tmp.quad("x", rail[0], rail[1], rail[2], rail[3]); tmp.quad("x", rail[3], rail[2], rail[1], rail[0]); k.col_faces.append_array(tmp.col_faces)
			for i in 5: k.box("planks", Transform3D(Basis(), Vector3(sx1 - RUN + .05 + i * .85, up + .48, sz1 + .03)), Vector3(.05, .95, .05), .004)
			k.box("planks", Transform3D(Basis(), Vector3(sx1 - RUN * .5, up + .97, sz1 + .03)), Vector3(RUN, .06, .07), .006)
		k.expose = 1
	_gable(k, W, D, fl * FH, c.roof, ext, dmg, c.get("pitch", .72))
	# chimney, downpipes, plinth
	var chx := hx * .45; k.box("brick", Transform3D(Basis(), Vector3(chx, fl * FH + D * .5 * c.get("pitch", .72) + .15, -.5)), Vector3(.62, 1.7, .55), .02); k.box("concrete", Transform3D(Basis(), Vector3(chx, fl * FH + D * .5 * c.get("pitch", .72) + 1.02, -.5)), Vector3(.76, .10, .70), .02)
	k.collide = false; k.tube("corr_grey", [Vector3(hx - .2, fl * FH - .05, hz + .42), Vector3(hx - .16, fl * FH - .35, hz + .22), Vector3(hx - .16, .12, hz + .20), Vector3(hx - .16, -.05, hz + .36)], .045, 8); k.beam("corr_grey", Vector3(-hx - .3, fl * FH - .02, hz + .46), Vector3(hx + .3, fl * FH - .06, hz + .46), .10, .08); k.collide = true
	k.box("concrete", Transform3D(Basis(), Vector3(-hx - .16, .10, 0)), Vector3(.05, .62, D + .3), .015); k.box("concrete", Transform3D(Basis(), Vector3(hx + .16, .10, 0)), Vector3(.05, .62, D + .3), .015)
	_rubble(k, root, c, dmg, W, D)
	finish(root, k); probe(root, Vector3(0, fl * FH * .5, 0), Vector3(W - .1, fl * FH + .5, D - .1), Color(.085, .088, .09)); w.houses.append({root = root, doors = doors, w = W, d = D, floors = fl, part = px, fh = FH}); return root

func _gable(k: MeshKit, W: float, D: float, y: float, m: String, ext: String, dmg: Vector2, pitch: float) -> void:
	var hx := W * .5 + .35; var hz := D * .5 + .48; var ry := D * .5 * pitch; var ey := y - .48 * pitch; var nx := int(W / .75); var nz := int(hz / .7)
	for s in [-1, 1]:
		var P := func(x: float, t: float, o: float) -> Vector3: return Vector3(x, lerpf(ey, y + ry, t) + o, s * hz * (1.0 - t))
		for i in nx:
			for j in nz:
				var x0 := -hx + i * 2.0 * hx / nx; var x1 := x0 + 2.0 * hx / nx; var t0 := float(j) / nz; var t1 := float(j + 1) / nz; var c := Vector2((x0 + x1) * .5, s * hz * (1.0 - (t0 + t1) * .5)); var dd := c.distance_to(dmg) + .55 * sin(i * 3.1 + j * 1.7)
				if dd < 1.7: continue
				var a := [P.call(x0, t0, .10), P.call(x1, t0, .10), P.call(x1, t1, .10), P.call(x0, t1, .10)]; var u := []; var sl := Vector2(hz, ry + .48 * pitch).length()
				for q in [[x0, t0], [x1, t0], [x1, t1], [x0, t1]]: u.append(Vector2(q[0], -q[1] * sl))
				if s < 0: a = [a[1], a[0], a[3], a[2]]; u = [u[1], u[0], u[3], u[2]]
				k.quad(m, a[0], a[1], a[2], a[3], u); var o := Vector3(0, -.07, 0); k.collide = false; k.quad("planks", a[1] + o, a[0] + o, a[3] + o, a[2] + o)
				if j == 0: k.quad("planks", a[0] + o, a[1] + o, a[1], a[0])
				k.collide = true
		k.collide = false
		for i in int(W / .9) + 1: var x := -W * .5 + i * W / int(W / .9); k.beam("planks", P.call(x, .02, -.03), P.call(x, .99, -.03), .06, .13)
		for e in [-1, 1]: k.beam("planks", P.call(e * hx, 0.0, .03), P.call(e * hx, 1.0, .03), .035, .20)
		k.collide = true
		for e in [-1, 1]:
			var g := [Vector3(e * W * .5, y, s * D * .5), Vector3(e * W * .5, y, 0), Vector3(e * W * .5, y + ry, 0)]
			for mm in [[0, ext], [1, "planks"]]:
				var off := Vector3(e * T * (.5 if mm[0] == 0 else -.5), 0, 0); if (e * s > 0) == (mm[0] == 0): k.tri(mm[1], g[0] + off, g[1] + off, g[2] + off)
				else: k.tri(mm[1], g[1] + off, g[0] + off, g[2] + off)
	k.collide = false; k.beam(m, Vector3(-hx, y + ry + .10, 0), Vector3(hx, y + ry + .10, 0), .26, .08); k.collide = true

func mound(k: MeshKit, c: Vector3, rad: float, h: float, m := "rubble") -> void:
	var n := 14; var rg := []
	for j in 5:
		var t := j / 4.0; var q := PackedVector3Array()
		for i in n: var a := TAU * i / n; var rr := rad * (1.0 - t * .92) * (1.0 + .22 * sin(i * 2.7 + c.x) + .12 * sin(i * 5.1)); q.append(c + Vector3(cos(a) * rr, h * (1.0 - pow(1.0 - t, 1.7)) * (1.0 + .15 * sin(i * 1.9 + j)) - .12, sin(a) * rr))
		rg.append(q)
	k.loft(m, rg, true, true)

func _rubble(k: MeshKit, _root: Node3D, c: Dictionary, dmg: Vector2, W: float, D: float) -> void:
	k.grime = .3
	if dmg.x < 90:
		mound(k, Vector3(dmg.x, .0, dmg.y), 1.35, .42)
		for i in 9: k.collide = false; var a := r.randf() * TAU; k.box("planks", Transform3D(Basis.from_euler(Vector3(r.randf_range(-.5, .5), r.randf() * TAU, r.randf_range(-.5, .5))), Vector3(dmg.x + cos(a) * 1.1, .32 + r.randf() * .2, dmg.y + sin(a) * 1.1)), Vector3(.07, .12, r.randf_range(.6, 2.2)), .006)
	for i in 34:
		var e := r.randi() % 2; var p := Vector3((W * .5 + r.randf_range(.3, 1.7)) * (1 if r.randf() < .5 else -1), -.30, r.randf_range(-.5, .5) * D) if e else Vector3(r.randf_range(-.5, .5) * W, -.30, (D * .5 + r.randf_range(.3, 1.6)) * (1 if r.randf() < .5 else -1))
		k.collide = false; k.box("brick" if r.randf() < .6 else "concrete", Transform3D(Basis.from_euler(Vector3(r.randf() * 3, r.randf() * 6, r.randf() * 3)), p), Vector3(.24, .075, .11) * r.randf_range(.7, 1.6), .008)
	k.collide = true; k.grime = 1

## Roofless shell with torn walls
func ruin(pos: Vector2, rot: float, W: float, D: float, sd: int, ext := "brick_old") -> void:
	r.seed = sd; var root := Node3D.new(); root.position = Vector3(pos.x, w.pad_height(pos, maxf(W, D) * .5) + .1, pos.y); root.rotation.y = rot; w.add_child(root); var k := MeshKit.new(); k.ground = -.1
	k.box("conc_floor", Transform3D(Basis(), Vector3(0, -.55, 0)), Vector3(W, 1.1, D)); var c := [Vector2(-W, D) * .5, Vector2(-W, -D) * .5, Vector2(W, -D) * .5, Vector2(W, D) * .5]
	for s in 4:
		var a: Vector2 = c[s]; var b: Vector2 = c[(s + 1) % 4]; var L := a.distance_to(b); var n := int(L / .45); var d := (b - a) / L; var ph := r.randf() * 9
		for i in n:
			var t := (i + .5) / n; var h := 1.5 + 1.7 * absf(t - .5) * 2.0 + .75 * sin(i * 1.3 + ph) + .35 * sin(i * 3.7 + ph) ; if s == 3: h -= .9
			if absf(t - .5) < .5 / (L / 1.3) and s in [1, 3]: continue
			h = clampf(h, .35, 3.2); var win := absf(fmod(t * L, 3.0) - 1.5) < .5 and s != 3; var p := a + d * (t * L); var x := Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(d.x, 0, d.y).cross(Vector3.UP)), Vector3(p.x, 0, p.y)); var sw := L / n + .002
			if win:
				k.box(ext, x * Transform3D(Basis(), Vector3(0, .45, 0)), Vector3(sw, .9, .32))
				if h > 2.3: k.box(ext, x * Transform3D(Basis(), Vector3(0, (2.2 + h) * .5, 0)), Vector3(sw, h - 2.2, .32))
			else: k.box(ext, x * Transform3D(Basis(), Vector3(0, h * .5, 0)), Vector3(sw, h, .32)); if r.randf() < .5: k.box("brick", x * Transform3D(Basis(Vector3.UP, r.randf_range(-.3, .3)), Vector3(0, h + .04, 0)), Vector3(.24, .08, .12), .006)
	mound(k, Vector3(-W * .22, .05, D * .15), 1.9, .75); mound(k, Vector3(W * .3, .05, -D * .25), 1.4, .55); mound(k, Vector3(.4, -.1, D * .5 + .8), 1.5, .4)
	for i in 8: k.collide = i < 3; k.beam("burnt" if i % 2 else "planks", Vector3(r.randf_range(-.4, .4) * W, .3, r.randf_range(-.4, .4) * D), Vector3(r.randf_range(-.5, .5) * W, r.randf_range(.4, 2.0), r.randf_range(-.5, .5) * D), .14, .18)
	k.collide = true; finish(root, k)

func warehouse(pos: Vector2, rot: float, W: float, D: float, sd: int, clad := "corr", crane := false) -> Node3D:
	r.seed = sd; var root := Node3D.new(); root.position = Vector3(pos.x, w.pad_height(pos, 8) + .14, pos.y); root.rotation.y = rot; w.add_child(root); var k := MeshKit.new(); k.ground = -.14; var H := 6.4; var hx := W * .5; var hz := D * .5
	k.box("slab", Transform3D(Basis(), Vector3(0, -.5, 0)), Vector3(W + .5, 1.0, D + .5)); var c := [Vector2(-hx, hz), Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz)]
	for s in 4:
		var a: Vector2 = c[s]; var b: Vector2 = c[(s + 1) % 4]; var L := a.distance_to(b); var holes := []; var up := []
		if s in [1, 3]: holes.append([L * .5, 5.0, 0.0, 4.6]); 
		else:
			holes.append([L * .16 if s == 0 else L * .84, 1.12, 0.0, 2.14]); var n := int(L / 5)
			for i in n: up.append([L * (i + .5) / n, 2.2, 2.9, 1.1])
		var low := []; var hi := []
		for q in holes: low.append([q[0], q[1], 0.0, 1.2]); hi.append([q[0], q[1], 0.0, q[3] - 1.2])
		wall(k, a, b, 0, 1.2, .24, "block", "block", low); hi.append_array(up); wall(k, a, b, 1.2, H - 1.2, .10, clad, clad, hi)
		k.collide = false
		for q in up:
			var x := at(a, b, q[0], 1.2 + q[2])
			for i in 5: k.box("metal_green", x * Transform3D(Basis(), Vector3(-1.1 + i * .55, .55, 0)), Vector3(.05, 1.1, .10), .006)
			for e in [0, .55, 1.1]: k.box("metal_green", x * Transform3D(Basis(), Vector3(0, e, 0)), Vector3(2.2, .05, .10), .006)
			for i in 8: if r.randf() < .55: k.quad("dirty_glass", x * Vector3(-1.1 + (i % 4) * .55, (i / 4) * .55, 0), x * Vector3(-.55 + (i % 4) * .55, (i / 4) * .55, 0), x * Vector3(-.55 + (i % 4) * .55, .55 + (i / 4) * .55, 0), x * Vector3(-1.1 + (i % 4) * .55, .55 + (i / 4) * .55, 0))
		for q in holes:
			var x := at(a, b, q[0], 0); for e in [-1, 1]: k.box("metal_red", x * Transform3D(Basis(), Vector3(e * (q[1] * .5 + .06), q[3] * .5, 0)), Vector3(.14, q[3], .34), .012)
			k.box("metal_red", x * Transform3D(Basis(), Vector3(0, q[3] + .06, 0)), Vector3(q[1] + .3, .14, .34), .012)
			if q[1] > 3: # sliding door leaves, part open
				k.collide = true; k.box("metal_green", x * Transform3D(Basis(), Vector3(-q[1] * .78, 2.35, .26)), Vector3(2.7, 4.7, .07), .01); k.box("rust", x * Transform3D(Basis(), Vector3(0, 4.86, .28)), Vector3(q[1] * 2.3, .12, .12), .01)
				for e in 4: k.box("rust", x * Transform3D(Basis(), Vector3(-q[1] * .78, .4 + e * 1.3, .31)), Vector3(2.66, .10, .05), .008)
				k.collide = false
			else: var dr := Door.make(1.0, 2.08, "metal"); dr.transform = x * Transform3D(Basis(), Vector3(-.5, .02, 0)); root.add_child(dr)
		k.collide = true
	# frame, trusses, roof with lit strips
	var bays := int(D / 5.0); var ry := 1.7
	for i in bays + 1:
		var z := -hz + .3 + i * (D - .6) / bays; k.collide = true
		for e in [-1, 1]: var cx: float = e * (hx - .30); k.box("metal_red", Transform3D(Basis(), Vector3(cx, H * .5, z)), Vector3(.05, H, .24)); k.collide = false; k.box("metal_red", Transform3D(Basis(), Vector3(cx - .1, H * .5, z)), Vector3(.02, H, .26)); k.box("metal_red", Transform3D(Basis(), Vector3(cx + .1, H * .5, z)), Vector3(.02, H, .26)); k.collide = true
		k.collide = false
		for e in [-1, 1]:
			k.beam("metal_red", Vector3(e * hx, H, z), Vector3(0, H + ry, z), .10, .14); k.beam("metal_red", Vector3(e * hx, H - .35, z), Vector3(0, H - .35, z), .09, .10)
			for j in 4: var xa: float = e * hx * (1.0 - j / 4.0); var xb: float = e * hx * (1.0 - (j + .5) / 4.0); k.beam("metal_red", Vector3(xa, H - .35, z), Vector3(xb, H + ry * (j + .5) / 4.0, z), .05); k.beam("metal_red", Vector3(xb, H + ry * (j + .5) / 4.0, z), Vector3(e * hx * (1.0 - (j + 1) / 4.0), H - .35, z), .05)
	k.collide = true; var nz := int(D / 1.6)
	for s in [-1, 1]:
		var sl := Vector2(hx + .5, ry).length()
		for j in nz:
			for i in 4:
				var t0 := i / 4.0; var t1 := (i + 1) / 4.0; var z0 := -hz - .4 + j * (D + .8) / nz; var z1 := z0 + (D + .8) / nz; var sky := i == 2 and j % 5 in [1, 2]; if r.randf() < .035 or sky and r.randf() < .3: continue
				var a := [Vector3(s * (hx + .5) * (1 - t0), H + .1 + ry * t0, z0), Vector3(s * (hx + .5) * (1 - t0), H + .1 + ry * t0, z1), Vector3(s * (hx + .5) * (1 - t1), H + .1 + ry * t1, z1), Vector3(s * (hx + .5) * (1 - t1), H + .1 + ry * t1, z0)]; var u := [Vector2(z0, t0 * sl), Vector2(z1, t0 * sl), Vector2(z1, t1 * sl), Vector2(z0, t1 * sl)]
				if s > 0: a = [a[1], a[0], a[3], a[2]]; u = [u[1], u[0], u[3], u[2]]
				var mt := "dirty_glass" if sky else "corr_grey"
				if sky: k.collide = false
				k.quad(mt, a[0], a[1], a[2], a[3], u); k.collide = false; k.quad(mt if sky else "corr_rust", a[1] - Vector3(0, .03, 0), a[0] - Vector3(0, .03, 0), a[3] - Vector3(0, .03, 0), a[2] - Vector3(0, .03, 0), [u[1], u[0], u[3], u[2]]); k.collide = true
	for e in [-1, 1]:
		for q in [1, -1]:
			var g := [Vector3(q * hx, H, e * hz), Vector3(0, H, e * hz), Vector3(0, H + ry, e * hz)]
			k.tri(clad, g[0], g[1], g[2]); k.tri(clad, g[1], g[0], g[2])
	finish(root, k, "metal"); probe(root, Vector3(0, 4.1, 0), Vector3(W - .1, 8.8, D - .1), Color(.075, .08, .085)); w.houses.append({root = root, w = W, d = D, floors = 1, part = 99, fh = H, ware = true})
	for i in 3:
		var l := Props.visual("hanging_industrial_lamp"); l.position = Vector3(0, H - .2, -hz + D * (i + .5) / 3); root.add_child(l); w.power_light(root, l.position - Vector3(0, 1.35, 0), Color(1, .86, .62), 5.5, 13, i == 1)
	if crane: var cr := Props.visual("overhead_crane"); cr.position = Vector3(0, 4.2, -2); cr.scale = Vector3.ONE * minf(1.6, (W - 1.0) / 12.5); root.add_child(cr)
	return root

func container(pos: Vector2, rot: float, m: String, open := false, yoff := 0.0) -> void:
	var root := Node3D.new(); root.position = Vector3(pos.x, w.pad_height(pos, 2) + .12 + yoff, pos.y); root.rotation.y = rot; w.add_child(root); var k := MeshKit.new(); k.ground = -.1 - yoff; var L := 6.06; var W := 2.44; var H := 2.59; var hl := L * .5; var hw := W * .5
	for x in [-1, 1]:
		for z in [-1, 1]: k.box(m, Transform3D(Basis(), Vector3(x * (hl - .08), H * .5, z * (hw - .08))), Vector3(.16, H, .16), .012); k.box("rust", Transform3D(Basis(), Vector3(x * (hl - .08), .06, z * (hw - .08))), Vector3(.19, .12, .18), .01); k.box("rust", Transform3D(Basis(), Vector3(x * (hl - .08), H - .05, z * (hw - .08))), Vector3(.19, .12, .18), .01)
	for z in [-1, 1]:
		k.box(m, Transform3D(Basis(), Vector3(0, .08, z * (hw - .05))), Vector3(L - .3, .16, .10), .01); k.box(m, Transform3D(Basis(), Vector3(0, H - .05, z * (hw - .05))), Vector3(L - .3, .10, .10), .01); k.collide = false
		var n := 20; var st := (L - .32) / n
		for i in n:
			var x0 := -hl + .16 + i * st; var p := [[x0, 0.0], [x0 + st * .32, 0.0], [x0 + st * .5, .036], [x0 + st * .82, .036], [x0 + st, 0.0]]
			for j in 4:
				var a := Vector3(p[j][0], .15, z * (hw - .02 - p[j][1])); var b := Vector3(p[j + 1][0], .15, z * (hw - .02 - p[j + 1][1])); var u := Vector3(0, H - .25, 0)
				if z > 0: k.quad(m, a, b, b + u, a + u); k.quad("rust", b, a, a + u, b + u)
				else: k.quad(m, b, a, a + u, b + u); k.quad("rust", a, b, b + u, a + u)
		k.collide = true; var t := MeshKit.new(); t.box("x", Transform3D(Basis(), Vector3(0, H * .5, z * (hw - .04))), Vector3(L, H, .06)); k.col_faces.append_array(t.col_faces)
	k.box(m, Transform3D(Basis(), Vector3(0, H - .03, 0)), Vector3(L - .1, .05, W - .1)); k.box("planks", Transform3D(Basis(), Vector3(0, .12, 0)), Vector3(L - .1, .06, W - .1)); k.box(m, Transform3D(Basis(), Vector3(-hl + .04, H * .5, 0)), Vector3(.05, H - .2, W - .2), .01)
	for e in [-1, 1]:
		var hinge := Vector3(hl - .02, 0, e * (hw - .08)); var bz := Basis(Vector3.UP, e * (2.2 if open else 0.0)); var x := Transform3D(bz, hinge) * Transform3D(Basis(), Vector3(.02, 0, -e * .57)); k.box(m, x * Transform3D(Basis(), Vector3(0, H * .5, 0)), Vector3(.045, H - .22, 1.12), .01); k.collide = false
		for q in [-.26, .22]: k.cyl("gun_bright", x * Vector3(.045, .12, q), x * Vector3(.045, H - .12, q), .016, 8); k.box("gun_bright", x * Transform3D(Basis(), Vector3(.055, 1.1, q + .12)), Vector3(.02, .035, .26), .004)
		for q in 4: k.box(m, x * Transform3D(Basis(), Vector3(.03, .5 + q * .55, 0)), Vector3(.02, .12, 1.0), .008)
		k.collide = true
	finish(root, k, "metal")

func fence(pts: Array, h := 2.4, wire := true) -> void:
	var k := MeshKit.new(); k.collide = false; k.ground = -99; var mesh := SurfaceTool.new(); mesh.begin(Mesh.PRIMITIVE_TRIANGLES); var b := StaticBody3D.new(); b.collision_layer = 64; b.collision_mask = 0; b.set_meta("mat", "metal"); var nf := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var c: Vector2 = pts[i + 1]; var L := a.distance_to(c); var n := maxi(1, int(round(L / 3.0)))
		for j in n:
			var p := a.lerp(c, float(j) / n); var q := a.lerp(c, float(j + 1) / n); var P: Vector3 = w.gp(p); var Q: Vector3 = w.gp(q); var u := Vector3(0, h, 0)
			k.cyl("corr_grey", P - Vector3(0, .3, 0), P + u, .035, 8); k.cyl("corr_grey", P + u * .985, Q + u * .985, .022, 6, -1, false)
			if wire:
				var ot := Vector3(q.y - p.y, 0, p.x - q.x).normalized() * .30; k.cyl("corr_grey", P + u, P + u + ot + Vector3(0, .34, 0), .018, 5)
				for e in 3: k.cyl("rust", P + u + (ot + Vector3(0, .34, 0)) * (e + 1) / 3.0, Q + u + (ot + Vector3(0, .34, 0)) * (e + 1) / 3.0, .005, 3, -1, false)
			var ds := L / n
			for v in [[P, 0, 0], [Q, ds, 0], [Q + u, ds, h], [P, 0, 0], [Q + u, ds, h], [P + u, 0, h]]: mesh.set_normal(Vector3((q - p).y, 0, -(q - p).x).normalized()); mesh.set_uv(Vector2(v[1], -v[2]) * 4.0); mesh.add_vertex(v[0])
			var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(P.distance_to(Q), h, .08); cs.shape = bx; cs.transform = Transform3D(Basis(Vector3((Q - P).x, 0, (Q - P).z).normalized(), Vector3.UP, Vector3((Q - P).x, 0, (Q - P).z).normalized().cross(Vector3.UP)), (P + Q) * .5 + u * .5); b.add_child(cs)
			var bb := MeshKit.new(); bb.box("x", cs.transform, bx.size); nf.append_array(bb.col_faces)
		if i == pts.size() - 2: var E: Vector3 = w.gp(c); k.cyl("corr_grey", E - Vector3(0, .3, 0), E + Vector3(0, h, 0), .035, 8)
	w.add_child(k.instance(140)); var mi := MeshInstance3D.new(); mi.mesh = mesh.commit(); var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/gen/chainlink.png"); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; mt.alpha_scissor_threshold = .35; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.roughness = .5; mt.metallic = .6; mt.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE; mi.material_override = mt; mi.visibility_range_end = 75; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; w.add_child(mi); w.add_child(b); w.nav_geo.append([nf, Transform3D()])

func plank_fence(a: Vector2, c: Vector2, sd: int) -> void:
	r.seed = sd; var L := a.distance_to(c); var n := int(L / 2.0); var k := MeshKit.new(); k.ground = -99
	for j in n:
		var P: Vector3 = w.gp(a.lerp(c, float(j) / n)); var Q: Vector3 = w.gp(a.lerp(c, float(j + 1) / n)); k.collide = true; k.box("planks", Transform3D(Basis(), P + Vector3(0, .6, 0)), Vector3(.10, 1.5, .10), .008)
		if r.randf() < .16: continue
		k.beam("planks", P + Vector3(0, .35, 0), Q + Vector3(0, .35, 0), .04, .08); k.beam("planks", P + Vector3(0, 1.0, 0), Q + Vector3(0, 1.0, 0), .04, .08); k.collide = false
		for i in 12:
			if r.randf() < .10: continue
			var p := P.lerp(Q, (i + .5) / 12.0); var d := (Q - P).normalized(); k.box("planks_grey", Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)).rotated(d.cross(Vector3.UP).normalized(), r.randf_range(-.04, .04)), p + Vector3(0, .68 + r.randf_range(-.05, .05), 0) + d.cross(Vector3.UP) * .035), Vector3(.14, 1.28, .022), .004)
		var t := MeshKit.new(); t.beam("x", P + Vector3(0, .65, 0), Q + Vector3(0, .65, 0), .06, 1.3); k.col_faces.append_array(t.col_faces)
	w.add_child(k.instance(110)); w.add_child(k.body("wood")); w.nav_geo.append([k.col_faces, Transform3D()])

func poles(pts: Array) -> void:
	var k := MeshKit.new(); k.grime = 0; var prev := []
	for i in pts.size():
		var p: Vector3 = w.gp(pts[i]); var d: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized(); var s := Vector3(-d.y, 0, d.x); var ln := Vector3(sin(i * 2.1) * .3, 0, cos(i * 1.7) * .2); var top := p + Vector3(0, 7.6, 0) + ln; k.collide = true; k.cyl("planks", p - Vector3(0, .4, 0), top, .13, 9, .09); k.collide = false; k.beam("planks", top - Vector3(0, .5, 0) - s * .9, top - Vector3(0, .5, 0) + s * .9, .09, .11); k.beam("rust", top - Vector3(0, 1.15, 0), top - Vector3(0, .5, 0) + s * .6, .03)
		var ins := []
		for e in [-.8, -.35, .35, .8]: var q: Vector3 = top - Vector3(0, .44, 0) + s * e; k.cyl("tiles", q, q + Vector3(0, .13, 0), .035, 8, .02); ins.append(q + Vector3(0, .12, 0))
		if prev.size():
			for e in 4:
				if i == 4 and e > 1: # torn line hangs down
					k.tube("dark", [prev[e], prev[e] + Vector3(.3, -2.5, .2), prev[e] + Vector3(.5, -5.5, .9), prev[e] + Vector3(1.5, -7.3, 1.6)], .011, 4); continue
				var g := []; for t in 9: var f := t / 8.0; g.append(prev[e].lerp(ins[e], f) - Vector3(0, 4.0 * f * (1 - f) * .85, 0))
				k.tube("dark", g, .011, 3)
		prev = ins
	w.add_child(k.instance()); w.add_child(k.body("wood"))

func tower(pos: Vector2) -> void: # guyed lattice comms mast
	var k := MeshKit.new(); k.grime = 0; var g: Vector3 = w.gp(pos); var H := 34.0; k.box("concrete", Transform3D(Basis(), g + Vector3(0, .2, 0)), Vector3(3.2, 1.2, 3.2), .04); k.collide = false; var n := 17; var P := func(i: int, c: int) -> Vector3: var s := lerpf(1.05, .30, float(i) / n); return g + Vector3((-1 if c in [0, 3] else 1) * s, .8 + i * H / n, (-1 if c < 2 else 1) * s)
	for i in n:
		for c in 4: k.cyl("metal_red", P.call(i, c), P.call(i + 1, c), .05, 6, -1, false); k.cyl("corr_grey", P.call(i, c), P.call(i + 1, (c + 1) % 4), .022, 4, -1, false); k.cyl("corr_grey", P.call(i, c), P.call(i, (c + 1) % 4), .022, 4, -1, false)
	for i in 3:
		var y := H * (.62 + i * .13); var a := i * 2.2; var d := Vector3(cos(a), 0, sin(a)); var c := g + Vector3(0, y, 0) + d * .95; var rg := []
		for q in 5: rg.append(MeshKit.ring(c + d * (.34 * pow(q / 4.0, 2.0)), d, .04 + .62 * q / 4.0, 20))
		k.loft("corr_grey", rg, false); rg.reverse(); k.loft("corr_grey", rg, false); k.beam("rust", g + Vector3(0, y, 0), c, .05)
	k.cyl("gun_bright", g + Vector3(0, H, 0), g + Vector3(0, H + 4.5, 0), .035, 6); k.cyl("gun_bright", g + Vector3(.3, H, .1), g + Vector3(.3, H + 2.5, .1), .02, 6)
	for i in 30: k.box("rust", Transform3D(Basis(), g + Vector3(0, 1.2 + i * .34, -1.0 + i * .008)), Vector3(.42, .025, .025))
	k.collide = true; var t := MeshKit.new(); t.box("x", Transform3D(Basis(), g + Vector3(0, 3, 0)), Vector3(2.0, 6, 2.0)); k.col_faces.append_array(t.col_faces)
	w.add_child(k.instance()); w.add_child(k.body("metal")); w.nav_geo.append([k.col_faces, Transform3D()]); w.tower_top = g + Vector3(0, H + 4.5, 0)

func watch(pos: Vector2, rot: float) -> void: # timber watchtower with a ladder
	var root := Node3D.new(); root.position = w.gp(pos); root.rotation.y = rot; w.add_child(root); var k := MeshKit.new(); var H := 3.6
	for x in [-1, 1]:
		for z in [-1, 1]: k.beam("planks", Vector3(x * 1.35, -.4, z * 1.35), Vector3(x * 1.1, H + 2.3, z * 1.1), .15)
	k.collide = false
	for s in 4: var b := Basis(Vector3.UP, s * PI * .5); k.beam("planks", b * Vector3(-1.3, .4, 1.28), b * Vector3(1.15, H - .3, 1.14), .05, .12); k.beam("planks", b * Vector3(1.3, .4, 1.28), b * Vector3(-1.15, H - .3, 1.14), .05, .12)
	k.collide = true; k.box("planks", Transform3D(Basis(), Vector3(0, H, 0)), Vector3(2.7, .10, 2.7))
	for s in 4:
		var b := Basis(Vector3.UP, s * PI * .5); if s == 0: k.box("planks_grey", Transform3D(b, b * Vector3(-.7, H + .55, 1.2)), Vector3(.9, 1.0, .05)); continue
		k.box("planks_grey", Transform3D(b, b * Vector3(0, H + .55, 1.2)), Vector3(2.4, 1.0, .05)); k.box("planks", Transform3D(b, b * Vector3(0, H + 1.08, 1.2)), Vector3(2.5, .07, .12), .006)
	k.box("corr_rust", Transform3D(Basis(Vector3.RIGHT, .16), Vector3(0, H + 2.45, 0)), Vector3(3.2, .03, 3.3)); k.collide = false
	for i in 11: k.box("planks", Transform3D(Basis(), Vector3(.55, .2 + i * .33, 1.42)), Vector3(.5, .05, .05), .004)
	for e in [.3, .8]: k.beam("planks", Vector3(e, -.2, 1.45), Vector3(e, H + .9, 1.38), .06)
	k.collide = true; finish(root, k, "wood")

func barn(pos: Vector2, rot: float, W: float, D: float, sd: int) -> void:
	r.seed = sd; var root := Node3D.new(); root.position = Vector3(pos.x, w.pad_height(pos, 6) + .06, pos.y); root.rotation.y = rot; w.add_child(root); var k := MeshKit.new(); k.ground = -.06; k.box("conc_floor", Transform3D(Basis(), Vector3(0, -.5, 0)), Vector3(W, 1.0, D)); var c := [Vector2(-W, D) * .5, Vector2(-W, -D) * .5, Vector2(W, -D) * .5, Vector2(W, D) * .5]; var H := 3.6
	for s in 4: var L: float = c[s].distance_to(c[(s + 1) % 4]); wall(k, c[s], c[(s + 1) % 4], 0, H, .09, "planks_grey", "planks", [[L * .5, 3.0, 0.0, 3.0]] if s in [1, 3] else [[L * .25, 1.0, 1.1, .9], [L * .75, 1.0, 1.1, .9]])
	k.collide = false
	for x in [-1, 1]:
		for i in 5: k.beam("planks", Vector3(x * (W * .5 - .15), 0, -D * .5 + .2 + i * (D - .4) / 4), Vector3(x * (W * .5 - .15), H, -D * .5 + .2 + i * (D - .4) / 4), .16)
	for i in 5: k.beam("planks", Vector3(-W * .5, H - .1, -D * .5 + .2 + i * (D - .4) / 4), Vector3(W * .5, H - .1, -D * .5 + .2 + i * (D - .4) / 4), .15, .18)
	k.collide = true; var k2 := Transform3D(Basis(Vector3.UP, PI * .5), Vector3()); var g := MeshKit.new(); g.ground = -.06; _gable(g, D, W, H, "corr_rust", "planks_grey", Vector2(1.6, 1.5), .62)
	var mi := g.instance(); mi.transform = k2; root.add_child(mi); var b2 := g.body("wood"); b2.transform = k2; root.add_child(b2)
	k.box("planks_grey", Transform3D(Basis(Vector3.UP, 1.9), Vector3(-1.5, 1.5, D * .5 + .8)) , Vector3(1.5, 2.9, .06), .008)
	for i in 7: k.box("sandbag", Transform3D(Basis(Vector3.UP, r.randf() * .3 + (i % 2) * 1.57), Vector3(-W * .3 + (i % 3) * 1.05, .28 + (i / 3) * .52, -D * .28)), Vector3(1.0, .5, .5), .05)
	finish(root, k, "wood"); probe(root, Vector3(0, 2.6, 0), Vector3(W - .1, 5.9, D - .1), Color(.08, .082, .08))
