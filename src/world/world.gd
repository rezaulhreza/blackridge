class_name World
extends Node3D
## The Blackridge valley: 500 x 500 m playable, built from baked data plus authored placements.

const N := 641
const HALF := 320.0
var heights: PackedFloat32Array
var splat: PackedByteArray
var nav_geo := []
var probes: Array[ReflectionProbe] = []
var panes: Array[SpotLight3D] = []
func window_light(root: Node3D, x: Transform3D) -> void: # soft daylight that falls off into the room
	var l := SpotLight3D.new(); root.add_child(l); l.transform = x * Transform3D(Basis(Vector3.RIGHT, -.22), Vector3(0, .9, .10)); l.spot_range = 8.0; l.spot_angle = 76; l.spot_angle_attenuation = .8; l.spot_attenuation = .9; l.light_specular = 0.0; l.light_cull_mask = 3; l.light_volumetric_fog_energy = 0; l.distance_fade_enabled = true; l.distance_fade_begin = 26; l.distance_fade_length = 10; panes.append(l)
var houses := []
var lights := [] # {light, emit, energy}
var powered := false
var tower_top := Vector3.ZERO
var env: Environment
var sun: DirectionalLight3D
var flash := 0.0
var bolt_at := 9.0
var weather := {}
var rain_fx: GPUParticles3D
var covers := PackedVector3Array() # position, w-packed separately
var cover_mask := PackedInt32Array()
var cover_cells := {}
var smoke_columns := []
var loops := []
var build: Build
var dyn: Node3D # movable and breakable objects, rebuilt on restart
var tile_count := 0

func h(x: float, z: float) -> float:
	var u := clampf(x + HALF, 0, N - 1.001); var v := clampf(z + HALF, 0, N - 1.001); var i := int(u); var j := int(v); var fx := u - i; var fz := v - j; var k := j * N + i
	return lerpf(lerpf(heights[k], heights[k + 1], fx), lerpf(heights[k + N], heights[k + N + 1], fx), fz)
func gp(p: Vector2, o := 0.0) -> Vector3: return Vector3(p.x, h(p.x, p.y) + o, p.y)
func pad_height(p: Vector2, r: float) -> float:
	var m := -1e9
	for i in 8: m = maxf(m, h(p.x + cos(i * TAU / 8) * r, p.y + sin(i * TAU / 8) * r))
	return lerpf(m, h(p.x, p.y), .35)
func surface_at(p: Vector3) -> String:
	if p.y > h(p.x, p.z) + .22: return ""
	var k := (clampi(roundi(p.z + HALF), 0, N - 1) * N + clampi(roundi(p.x + HALF), 0, N - 1)) * 4
	if splat[k] > 120: return "mud"
	if splat[k + 2] > 120: return "gravel"
	return "grass" if splat[k + 1] > 110 else "forest"

func build_all(progress: Callable) -> void:
	build = Build.new(self); await progress.call(.05, "Terrain"); _terrain(); await progress.call(.15, "Forest"); _forest(); await progress.call(.35, "Village")
	var lite := OS.get_environment("LITE") != "" # dev only: village without the far areas
	_village(); await progress.call(.55, "Compound")
	if not lite: _compound()
	await progress.call(.72, "Checkpoint")
	if not lite: _checkpoint(); _landing(); _roadside()
	await progress.call(.82, "Weather"); _sky(); spawn_dynamic(); remember(); await progress.call(.88, "Navigation"); _nav(); await progress.call(.95, "Lighting")

# ------------------------------------------------------------------ terrain
func _bin(n: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("res://assets/gen/" + n)
func _terrain() -> void:
	var raw := _bin("heights.bin"); heights = raw.to_float32_array(); splat = _bin("splat.bin")
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, raw); var si := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, splat); var ni := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, _bin("tnormal.bin")); si.generate_mipmaps(); ni.generate_mipmaps()
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/terrain.gdshader"); m.set_shader_parameter("hmap", ImageTexture.create_from_image(hi)); m.set_shader_parameter("splat", ImageTexture.create_from_image(si)); m.set_shader_parameter("nmap", ImageTexture.create_from_image(ni)); m.set_shader_parameter("noise_t", load("res://assets/gen/noise.png"))
	var sets := ["forest_leaves_03", "leafy_grass", "brown_mud_03", "forest_ground_04"]
	for i in 4:
		for q in [["d", "diff"], ["n", "nor"], ["a", "arm"]]: m.set_shader_parameter(q[0] + str(i), load("res://assets/tex/%s_%s.jpg" % [sets[i], q[1]]))
	var near := _grid(64, 1); var far := _grid(64, 4)
	for cz in 10:
		for cx in 10:
			var o := Vector3(-HALF + cx * 64, 0, -HALF + cz * 64); var lo := 1e9; var hi2 := -1e9
			for a in range(0, 65, 4):
				for b in range(0, 65, 4): var y := heights[(cz * 64 + b) * N + cx * 64 + a]; lo = minf(lo, y); hi2 = maxf(hi2, y)
			for l in 2:
				var mi := MeshInstance3D.new(); mi.mesh = [near, far][l]; mi.material_override = m; mi.position = o; mi.custom_aabb = AABB(Vector3(0, lo - 3, 0), Vector3(64, hi2 - lo + 6, 64)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if l == 0: mi.visibility_range_end = 125
				else: mi.visibility_range_begin = 125
				add_child(mi)
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("mat", "terrain"); var c := CollisionShape3D.new(); var s := HeightMapShape3D.new(); s.map_width = N; s.map_depth = N; s.map_data = heights; c.shape = s; b.add_child(c); add_child(b)
	# border walls just inside the ridge line
	var wb := StaticBody3D.new(); wb.collision_layer = 64; wb.set_meta("mat", "none")
	for i in 4: var wc := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(520, 120, 2); wc.shape = bx; wc.transform = Transform3D(Basis(Vector3.UP, i * PI * .5), Basis(Vector3.UP, i * PI * .5) * Vector3(0, 0, 251)); wb.add_child(wc)
	add_child(wb)

func _grid(size: int, st: int) -> ArrayMesh:
	var n := size / st + 1; var v := PackedVector3Array(); var ix := PackedInt32Array()
	for j in n + 2:
		for i in n + 2: var e := i == 0 or j == 0 or i == n + 1 or j == n + 1; v.append(Vector3(clampi(i - 1, 0, n - 1) * st, -1.5 if e else 0.0, clampi(j - 1, 0, n - 1) * st))
	for j in n + 1:
		for i in n + 1: var a := j * (n + 2) + i; ix.append_array([a, a + 1, a + n + 2, a + 1, a + n + 3, a + n + 2])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[0] = v; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

# ------------------------------------------------------------------ vegetation
func _mm(mesh: Mesh, xs: Array, cust := []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = cust.size() > 0; mm.mesh = mesh; mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if cust.size(): mm.set_instance_custom_data(i, cust[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; add_child(mi); return mi

func _forest() -> void:
	var t := _bin("trees.bin").to_float32_array(); var ch := {}; var bodies := {}
	for i in range(0, t.size(), 6):
		var p := Vector3(t[i], t[i + 1], t[i + 2]); var ty := int(t[i + 5])
		var skip := false
		for q in [[124, -90, 64, 54], [-88, 34, 9, 8]]: if absf(p.x - q[0]) < q[2] and absf(p.z - q[1]) < q[3]: skip = true
		if skip: continue
		var k := Vector3i(floori(p.x / 40), floori(p.z / 40), ty); var x := Transform3D(Basis(Vector3.UP, t[i + 3]).scaled(Vector3.ONE * t[i + 4]), p); if not ch.has(k): ch[k] = []
		ch[k].append(x)
		if absf(p.x) < 256 and absf(p.z) < 256:
			var bk := Vector2i(k.x, k.y); if not bodies.has(bk): var sb := StaticBody3D.new(); sb.collision_layer = 1; sb.collision_mask = 0; sb.set_meta("mat", "wood"); add_child(sb); bodies[bk] = sb
			var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = .27 * t[i + 4]; cy.height = 9; cs.shape = cy; cs.position = p + Vector3(0, 4.4, 0); bodies[bk].add_child(cs); trees.append(Vector3(p.x, p.z, .3 * t[i + 4]))
	var me := []
	for ty in 2: me.append([Veg.tree(ty, 0), Veg.tree(ty, 1), Veg.impostor(ty)])
	for k in ch:
		for l in 3:
			var mi := _mm(me[k.z][l], ch[k]); mi.set_meta("veg", l); mi.add_to_group("veg"); mi.visibility_range_begin = [0, 52, 118][l]; mi.visibility_range_end = [52, 118, 0][l]
			if l == 2: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g := _bin("grass.bin").to_float32_array(); var gc := {}; var gd := {}
	for i in range(0, g.size(), 6):
		var k := Vector2i(floori(g[i] / 20), floori(g[i + 2] / 20)); if not gc.has(k): gc[k] = []; gd[k] = []
		if _in_building(g[i], g[i + 2]): continue
		gc[k].append(Transform3D(Basis(Vector3.UP, g[i + 3]).scaled(Vector3(1.15, g[i + 4], 1.15)), Vector3(g[i], g[i + 1], g[i + 2]))); gd[k].append(Color(g[i + 5], 0, 0))
	var gm := [Veg.grass(44, 5), Veg.grass(44, 9), Veg.grass(13, 5, 2.5), Veg.grass(13, 9, 2.5)]; var gi := 0
	for k in gc:
		gi += 1
		for l in 2: var mi := _mm(gm[gi % 2 + l * 2], gc[k], gd[k]); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.set_meta("lod", l); mi.add_to_group("grass"); mi.visibility_range_begin = 0 if l == 0 else 24; mi.visibility_range_end = 24 if l == 0 else 66
	# undergrowth from the scanned library: ferns, shrubs, weeds, branches, saplings
	var kinds := [["fern_02", ["_a", "_b", "_c", "_d"], 1.25], ["shrub_03", ["_a", "_b", "_c", "_d"], 2.0], ["shrub_04", [""], 1.6], ["weed_plant_02", ["_a_", "_b_", "_c_"], 1.6], ["fern_02", ["_b"], 1.6], ["dry_branches_medium_01", ["_a", "_b", "_c"], 1.3], ["sapling", [""], 1.0]]
	var u := _bin("under.bin").to_float32_array(); var uc := {}
	for i in range(0, u.size(), 6):
		var kd := int(u[i + 5]); var vr := (i / 6) % (kinds[kd][1] as Array).size(); var k := Vector4i(floori(u[i] / 40), floori(u[i + 2] / 40), kd, vr); if _in_building(u[i], u[i + 2]): continue
		if not uc.has(k): uc[k] = []
		uc[k].append(Transform3D(Basis(Vector3.UP, u[i + 3]).scaled(Vector3.ONE * u[i + 4] * float(kinds[kd][2])), Vector3(u[i], u[i + 1], u[i + 2])))
	var cache := {}
	for k: Vector4i in uc:
		var ck := Vector2i(k.z, k.w)
		if not cache.has(ck):
			if kinds[k.z][0] == "sapling": cache[ck] = [Veg.tree(1, 1), Basis().scaled(Vector3.ONE * .16)]
			else:
				var v := Props.visual(kinds[k.z][0]); cache[ck] = null
				for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
					if kinds[k.z][1][k.w] == "" or String(m.name).contains(kinds[k.z][1][k.w]): cache[ck] = [m.mesh, m.transform.basis]; break
				v.free()
		if cache[ck] == null: continue
		var xs := []
		for x: Transform3D in uc[k]: xs.append(Transform3D(x.basis * cache[ck][1], x.origin))
		var mi := _mm(cache[ck][0], xs); mi.visibility_range_end = 52; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.add_to_group("grass")
var trees := PackedVector3Array()
var foot := [] # building footprints: [pos, rot, hw, hd]
const LOTS := [[-66, 71, .52, 11.0, 8.4], [-109, 76, 2.10, 9.6, 7.6], [-88, 33, 2.86, 12.4, 9.4], [-38, 57, .43, 9.6, 7.6], [-31, 2, .45, 9.6, 7.8], [-124, 50, 2.5, 8.6, 7.2], [-52, -14, 1.30, 9, 12], [-20, 47, .35, 9, 7.5], [-72, -196, 1.2, 9.6, 7.6], [95, -74, 0, 20, 32], [134, -68, 0, 20, 28], [165, -106, 0, 18, 34], [101, -124, 0, 14.6, 9.4], [79, -112, 1.57, 8, 6], [31, 11, .4, 3.4, 3.0]]
func _in_building(x: float, z: float) -> bool:
	for l in LOTS:
		var d := Vector2(x - l[0], z - l[1]).rotated(l[2]); if absf(d.x) < l[3] * .5 + .35 and absf(d.y) < l[4] * .5 + .35: return true
	return false

# ------------------------------------------------------------------ placement helpers
func put(n: String, p: Vector2, rot := 0.0, kind := "metal", o := {}) -> Node3D:
	var b := Props.make_static(n, kind, o.get("vis", 110.0), o.get("only", "")); var bb: AABB = b.get_meta("bb"); b.position = gp(p, o.get("y", 0.0) - (bb.position.y if o.get("sit", true) else 0.0)); b.rotation = Vector3(o.get("tx", 0.0), rot, o.get("tz", 0.0)); if o.has("s"): b.scale = Vector3.ONE * o.s
	add_child(b); var k := MeshKit.new(); k.box("x", Transform3D(Basis(), bb.get_center()), bb.size); nav_geo.append([k.col_faces, b.transform]); return b

var dyn_list := []
func prop(n: String, p: Vector3, rot: float, kind: String, m: float, hp := 0.0, only := "", tilt := 0.0) -> void: dyn_list.append([n, p, rot, kind, m, hp, only, tilt])
func prop2(n: String, p: Vector2, rot: float, kind: String, m: float, hp := 0.0, y := 0.0) -> void: prop(n, gp(p, y + .02), rot, kind, m, hp)
func spawn_dynamic() -> void:
	if dyn: dyn.queue_free()
	dyn = Node3D.new(); add_child(dyn)
	for d in dyn_list:
		var b := Movable.make(d[0], d[3], d[4], d[5], d[6]); var bb: AABB = b.get_meta("bb"); b.position = d[1] - Vector3(0, bb.position.y if d[7] == 0.0 else -.1, 0); b.rotation = Vector3(d[7], d[2], 0); dyn.add_child(b)

var fixtures := [] # doors and panes as built, so a restart can put back what was broken
func remember() -> void:
	for d: Door in get_tree().get_nodes_in_group("doors"): fixtures.append([d.get_parent(), d.transform, d, [d.w, d.get_meta("h"), d.kind]])
	for g: Glass in get_tree().get_nodes_in_group("panes"): fixtures.append([g.get_parent(), g.transform, g, [g.size]])
func restore() -> void:
	for f in fixtures:
		if is_instance_valid(f[2]) and not f[2].is_queued_for_deletion():
			if f[2] is Door: f[2].open = false; f[2].ang = 0.0; f[2].target = 0.0; f[2].hp = 90.0; f[2].transform = f[1]; f[2].set_physics_process(false)
			continue
		var n: Node3D = Door.make(f[3][0], f[3][1], f[3][2]) if f[3].size() == 3 else Glass.make(f[3][0]); n.transform = f[1]; f[0].add_child(n); f[2] = n
	spawn_dynamic()

func sandbags(a: Vector2, c: Vector2, rows := 5, sd := 1) -> void:
	var r := RandomNumberGenerator.new(); r.seed = sd; var L := a.distance_to(c); var n := int(L / .52); var d := (c - a) / L; var xs := []; var k := MeshKit.new()
	for j in rows:
		for i in n + 1:
			if j == rows - 1 and r.randf() < .22: continue
			var p := a + d * ((i + (.5 if j % 2 else 0.0)) * .52); xs.append(Transform3D(Basis(Vector3.UP, -d.angle() + r.randf_range(-.09, .09)) * Basis(Vector3.RIGHT, r.randf_range(-.07, .07)) * Basis().scaled(Vector3(1, r.randf_range(.9, 1.08), 1)), gp(p, .09 + j * .155) + Vector3(d.y, 0, -d.x) * r.randf_range(-.03, .03)))
	var mi := _mm(bag(), xs); mi.visibility_range_end = 120
	for i in int(ceil(L)): var p := a.lerp(c, (i + .5) / ceil(L)); k.box("x", Transform3D(Basis(Vector3.UP, -d.angle()), gp(p, rows * .155 * .5)), Vector3(L / ceil(L) + .1, rows * .155 + .04, .36))
	add_child(k.body("dirt")); nav_geo.append([k.col_faces, Transform3D()])
static var _bag: ArrayMesh
func bag() -> ArrayMesh:
	if _bag: return _bag
	var k := MeshKit.new(); k.collide = false; k.grime = .4; k.ground = -1; var rg := []; var n := 14
	for j in 11:
		var t := j / 10.0 * 2.0 - 1.0; var e := pow(1.0 - pow(absf(t), 4.0), .42); var q := PackedVector3Array()
		for i in n: var a := TAU * i / n; var c := cos(a); var s := sin(a); q.append(Vector3(t * .29, signf(s) * pow(absf(s), .75) * .088 * maxf(e, .12) + .006 * sin(t * 9 + a * 3) - .012 * (1.0 - t * t), signf(c) * pow(absf(c), .8) * .165 * maxf(e, .55) + .005 * sin(t * 13 + a)))
		rg.append(q)
	k.loft("sandbag", rg); _bag = k.mesh(); return _bag

func power_light(parent: Node3D, p: Vector3, col: Color, e: float, rng: float, shadow := false, spot := false, aim := Vector3.ZERO) -> void:
	var l: Light3D
	if spot: var s := SpotLight3D.new(); s.spot_range = rng; s.spot_angle = 52; s.spot_attenuation = .9; l = s
	else: var o := OmniLight3D.new(); o.omni_range = rng; o.omni_attenuation = 1.1; l = o
	l.light_color = col; l.light_energy = e; l.shadow_enabled = shadow; l.position = p; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.distance_fade_length = 25; l.distance_fade_shadow = 40; l.light_volumetric_fog_energy = 2.2; l.shadow_bias = .06; parent.add_child(l)
	if spot: l.look_at_from_position(l.global_position, aim)
	var m := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = .085; sp.height = .15; sp.radial_segments = 10; sp.rings = 5; m.mesh = sp; m.material_override = Mats.get_mat("white_emit"); m.position = p; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(m); l.visible = false; m.visible = false; lights.append({l = l, m = m, e = e, ph = randf() * 9})

func set_power(on: bool, stagger := true) -> void:
	powered = on
	for i in lights.size():
		var q: Dictionary = lights[i]
		if on and stagger: get_tree().create_timer(.25 + i * .12).timeout.connect(func(): if powered and is_instance_valid(q.l): q.l.visible = true; q.m.visible = true; Sfx.at("switch", q.l.global_position, -10, .7))
		else: q.l.visible = on; q.m.visible = on
	if on: get_tree().create_timer(3.5).timeout.connect(refresh_probes)
func refresh_probes() -> void:
	for p in probes: p.update_mode = ReflectionProbe.UPDATE_ALWAYS
	await get_tree().process_frame; await get_tree().process_frame
	for p in probes: p.update_mode = ReflectionProbe.UPDATE_ONCE

# ------------------------------------------------------------------ village
func _lot(i: int) -> Array: return [Vector2(LOTS[i][0], LOTS[i][1]), LOTS[i][2]]
func _village() -> void:
	var c := [{ext = "plaster", int = "wallpaper", roof = "roof_red", floors = 2, seed = 11, door = .62, part = .56, hole = Vector2(3.2, 2.1)}, {ext = "plaster_ochre", int = "int_paint", roof = "roof_grey", floors = 1, seed = 22, door = .5, part = .5}, {ext = "brick_old", int = "wallpaper", roof = "roof_grey", floors = 2, seed = 33, door = .35, part = .60, broken = .7}, {ext = "plaster_green", int = "int_paint", roof = "roof_grey", floors = 1, seed = 44, door = .5, hole = Vector2(-2.6, 1.6)}, {ext = "plaster_blue", int = "wallpaper", roof = "roof_red", floors = 1, seed = 55, door = .62}, {ext = "plaster", int = "int_paint", roof = "roof_grey", floors = 1, seed = 66, door = .5}]
	for i in 6: var l := _lot(i); c[i].pos = l[0]; c[i].rot = l[1]; c[i].w = LOTS[i][3]; c[i].d = LOTS[i][4]; var root := build.house(c[i]); furnish(houses[-1], c[i].seed)
	build.barn(_lot(6)[0], _lot(6)[1], 9, 12, 77); build.ruin(_lot(7)[0], _lot(7)[1], 9, 7.5, 88)
	build.plank_fence(Vector2(-78, 76), Vector2(-71, 82), 1); build.plank_fence(Vector2(-100, 84), Vector2(-112, 90), 2); build.plank_fence(Vector2(-47, 63), Vector2(-46, 72), 3); build.plank_fence(Vector2(-44, 48), Vector2(-49, 42), 4); build.plank_fence(Vector2(-40, 8), Vector2(-41, -4), 5); build.plank_fence(Vector2(-74, 38), Vector2(-72, 26), 6); build.plank_fence(Vector2(-116, 60), Vector2(-128, 60), 7); build.plank_fence(Vector2(-23, 10), Vector2(-14, 2), 8)
	build.poles([Vector2(-158, 232), Vector2(-144, 192), Vector2(-129, 150), Vector2(-117, 118), Vector2(-94, 87), Vector2(-66, 50), Vector2(-26, 28), Vector2(14, 15), Vector2(56, 4), Vector2(88, -16), Vector2(122, -29), Vector2(160, -36)])
	put("covered_car", Vector2(-78, 48), 2.2, "metal"); put("covered_car", Vector2(-115, 66), .4, "metal", {tz = .03}); wreck("truck", Vector2(-63, 46.5), 2.35, .03); smoke_columns.append(gp(Vector2(-62, 46), 1.4))
	put("wooden_picnic_table", Vector2(-97, 60), .5, "wood"); put("metal_trash_can", Vector2(-59.5, 65), .3, "metal", {only = "rust"}); put("tree_stump_01", Vector2(-104, 58), 1, "wood", {y = -.15}); put("exterior_aircon_unit", Vector2(-93.4, 28.0), 2.86, "metal", {only = "rusted", y = 2.1})
	put("utility_box_01", Vector2(-70, 57.6), .6, "metal"); put("boulder_01", Vector2(-50, 24), .4, "concrete", {s = 1.2, y = -.2}); put("concrete_road_barrier_02", Vector2(-49.5, 33.5), .9, "concrete"); put("concrete_road_barrier_02", Vector2(-47.6, 31.4), 1.0, "concrete", {tz = .05}); put("concrete_road_barrier_02", Vector2(-91, 74), 2.2, "concrete")
	sandbags(Vector2(-55, 40), Vector2(-52.2, 42.5), 5, 3); sandbags(Vector2(-79, 24), Vector2(-76, 22.5), 5, 4); sandbags(Vector2(-95, 47), Vector2(-91.5, 45.5), 4, 5); sandbags(Vector2(-43, 21.4), Vector2(-39.8, 20.2), 6, 6)
	for q in [[-57.6, 63.2, .4], [-56.9, 62.9, 1.0], [-103, 71.4, 0], [-45, -8.6, .3], [-44.2, -9.2, 1.4], [-45.1, -9.6, .8]]: prop2("barrel_03", Vector2(q[0], q[1]), q[2], "metal", 22)
	for q in [[-73.6, 62.2, .2], [-84, 41.6, .7], [-35, 9.4, .2], [-34.2, 9.7, 1.2], [-118.6, 47, .2], [-56.5, -5.6, .4]]: prop2("wooden_crate_02", Vector2(q[0], q[1]), q[2], "wood", 16, 45)
	for q in [[-61, 52, .3], [-60.6, 52.9, .9], [-98, 40, 0]]: prop2("old_tyre", Vector2(q[0], q[1]), q[2], "wood", 9, 0, .3)
	for q in [[-75.0, 61.0], [-34.6, 49.6], [-101.4, 66.8]]: put("trashbag", Vector2(q[0], q[1]), q[0], "dirt")

func wreck(n: String, p: Vector2, rot: float, tilt := 0.0, hull := 2.4) -> void:
	var g := gp(p); var v := Props.visual(n); v.position = g + Vector3(0, .0, 0); v.rotation = Vector3(0, rot, tilt); add_child(v); var nf := PackedVector3Array(); var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("mat", "metal")
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false): var c := CollisionShape3D.new(); c.shape = m.mesh.create_trimesh_shape(); c.transform = v.transform * m.transform; b.add_child(c)
	add_child(b); var bb := Props.bounds(v); var k := MeshKit.new(); k.box("x", Transform3D(Basis(), Vector3(bb.get_center().x, hull * .5, bb.get_center().z)), Vector3(bb.size.x * .92, hull, bb.size.z * .95)); nav_geo.append([k.col_faces, v.transform])

## Rooms are filled along their walls so walkways stay open.
func furnish(q: Dictionary, sd: int) -> void:
	var r := RandomNumberGenerator.new(); r.seed = sd * 7; var root: Node3D = q.root; var hx: float = q.w * .5 - .25; var hz: float = q.d * .5 - .25
	var P := func(n: String, x: float, z: float, rot: float, kind: String, m: float, hp: float, y := 0.0):
		for o in [0.0, 1.3, -1.3, 2.2, -2.2, 99.0]: # slide along the wall until every doorway stays clear
			if o > 50: return
			var c := Vector2(x + o, z); if absf(c.x) > hx - .3 and o != 0.0 or (o != 0.0 and signf(c.x - q.part) != signf(x - q.part)): continue
			if q.doors.all(func(d: Vector3) -> bool: return absf(d.y - y) > 1.0 or c.distance_to(Vector2(d.x, d.z)) > (1.75 if m > 20 else 1.15)): x += o; break
		prop(n, root.transform * Vector3(x, y + .03, z), root.rotation.y + rot, kind, m, hp)
	for f in q.floors:
		var y: float = f * q.fh
		var x0: float = q.part + .1; var right := hx - x0
		if f == 0: # kitchen left front, bedroom left back or stairs, living room right
			P.call("electric_stove", -hx + .32, hz - 1.0, PI * .5, "metal", 40, 0, y); P.call("painted_wooden_table", -hx + 1.9, hz - .95, 0, "wood", 26, 70, y); P.call("painted_wooden_chair_01", -hx + 1.5, hz - 1.9, PI + r.randf_range(-.4, .4), "wood", 5, 25, y); P.call("painted_wooden_chair_01", -hx + 2.6, hz - 1.95, PI + r.randf_range(-.9, .9), "wood", 5, 25, y)
			if q.floors == 1: P.call("old_bed_frame", -hx + .55, -hz + 1.15, 0, "metal", 30, 0, y); P.call("painted_wooden_nightstand", -hx + 1.4, -hz + .4, 0, "wood", 9, 35, y)
			P.call("painted_wooden_sofa", hx - .5, .0, -PI * .5, "wood", 45, 120, y); P.call("Television_01", x0 + .45, -hz + 1.4, PI * .5, "metal", 14, 30, y + .62 if false else y); P.call("wooden_bookshelf_worn", x0 + right * .55, -hz + .34, 0, "wood", 38, 90, y) if q.floors > 1 else P.call("painted_wooden_cabinet", x0 + .8, -hz + .36, 0, "wood", 32, 80, y); P.call("painted_wooden_chair_01", x0 + right * .5, hz - 1.4, r.randf() * 6, "wood", 5, 25, y)
		else:
			P.call("vintage_day_bed", hx - .55, hz - 1.5, -PI * .5, "wood", 34, 0, y); P.call("painted_wooden_cabinet", hx - .4, -hz + 1.6, -PI * .5, "wood", 32, 80, y); P.call("WoodenTable_03", x0 + .8, hz - .4, PI, "wood", 28, 70, y); P.call("painted_wooden_chair_01", x0 + 1.2, hz - 1.3, .4, "wood", 5, 25, y); P.call("old_bed_frame", -hx + .55, hz - 1.2, 0, "metal", 30, 0, y); P.call("painted_wooden_nightstand", -hx + 1.4, hz - .4, PI, "wood", 9, 35, y)
		P.call("metal_jerrycan_green" if r.randf() < .4 else "plastic_crate_02", x0 + .5, .6 + r.randf(), r.randf() * 6, "metal", 4, 0, y)

# ------------------------------------------------------------------ industrial compound
func _compound() -> void:
	build.warehouse(_lot(9)[0], 0, 20, 32, 101, "corr", true); build.warehouse(_lot(10)[0], 0, 20, 28, 102, "corr_grey"); build.warehouse(_lot(11)[0], 0, 18, 34, 103, "corr_rust")
	build.house({pos = _lot(12)[0], rot = 0.0, w = 14.6, d = 9.4, floors = 2, ext = "precast", int = "int_paint", roof = "corr_grey", seed = 120, door = .5, part = .5, broken = .3, pitch = .34, floor = "lino"}); _control(houses[-1])
	build.house({pos = _lot(13)[0], rot = PI * .5, w = 8.0, d = 6.0, floors = 1, ext = "block", int = "concrete", roof = "corr_rust", seed = 131, door = .5, part = .72, broken = .8, pitch = .3, floor = "conc_floor", back = false})
	build.tower(Vector2(136, -127)); var W := 66.0; var E := 184.0; var S := -42.0; var N_ := -140.0
	build.fence([Vector2(97, S), Vector2(W, S), Vector2(W, -86)]); build.fence([Vector2(W, -93), Vector2(W, N_), Vector2(111, N_)]); build.fence([Vector2(129, N_), Vector2(E, N_), Vector2(E, -78)]); build.fence([Vector2(E, -74), Vector2(E, -52), Vector2(150, S), Vector2(110, S)])
	for q in [[116, -98, .05, "corr_rust"], [116, -101.2, .02, "metal_green"], [122, -92, 1.5, "metal_red"], [149.5, -92, 1.62, "metal_green"], [149.3, -84.5, 1.55, "corr_rust"], [80, -132, .1, "metal_red"], [112, -53, .25, "metal_green"], [147, -121, .6, "metal_red"], [72, -57, 1.57, "corr_rust"], [159, -58, .2, "metal_green"]]: build.container(Vector2(q[0], q[1]), q[2], q[3], q[0] in [122.0, 80.0, 112.0, 159.0] or q[0] == 122 or q[0] == 80 or q[0] == 112)
	build.container(Vector2(116.2, -99.6), .06, "metal_red", false, 2.62); wreck("apc", Vector2(104, -47), 2.7, .0); wreck("truck", Vector2(121, -73), .12); wreck("truck", Vector2(152, -70), 3.0)
	for q in [[106.6, -90, 1.57], [106.4, -88, 1.62], [128, -110, 0], [130, -110.2, .04], [92, -101, .5], [154, -99, 1.5], [97.4, -41, .1], [110, -41.4, -.2]]: put("concrete_road_barrier_02", Vector2(q[0], q[1]), q[2], "concrete")
	sandbags(Vector2(113, -45), Vector2(116.4, -44.4), 6, 21); sandbags(Vector2(93, -45.4), Vector2(90, -47), 6, 22); sandbags(Vector2(107, -115.5), Vector2(110.6, -115), 5, 23); sandbags(Vector2(124, -120), Vector2(127, -122), 5, 24); sandbags(Vector2(86, -105), Vector2(88.6, -102.5), 5, 25)
	build.watch(Vector2(90.5, -53), 0); build.watch(Vector2(176, -133), 2.4)
	for q in [[93, -84], [96.5, -84], [93.2, -80.6], [89, -66], [98, -62], [130, -62], [134, -61], [138, -75], [128, -79], [163, -112], [168, -98], [161, -95]]: put("wooden_military_crate", Vector2(q[0], q[1]), q[0] * 1.3, "wood"); put("wooden_military_crate", Vector2(q[0] + .05, q[1] - .03), q[0] * 1.3 + .1, "wood", {y = .46}) if int(q[0]) % 2 else null
	for q in [[88.4, -70, 0], [101, -70, .3], [140.6, -64, 1.5], [170.4, -110, 1.6], [159, -104, .2]]: put("tool_cart", Vector2(q[0], q[1]), q[2], "metal")
	for q in [[103.2, -86, .2], [103.0, -85.3, .7], [102.4, -85.8, 1.2], [127, -57, 0], [126.6, -56.3, .4], [76, -118, 0], [75.4, -117.3, .4], [75.6, -118.2, 1], [172, -92, 0], [171.4, -92.6, .8]]: prop2("Barrel_01" if int(absf(q[1]) * 10) % 3 else "barrel_03", Vector2(q[0], q[1]), q[2], "metal", 24, 0, .14)
	for q in [[91, -77], [98.6, -76.4], [136, -58.4], [131, -72], [166, -103], [161.4, -118], [101.6, -60.6]]: prop2("wooden_crate_02", Vector2(q[0], q[1]), q[0], "wood", 16, 45, .16); prop2("wooden_crate_02", Vector2(q[0] + .75, q[1] + .1), q[0] + .2, "wood", 16, 45, .16)
	for i in 9: put("cement_bag", Vector2(128.2 + (i % 3) * .5, -80.6), .1 * i, "dirt", {y = .14 + (i / 3) * .17})
	put("portable_generator", Vector2(79.6, -110.6), .3, "metal", {y = .3, s = 1.5}); put("power_box_01", Vector2(81.62, -113.2), PI * 1.5, "metal", {y = 1.35, sit = false}); put("modular_industrial_pipes_01", Vector2(76.9, -109.6), 1.57, "metal", {y = .32, only = "pipe02"}); put("hand_truck", Vector2(101.8, -66), 1.0, "metal", {y = .14}); put("exterior_aircon_unit", Vector2(108.5, -127), 1.57, "metal", {only = "rusted", y = 2.5})
	for q in [[70, -64], [84, -92], [120, -86], [146, -76], [132, -114], [112, -44], [96, -112], [152, -112]]: _flood(Vector2(q[0], q[1]))
	gen_pos = gp(Vector2(79.6, -110.6), .9)

var gen_pos := Vector3.ZERO
var relay_pos := Vector3.ZERO
func _flood(p: Vector2) -> void:
	var k := MeshKit.new(); var g := gp(p); k.cyl("corr_grey", g - Vector3(0, .3, 0), g + Vector3(0, 6.4, 0), .075, 10, .05); k.box("concrete", Transform3D(Basis(), g + Vector3(0, .1, 0)), Vector3(.5, .5, .5), .03); k.collide = false; var a := (Vector2(124, -92) - p).normalized(); var d := Vector3(a.x, 0, a.y); k.beam("corr_grey", g + Vector3(0, 6.3, 0), g + Vector3(0, 6.55, 0) + d * .7, .06); k.box("dark", Transform3D(Basis.looking_at(d + Vector3(0, -.8, 0)), g + Vector3(0, 6.5, 0) + d * .7), Vector3(.42, .10, .30), .015)
	add_child(k.instance(200)); add_child(k.body("metal")); power_light(self, g + Vector3(0, 6.42, 0) + d * .82, Color(1, .90, .72), 9.0, 24, absf(p.x - 120) < 14 or p.x == 84, true, g + d * 8.0)

func _control(q: Dictionary) -> void:
	var root: Node3D = q.root; var y: float = q.fh; var S := func(n: String, p: Vector3, rot: float, kind := "metal", s := 1.0): var b := Props.make_static(n, kind, 60); b.transform = root.transform * Transform3D(Basis(Vector3.UP, rot).scaled(Vector3.ONE * s), p); add_child(b); var bb: AABB = b.get_meta("bb"); var k := MeshKit.new(); k.box("x", Transform3D(Basis(), bb.get_center()), bb.size); nav_geo.append([k.col_faces, b.transform])
	S.call("metal_office_desk", Vector3(3.6, y + .02, 3.75), PI); S.call("metal_office_desk", Vector3(5.7, y + .02, 3.75), PI); S.call("vintage_radio_transceiver", Vector3(4.0, y + .82, 3.72), PI, "metal", 1.35); S.call("boombox", Vector3(5.4, y + .82, 3.9), PI); S.call("metal_stool_01", Vector3(3.7, y + .02, 2.75), 0); S.call("utility_box_01", Vector3(6.6, y + .02, 1.2), -PI * .5); S.call("utility_box_01", Vector3(6.6, y + .02, .55), -PI * .5); S.call("metal_office_desk", Vector3(-5.6, .02, 3.6), PI); S.call("metal_tool_chest", Vector3(-6.2, .82, 3.7), PI); S.call("wooden_bookshelf_worn", Vector3(1.2, y + .02, -4.2), 0, "wood"); S.call("WoodenTable_03", Vector3(4.4, .02, -4.1), 0, "wood"); S.call("wheelchair_01", Vector3(5.6, .02, 2.8), 2.2); S.call("wooden_military_crate", Vector3(-3.0, y + .02, 3.9), 0, "wood")
	relay_pos = root.transform * Vector3(4.0, y + 1.0, 3.6); power_light(root, Vector3(3.5, y + 2.5, 1.5), Color(.92, .96, 1), 2.4, 8, true); power_light(root, Vector3(-3.5, y + 2.5, 1.5), Color(.92, .96, 1), 1.8, 7); power_light(root, Vector3(3.5, 2.45, .5), Color(1, .9, .74), 2.0, 7); power_light(root, Vector3(-3.6, 2.45, 1), Color(1, .9, .74), 2.0, 7)

# ------------------------------------------------------------------ checkpoint, landing zone, road edges
func _checkpoint() -> void:
	for q in [[38, 5.4, .1], [40, 5.2, .0], [46.4, -7.6, .3], [48.4, -8.4, .3], [30, 1.2, 1.3], [54, .6, 1.3], [25.6, 9.6, .9]]: put("concrete_road_barrier_02", Vector2(q[0], q[1]), q[2], "concrete")
	sandbags(Vector2(33, 7.2), Vector2(37, 6.6), 6, 31); sandbags(Vector2(33, 7.2), Vector2(32.4, 10.6), 6, 32); sandbags(Vector2(42, -8.6), Vector2(38.4, -7.4), 6, 33); sandbags(Vector2(42, -8.6), Vector2(43, -11.6), 6, 34); sandbags(Vector2(52, 5.4), Vector2(54.6, 4.0), 5, 35)
	var root := Node3D.new(); root.position = gp(Vector2(31, 11), .12); root.rotation.y = .4; add_child(root); var k := MeshKit.new(); k.ground = -.12; k.box("concrete", Transform3D(Basis(), Vector3(0, -.3, 0)), Vector3(3.4, .6, 3.0)); var c := [Vector2(-1.5, 1.3), Vector2(-1.5, -1.3), Vector2(1.5, -1.3), Vector2(1.5, 1.3)]
	for s in 4: var L: float = c[s].distance_to(c[(s + 1) % 4]); build.wall(k, c[s], c[(s + 1) % 4], 0, 2.5, .12, "paint_wood", "ply", [[L * .5, .95, 0, 2.05]] if s == 0 else [[L * .5, L * .62, 1.0, .95]])
	k.box("corr_rust", Transform3D(Basis(Vector3.RIGHT, .08), Vector3(0, 2.62, 0)), Vector3(3.7, .05, 3.4)); build.finish(root, k, "wood"); build.watch(Vector2(24, 2), .3)
	k = MeshKit.new(); var a := gp(Vector2(38.5, 4.6)); var b := gp(Vector2(44.6, -4.4)); k.box("metal_red", Transform3D(Basis(), a + Vector3(0, .55, 0)), Vector3(.28, 1.1, .28), .02); k.collide = false; k.beam("metal_red", a + Vector3(0, .95, 0), a.lerp(b, .55) + Vector3(0, 4.2, 0), .09); k.beam("concrete", a + Vector3(0, .95, 0), a - (b - a).normalized() * .8 + Vector3(0, .55, 0), .22); add_child(k.instance(120)); add_child(k.body("metal")); wreck("apc", Vector2(58, -11), 1.15, -.05); smoke_columns.append(gp(Vector2(59, -11), 1.8))
	for q in [[34.4, 9.4], [35.6, 9.0]]: put("wooden_military_crate", Vector2(q[0], q[1]), .3, "wood")
	put("ammo_box", Vector2(34.4, 9.4), .5, "metal", {y = .47}); prop2("metal_jerrycan_green", Vector2(33.4, 12.2), .4, "metal", 12); prop2("barrel_03", Vector2(28.8, 12.4), 0, "metal", 22); prop2("barrel_03", Vector2(28.4, 11.7), 0, "metal", 22); put("portable_generator", Vector2(29, 13.4), 1, "metal")

const LZ := Vector2(-94, -176)
func _landing() -> void:
	build.house({pos = _lot(8)[0], rot = LOTS[8][2], w = 9.6, d = 7.6, floors = 1, ext = "brick_dark", int = "int_paint", roof = "roof_grey", seed = 140, door = .5, hole = Vector2(2.4, -1.5), broken = .8}); furnish(houses[-1], 14)
	for q in [[-80, -168, -77.6, -171.4, 6], [-79, -183, -82, -186, 6], [-92, -158, -96.4, -157.4, 6], [-110, -166, -111.4, -170, 6], [-109, -186, -105.6, -188.6, 6], [-88, -193, -92, -194.4, 6], [-72, -178, -71, -182, 5], [-101, -150, -104.6, -150.6, 5], [-119, -178, -119.4, -182, 5]]: sandbags(Vector2(q[0], q[1]), Vector2(q[2], q[3]), q[4], int(-q[0]))
	for q in [[-78.4, -166, .6], [-97.8, -156.2, .1], [-111.6, -172, 1.3], [-86, -194, .3], [-113, -160, .6]]: put("concrete_road_barrier_02", Vector2(q[0], q[1]), q[2], "concrete")
	for q in [[-82.4, -181.6], [-83.6, -182.6], [-93.6, -160], [-107.6, -168.8], [-106, -184.4], [-89.4, -190.6]]: put("wooden_military_crate", Vector2(q[0], q[1]), q[0], "wood")
	put("vintage_radio_transceiver", Vector2(-83.4, -182.5), 1, "metal", {y = .47}); put("medical_box", Vector2(-93.6, -160), .4, "metal", {y = .47}); wreck("truck", Vector2(-114, -150), .35, .04); put("boulder_01", Vector2(-68, -166), 1, "concrete", {s = 1.7, y = -.3}); put("rock_moss_set_02", Vector2(-128, -190), 1, "concrete", {only = "rock13", s = 1.4, y = -.2}); put("dead_tree_trunk", Vector2(-99, -196), .3, "wood", {s = 1.7})
	for q in [[-85, -160, 0], [-103, -160, 1], [-103, -192, 2], [-85, -190, 3]]: prop2("metal_jerrycan_green", Vector2(q[0], q[1]), q[2], "metal", 10)

func _roadside() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5
	for q in [[-134, 150], [-120, 142], [-148, 178], [-126, 118], [-60, -30], [-88, -70], [-20, -10], [10, 40], [60, 20], [70, -20], [40, -60], [0, -120], [-40, -130], [60, -140], [-140, -110], [-150, -60], [-140, 90], [-90, 120], [-30, 90], [150, -10], [200, -90], [100, 20], [-10, -60], [20, -90], [-60, -110], [-150, 30]]:
		var p := Vector2(q[0], q[1]) + Vector2(r.randf_range(-6, 6), r.randf_range(-6, 6)); var i := r.randi() % 6 + 1; var n := "rock_moss_set_01" if r.randf() < .6 else "rock_moss_set_02"; put(n, p, r.randf() * 6, "concrete", {only = "rock0%d" % i if n.ends_with("1") else ["rock07", "rock10", "rock11", "rock13", "rock12", "rock09"][i - 1], s = r.randf_range(.9, 1.5), y = -.3, vis = 130.0})
		if r.randf() < .6: put("dead_tree_trunk", p + Vector2(r.randf_range(-7, 7), r.randf_range(-7, 7)), r.randf() * 6, "wood", {s = r.randf_range(1.3, 2.2), y = -.05, vis = 80.0})
		if r.randf() < .5: put("tree_stump_01", p + Vector2(r.randf_range(-9, 9), r.randf_range(-9, 9)), r.randf() * 6, "wood", {y = -.22, vis = 70.0})
	wreck("truck", Vector2(-131.5, 136), .5, .05); put("concrete_road_barrier_02", Vector2(-140, 166), .4, "concrete"); wreck("truck", Vector2(74, -13), 1.5, -.04)
	sandbags(Vector2(-17, 21), Vector2(-13.8, 20), 5, 41); sandbags(Vector2(-80, -22), Vector2(-77, -21), 5, 42); sandbags(Vector2(-101, -92), Vector2(-98, -91.4), 5, 43)

# ------------------------------------------------------------------ sky and weather
const WEATHER := {
	"overcast": {inside = Color(.80, .83, .87), ie = 2.7, sky = "overcast_soil_puresky", e = .78, amb = .74, sun = 2.0, col = Color(.96, .97, 1.0), rot = Vector3(-46, 38, 0), fog = .72, fb = 24.0, fe = 460.0, fogc = Color(.47, .52, .56), vol = .0035, wet = .42, rain = 0.0, wind = .55, exp = .98, lut = {con = 1.36, sat = 1.06, sh = Color(-.012, .002, .016), hi = Color(.018, .008, -.014), black = -.012, green = .82}},
	"storm": {inside = Color(.40, .46, .56), ie = 1.15, sky = "kloppenheim_07_puresky", e = .55, amb = 1.0, sun = .55, col = Color(.60, .72, .92), rot = Vector3(-38, 120, 0), fog = .92, fb = 8.0, fe = 230.0, fogc = Color(.085, .108, .138), vol = .009, wet = 1.0, rain = 1.0, wind = 1.5, exp = 1.55, lut = {con = 1.12, sat = .90, sh = Color(-.012, .002, .022), hi = Color(.030, .012, -.022), black = -.006, green = .7}},
	"dawn": {inside = Color(.80, .78, .80), ie = 2.4, sky = "kloofendal_misty_morning_puresky", e = 1.0, amb = .95, sun = 3.4, col = Color(1.0, .78, .55), rot = Vector3(-17, -58, 0), fog = .70, fb = 22.0, fe = 430.0, fogc = Color(.56, .52, .50), vol = .0045, wet = .75, rain = 0.0, wind = .5, exp = .98, lut = {con = 1.24, sat = 1.06, sh = Color(-.016, .002, .024), hi = Color(.030, .010, -.024), black = -.010, green = .85}},
}
## Film grade as a 3D LUT: contrast curve, split toning, greens pulled toward olive.
static func make_lut(g: Dictionary) -> ImageTexture3D:
	var n := 33; var sl: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for y in n:
			for x in n:
				var c := Vector3(x, y, b) / (n - 1.0); var l := c.dot(Vector3(.2126, .7152, .0722)); var gr := clampf((c.y - maxf(c.x, c.z)) * 4.0, 0, 1)
				c = Vector3(l, l, l).lerp(c, g.sat * lerpf(1.0, g.green, gr)); c.x += gr * .025 * l
				for i in 3: var v := c[i]; var s := v - .42; v = .42 + s * lerpf(g.con, 1.0, .75 * smoothstep(.26, .02, v)) - s * absf(s) * s * (g.con - 1.0) * 1.5; c[i] = v + g.black * (1.0 - v)
				var t := smoothstep(.05, .75, l); c += Vector3(g.sh.r, g.sh.g, g.sh.b) * (1.0 - t) * minf(1.0, l * 9.0) + Vector3(g.hi.r, g.hi.g, g.hi.b) * t
				im.set_pixel(x, y, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		sl.append(im)
	var t3 := ImageTexture3D.new(); t3.create(Image.FORMAT_RGB8, n, n, n, false, sl); return t3
func _sky() -> void:
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; add_child(we); sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 95; sun.directional_shadow_split_1 = .08; sun.directional_shadow_split_2 = .22; sun.directional_shadow_split_3 = .5; sun.directional_shadow_blend_splits = false; sun.shadow_bias = .04; sun.shadow_normal_bias = 1.2; sun.light_angular_distance = .0; sun.shadow_blur = 1.6; add_child(sun)
	env.background_mode = Environment.BG_SKY; var sk := Sky.new(); sk.sky_material = PanoramaSkyMaterial.new(); sk.radiance_size = Sky.RADIANCE_SIZE_128; sk.process_mode = Sky.PROCESS_MODE_QUALITY; env.sky = sk; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_depth_curve = .85; env.fog_sky_affect = .55; env.fog_aerial_perspective = .25; env.volumetric_fog_enabled = true; env.volumetric_fog_length = 70; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_ambient_inject = .15; env.volumetric_fog_gi_inject = .0; env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 2.8; env.ssao_power = 1.6; env.ssao_light_affect = .22; env.glow_enabled = true; env.glow_intensity = .28; env.glow_bloom = .02; env.glow_hdr_threshold = 1.35; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN; env.adjustment_enabled = true
	_rain(); set_weather("overcast")

func set_weather(n: String) -> void:
	var w: Dictionary = WEATHER[n]; weather = w; (env.sky.sky_material as PanoramaSkyMaterial).panorama = load("res://assets/sky/%s.hdr" % w.sky); env.background_energy_multiplier = w.e; env.ambient_light_energy = w.amb; sun.light_energy = w.sun; sun.light_color = w.col; sun.rotation_degrees = w.rot; sun.light_volumetric_fog_energy = 1.4 if n == "dawn" else .7
	env.fog_density = w.fog; env.fog_depth_begin = w.fb; env.fog_depth_end = w.fe; env.fog_light_color = w.fogc; env.fog_sun_scatter = .16 if n == "dawn" else .03; env.fog_height = -4; env.fog_height_density = .0; env.volumetric_fog_density = w.vol; env.volumetric_fog_albedo = w.fogc.lightened(.35); env.ambient_light_sky_contribution = 1.0; env.tonemap_exposure = w.exp; env.adjustment_color_correction = make_lut(w.lut)
	RenderingServer.global_shader_parameter_set("wetness", w.wet); RenderingServer.global_shader_parameter_set("rain", w.rain); RenderingServer.global_shader_parameter_set("wind", w.wind); rain_fx.emitting = w.rain > .05; rain_fx.visible = w.rain > .05; storm = n == "storm"
	for p in probes: p.ambient_color = w.inside; p.ambient_color_energy = w.ie * .62
	for l in panes: l.light_color = w.inside; l.light_energy = w.ie * .55
	refresh_probes(); Sfx.ambience(n)
var storm := false

func _rain() -> void:
	rain_fx = GPUParticles3D.new(); rain_fx.amount = 2600; rain_fx.lifetime = .62; rain_fx.visibility_aabb = AABB(Vector3(-20, -14, -20), Vector3(40, 28, 40)); rain_fx.local_coords = false; var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(15, .5, 15); pm.direction = Vector3(.10, -1, .06); pm.spread = 1.5; pm.initial_velocity_min = 19; pm.initial_velocity_max = 24; pm.gravity = Vector3(1, -6, .6); pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT; rain_fx.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(.010, .62); var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(.70, .78, .88, .16); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if false else BaseMaterial3D.SHADING_MODE_PER_VERTEX; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; m.roughness = .3; q.material = m; rain_fx.draw_pass_1 = q; rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rain_fx)
	var hc := GPUParticlesCollisionHeightField3D.new(); hc.size = Vector3(44, 30, 44); hc.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512; hc.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED; hc.follow_camera_enabled = false; rain_fx.set_meta("hc", hc); add_child(hc)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	if rain_fx.emitting:
		rain_fx.global_position = cam.global_position + Vector3(0, 9, 0) - Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z) * 5.0; var hc: Node3D = rain_fx.get_meta("hc"); var tgt := cam.global_position.snapped(Vector3(6, 6, 6)); if hc.global_position != tgt: hc.global_position = tgt
	if storm:
		bolt_at -= dt
		if bolt_at < 0: bolt_at = randf_range(9, 24); flash = 1.0; var d := randf_range(.6, 3.4); get_tree().create_timer(d).timeout.connect(func(): Sfx.ui("thunder", -3 - d * 3, randf_range(.85, 1.1)))
		flash = maxf(0, flash - dt * 2.6); var f := flash * (.35 + .65 * absf(sin(Time.get_ticks_msec() * .031))); sun.light_energy = weather.sun + f * 4.5; env.background_energy_multiplier = weather.e + f * .9
	if powered:
		var t := Time.get_ticks_msec() * .001
		for i in lights.size(): var q: Dictionary = lights[i]; if i % 5 == 1 and q.l.visible: q.l.light_energy = q.e * (.75 + .25 * signf(sin(t * 9.0 + q.ph) + sin(t * 23.0 + q.ph * 2) + 1.1))

# ------------------------------------------------------------------ navigation and cover
const NAV := "res://assets/gen/nav.res"
const COV := "res://assets/gen/cover.bin"
func _nav() -> void:
	if OS.get_cmdline_user_args().has("bakenav"): return
	if ResourceLoader.exists(NAV):
		var packed: Resource = load(NAV)
		for m in packed.get_meta("tiles"): var nr := NavigationRegion3D.new(); nr.navigation_mesh = m; nr.use_edge_connections = false if m.get_polygon_count() == 0 else true; add_child(nr); tile_count += 1
		NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, .6)
	if FileAccess.file_exists(COV):
		var f := FileAccess.get_file_as_bytes(COV).to_float32_array()
		for i in range(0, f.size(), 4):
			var p := Vector3(f[i], f[i + 1], f[i + 2]); var k := Vector2i(floori(p.x / 12), floori(p.z / 12)); if not cover_cells.has(k): cover_cells[k] = PackedInt32Array()
			cover_cells[k].append(covers.size()); covers.append(p); cover_mask.append(int(f[i + 3]))

## Offline: bakes tiled navigation and a cover map (8 directions, crouch and standing height).
func bake_nav() -> Array:
	var src := NavigationMeshSourceGeometryData3D.new(); var fc := PackedVector3Array(); var st := 2
	for j in range(68, 572, st):
		for i in range(68, 572, st): var a := Vector3(i - HALF, heights[j * N + i], j - HALF); var b := Vector3(i + st - HALF, heights[j * N + i + st], j - HALF); var c := Vector3(i - HALF, heights[(j + st) * N + i], j + st - HALF); var d := Vector3(i + st - HALF, heights[(j + st) * N + i + st], j + st - HALF); fc.append_array([a, b, c, b, d, c])
	src.add_faces(fc, Transform3D())
	for g in nav_geo: if g[0].size(): src.add_faces(g[0], g[1])
	for t in trees:
		var p := PackedVector3Array()
		for i in 6: p.append(Vector3(t.x + cos(i * TAU / 6) * t.z, 0, t.y + sin(i * TAU / 6) * t.z))
		src.add_projected_obstruction(p, h(t.x, t.y) - 1, 5, false)
	var tiles := []; var S := 84.0
	for z in 6:
		for x in 6:
			var m := NavigationMesh.new(); m.cell_size = .12; m.cell_height = .1; m.agent_radius = .24; m.agent_height = 1.8; m.agent_max_climb = .4; m.agent_max_slope = 48; m.border_size = 1.5; m.region_min_size = 12; m.edge_max_error = 1.2; m.filter_ledge_spans = false; m.filter_walkable_low_height_spans = true
			m.filter_baking_aabb = AABB(Vector3(-252 + x * S - 1.5, -60, -252 + z * S - 1.5), Vector3(S + 3, 150, S + 3)); NavigationServer3D.bake_from_source_geometry_data_async(m, src); tiles.append(m)
	for m in tiles:
		while NavigationServer3D.is_baking_navigation_mesh(m): await get_tree().process_frame
	var r := Resource.new(); r.set_meta("tiles", tiles); print("nav tiles ", tiles.size(), " polys ", tiles.map(func(m): return m.get_polygon_count()).reduce(func(a, b): return a + b)); ResourceSaver.save(r, NAV, ResourceSaver.FLAG_COMPRESS)
	return tiles
func bake_cover(tiles: Array) -> void:
	var sp := get_world_3d().direct_space_state; var out := PackedFloat32Array(); var seen := {}; var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1 | 4
	var dirs := PackedVector3Array()
	for d in 8: dirs.append(Vector3(cos(d * TAU / 8), 0, sin(d * TAU / 8)))
	for m: NavigationMesh in tiles:
		var vs := m.get_vertices()
		for pi in m.get_polygon_count():
			var poly := m.get_polygon(pi)
			for t in range(1, poly.size() - 1):
				var a := vs[poly[0]]; var b := vs[poly[t]]; var c := vs[poly[t + 1]]; var a2 := Vector2(a.x, a.z); var b2 := Vector2(b.x, b.z); var c2 := Vector2(c.x, c.z); var den := (b2 - a2).cross(c2 - a2)
				if absf(den) < .001: continue
				for z in range(ceili(minf(a.z, minf(b.z, c.z))), floori(maxf(a.z, maxf(b.z, c.z))) + 1):
					for xi in range(ceili(minf(a.x, minf(b.x, c.x))) - 1, floori(maxf(a.x, maxf(b.x, c.x))) + 1):
						var x := xi + (.5 if z % 2 else 0.0); var u := Vector2(x, z) - a2; var v := (u.cross(c2 - a2)) / den; var w := ((b2 - a2).cross(u)) / den
						if v < 0 or w < 0 or v + w > 1: continue
						var p := a + (b - a) * v + (c - a) * w; var key := Vector3i(xi, z, roundi(p.y))
						if seen.has(key): continue
						seen[key] = 1; var low := 0; var high := 0
						for d in 8:
							q.from = p + Vector3(0, .75, 0); q.to = q.from + dirs[d] * 1.25
							if sp.intersect_ray(q):
								low |= 1 << d; q.from.y += .8; q.to.y += .8
								if sp.intersect_ray(q): high |= 1 << d
						if low == 0 or low == 255: continue
						out.append_array([p.x, p.y, p.z, float(low | high << 8)])
	var f := FileAccess.open(COV, FileAccess.WRITE); f.store_buffer(out.to_byte_array()); f.close(); print("cover points ", out.size() / 4, " of ", seen.size())
