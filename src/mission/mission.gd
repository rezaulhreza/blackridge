class_name Mission
extends Node
## Runs one operation: objectives, encounters, checkpoints, squad orders, success and failure.

signal finished(won: bool, reason: String)
signal toast(text: String)
signal objective_changed

const INFO := {
	1: ["FIRST CONTACT", "Recon team Sable went silent in the village. Find them.", "overcast"],
	2: ["BLACKOUT", "The compound is dark and the storm is in. Bring the radio back.", "storm"],
	3: ["LAST STAND", "Hold the north field until the helicopter lands.", "dawn"],
	4: ["SKIRMISH", "No objectives. Hold out against patrols for as long as you can.", "overcast"]}
static var saved := {} # checkpoint: {mission, cp, ammo, frags, bandages, gun}
var id := 1
var cp := 0
var world: World
var pl: Player
var objective := ""
var marker := Vector3.INF
var clock := 0.0
var over := false
var team: Array[Soldier] = []
var foes: Array[Soldier] = []
var bodies: Array[Soldier] = []
var kills := 0
var heads := 0
var task := {}
var wave := 0
var progress := -1.0
var heli: Heli
var away := 0.0
var hit_t := 0.0
var hit_kill := false
var ring := ""
var calm := 0.0
var hot := 0.0 # the squad holds its fire until the player or the enemy starts
var skirmish_best := 0

static func launch(n: int, from_cp := 0) -> Mission: var m := Mission.new(); m.id = n; m.cp = from_cp; return m
func begin() -> void:
	world = Game.world; pl = Game.player; Game.mission = self; clock = 0; Soldier.claimed.clear(); Soldier.nade_gate = 0; Soldier.bark_gate.clear(); world.set_power(false); world.set_weather(INFO[id][2] if id != 4 else ["overcast", "storm", "dawn"][randi() % 3]); Game.apply(); _ammo_crates()
	pl.died.connect(func(): _fail("You were killed in action.")); Sfx.stop_speech(); Sfx.set_mood("tense")
	if cp > 0 and saved.get("mission", 0) == id: pl.ammo = saved.ammo.duplicate(true); pl.frags = saved.frags; pl.bandages = saved.bandages; for k in pl.ammo: pl.ammo[k][1] = maxi(pl.ammo[k][1], 90 if k == "rifle" else 30)
	await get_tree().physics_frame
	match id:
		1: _m1()
		2: _m2()
		3: _m3()
		4: _skirmish()

# ------------------------------------------------------------------ script helpers
func until(c: Callable) -> void: while not c.call() or over: await get_tree().physics_frame
func wait(s: float) -> void: var e := clock + s; await until(func(): return clock >= e)
func near(p: Vector2, r: float) -> Callable: return func(): return Vector2(pl.global_position.x, pl.global_position.z).distance_to(p) < r
func obj(t: String, p := Vector3.INF) -> void: objective = t; marker = p; Sfx.ui("obj", -12); objective_changed.emit()
func mark(p: Vector2, o := 1.4) -> Vector3: return world.gp(p, o)
func checkpoint(n: int) -> void:
	cp = n; saved = {mission = id, cp = n, ammo = pl.ammo.duplicate(true), frags = pl.frags, bandages = pl.bandages}; toast.emit("Checkpoint")
	for s in team: if is_instance_valid(s) and s.alive(): s.hp = 100
func place(p: Vector2, yaw: float, o := .1) -> void: # player and squad
	pl.global_position = world.gp(p, o); pl.yaw = deg_to_rad(yaw); pl.pitch = 0; var f := Vector2(-sin(pl.yaw), -cos(pl.yaw)); var r := Vector2(cos(pl.yaw), -sin(pl.yaw))
	for i in 2: var q := p + f * 1.2 + r * (2.2 if i == 0 else -2.4); var s := Soldier.spawn(snap(world.gp(q)), 0, "rifle", pl.yaw, ["Voss", "Dekker"][i]); s.slot = i + 1; team.append(s); s.killed.connect(_lost)
func snap(p: Vector3) -> Vector3: var n := NavigationServer3D.map_get_closest_point(pl.get_world_3d().navigation_map, p); return n if n.distance_to(p) < 9 else p
func enemy(p: Vector2, o := {}) -> Soldier:
	var s := Soldier.spawn(snap(world.gp(p, o.get("y", 0.0))), 1, o.get("kind", "rifle"), deg_to_rad(o.get("yaw", randf() * 360.0))); s.killed.connect(_dead)
	for q in o.get("route", []): s.route.append(snap(world.gp(q)))
	if o.has("push"): s.push_to = snap(world.gp(o.push)); s.state = Soldier.PATROL
	if o.has("leash"): s.leash = world.gp(o.leash)
	foes.append(s); return s
func left() -> int:
	var n := 0
	for s in foes: if is_instance_valid(s) and not s.dead: n += 1
	return n
func assault(from: Array, n: int, to: Vector2, kinds := {}) -> void: # squads arrive in twos and threes from places the player is not looking at
	var c := pl.cam; var opts := from.duplicate(); opts.sort_custom(func(a, b): return (1 if c.is_position_in_frustum(world.gp(a, 1)) else 0) < (1 if c.is_position_in_frustum(world.gp(b, 1)) else 0)); var k := 0
	for i in n:
		while left() >= 13: await wait(1)
		var p: Vector2 = opts[(i / 3) % mini(opts.size(), 3)] + Vector2(randf_range(-3, 3), randf_range(-3, 3)); var kind: String = "rpg" if kinds.get("rpg", 0) > k else "rifle"; if kind == "rifle" and kinds.get("marksman", 0) > k - kinds.get("rpg", 0): kind = "marksman"
		k += 1; var s := enemy(p, {push = to, kind = kind}); s.morale += .15; await wait(.5 if i % 3 != 2 else 2.4)
func _process(_dt: float) -> void: pass
func _physics_process(dt: float) -> void:
	if over: return
	clock += dt; hit_t = maxf(0, hit_t - dt); _task(dt); var fight := false
	for s in foes: if is_instance_valid(s) and not s.dead and s.state == Soldier.FIGHT and s.see: fight = true; break
	hot = 40.0 if fight else maxf(0, hot - dt)
	calm = 0.0 if fight else calm + dt; Sfx.set_mood("action" if calm < 9 and clock > 3 else "tense")
	if fmod(clock, 2.0) < dt: _tidy()
func _tidy() -> void: # old bodies out of sight are removed first
	while bodies.size() > 14:
		var b: Soldier = bodies.pop_front()
		if is_instance_valid(b):
			if b.doll: b.doll.queue_free()
			b.queue_free()
	foes = foes.filter(func(s): return is_instance_valid(s) and not s.dead)
func _ammo_crates() -> void:
	for q in [[34.4, 9.4], [93.2, -80.6], [138, -75], [-82.4, -181.6], [-107.6, -168.8], [-93.6, -160]]: UsePoint.make(world.gp(Vector2(q[0], q[1]), .62), "Resupply", .9, func(): pl.ammo.rifle[1] = 180; pl.ammo.pistol[1] = 60; pl.frags = 4; pl.bandages = 3; Sfx.ui("mag_in", -4); toast.emit("Ammunition and dressings full"))

# ------------------------------------------------------------------ hold-to-use tasks and squad
func begin_task(n: Node3D, secs: float, cb: Callable) -> void: task = {n = n, t = 0.0, len = secs, cb = cb}; Sfx.ui("cloth", -8)
func _task(dt: float) -> void:
	if task.is_empty(): return
	var c: Vector3 = task.n.center() if is_instance_valid(task.n) else Vector3.INF
	if not (pl.down("use") or pl.down("reload")) or pl.dead or c.distance_to(pl.cam.global_position) > 3.0: task = {}; return
	task.t += dt; if task.t >= task.len: var cb: Callable = task.cb; task = {}; cb.call()
func task_k() -> float: return task.t / task.len if task.size() else -1.0
func revive(s: Soldier, _p: Player) -> void: begin_task(s, 2.6, func(): s.revive(); s.killed.is_connected(_lost); Sfx.ui("cloth", -4))
func squad_down(s: Soldier) -> void: toast.emit("%s is down" % s.call_sign)
func _lost(s: Soldier, _by: Node) -> void:
	team.erase(s); toast.emit("%s has been lost" % s.call_sign); if s.call_sign.begins_with("Sable"): _fail("A member of Sable was lost.")
	elif team.filter(func(q): return not q.call_sign.begins_with("Sable")).is_empty() and id != 4: _fail("Both squadmates were lost.")
func _dead(s: Soldier, by: Node) -> void: bodies.append(s); if by == pl: kills += 1
func player_hit(_s: Soldier, kill: bool, head: bool) -> void: hit_t = .22 if kill else .13; hit_kill = kill; Sfx.ui("ui_hit" if Sfx.lib.has("ui_hit") else "switch", -22 if not kill else -16, 2.2 if not kill else 1.6); if kill and head: heads += 1
func player_reloading() -> void: for s in team: if s.alive() and s.target: s._bark("supp", 1); return
func command(c: String, p: Vector3) -> void:
	var r := Vector3(cos(pl.yaw), 0, -sin(pl.yaw)); var i := 0; if c == "cmd_attack": hot = 40.0
	for s in team:
		if not s.alive() or s.call_sign.begins_with("Sable"): continue
		s.order = {"cmd_move": "move", "cmd_follow": "follow", "cmd_hold": "hold", "cmd_attack": "attack"}[c]; s.order_pos = snap(p + r * (1.6 if s.slot == 1 else -1.6)) if c in ["cmd_move", "cmd_attack"] else s.global_position; s.think = .05 + i * .25; s.cover = Vector3.INF
		if c == "cmd_attack":
			var best: Soldier = null; var bd := 24.0
			for e in foes: if is_instance_valid(e) and not e.dead and e.global_position.distance_to(p) < bd: bd = e.global_position.distance_to(p); best = e
			if best: s._spot(best, best.global_position, 1.0)
		if i == 0: s._bark({"cmd_move": "move", "cmd_follow": "follow", "cmd_hold": "hold", "cmd_attack": "supp"}[c], 2)
		i += 1
	ring = {"cmd_move": "Move there", "cmd_follow": "Regroup", "cmd_hold": "Hold here", "cmd_attack": "Suppress"}[c]; toast.emit("Squad: " + ring)
func bark(i: int, k: String) -> void: if i < team.size() and is_instance_valid(team[i]): team[i]._bark(k, 2)
func _fail(why: String) -> void:
	if over: return
	Sfx.stop_speech(); Sfx.speak("fail_sq"); await get_tree().create_timer(2.6).timeout
	if over: return
	over = true; finished.emit(false, why)
func _win() -> void: if not over and not pl.dead: over = true; pl.frozen = true; finished.emit(true, "")

# ------------------------------------------------------------------ 01 First contact
func _m1() -> void:
	var C := Vector2(-88, 33); var road := [Vector2(-128, 120), Vector2(-120, 112), Vector2(-131, 126)]
	if cp == 0:
		place(Vector2(-150, 205), -14); Sfx.speak("m1_intro"); obj("Follow the road to the village", mark(Vector2(-118, 122)))
		enemy(Vector2(-122, 117), {route = road}); enemy(Vector2(-129, 113), {yaw = 200.0}); enemy(Vector2(-110, 112), {route = [Vector2(-110, 112), Vector2(-102, 106)]})
		await wait(5); if hot <= 0: Sfx.speak("m1_road", "Voss")
		await until(near(Vector2(-120, 124), 24)); await until(func(): return left() == 0 or near(Vector2(-112, 112), 14).call()); Sfx.speak("m1_shots", "Dekker")
		for i in 3: Sfx.at("dist", world.gp(Vector2(-80, 20)), 6, 1, 700, 40); await wait(.35)
		checkpoint(1)
	else: if cp == 1: place(Vector2(-116, 118), -30)
	if cp == 1:
		obj("Search the village for Sable", mark(Vector2(-92, 62))); for q in [[Vector2(-80, 58), Vector2(-94, 60), Vector2(-100, 50)], [Vector2(-60, 60), Vector2(-52, 46), Vector2(-70, 50)], [Vector2(-104, 66), Vector2(-112, 60)], [Vector2(-74, 40), Vector2(-70, 24)]]: enemy(q[0], {route = q})
		enemy(Vector2(-66, 71), {yaw = 160.0}); enemy(Vector2(-109, 76), {yaw = 120.0}); enemy(Vector2(-100, 26), {yaw = 40.0}); if Game.cfg.difficulty > 0: enemy(Vector2(-46, 52), {route = [Vector2(-46, 52), Vector2(-50, 36)]})
		var sb := _sable(C); await until(near(Vector2(-92, 62), 34)); Sfx.speak("m1_village"); await until(func(): return near(Vector2(-96, 58), 16).call() or left() < 4); obj("Reach the brick house", mark(C, 1.6)); await until(func(): return _sees(sb[0]) or _sees(sb[1]))
		for s in sb: s.passive = false
		Sfx.speak("m1_found", "Sable"); checkpoint(2); await wait(5)
	elif cp == 2: _sable(C); place(Vector2(-88, 33), 100, .3)
	if cp == 2:
		obj("Hold the house with Sable", mark(C, 1.6)); Sfx.speak("m1_counter", "Voss"); await wait(3); var east := [Vector2(-30, 28), Vector2(-34, 44), Vector2(-46, -2), Vector2(-26, 14)]; await assault(east, 5 + Game.cfg.difficulty, C); await until(func(): return left() <= 2); await wait(3); await assault([Vector2(-60, -22), Vector2(-120, 22), Vector2(-34, 44)], 5 + Game.cfg.difficulty, C); await until(func(): return left() == 0)
		await wait(2); Sfx.speak("m1_sable", "Voss"); await wait(5)
		for s in team.duplicate(): if s.call_sign.begins_with("Sable"): team.erase(s); s.order_pos = snap(world.gp(Vector2(-150, 200))); s.order = "move"
		checkpoint(3)
	elif cp == 3: place(Vector2(-76, 40), -80)
	obj("Clear the checkpoint on the east road", mark(Vector2(38, 2))); for q in [[Vector2(36, 9), Vector2(30, 16)], [Vector2(44, -11), Vector2(50, -4)], [Vector2(22, 4), Vector2(12, 8)]]: enemy(q[0], {route = q, leash = Vector2(38, 2)})
	enemy(Vector2(34, 10), {leash = Vector2(38, 2), yaw = 90.0}); enemy(Vector2(48, 4), {leash = Vector2(38, 2), kind = "marksman", yaw = 90.0}); await until(func(): return near(Vector2(38, 2), 30).call() and left() == 0); await wait(2); Sfx.speak("m1_done"); obj("Regroup at the barrier", mark(Vector2(40, 0))); await until(near(Vector2(40, 0), 9)); await wait(4); _win()
func _sees(s: Soldier) -> bool: var o := pl.cam.global_position; return o.distance_to(s.global_position) < 9 and pl.cam.is_position_in_frustum(s.center()) and pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, s.center(), 1)).is_empty()
func _sable(c: Vector2) -> Array:
	var a := []
	for i in 2: var s := Soldier.spawn(snap(world.gp(c + Vector2(1.5 - i * 3.0, -1.0 + i * 1.6), .3)), 0, "rifle", 1.2 + i, "Sable %d" % (i + 1)); s.order = "hold"; s.order_pos = s.global_position; s.hp = 100; s.slot = i + 1; s.passive = cp < 2; team.append(s); s.killed.connect(_lost); a.append(s)
	return a

# ------------------------------------------------------------------ 02 Blackout
func _m2() -> void:
	var gate := Vector2(103, -44); var gen := UsePoint.make(world.gen_pos, "Start the generator", 1.6, func(): set_meta("gen", get_meta("gen", 0) + 1)); gen.on = false; var relay := UsePoint.make(world.relay_pos, "Restore the relay", 5.0, func(): set_meta("relay", 1)); relay.on = false
	if cp == 0:
		place(Vector2(30, -66), -100); Sfx.speak("m2_intro"); obj("Get inside the compound", mark(Vector2(67, -89.5))); _garrison(true); await wait(7); toast.emit("The west fence is cut. The south gate is guarded."); await until(func(): return pl.global_position.x > 67 and pl.global_position.z < -40); Sfx.speak("m2_gen", "Dekker"); checkpoint(1)
	elif cp == 1: place(Vector2(70, -90), -90); _garrison(false)
	if cp == 1:
		gen.on = true; obj("Start the generator", world.gen_pos); await until(func(): return get_meta("gen", 0) > 0); gen.on = false; Sfx.at("switch", world.gen_pos, 0, .6); Sfx.speak("m2_fuel", "Voss"); var can_p := world.gp(Vector2(137.4, -62), .5); var can := Props.visual("metal_jerrycan_green"); world.dyn.add_child(can); can.global_position = world.gp(Vector2(137.4, -62), .15)
		var u := UsePoint.make(can_p, "Take the fuel", .5, func(): set_meta("fuel", 1)); await wait(2); obj("Find fuel in the middle warehouse", can_p); await until(func(): return get_meta("fuel", 0) == 1); u.on = false; can.queue_free(); Sfx.ui("mag_out", -3, .6); gen.text = "Fuel and start the generator"; gen.secs = 3.0; gen.on = true; obj("Take the fuel to the generator", world.gen_pos)
		enemy(Vector2(120, -90), {push = Vector2(128, -72)}); enemy(Vector2(116, -108), {push = Vector2(128, -72)}); await until(func(): return get_meta("gen", 0) > 1); gen.on = false; world.set_power(true); Sfx.boom.call_deferred(world.gen_pos + Vector3(0, -400, 0)); Game.noise(world.gen_pos, 60, pl); Sfx.speak("m2_on", "Voss"); checkpoint(2); _gen_sound()
	elif cp == 2: place(Vector2(84, -112), -90); world.set_power(true, false); _gen_sound()
	if cp == 2:
		obj("Reach the relay in the control room", world.relay_pos); assault([Vector2(103, -46), Vector2(120, -138), Vector2(168, -84), Vector2(140, -52)], 6 + Game.cfg.difficulty, Vector2(100, -112)); relay.on = true; await until(func(): return pl.global_position.distance_to(world.relay_pos) < 5); Sfx.speak("m2_relay", "Dekker"); await until(func(): return get_meta("relay", 0) == 1); relay.on = false; checkpoint(3)
	elif cp == 3: var rp := world.relay_pos; place(Vector2(rp.x - 1.5, rp.z - 2), 0, 3.6)
	if cp == 3:
		world.set_power(true, false); obj("Defend the control room", world.relay_pos); progress = 0; assault([Vector2(120, -138), Vector2(103, -46), Vector2(70, -100), Vector2(170, -90)], 9 + 2 * Game.cfg.difficulty, Vector2(101, -118)); var T := 70.0
		while progress < 1: await get_tree().physics_frame; if not over and not get_tree().paused and pl.global_position.distance_to(world.relay_pos) < 26: progress += get_physics_process_delta_time() / T
		progress = -1; Sfx.speak("m2_up"); await wait(4); checkpoint(4)
	elif cp == 4: place(Vector2(101, -114), 0); world.set_power(true, false)
	Sfx.speak("m2_done"); obj("Leave through the north gap", mark(Vector2(120, -146))); if left() < 3: enemy(Vector2(116, -136), {leash = Vector2(120, -138)}); enemy(Vector2(126, -134), {leash = Vector2(120, -138)})
	await until(near(Vector2(120, -146), 9)); _win()
func _garrison(all: bool) -> void:
	var rs := [[Vector2(102, -50), Vector2(112, -58)], [Vector2(84, -92), Vector2(84, -72), Vector2(80, -100)], [Vector2(120, -86), Vector2(120, -104), Vector2(108, -98)], [Vector2(146, -80), Vector2(150, -100)], [Vector2(96, -110), Vector2(110, -112)], [Vector2(134, -66), Vector2(134, -74)]]
	if all: rs.append([Vector2(114, -40), Vector2(98, -38)]); rs.append([Vector2(92, -70), Vector2(98, -80)])
	for r in rs: enemy(r[0], {route = r})
	enemy(Vector2(101, -122), {yaw = 180.0}); if all: enemy(Vector2(108, -46), {yaw = 180.0, kind = "marksman"})
func _gen_sound() -> void: var a := AudioStreamPlayer3D.new(); a.stream = Sfx.loop("generator"); a.unit_size = 7; a.max_distance = 80; a.volume_db = 2; a.bus = "World"; world.dyn.add_child(a); a.global_position = world.gen_pos; a.play()

# ------------------------------------------------------------------ 03 Last stand
func _m3() -> void:
	var Z := World.LZ; var c := mark(Z, .5); var east := [Vector2(-34, -170), Vector2(-38, -190), Vector2(-40, -150)]; var south := [Vector2(-90, -112), Vector2(-108, -108), Vector2(-70, -116)]; var west := [Vector2(-156, -170), Vector2(-152, -196), Vector2(-150, -146)]; var d: int = Game.cfg.difficulty
	place(Z + Vector2(4, 6), -90); _leash_zone()
	if cp == 0: Sfx.speak("m3_intro"); obj("Dig in around the field", c); await wait(9); Sfx.speak("m3_dig", "Voss"); await wait(13); Sfx.speak("m3_w1", "Dekker"); obj("Hold the landing zone", c); await assault(east, 7 + d, Z); await until(func(): return left() <= 1); await wait(6); checkpoint(1)
	if cp == 1: obj("Hold the landing zone", c); await wait(3); Sfx.speak("m3_w2", "Voss"); await assault(south, 8 + d * 2, Z, {rpg = 1}); await until(func(): return left() <= 2); await wait(5); checkpoint(2)
	if cp == 2:
		obj("Hold for two more minutes", c); Sfx.speak("m3_near", "Hawk Two One"); await wait(6); Sfx.speak("m3_w3", "Dekker"); assault(east + west, 7 + d * 2, Z, {rpg = 1, marksman = 1}); await wait(38); assault(south + west, 7 + d * 2, Z, {rpg = 1}); await wait(34); checkpoint(3)
	Sfx.speak("m3_smoke", "Hawk Two One"); obj("Hold until the helicopter lands", c); var lz := world.gp(Z); _smoke(lz + Vector3(7, .1, 5)); heli = Heli.make(lz + Vector3(230, 60, -260)); heli.fly(lz + Vector3(60, 24, -70), 42); if left() < 4: assault(east + south, 5 + d, Z)
	await until(func(): return heli.global_position.distance_to(lz) < 115); heli.land(lz + Vector3(0, .02, 0)); await until(func(): return heli.down); Sfx.speak("m3_board", "Voss"); obj("Get to the helicopter", lz + Vector3(0, 1.6, 0))
	for s in team: s.order = "move"; s.order_pos = snap(lz + Vector3(2.6 if s.slot == 1 else -2.6, 0, 0))
	await until(func(): return Vector2(pl.global_position.x - lz.x, pl.global_position.z - lz.z).length() < 4.2); pl.frozen = true; pl.view.visible = false; Sfx.speak("m3_done"); _ride(lz)
	await wait(9); _win()
func _ride(lz: Vector3) -> void: # climb out with the player looking back at the valley
	for s in team: s.visible = false; s.rig.visible = false; s.global_position = lz + Vector3(0, -60, 0); s.set_physics_process(false)
	var hud: Variant = get_parent().get("hud"); if hud: hud.fade = 1.0
	obj("Leaving Blackridge"); heli.fly(lz + Vector3(-60, 40, 190), 26); pl.set_meta("seat", heli); pl.collision_layer = 0; pl.collision_mask = 0
func _smoke(p: Vector3) -> void: FX.column(p, .28, .34); Sfx.at("hit_metal", p, -4)
func _leash_zone() -> void: # leaving the field loses the landing zone
	while not over:
		await wait(1); var d := Vector2(pl.global_position.x, pl.global_position.z).distance_to(World.LZ); if d > 72 and not pl.frozen: away += 1; if fmod(away, 5) == 1: toast.emit("Return to the landing zone")
		else: away = 0
		if away > 18: _fail("The landing zone was abandoned."); return

# ------------------------------------------------------------------ Skirmish
func _skirmish() -> void:
	var sites := [[Vector2(-84, 48), [Vector2(-34, 30), Vector2(-130, 100), Vector2(-60, -24), Vector2(-60, 104), Vector2(-134, 20)]], [Vector2(116, -88), [Vector2(103, -30), Vector2(56, -90), Vector2(120, -152), Vector2(196, -70), Vector2(172, -40)]], [Vector2(-94, -172), [Vector2(-34, -170), Vector2(-90, -112), Vector2(-156, -170), Vector2(-60, -210)]]]
	var s: Array = sites[randi() % 3]; place(s[0], randf() * 360); if s[0].x > 0: world.set_power(true, false)
	Sfx.speak("sk_intro"); obj("Survive", Vector3.INF); await wait(8)
	while true:
		wave += 1; obj("Wave %d" % wave); if wave > 1: Sfx.speak("sk_wave")
		await assault(s[1], mini(4 + wave * 2, 18), s[0], {rpg = 1 if wave > 2 and wave % 2 else 0, marksman = 1 if wave > 1 else 0}); await until(func(): return left() <= 1); toast.emit("Wave %d cleared" % wave); pl.ammo.rifle[1] = mini(210, pl.ammo.rifle[1] + 90); pl.frags = mini(4, pl.frags + 1); pl.bandages = mini(4, pl.bandages + 1)
		for q in team: if q.can_use(): q.revive()
		await wait(12)
