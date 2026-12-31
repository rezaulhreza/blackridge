class_name Props
extends RefCounted
## Loads library models (optimised copy first) and wraps them as static, movable or breakable objects.

static var scenes := {}

## Library scans arrive too clean and bright for this valley, so each gets a darker, duller tint.
const TINT := {"boulder": Color(.46, .47, .47), "rock_moss": Color(.62, .64, .62), "concrete_road_barrier": Color(.50, .49, .46), "apc": Color(.55, .55, .52), "wooden_crate_02": Color(.52, .55, .55), "barrel_03": Color(.42, .44, .44), "Barrel_01": Color(.6, .6, .58), "plastic_crate": Color(.5, .5, .5), "painted_wooden": Color(.60, .57, .50), "tool_cart": Color(.55, .55, .5), "heli": Color(.8, .8, .8)}

static func scene(n: String) -> PackedScene:
	if scenes.has(n): return scenes[n]
	var p := "res://assets/built/%s.glb" % n
	if not ResourceLoader.exists(p): p = "res://assets/models/%s/%s.gltf" % [n, n]
	if not ResourceLoader.exists(p): push_warning("missing model " + n); scenes[n] = null; return null
	scenes[n] = load(p); return scenes[n]

static func fix_materials(n: Node) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(i)
			if mt is BaseMaterial3D and not mt.has_meta("fx"):
				mt.set_meta("fx", 1)
				for t in TINT: if String(mt.resource_name).contains(t): mt.albedo_color = TINT[t]
				if Mats.DEF.has(mt.resource_name) or mt.resource_name in ["lens", "heli_glass"]: m.mesh.surface_set_material(i, Mats.get_mat("lens"))
				elif mt.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and not mt.resource_name.contains("glass"): mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; mt.alpha_scissor_threshold = .4

static func visual(n: String, only := "") -> Node3D:
	var s := scene(n); if s == null: return Node3D.new()
	var v: Node3D = s.instantiate(); fix_materials(v)
	if only != "":
		for m in v.find_children("*", "MeshInstance3D", true, false):
			if not String(m.name).contains(only): m.free()
	return v

static func bounds(v: Node3D) -> AABB:
	var bb := AABB(); var first := true
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D(); var q: Node = m
		while q != v: x = (q as Node3D).transform * x; q = q.get_parent()
		var b: AABB = x * m.get_aabb(); bb = b if first else bb.merge(b); first = false
	return bb

static func box_shape(bb: AABB, shrink := .97) -> CollisionShape3D:
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = (bb.size * shrink).max(Vector3.ONE * .03); c.shape = b; c.position = bb.get_center(); return c

static func make_static(n: String, kind: String, vis := 0.0, only := "") -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.collision_mask = 0; b.set_meta("mat", kind); var v := visual(n, only); b.add_child(v); var bb := bounds(v); b.add_child(box_shape(bb)); b.set_meta("bb", bb)
	if vis > 0:
		for m in v.find_children("*", "MeshInstance3D", true, false): m.visibility_range_end = vis
	return b
