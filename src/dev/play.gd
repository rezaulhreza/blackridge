extends Node3D
# Dev: a scripted player walks through moves and takes pictures. Lines: time action=value ... | shot name
func _ready() -> void: _go()
func _go() -> void:
	Game.shot_mode = true; var a := OS.get_cmdline_user_args(); var w := World.new(); add_child(w); Game.world = w; FX.reset(self); await w.build_all(func(_p, _m): await get_tree().process_frame); w.set_weather(a[0]); Game.apply()
	var p := Player.new(); add_child(p); Game.player = p; var v := a[1].split_floats(","); p.global_position = w.gp(Vector2(v[0], v[1]), .1 + (v[3] if v.size() > 3 else 0.0)); p.yaw = deg_to_rad(v[2]); p.fake = {}; await get_tree().create_timer(.5).timeout
	for i in range(2, a.size()):
		for q in a[i].split(","):
			var k := q.get_slice("=", 0); var x := q.get_slice("=", 1)
			match k:
				"wait": await get_tree().create_timer(float(x)).timeout
				"shot": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("res://shots/p_%s.png" % x)
				"yaw": p.yaw = deg_to_rad(float(x))
				"pitch": p.pitch = deg_to_rad(float(x))
				"tp": var c := x.split_floats("/"); p.global_position = w.gp(Vector2(c[0], c[1]), .1 + (c[2] if c.size() > 2 else 0.0)); p.velocity = Vector3.ZERO
				"log": print("QA ", x, " pos ", p.global_position.snapped(Vector3.ONE * .01), " vel ", snappedf(p.velocity.length(), .01), " st ", p.stance, " stam ", snappedf(p.stamina, .01), " ammo ", p.ammo[p.gun], " act ", p.view.act, " hp ", int(p.hp), " fps ", Engine.get_frames_per_second())
				"ammo": p.ammo[p.gun][0] = int(x)
				"hurt": p.hit(p.center(), Vector3.FORWARD, float(x), self)
				_: p.fake[k] = float(x)
	get_tree().quit()
