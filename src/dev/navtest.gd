extends SceneTree
# Dev: godot --headless --path . -s src/dev/navtest.gd   Which places can the baked navigation reach from the start?
class HeightMap:
	var d := FileAccess.get_file_as_bytes("res://assets/gen/heights.bin").to_float32_array()
	func h(x: float, z: float) -> float: return d[roundi(z + 320) * 641 + roundi(x + 320)]
func _init() -> void: _go()
func reach(map: RID, a: Vector3, b: Vector3) -> bool:
	var q := NavigationPathQueryParameters3D.new(); q.map = map; q.start_position = a; q.target_position = b; q.path_search_max_polygons = 80000; var r := NavigationPathQueryResult3D.new(); NavigationServer3D.query_path(q, r); return r.path.size() > 0 and r.path[-1].distance_to(b) < .6
func _go() -> void:
	var W := HeightMap.new()
	var tiles: Array = load("res://assets/gen/nav.res").get_meta("tiles"); var map := NavigationServer3D.map_create(); var nm: NavigationMesh = tiles[0]; NavigationServer3D.map_set_cell_size(map, nm.cell_size); NavigationServer3D.map_set_cell_height(map, nm.cell_height); NavigationServer3D.map_set_edge_connection_margin(map, .6); NavigationServer3D.map_set_active(map, true)
	for m in tiles: var r := NavigationServer3D.region_create(); NavigationServer3D.region_set_map(r, map); NavigationServer3D.region_set_navigation_mesh(r, m)
	while NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, Vector3(-120, 5, 124)) == Vector3.ZERO: await physics_frame
	var L := [[-66, 71, .52, 11.0, 8.4], [-109, 76, 2.10, 9.6, 7.6], [-88, 33, 2.86, 12.4, 9.4], [-38, 57, .43, 9.6, 7.6], [-31, 2, .45, 9.6, 7.8], [-124, 50, 2.5, 8.6, 7.2], [-52, -14, 1.30, 9, 12], [-20, 47, .35, 9, 7.5], [-72, -196, 1.2, 9.6, 7.6], [95, -74, 0, 20, 32], [134, -68, 0, 20, 28], [165, -106, 0, 18, 34], [101, -124, 0, 14.6, 9.4], [79, -112, 1.57, 8, 6], [31, 11, .4, 3.4, 3.0]]
	print("QA tiles ", tiles.size(), " agent r ", nm.agent_radius, " h ", nm.agent_height, " climb ", nm.agent_max_climb, " cell ", nm.cell_size, "/", nm.cell_height)
	var from := NavigationServer3D.map_get_closest_point(map, Vector3(-120, 5, 124))
	print("QA start ", from, " iteration ", NavigationServer3D.map_get_iteration_id(map)); var tot := 0
	for m in tiles: tot += m.get_polygon_count()
	print("QA polys ", tot)
	for q in L:
		var gy: float = W.h(q[0], q[1]) + .15; var ys := {}; var hub := Vector2(84, -92) if q[0] > 60 else (Vector2(-94, -176) if q[1] < -150 else (Vector2(38, 2) if q[0] > 0 else Vector2(-96, 58))); var o0 := NavigationServer3D.map_get_closest_point(map, Vector3(hub.x, W.h(hub.x, hub.y), hub.y))
		for a in range(-2, 3): for b in range(-2, 3):
			var o := Vector2(a * q[3] * .19, b * q[4] * .19).rotated(-q[2]); var x: float = q[0] + o.x; var z: float = q[1] + o.y
			for y in [gy, gy + 3.0]:
				var p := NavigationServer3D.map_get_closest_point(map, Vector3(x, y, z)); if Vector2(p.x - x, p.z - z).length() > .25 or absf(p.y - y) > 1.0: continue
				var ok := reach(map, o0, p); var k := "ground" if y == gy else "above"; ys[k] = ys.get(k, [0, 0]); ys[k][0] += 1; ys[k][1] += int(ok)
		print("QA lot ", L.find(q), " at ", q[0], ",", q[1], "  floor level: [points, reachable] ", ys)
	for q in [["village", -96, 58], ["m1 start", -150, 205], ["checkpoint", 38, 2], ["m2 start", 30, -66], ["west hole", 70, -90], ["yard", 84, -92], ["yard2", 120, -90], ["south gate", 103, -36], ["north gap", 120, -146], ["LZ", -94, -176], ["LZ east", -34, -170], ["LZ south", -90, -112], ["LZ west", -156, -170]]:
		var o := NavigationServer3D.map_get_closest_point(map, Vector3(q[1], W.h(q[1], q[2]), q[2])); print("QA place ", q[0], " off ", snappedf(Vector2(o.x - q[1], o.z - q[2]).length(), .1), " reachable ", reach(map, from, o))
	quit()
