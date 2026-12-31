extends SceneTree
# Dev: godot --headless --path . -s src/dev/navmap.gd -- x,z,half ...   Letter map of the walkable islands near a point ('.' = not walkable).
func _init() -> void:
	var tiles: Array = load("res://assets/gen/nav.res").get_meta("tiles")
	for a in OS.get_cmdline_user_args():
		var c := a.split_floats(","); var half: float = c[2]; var st := half / 24.0; var polys := []; var base := 0; var par := PackedInt32Array()
		for m: NavigationMesh in tiles:
			var vs := m.get_vertices(); if vs.is_empty(): continue
			for i in vs.size(): par.append(base + i)
			for k in m.get_polygon_count():
				var p := m.get_polygon(k); var lo := Vector2(1e9, 1e9); var hi := -lo
				for i in p: lo = lo.min(Vector2(vs[i].x, vs[i].z)); hi = hi.max(Vector2(vs[i].x, vs[i].z)); _join(par, base + p[0], base + i)
				if lo.x < c[0] + half and hi.x > c[0] - half and lo.y < c[1] + half and hi.y > c[1] - half:
					var pts := PackedVector2Array(); var y := 0.0
					for i in p: pts.append(Vector2(vs[i].x, vs[i].z)); y += vs[i].y / p.size()
					polys.append([pts, base + p[0], y])
			base += vs.size()
		var names := {}; print("MAP ", a)
		for j in 33:
			var row := ""
			for i in 49:
				var q := Vector2(c[0] - half + i * st, c[1] - half + j * half / 16.0); var best := 1e9; var ch := "."
				for p in polys:
					if p[2] < best and Geometry2D.is_point_in_polygon(q, p[0]):
						best = p[2]; var r := _root(par, p[1])
						if not names.has(r): names[r] = char(65 + names.size() % 57)
						ch = names[r]
				row += ch
			print("MAP ", row)
		var hs := {}
		for p in polys:
			var n: String = names.get(_root(par, p[1]), "?"); if not hs.has(n): hs[n] = [1e9, -1e9]
			hs[n] = [minf(hs[n][0], p[2]), maxf(hs[n][1], p[2])]
		print("MAP heights ", hs)
	quit()
func _root(p: PackedInt32Array, i: int) -> int:
	while p[i] != i: i = p[i]
	return i
func _join(p: PackedInt32Array, a: int, b: int) -> void: var x := _root(p, a); var y := _root(p, b); if x != y: p[maxi(x, y)] = mini(x, y)
