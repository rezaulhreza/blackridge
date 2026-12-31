extends Node
## Dev: plays a mission by itself through the same inputs a person uses. args: mission=N,cp [god] [speed=x] [every=s] [limit=s] [idle]
var args := []
var o := {}
var path := PackedVector3Array()
var pi := 0
var re := 0.0
var clock := 0.0
var shot_t := 1.0
var n := 0
var last := ""
var fr := 0
var worst := 0.0
var acc := 0.0
var react := 0.0
var gpu := 0.0
var cpu := 0.0
var gn := 0
var stuck := 0.0
var lp := Vector3.ZERO
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; for a in args: o[a.get_slice("=", 0)] = a.get_slice("=", 1) if a.contains("=") else "1"
	Game.shot_mode = true; Engine.time_scale = float(o.get("speed", "1")); Engine.max_physics_steps_per_frame = 16
func say(s: String) -> void: print("QA %5.1f %s" % [Game.mission.clock if Game.mission else clock, s])
func snap(nm: String) -> void: await Game.photo("res://shots/p_%s.png" % nm)
func _process(dt: float) -> void:
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp); cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + Performance.get_monitor(Performance.TIME_PROCESS) * 0.0 + RenderingServer.get_frame_setup_time_cpu(); gn += 1
	clock += dt / Engine.time_scale; acc += dt / Engine.time_scale; fr += 1; worst = maxf(worst, dt / Engine.time_scale); var m := Game.mission; var p := Game.player; var main: Node = get_parent()
	if acc > 5 and o.has("who") and m and p:
		say("  target %s path %d/%d to marker %.1f" % [p.target, pi, path.size(), p.global_position.distance_to(m.marker) if m.marker != Vector3.INF else 0.0])
		for s in m.foes: if is_instance_valid(s) and not s.dead: say("  foe %s st %d at %s d %.0f goal %s path %d cover %s hp %d press %s" % [s.kind, s.state, s.global_position.snapped(Vector3.ONE), s.global_position.distance_to(p.global_position), s.goal.snapped(Vector3.ONE) if "goal" in s else "-", s.path.size(), s.cover != Vector3.INF, s.hp, s.get("press")])
	if acc > 5: say("ms/frame %.1f worst %.0f  gpu %.1f cpu %.1f vram %d  hp %d  foes %d  pos %s  kills %d draws %d" % [acc / fr * 1000, worst * 1000, gpu / maxi(gn, 1), cpu / maxi(gn, 1), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, p.hp if p else 0.0, m.left() if m else 0, p.global_position.snapped(Vector3.ONE) if p else Vector3.ZERO, m.kills if m else 0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]); acc = 0.0; gpu = 0.0; cpu = 0.0; gn = 0; fr = 0; worst = 0
	if clock > float(o.get("limit", "50")): say("limit"); get_tree().quit(); set_process(false); return
	shot_t -= dt / Engine.time_scale
	if shot_t <= 0: shot_t = float(o.get("every", "6")); n += 1; snap("%02d" % n)
	if main.state == "end": say("END " + str(main.menu.result.title) + " | " + str(main.menu.result.text) + " " + str(main.menu.result.stats)); shot_t = 99; set_process(false); await get_tree().create_timer(.6).timeout; await snap("%02d" % (n + 1)); get_tree().quit(); return
	if m == null or p == null or main.state != "play": return
	if m.objective != last: last = m.objective; say("OBJ " + last)
	if p.fake == null: p.fake = {}
	if o.has("god"): p.hp = 100; p.bleed = 0; for s in m.team: if s.state != Soldier.DOWN: s.hp = 100
	if o.has("spy"): spy(dt, p, m)
	if o.has("idle"): return
	drive(dt, p, m)
var sc: Camera3D
var who: Node3D
var spt := 0.0
func spy(dt: float, p: Player, m: Mission) -> void: # a spectator camera that visits soldiers in turn, friend and foe
	if sc == null: sc = Camera3D.new(); sc.fov = 50; sc.near = .05; add_child(sc)
	spt -= dt / Engine.time_scale
	if spt <= 0 or not is_instance_valid(who):
		spt = float(o.get("every", "3")); var all := []; for s in m.team + m.foes: if is_instance_valid(s) and s.global_position.distance_to(p.global_position) < 90: all.append(s)
		if all.is_empty(): return
		who = all[n % all.size()]
	var c: Vector3 = who.doll.centre() if who.doll else who.global_position + Vector3(0, 1.0, 0); var a := clock * .5 + n * 1.3; var at := c + Vector3(sin(a), .22, cos(a)) * 2.7
	var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, at, 1)); if h: at = c + (h.position - c) * .85
	sc.global_position = at; sc.look_at(c); sc.make_current(); get_parent().hud.visible = false
func drive(dt: float, p: Player, m: Mission) -> void:
	var f := {}; var e: Soldier = null; var bd := 75.0; var sp := p.get_world_3d().direct_space_state; var eye := p.cam.global_position
	for s in m.foes: if is_instance_valid(s) and not s.dead: var d := s.global_position.distance_to(eye); if d < bd and sp.intersect_ray(PhysicsRayQueryParameters3D.create(eye, s.center(), 1)).is_empty(): bd = d; e = s
	if m.pl.hp < 45 and p.bandages > 0 and e == null: f.equipment = 1.0
	if e: # track with a reaction delay, fire in bursts
		react += dt; var to := e.center() - eye; var ty := atan2(-to.x, -to.z); var tp := asin(to.normalized().y); p.yaw = lerp_angle(p.yaw, ty, 1 - exp(-dt * 7)); p.pitch = lerpf(p.pitch, tp, 1 - exp(-dt * 7)); f.aim = 1.0
		if react > .5 and absf(angle_difference(p.yaw, ty)) < .02 and fmod(clock, .9) < .5: f.fire = 1.0
	else:
		react = 0; var goal := m.marker if m.marker != Vector3.INF else Vector3.INF
		if m.left() > 0 and (goal == Vector3.INF or p.global_position.distance_to(goal) < 3.0) and p.target == null: # nothing in sight at the goal: go and look for them
			var nd := 1e9
			for s in m.foes: if is_instance_valid(s) and not s.dead and s.global_position.distance_to(p.global_position) < nd: nd = s.global_position.distance_to(p.global_position); goal = s.global_position
		for s in m.team: if s.can_use(): goal = s.global_position
		if goal != Vector3.INF:
			re -= dt; if re <= 0: re = 1.2; path = NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, goal, true); pi = 1
			var reach := 1.3
			if pi < path.size() and (Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > reach or absf(p.global_position.y - goal.y) > 2.0):
				var q := path[pi]; if Vector2(q.x - p.global_position.x, q.z - p.global_position.z).length() < .45: pi = mini(pi + 1, path.size() - 1); q = path[pi]
				var d := q - p.global_position; p.yaw = lerp_angle(p.yaw, atan2(-d.x, -d.z), 1 - exp(-dt * 8)); p.pitch = lerpf(p.pitch, 0, dt * 4); if absf(angle_difference(p.yaw, atan2(-d.x, -d.z))) < .5: f.fwd = 1.0; if Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > 14: f.sprint = 1.0
				stuck = stuck + dt if p.global_position.distance_to(lp) < dt * .3 else 0.0; lp = p.global_position; if stuck > .8: stuck = 0; f.jump = 1.0; if stuck == 0 and p.vaulting == false: var hit := p.get_last_slide_collision(); say("bot blocked at %s heading %s by %s" % [p.global_position.snapped(Vector3.ONE * .1), q.snapped(Vector3.ONE * .1), (hit.get_collider() as Node).get_path() if hit else "-"])
			var to := goal - eye; if to.length() < 2.4 or (path.size() and pi >= path.size() - 1 and path[-1].distance_to(p.global_position) < .6): p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z), dt * 8); p.pitch = lerpf(p.pitch, asin(to.normalized().y), dt * 8)
		if p.target:
			if p.target is Door: f.use = 1.0 if not p.target.open and fmod(clock, .5) < .25 else 0.0
			elif p.target is UsePoint or p.target is Soldier: f.use = 1.0
		if p.ammo[p.gun][0] < 12 and p.view.act == "": f.reload = 1.0 if fmod(clock, .4) < .15 else 0.0
	p.fake = f
