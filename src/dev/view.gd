extends Node3D
# Dev: loads the world once and photographs named viewpoints.
# godot --path . res://src/dev/view.tscn -- =storm name:x,y,z,tx,ty,tz ... =dawn name:... ; suffixes on a name switch features off: !ao !vf !fog !lut
func _ready() -> void: _go()
func _go() -> void:
	Game.shot_mode = true; var a := OS.get_cmdline_user_args(); var w := World.new(); add_child(w); Game.world = w; FX.reset(self); var t := Time.get_ticks_msec()
	await w.build_all(func(_p, m): print(m, " ", Time.get_ticks_msec() - t); await get_tree().process_frame)
	print("built ms ", Time.get_ticks_msec() - t); Game.apply()
	if a.has("bakenav"):
		var tl := await w.bake_nav(); print("QA nav ms ", Time.get_ticks_msec() - t); await get_tree().physics_frame; await get_tree().physics_frame
		w.bake_cover(tl); print("QA cover ms ", Time.get_ticks_msec() - t); get_tree().quit(); return
	for s in w.smoke_columns: FX.column(s)
	var c := Camera3D.new(); c.fov = 74; c.near = .05; c.far = 900; add_child(c); c.make_current(); c.position = Vector3(0, 30, 0)
	for q in a:
		if q.begins_with("="):
			w.set_weather(q.substr(1)); w.set_power(q == "=storm", false)
			for k in 12: await get_tree().process_frame
			continue
		var n := q.get_slice(":", 0); var v := q.get_slice(":", 1).split_floats(","); c.position = Vector3(v[0], w.h(v[0], v[2]) + v[1], v[2]); c.look_at(Vector3(v[3], w.h(v[3], v[5]) + v[4], v[5]))
		w.env.ssao_enabled = not n.contains("!ao"); w.env.volumetric_fog_enabled = not n.contains("!vf"); w.env.fog_enabled = not n.contains("!fog"); w.env.adjustment_enabled = not n.contains("!lut")
		for k in 24: await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for k in 12: await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t0) / 12000.0; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % n)
		print(n, " ms/frame ", snappedf(ms, .1), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
