extends SceneTree
# Dev: contact sheet + dimensions for every model.
func _initialize():
	_go.call_deferred()
func _go():
	var vp := SubViewport.new(); vp.size = Vector2i(220, 190); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.35,.38,.4)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = .6
	vp.add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-45, 40, 0); vp.add_child(l)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.far = 200; vp.add_child(c)
	var names := []
	for d in DirAccess.get_directories_at("res://assets/models"): names.append(d)
	names.append("SOLDIER")
	var sheet := Image.create(220 * 9, 190 * int(ceil(names.size() / 9.0)), false, Image.FORMAT_RGB8)
	for i in names.size():
		var p: String = "res://assets/chars/soldier.glb" if names[i] == "SOLDIER" else "res://assets/models/%s/%s.gltf" % [names[i], names[i]]
		var n: Node3D = load(p).instantiate(); vp.add_child(n)
		var bb := AABB(); var first := true; var info := ""
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var t := 0
			for s in m.mesh.get_surface_count(): t += m.mesh.surface_get_array_index_len(s) / 3
			var b: AABB = m.global_transform * m.get_aabb()
			info += " [%s t%d s%d %.2f,%.2f,%.2f]" % [m.name, t, m.mesh.get_surface_count(), b.size.x, b.size.y, b.size.z]
			bb = b if first else bb.merge(b); first = false
		print("%d %s size %.2f %.2f %.2f min %.2f %.2f %.2f%s" % [i, names[i], bb.size.x, bb.size.y, bb.size.z, bb.position.x, bb.position.y, bb.position.z, info.left(420)])
		var r := bb.size.length() * .5
		c.size = r * 2.0; c.position = bb.get_center() + Vector3(.6, .45, 1).normalized() * (r * 2 + 1); c.look_at(bb.get_center())
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, 220, 190), Vector2i(i % 9 * 220, i / 9 * 190))
		n.free()
	sheet.save_png("res://shots/sheet.png"); quit()
