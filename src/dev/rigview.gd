extends Node3D
# Dev: photographs the soldier rig in poses. args: name:pose,camera_yaw,camera_height,dist,look_height
const POSES := {"none": [0, 0, 1, 0, 0], "idle": [0, 0, 1, 0, 0], "low": [0, 0, 0, 0, 0], "walk": [1.5, 0, 0, 0, 0], "run": [4.6, 0, 1, 0, 0], "sprint": [5.6, 0, 1, 1, 0], "strafe": [2.2, 90, 1, 0, 0], "back": [1.6, 180, 1, 0, 0], "crouch": [0, 0, 1, 0, 1], "cwalk": [1.4, 0, 1, 0, 1], "prone": [0, 0, 1, 0, 2], "up": [0, 0, 1, 0, 0], "down": [0, 0, 1, 0, 0]}
func _ready() -> void: _go()
func _go() -> void:
	Game.shot_mode = true; var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(.30, .32, .34); e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(.6, .65, .7); e.environment.ambient_light_energy = .7; e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment.ssao_enabled = true; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-48, 40, 0); s.shadow_enabled = true; s.light_energy = 1.8; add_child(s); var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); f.mesh = pm; add_child(f); var sb := StaticBody3D.new(); var sc := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(30, 1, 30); sc.shape = bx; sc.position.y = -.5; sb.add_child(sc); add_child(sb)
	var cam := Camera3D.new(); cam.fov = 38; cam.near = .02; add_child(cam); var im := []; var a := OS.get_cmdline_user_args()
	for q in a:
		var n := q.get_slice(":", 0); var v := q.get_slice(":", 1).split(","); var p: Array = POSES[v[0]]; var r := Rig.new(); add_child(r); r.setup(v[5] if v.size() > 5 else "ally"); var k := v[6] if v.size() > 6 else "rifle"
		r.gun = Guns.make(k); r.add_child(r.gun); r.hold = Guns.hold(k); var cu := Guns.curls(k)
		for h in cu: r.fingers(h, cu[h][0], cu[h][1])
		r.vel = Basis(Vector3.UP, deg_to_rad(p[1])) * Vector3(0, 0, -p[0]); r.ready_ = p[2]; r.sprint = p[3]; r.stance = p[4]; r.aim = Vector3(0, {"up": .55, "down": -.55}.get(v[0], 0.0), -1).normalized()
		for i in 70 + randi() % 9: r.update(1 / 60.0)
		var yaw := deg_to_rad(float(v[1])); var at := Vector3(0, float(v[4]), 0); if v[0] == "prone": at.z = -.1
		if v.size() > 7: at = r.gun.global_transform * Vector3(float(v[7]), float(v[8]), float(v[9]))
		if v[0] == "none": for m in r.meshes: r.meshes[m].visible = false
		cam.position = at + Vector3(sin(yaw) * float(v[3]), float(v[2]), -cos(yaw) * float(v[3])); cam.look_at(at); cam.make_current()
		if v[0] in ["run", "idle", "sprint", "crouch"] and q.contains("@"): # name@part:pose -> shoot that part, photograph the fall
			var part := n.get_slice("@", 1); var d := Ragdoll.new(); add_child(d); r.gun.visible = false; var dir := Vector3(0, .05, 1).normalized() if part != "blast" else Vector3(.6, .9, .3).normalized()
			d.start(r, r.vel, "chest" if part == "blast" else part, dir * (420.0 if part == "blast" else 90.0), 1.25); var tt := 0.0; var k2 := 0
			for w in [.15, .4, .8, 2.2]:
				while tt < w: await get_tree().physics_frame; tt += 1.0 / Engine.physics_ticks_per_second
				var c2 := d.centre(); cam.position = c2 + Vector3(sin(yaw) * float(v[3]), 1.0, -cos(yaw) * float(v[3])); cam.look_at(c2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/r_%s_%d.png" % [n.replace("@", "_"), k2]); k2 += 1
			print("QA ", n, " settled ", d.settled, " still ", snappedf(d.still, .01)); d.queue_free(); r.queue_free(); await get_tree().process_frame; continue
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/r_%s.png" % n); r.queue_free(); await get_tree().process_frame
	print("QA stride ", Rig.clips.Walk.stride, " ", Rig.clips.Run.stride, " shift ", Rig.clips.Walk.shift, " ", Rig.clips.Run.shift); get_tree().quit()
