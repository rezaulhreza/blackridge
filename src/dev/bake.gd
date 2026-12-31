extends SceneTree
# Dev: bakes bough cards and tree impostors to assets/gen.  godot --path . -s src/dev/bake.gd -- boughs|imp
func _initialize(): _go.call_deferred()
func shot(vp: SubViewport) -> Image:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); return im
func dilate(im: Image) -> Image: return im # RGB fill runs in tools/dilate.py
func _go():
	var mode := OS.get_cmdline_user_args()[0]; var vp := SubViewport.new(); vp.own_world_3d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; root.add_child(vp)
	var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.06, .08, .03, 0); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = .72; vp.add_child(e)
	var l := DirectionalLight3D.new(); l.rotation_degrees = Vector3(-60, 30, 0); l.light_energy = .75; l.shadow_enabled = true; l.directional_shadow_max_distance = 60; vp.add_child(l)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.far = 200; vp.add_child(c)
	if mode == "boughs":
		vp.size = Vector2i(512, 512); var at := Image.create(1024, 1024, false, Image.FORMAT_RGBA8); var i := 0
		for q in [["pine_sapling_small", "_a"], ["pine_sapling_small", "_c"], ["fir_sapling", "_a"], ["fir_sapling", "_b"]]:
			var n: Node3D = load("res://assets/models/%s/%s.gltf" % [q[0], q[0]]).instantiate(); vp.add_child(n)
			for m in n.find_children("*", "MeshInstance3D", true, false):
				if not m.name.ends_with(q[1]): m.visible = false; continue
				var b: AABB = m.global_transform * m.get_aabb(); m.lod_bias = 100; c.size = maxf(b.size.y, b.size.x) * 1.01; c.position = Vector3(b.get_center().x, b.position.y + c.size * .5, 10)
				# spread the foliage so a card reads as a flat bough
				m.scale.x *= minf(1.55, b.size.y / b.size.x); c.position.x = (m.global_transform * m.get_aabb()).get_center().x
			at.blit_rect(await shot(vp), Rect2i(0, 0, 512, 512), Vector2i(i % 2, i / 2) * 512); i += 1; n.free()
		dilate(at).save_png("res://assets/gen/boughs.png")
	else:
		vp.size = Vector2i(512, 1024); RenderingServer.global_shader_parameter_set("wind", 0.0); RenderingServer.global_shader_parameter_set("wetness", 0.0)
		for t in 2:
			var m := MeshInstance3D.new(); m.mesh = Veg.tree(t, 0); vp.add_child(m); var h := 20.0 if t == 0 else 17.5; c.size = h; c.keep_aspect = Camera3D.KEEP_HEIGHT; c.position = Vector3(0, h * .5, 60)
			dilate(await shot(vp)).save_png("res://assets/gen/imp%d.png" % t); m.free()
	quit()
