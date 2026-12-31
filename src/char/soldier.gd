class_name Soldier
extends CharacterBody3D
## Combat AI for both sides. Senses build awareness, thinking picks a role and a covered position, the body carries it out.

signal killed(s: Soldier, by: Node)
enum {IDLE, PATROL, ALERT, FIGHT, SEARCH, RETREAT, DOWN}
const PARTS := [["Head", "", .125], ["Spine1", "Neck", .185], ["Hips", "Spine1", .165], ["LeftArm", "LeftForeArm", .068], ["LeftForeArm", "LeftHand", .058], ["RightArm", "RightForeArm", .068], ["RightForeArm", "RightHand", .058], ["LeftUpLeg", "LeftLeg", .092], ["LeftLeg", "LeftFoot", .070], ["RightUpLeg", "RightLeg", .092], ["RightLeg", "RightFoot", .070]]

var team := 1               # 0 friendly, 1 hostile
var kind := "rifle"         # rifle, marksman, rpg
var voice := "en1"
var call_sign := ""
var hp := 100.0
var dead := false
var rig: Rig
var doll: Ragdoll
var agent: NavigationAgent3D
var shape: CollisionShape3D
var state := IDLE
var aware := {}             # target -> 0..1.3
var mem := {}               # target -> {pos, t, seen}
var target: Node3D
var see := false
var look := Vector3.FORWARD # desired aim direction
var aim_err := Vector2.ZERO
var settle := 0.0           # time on target, tightens the group
var supp := 0.0
var morale := .85
var skill := 1.0
var mag := 30
var burst := 0
var cool := 0.0
var pause := 0.0
var reload_t := 0.0
var goal := Vector3.INF
var path := PackedVector3Array()
var pi := 0
var gait := 0.0             # wanted speed
var stance := 0
var cover := Vector3.INF
var cover_high := false
var peek := 0.0             # >0 exposed to fire
var peek_side := 0.0
var hide_t := 0.0
var think := 0.0
var sense := 0.0
var role := "hold"
var route := []             # patrol points
var ri := 0
var wait := 0.0
var order := "follow"       # squad orders
var order_pos := Vector3.ZERO
var slot := 1
var flash: Node3D
var flash_t := 0.0
var stuck := 0.0
var last_pos := Vector3.ZERO
var limp := 0.0
var arm := 0.0
var getup := 0.0
var from_pose := {}
var from_hip := Vector3.ZERO
var skip := 0
var acc := 0.0
var leash := Vector3.INF    # defend around this point
var press := 0.0             # an assault closes in the longer a fight drags on
var push_to := Vector3.INF  # assault objective when no contact
var downed_t := 0.0
var nade_cd := 6.0
var anger := 0.0
var step_ph := 0.0
var facing := Vector3.FORWARD
var strafe := Vector3.ZERO
var passive := false        # out of sight and holding fire until the player finds them
static var claimed := {}    # cover point -> soldier
static var nade_gate := 0.0
static var bark_gate := {}

static func spawn(p: Vector3, team_: int, kind_ := "rifle", yaw := 0.0, sign_ := "") -> Soldier:
	var s := Soldier.new(); s.team = team_; s.kind = kind_; s.call_sign = sign_; Game.world.dyn.add_child(s); s.global_position = p; s.facing = Vector3(-sin(yaw), 0, -cos(yaw)); s.look = s.facing; return s

func _ready() -> void:
	collision_layer = 2; collision_mask = 1 | 4 | 64; floor_snap_length = .4; floor_max_angle = deg_to_rad(52); shape = CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = .30; c.height = 1.75; shape.shape = c; shape.position.y = .88; add_child(shape)
	rig = Rig.new(); add_child(rig); rig.setup("ally" if team == 0 else "enemy"); rig.top_level = true; add_to_group("soldiers"); add_to_group("enemies" if team == 1 else "squad"); voice = ("voss" if call_sign == "Voss" else "dek") if team == 0 else ["en1", "en2"][randi() % 2]; set_meta("pitch", 1.0 if team == 0 else randf_range(.92, 1.08))
	arm_with({"rifle": "rifle", "marksman": "marksman", "rpg": "launcher"}[kind]); rig.ground = _ground; Game.noise_made.connect(_hear); skill = 1.0 if team == 0 else [1.45, 1.0, .72][Game.cfg.difficulty]; morale = randf_range(.7, 1.0) if team == 1 else 1.2; sense = randf() * .2; think = randf(); last_pos = global_position
	if kind == "rpg": mag = 1
	flash = Node3D.new(); add_child(flash); flash.top_level = true
	for i in 2: var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.42, .42); m.mesh = q; var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/gen/flash.png"); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(5, 3, 1.4); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; if i == 0: mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flash.visible = false
func arm_with(k: String) -> void:
	if rig.gun: rig.gun.queue_free()
	rig.gun = Guns.make(k); rig.add_child(rig.gun); rig.hold = Guns.hold(k); rig.set_meta("gun", k); var c := Guns.curls(k)
	for h in c: rig.fingers(h, c[h][0], c[h][1])
func _ground(x: float, z: float) -> float: var y: float = Game.world.h(x, z); return y if absf(y - global_position.y) < .40 else global_position.y
func center() -> Vector3: return global_position + Vector3(0, [1.15, .80, .25][stance] if doll == null else .2, 0)
func head() -> Vector3: return global_position + Vector3(0, [1.60, 1.12, .40][stance], 0)
func foes() -> Array:
	var a: Array = get_tree().get_nodes_in_group("squad" if team == 1 else "enemies"); if team == 1 and Game.player and not Game.player.dead: a = a + [Game.player]
	return a
func mates() -> Array: return get_tree().get_nodes_in_group("enemies" if team == 1 else "squad")
func alive() -> bool: return not dead and state != DOWN

# ------------------------------------------------------------------ hits
func trace(from: Vector3, dir: Vector3) -> Dictionary: # nearest limb along the ray
	rig.begin(); var best := {}; var bd := 1e9
	for p in PARTS:
		var a := rig.bw(p[0]).origin; var b := rig.bw(p[1]).origin if p[1] != "" else a + rig.bw("Head").basis.y * .17; if p[1] == "": a += rig.bw("Head").basis.y * .05
		var q := Geometry3D.get_closest_points_between_segments(from, from + dir * 420.0, a, b); var d := q[0].distance_to(q[1])
		if d < p[2]: var along := from.distance_to(q[0]) - sqrt(maxf(0, p[2] * p[2] - d * d)); if along < bd: bd = along; best = {part = p[0], pos = from + dir * along}
	return best
func hit(p: Vector3, dir: Vector3, dmg: float, by: Node = null) -> void: hit_part("Spine2", p, dir, dmg, by)
func hit_part(part: String, pos: Vector3, dir: Vector3, dmg: float, by: Node) -> void:
	if dead:
		if doll: doll.push(Ragdoll.body_for(part), dir * dmg * .7, pos)
		return
	if by is Soldier and by.team == team: dmg *= .15
	if by is Player and team == 0: dmg *= .35
	var k := 1.0; var leg := part.contains("Leg") or part.contains("Foot")
	if part == "Head" or part == "Neck": k = 4.2 if randf() < .72 else 1.6
	elif leg or part.contains("Arm") or part.contains("Hand"): k = .62
	dmg *= k * (1.0 if team == 1 else .42); hp -= dmg; supp = minf(1.4, supp + .5); morale -= dmg * .0035; settle = 0; rig.impact(dir, clampf(dmg * .11, 1.5, 7.0)); FX.puff(pos, -dir, "blood")
	if randf() < .5: _splat(pos, dir)
	if by is Player: by.hits += 1; if Game.mission: Game.mission.player_hit(self, hp <= 0, part == "Head")
	if by is Node3D and by != self and by != null and (by is Player or by is Soldier) and by.team_of() != team: _spot(by, by.center(), 1.2)
	if hp <= 0:
		if team == 0 and state != DOWN: _go_down(dir, part)
		elif team == 1: die(dir, part, dmg, by)
		return
	if leg:
		limp = minf(1, limp + .5); if (rig.speed > 3.2 or dmg > 26) and randf() < .55: knock(dir * 60 + Vector3(velocity.x, 0, velocity.z) * 14, part)
	elif part.contains("Arm") or part.contains("Hand"): arm = minf(1, arm + .45)
	elif dmg > 24 and randf() < .22 * (1.3 - morale): knock(dir * 80, part)
	_bark("hit", 1); think = minf(think, .15)
func team_of() -> int: return team
func _splat(p: Vector3, dir: Vector3) -> void:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + dir * 2.4 + Vector3(0, -1.2, 0), 1)); if h: FX.decal(h.position, h.normal, "blood", randf_range(.25, .55))
func blast(p: Vector3, dir: Vector3, dmg: float, by: Node) -> void:
	if dead:
		if doll: doll.push("chest", dir * dmg * 2.2); doll.push("pelvis", dir * dmg * 1.4)
		return
	if dmg < 4: supp = minf(1.4, supp + .4); return
	hit_part("Spine2", center(), dir.normalized(), dmg * (1.0 if team == 1 else .8), by); if alive() and dmg > 14 and doll == null: knock(dir * dmg * 2.4 + Vector3(0, 30, 0), "Spine2")
func suppress(d: float) -> void: supp = minf(1.4, supp + .26 * (1.4 - d * .4)); settle *= .6; if supp > .8: think = minf(think, .2)

func die(dir: Vector3, part: String, dmg: float, by: Node) -> void:
	dead = true; hp = 0; _release(); remove_from_group("enemies"); remove_from_group("squad"); remove_from_group("soldiers"); add_to_group("bodies"); collision_layer = 0; shape.disabled = true; velocity = Vector3.ZERO
	if randf() < .45 and part != "Head": Sfx.say(self, voice + "_hit", 1)
	_drop_gun(dir); _limp_body(dir * clampf(dmg * 1.5, 25, 190), part, .45 if part == "Head" else 1.25); killed.emit(self, by); Sfx.at("body", global_position, -3)
	for m: Soldier in mates():
		if m.alive() and m.global_position.distance_to(global_position) < 26: m.morale -= .16; m.think = minf(m.think, .4); if randf() < .4: m._bark("down", 1)
func _limp_body(imp: Vector3, part: String, tone: float) -> void:
	if doll: doll.queue_free()
	doll = Ragdoll.new(); Game.world.dyn.add_child(doll); doll.start(rig, velocity, Ragdoll.body_for(part), imp, tone)
func _drop_gun(dir: Vector3) -> void:
	if rig.gun == null: return
	var g := rig.gun; rig.gun = null; var d := Dropped.new(); d.kind = rig.get_meta("gun"); Game.world.dyn.add_child(d); d.take(g, velocity + dir * 1.2 + Vector3(0, .8, 0), center())
func knock(imp: Vector3, part: String) -> void: # knocked over, not killed: ragdoll first, then climbs back up
	if doll or state == DOWN: return
	_release(); _limp_body(imp, part, .8); doll.keep = true; getup = 1.5 + randf() * .7; shape.disabled = true; path.clear(); stance = 2
func _rise() -> void:
	from_pose.clear(); for n in Rig.LOWER + ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]: from_pose[n] = rig.skel.get_bone_pose_rotation(rig.id[n])
	var c := doll.centre(); var y: float = _floor_at(c); global_position = Vector3(c.x, y, c.z); from_hip = rig.skel.get_bone_pose_position(rig.id.Hips); var hb: Basis = doll.b.chest.global_basis; var f := hb.y * (1.0 if true else -1.0); f.y = 0; if f.length() > .2: facing = f.normalized(); look = facing
	rig.set_meta("at", rig.global_transform); doll.queue_free(); doll = null; shape.disabled = false; rig.crouch = 2.0; stance = 2; getup = -1.0; velocity = Vector3.ZERO
func _floor_at(p: Vector3) -> float: var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, .8, 0), p - Vector3(0, 2.5, 0), 1)); return h.position.y if h else Game.world.h(p.x, p.z)

# squadmates are wounded, not killed outright
func _go_down(dir: Vector3, part: String) -> void: state = DOWN; downed_t = 0; hp = 1; _limp_body(dir * 60, part, 1.0); doll.keep = true; shape.disabled = true; _bark("down2", 2); _release(); add_to_group("use"); if Game.mission: Game.mission.squad_down(self)
func can_use() -> bool: return state == DOWN and not dead
func prompt() -> String: return "Hold on to revive " + call_sign
func use_by(p: Player) -> void: if Game.mission: Game.mission.revive(self, p)
func revive() -> void: remove_from_group("use"); state = FIGHT; hp = 65; _rise(); _bark("thanks", 2)

# ------------------------------------------------------------------ senses
func _hear(p: Vector3, radius: float, src: Node) -> void:
	if not alive() or src == self or src == null: return
	var t: Node = src
	if t is Soldier and t.team == team: return
	if not (t is Player or t is Soldier): if radius < 20: return
	var d := global_position.distance_to(p); var r := radius * (1.0 if Game.world.weather.rain < .1 else .62); if d > r: return
	if (t is Player and team == 0): return
	var loud := 1.0 - d / r; var err := lerpf(9.0, 1.5, loud) * (1.0 if state != FIGHT else .7); var q := p + Vector3(randf_range(-err, err), 0, randf_range(-err, err))
	if t is Player or t is Soldier:
		aware[t] = maxf(aware.get(t, 0.0), minf(.92, aware.get(t, 0.0) + .25 + loud * .6)); if not see or t != target: mem[t] = {pos = q, t = _now(), seen = mem.get(t, {}).get("seen", false)}
	if state in [IDLE, PATROL]: state = ALERT; wait = randf_range(.5, 1.2); goal = Vector3.INF; look = (q - global_position).normalized(); push_to = push_to; set_meta("sus", q); if radius < 60: _bark("susp", 0)
func _now() -> float: return Time.get_ticks_msec() * .001
func _spot(t: Node3D, p: Vector3, a: float) -> void: aware[t] = maxf(aware.get(t, 0.0), a); mem[t] = {pos = p, t = _now(), seen = true}
func _senses(dt: float) -> void:
	var W := Game.world.weather; var rng := 125.0 if W.rain < .1 else 62.0; if team == 0: rng = 110.0 if W.rain < .1 else 70.0
	var eye := head(); var sp := get_world_3d().direct_space_state; var best: Node3D = null; var bs := -1e9; see = false
	for t: Node3D in foes():
		if t is Soldier and (not t.alive() or t.passive): continue
		var c: Vector3 = t.center(); var to := c - eye; var d := to.length(); var a: float = aware.get(t, 0.0); var vis := false
		if d < rng:
			var ang := rad_to_deg(Vector3(look.x, look.y * .3, look.z).angle_to(to)); var fov := 58.0 if state in [IDLE, PATROL] else 88.0
			if ang < fov or d < 2.5:
				var hp_: Vector3 = t.head() if t is Soldier else t.cam.global_position
				vis = _clear(sp, eye, c) or _clear(sp, eye, hp_)
				if vis:
					var k := clampf(1.35 - d / rng, .06, 1.3) * (1.0 if ang < 26 else .5) * (1.6 if state == FIGHT else 1.0)
					var st: int = t.stance; k *= [1.0, .62, .26][st]; var v: float = t.velocity.length(); k *= .62 + minf(v, 6) * .14
					if team == 1 and state in [IDLE, PATROL]: k *= clampf(1.35 - d / 62.0, .07, 1.0) # a bored guard misses movement far away
					if t is Player and t.torch_on and W.sun < .8: k *= 2.2
					if t is Player and st > 0 and Game.world.surface_at(t.global_position) in ["grass", "forest"]: k *= .55
					a = minf(1.3, a + k * dt * (3.6 if team == 1 else 5.0) * (1.25 / skill if team == 1 else 1.0)); if d < 6: a = 1.3
		if not vis: a = maxf(0.0, a - dt * (.05 if state == FIGHT else .12))
		aware[t] = a
		if vis and a >= 1.0:
			var fresh: bool = not mem.has(t) or _now() - mem[t].t > 6.0; mem[t] = {pos = t.global_position, t = _now(), seen = true}; if fresh: _contact(t)
		if a >= .55 and mem.has(t):
			var s := -d * .02 + (1.0 if vis else 0.0) + (.4 if t == target else 0.0) + (.25 if t is Player else 0.0); if s > bs: bs = s; best = t; see = vis and a >= 1.0
	if best != target: settle = 0
	target = best
	if target and aware[target] >= 1.0 and state in [IDLE, PATROL, ALERT, SEARCH]: state = FIGHT; think = randf_range(.05, .3)
	elif target and aware[target] >= .55 and state in [IDLE, PATROL]: state = ALERT; wait = .6; set_meta("sus", mem[target].pos); _bark("susp2", 0)
func _clear(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
func _contact(t: Node3D) -> void: # shout: friends in earshot learn roughly where, after they have heard it
	if team == 1 or Game.mission.clock > 14 or t.global_position.distance_to(global_position) < 60: _bark("contact" if randf() < .5 else "contact2", 1)
	var p: Vector3 = t.global_position
	for m: Soldier in mates():
		if m == self or not m.alive() or m.global_position.distance_to(global_position) > 42: continue
		var w: WeakRef = weakref(m); get_tree().create_timer(randf_range(.4, 1.4)).timeout.connect(func(): var s: Soldier = w.get_ref(); if s and s.alive() and is_instance_valid(t): s.aware[t] = maxf(s.aware.get(t, 0.0), .9); if not s.see: s.mem[t] = {pos = p + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), t = s._now(), seen = false}; if s.state in [IDLE, PATROL, ALERT, SEARCH]: s.state = FIGHT; s.think = .1)
func _bark(k: String, pr: int) -> void:
	var g := voice + k; if bark_gate.get(g, 0.0) > _now() and pr < 2: return
	bark_gate[g] = _now() + 5.0; Sfx.say(self, voice + "_" + k, pr)

# ------------------------------------------------------------------ thinking
func _think() -> void:
	think = randf_range(.9, 1.8)
	if team == 0: _think_squad(); return
	match state:
		IDLE, PATROL: _patrol()
		ALERT: _investigate()
		FIGHT: _fight()
		SEARCH: _search()
		RETREAT: if goal == Vector3.INF or _at_goal(): state = FIGHT; morale = maxf(morale, .42)
func _patrol() -> void:
	stance = 0; if push_to != Vector3.INF: if goal == Vector3.INF or _at_goal(): var far := global_position.distance_to(push_to) > 9; if far or wait <= 0: wait = randf_range(1.0, 3.0); var j := 5.0 if far else 16.0; _go(push_to + Vector3(randf_range(-j, j), 0, randf_range(-j, j)), 3.4 if far else 1.8)
	if push_to != Vector3.INF: return
	if route.is_empty(): return
	if goal == Vector3.INF or _at_goal():
		if wait > 0: return
		ri = (ri + 1) % route.size(); wait = randf_range(1.5, 5.0); _go(route[ri], 1.45)
func _investigate() -> void:
	var p: Vector3 = get_meta("sus", global_position)
	if wait > 0: look = (p + Vector3(0, 1.2, 0) - head()).normalized(); return
	if goal == Vector3.INF: _go(p, 1.9); wait = 0
	elif _at_goal(): if get_meta("looked", 0) < 3: set_meta("looked", get_meta("looked", 0) + 1); look = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(); wait = 1.4
	else: set_meta("looked", 0); state = PATROL if push_to != Vector3.INF or route.size() else IDLE; goal = Vector3.INF
func _fight() -> void:
	if target == null or not mem.has(target): state = SEARCH; return
	var m: Dictionary = mem[target]; var age: float = _now() - m.t; var tp: Vector3 = m.pos; var d := global_position.distance_to(tp)
	if morale < .22 and randf() < .7: state = RETREAT; _bark("lost", 1); var c := _find_cover(tp, 34, d + 12, 60); if c != Vector3.INF: _take(c, 5.0); return
	if age > 5.5 and not see: state = SEARCH; set_meta("sweep", 0); _bark("lost", 0); return
	if push_to != Vector3.INF and supp < .8 and morale > .35: press = minf(20.0, press + 1.0)
	# one in three works round the side while the others keep heads down
	var fl := 0; var near := 0
	for o: Soldier in mates(): if o != self and o.alive() and o.state == FIGHT and o.global_position.distance_to(global_position) < 45: near += 1; if o.role == "flank": fl += 1
	if role != "flank" and kind == "rifle" and near >= 2 and fl < 1 + near / 5 and supp < .5 and morale > .55 and randf() < .45: role = "flank"; _bark("flank", 1)
	elif role == "flank" and (supp > .8 or randf() < .12): role = "hold"
	if kind == "rpg": role = "hold"
	if kind == "rifle" and nade_cd <= 0 and nade_gate < _now() and age < 5 and d > 9 and d < 27 and (not see or target is Player) and randf() < .34 * (1.2 / skill): if _try_nade(tp): return
	if cover != Vector3.INF and _at_goal():
		if _exposed(tp): cover = Vector3.INF
		elif randf() < (.80 if role != "flank" else .45) - press * .02 and d < 62 - press: return
	var want := 22.0 if role != "flank" else 12.0; if kind == "marksman": want = 65.0
	else: want = maxf(9.0, want - press * .7)
	if leash != Vector3.INF and global_position.distance_to(leash) > 26: want = d
	var side := Vector3.INF; if role == "flank": var v := (global_position - tp).normalized(); var ang := 1.15 * (1.0 if get_instance_id() % 2 else -1.0); side = tp + v.rotated(Vector3.UP, ang) * 15.0
	var c := _find_cover(tp, 20 if role != "flank" else 30, maxf(7, want - 14), want + 16, side)
	if c != Vector3.INF:
		_take(c, 4.7 if supp < .9 else 5.3); if near and randf() < .3: _bark("adv" if role != "flank" else "supp", 0)
	elif d > 30: _go(tp.lerp(global_position, .55), 4.2)
	else: strafe = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.6; stance = 1 if randf() < .7 else 0; cover = Vector3.INF; goal = Vector3.INF; peek = randf_range(1.5, 3)
func _search() -> void:
	var n: int = get_meta("sweep", 0); if target and mem.has(target) and _now() - mem[target].t < 2: state = FIGHT; return
	if goal != Vector3.INF and not _at_goal(): return
	if n > (4 if push_to == Vector3.INF else 1): state = PATROL if route.size() or push_to != Vector3.INF else IDLE; aware.clear(); mem.clear(); goal = Vector3.INF; stance = 0; return
	set_meta("sweep", n + 1); var p := global_position; for t in mem: p = mem[t].pos; break
	if n == 1: _bark("search", 0)
	_go(p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * (2.0 + n * 5.0), 2.3); stance = 0; cover = Vector3.INF
func _think_squad() -> void:
	if state == DOWN: return
	var pl := Game.player; var pp := pl.global_position; var f := Vector3(-sin(pl.yaw), 0, -cos(pl.yaw)); var r := Vector3(cos(pl.yaw), 0, -sin(pl.yaw)); var fight: bool = target != null and mem.has(target) and _now() - mem[target].t < 7; state = FIGHT if fight else PATROL; think = randf_range(.35, .8)
	var going := pl.velocity.length() > 1.2; var base := pp + f * ((3.6 if going else 1.6) if slot == 1 else -2.4) + r * (3.1 if slot == 1 else -3.0)
	if order == "hold" or order == "move": base = order_pos
	elif order == "attack": base = pp.lerp(order_pos, .45) + r * (4.0 if slot == 1 else -4.0)
	var gap := global_position.distance_to(base); var leashd := 14.0 if order == "follow" else 9.0
	if fight:
		var tp: Vector3 = mem[target].pos
		if cover != Vector3.INF and cover.distance_to(base) < leashd + 4 and not _exposed(tp) and not (supp > 1.1): return
		if goal != Vector3.INF and not _at_goal(): return
		var c := _find_cover(tp, leashd, 6, 90, base); if c != Vector3.INF: _take(c, 4.8); if randf() < .25: _bark("cover" if supp > .5 else "move", 0)
		else: goal = Vector3.INF; stance = 1; peek = 2.5
		return
	cover = Vector3.INF; _release(); if order == "attack": order = "follow"
	if gap > (3.4 if order == "follow" else 1.6): var p := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, base); _go(p, 6.5 if gap > 9 or pl.sprinting and gap > 3.5 else (3.7 if gap > 5 else (pl.velocity.length() + .5 if pl.velocity.length() > 1 else 2.2))); stance = 0 if gap > 7 else mini(pl.stance, 1)
	elif _at_goal() or goal == Vector3.INF:
		stance = mini(pl.stance, 1); if randf() < .3: look = (f + r * (.8 if slot == 1 else -.9) * randf_range(.2, 1.6) - f * randf_range(0, 1.4)).normalized()
	elif pl.velocity.length() < .3 and gap < 1.4: goal = Vector3.INF; path.clear()

# ------------------------------------------------------------------ cover
func _find_cover(threat: Vector3, radius: float, dmin: float, dmax: float, toward := Vector3.INF) -> Vector3:
	var w := Game.world; var o := global_position; var mid := o if toward == Vector3.INF else o.lerp(toward, .6); var best := Vector3.INF; var bs := -1e9; var n := ceili(radius / 12.0); var ck := Vector2i(floori(mid.x / 12), floori(mid.z / 12)); var cand := []
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			for k in w.cover_cells.get(ck + Vector2i(i, j), PackedInt32Array()):
				var p := w.covers[k]; if p.distance_to(mid) > radius or absf(p.y - o.y) > 5: continue
				var td := threat - p; var dt := td.length(); if dt < dmin or dt > dmax: continue
				var oct := posmod(roundi(atan2(td.z, td.x) / (TAU / 8)), 8); if not w.cover_mask[k] & (1 << oct): continue
				var key := p.snapped(Vector3.ONE); if claimed.has(key) and is_instance_valid(claimed[key]) and claimed[key] != self and claimed[key].alive(): continue
				var s := -p.distance_to(o) * .06 - (absf(dt - (dmin + dmax) * .5)) * .03 + randf() * .5; if toward != Vector3.INF: s -= p.distance_to(toward) * .12
				if not w.cover_mask[k] & (1 << (oct + 8)): s += .5
				cand.append([s, p, k, oct])
	cand.sort_custom(func(a, b): return a[0] > b[0]); var sp := get_world_3d().direct_space_state
	for i in mini(cand.size(), 7): # must be able to shoot from it
		var p: Vector3 = cand[i][1]; var high: bool = w.cover_mask[cand[i][2]] & (1 << (int(cand[i][3]) + 8)) != 0; var tt := threat + Vector3(0, 1.2, 0); var rt := (threat - p).normalized().cross(Vector3.UP); var ok := false
		if not high: ok = _clear(sp, p + Vector3(0, 1.55, 0), tt)
		else:
			for s in [1.0, -1.0]: if _clear(sp, p + Vector3(0, 1.45, 0) + rt * s * .85, tt) and _clear(sp, p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + rt * s * .9): ok = true; peek_side = s; break
		var sc: float = cand[i][0] - (0.0 if ok else 1.4); if sc > bs: bs = sc; best = p; cover_high = high
	return best
func _take(p: Vector3, v: float) -> void: _release(); cover = p; claimed[p.snapped(Vector3.ONE)] = self; _go(p, v); stance = 0; hide_t = randf_range(.3, 1.0); peek = 0
func _release() -> void: if cover != Vector3.INF: claimed.erase(cover.snapped(Vector3.ONE)); cover = Vector3.INF
func _exposed(t: Vector3) -> bool: return _clear(get_world_3d().direct_space_state, global_position + Vector3(0, .7, 0), t + Vector3(0, 1.1, 0))
func _try_nade(tp: Vector3) -> bool:
	var o := head() + Vector3(0, .2, 0); var d := tp - o; var flat := Vector3(d.x, 0, d.z); var L := flat.length(); var g := 9.8; var a := deg_to_rad(43); var q := g * L * L / (2.0 * pow(cos(a), 2) * (L * tan(a) - d.y)); if q <= 0: return false
	var v := sqrt(q); if v > 19: return false
	for m: Soldier in mates(): if m != self and m.alive() and m.global_position.distance_to(tp) < 9: return false
	var vel := flat.normalized() * v * cos(a) + Vector3(0, v * sin(a), 0); if not _clear(get_world_3d().direct_space_state, o, o + vel * .55 + Vector3(0, -1.4, 0)): return false
	nade_cd = randf_range(18, 34); nade_gate = _now() + 11; _bark("nade", 2); var w: WeakRef = weakref(self); look = vel.normalized(); throw_t = 1.0
	get_tree().create_timer(.62).timeout.connect(func(): var s: Soldier = w.get_ref(); if s and s.alive() and s.doll == null: Grenade.toss(s.rig.left_to.origin, vel, s, 4.0)); return true
var throw_t := 0.0
func grenade_near(g: Node3D) -> void: # run from a live grenade if there is time to notice it
	if not alive() or doll or global_position.distance_to(g.global_position) > 8.5 or randf() > .85: return
	_bark("inc" if team == 0 else "nade", 2); var away := global_position - g.global_position; away.y = 0; if away.length() < .3: away = -facing
	_release(); _go(global_position + away.normalized() * 9.5, 5.6); stance = 0; think = 2.4; peek = 0

# ------------------------------------------------------------------ motion
func _go(p: Vector3, v: float) -> void:
	goal = p; gait = v; stuck = 0; strafe = Vector3.ZERO; path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, p, true); pi = 1 if path.size() > 1 else 0; if path.is_empty(): goal = Vector3.INF
func _at_goal() -> bool: return goal == Vector3.INF or pi >= path.size()
func _physics_process(dt: float) -> void:
	if dead: return
	if doll:
		if state == DOWN: downed_t += dt; global_position = doll.centre() - Vector3(0, .1, 0); if downed_t > 75: _bleed_out(); return
		if state != DOWN: getup -= dt; global_position = doll.centre() - Vector3(0, .1, 0); if getup <= 0 and doll.still > .05 or getup < -2: _rise()
		return
	if passive: velocity = Vector3(0, velocity.y - 14 * dt if not is_on_floor() else -.5, 0); stance = 1; move_and_slide(); return
	sense -= dt; think -= dt; wait -= dt; nade_cd -= dt; cool -= dt; supp = maxf(0, supp - dt * .30); limp = maxf(0, limp - dt * .012); arm = maxf(0, arm - dt * .03); morale = minf(1.0, morale + dt * .012); throw_t = maxf(0, throw_t - dt * 1.05)
	if sense <= 0: _senses(.2); sense = .2
	if think <= 0: _think()
	if getup < 0: getup += dt * .75; stance = 2 if getup < -.72 else (1 if getup < -.25 else 0); velocity.x = 0; velocity.z = 0
	else: _travel(dt)
	velocity.y = velocity.y - 14 * dt if not is_on_floor() else -.5
	if Vector3(velocity.x, 0, velocity.z).length() > .02 or not is_on_floor(): move_and_slide()
	_combat(dt)
func _travel(dt: float) -> void:
	var wish := Vector3.ZERO; var moving := goal != Vector3.INF and pi < path.size()
	if moving:
		var p: Vector3 = path[pi]; var to: Vector3 = p - global_position; to.y = 0; if to.length() < (.34 if pi < path.size() - 1 else .28): pi += 1; if pi >= path.size(): _arrive(); return
		wish = to.normalized() * gait * (1.0 - limp * .4) * (.55 if stance == 1 else 1.0); if pi == path.size() - 1: wish *= clampf(to.length() / 1.1, .35, 1)
		var got := Vector3(global_position.x - last_pos.x, 0, global_position.z - last_pos.z).length(); stuck = stuck + dt if got < gait * dt * .25 else maxf(0, stuck - dt * 2)
		if stuck > .45: _unstick()
		elif gait > 0 and Engine.get_physics_frames() % 9 == get_instance_id() % 9: _door_ahead(to)
	elif strafe != Vector3.ZERO and state == FIGHT:
		wish = strafe; if randf() < dt * .6: strafe = Vector3.ZERO
	elif cover != Vector3.INF and cover_high and target: # slide out from a tall corner to fire, back in to hide
		var rt := (mem[target].pos - cover as Vector3).normalized().cross(Vector3.UP) if mem.has(target) else Vector3.ZERO; var spot := cover + rt * peek_side * (.72 if peek > 0 else 0.0); var to := spot - global_position; to.y = 0; if to.length() > .08: wish = to.normalized() * minf(to.length() * 4.5, 1.9)
	last_pos = global_position
	for g in ["soldiers"]: # keep shoulder room
		for o: Node3D in get_tree().get_nodes_in_group(g): if o != self: var v := global_position - o.global_position; v.y = 0; var l := v.length(); if l < .85 and l > .01: wish += v / l * (.85 - l) * 3.4
	if team == 0: var v := global_position - Game.player.global_position; v.y = 0; if v.length() < 1.05: wish += v.normalized() * 2.2
	var fl := Vector3(velocity.x, 0, velocity.z).lerp(wish, 1 - exp(-dt * 6.5)); velocity.x = fl.x; velocity.z = fl.z; var sp := fl.length()
	if sp > .6: step_ph += sp * dt; if step_ph > (.78 if sp < 3 else 1.15): step_ph = 0; Sfx.at("step_" + _mat(), global_position, -13 + minf(sp, 5) * 1.6, 1, 34, 3.5); if randf() < .3: Sfx.at("cloth", global_position, -20, 1, 16, 3)
	if team == 1 and sp > 2: Game.noise(global_position, 12, self)
func _mat() -> String: var s: String = Game.world.surface_at(global_position); return s if s != "" else "wood"
func _arrive() -> void:
	velocity.x *= .3; velocity.z *= .3; path.clear(); pi = 0
	if cover == Vector3.INF: goal = Vector3.INF
	else: stance = 1 if not cover_high else 0; hide_t = randf_range(.2, .9)
func _door_ahead(to: Vector3) -> void: # open a closed door before walking into it
	for d: Door in get_tree().get_nodes_in_group("doors"):
		if d.open or d.locked: continue
		var v := d.center() - global_position; if absf(v.y - 1.0) > 1.2: continue
		v.y = 0; if v.length() < 1.35 and v.normalized().dot(to.normalized()) > .55: d.use(global_position, state == FIGHT); return
func _unstick() -> void:
	stuck = 0
	for d: Door in get_tree().get_nodes_in_group("doors"): if not d.open and d.center().distance_to(global_position + Vector3(0, 1, 0)) < 1.7: d.use(global_position, state == FIGHT); return
	var r := velocity.cross(Vector3.UP).normalized() * (1 if randf() < .5 else -1); velocity += r * 2.4; set_meta("fails", get_meta("fails", 0) + 1); if get_meta("fails") > 3: set_meta("fails", 0); var g := goal; if g != Vector3.INF: _go(g + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), gait)
func _bleed_out() -> void: remove_from_group("use"); doll.keep = false; dead = true; remove_from_group("squad"); remove_from_group("soldiers"); killed.emit(self, null)

# ------------------------------------------------------------------ shooting
func _combat(dt: float) -> void:
	flash_t -= dt; flash.visible = flash_t > 0; var moving := Vector3(velocity.x, 0, velocity.z).length(); var want := facing
	if reload_t > 0:
		reload_t -= dt; if reload_t <= 0: mag = 30 if kind == "rifle" else (5 if kind == "marksman" else 1); reload_t = 0
	var fighting := state == FIGHT and target != null and mem.has(target) and is_instance_valid(target); rig.ready_ = move_toward(rig.ready_, 1.0 if (fighting and moving < 4.4) or state in [ALERT, SEARCH] else 0.0, dt * 3.4); rig.sprint = move_toward(rig.sprint, 1.0 if moving > 4.6 and not (fighting and see and team == 0) else 0.0, dt * 4)
	if fighting:
		var tp: Vector3 = target.center() if see else mem[target].pos + Vector3(0, 1.1, 0); var o := muzzle(); var d := o.distance_to(tp); if see: tp += target.velocity * d / 800.0; settle += dt
		var jit := (.022 + .030 * exp(-settle * .9)) * skill * (1.0 + supp * 1.3 + arm + moving * .22) * (.55 if kind == "marksman" else 1.0) * (.72 if team == 0 else 1.0); aim_err = aim_err.lerp(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * jit, 1 - exp(-dt * 5))
		var to := (tp - o).normalized(); var r := to.cross(Vector3.UP).normalized(); want = (to + r * aim_err.x + Vector3.UP * aim_err.y).normalized()
		# hide, then lean or stand to shoot; heavy fire keeps heads down
		if cover != Vector3.INF and _at_goal():
			if peek > 0:
				peek -= dt; stance = 0; if peek <= 0 or supp > .95: peek = 0; hide_t = randf_range(.7, 2.0) * (1.0 + supp); stance = 0 if cover_high else 1
			else: hide_t -= dt * (1.0 if supp < .9 else .35); stance = 0 if cover_high else 1; if hide_t <= 0 and reload_t <= 0: peek = randf_range(1.6, 3.4); pause = randf_range(.15, .4)
		elif not cover != Vector3.INF: peek = maxf(peek, .5)
		var can := (peek > 0 or cover == Vector3.INF or not _at_goal()) and moving < 3.6 and reload_t <= 0 and rig.ready_ > .8 and throw_t <= 0; pause -= dt; var fresh: bool = see or _now() - mem[target].t < 2.6
		if mag <= 0 and reload_t <= 0: reload_t = 2.7 if kind != "rpg" else 6.0; _bark("reload", 1); Sfx.at("mag_out", global_position, -8, 1, 30); peek = 0
		if can and fresh and pause <= 0 and cool <= 0 and (team == 1 or Game.mission == null or Game.mission.hot > 0 or d < 16) and look.angle_to(to) < .09: _shoot(o, to, d)
	elif moving > .4: want = Vector3(velocity.x, 0, velocity.z).normalized()
	elif state in [ALERT, SEARCH] or team == 0: want = look if absf(look.y) < .6 else facing
	if fighting and moving > 4.4 and not see: want = Vector3(velocity.x, 0, velocity.z).normalized()
	var k := 1 - exp(-dt * (9.0 if fighting else 4.5)); if want.length() > .1: look = look.slerp(want, k).normalized() if look.angle_to(want) < 3.0 else look.rotated(Vector3.UP, .4)
	facing = Vector3(look.x, 0, look.z).normalized()
func muzzle() -> Vector3: return global_position + Vector3(0, [1.44, .98, .34][stance], 0) + facing * .55
func _shoot(o: Vector3, to: Vector3, d: float) -> void:
	var sp := get_world_3d().direct_space_state; var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + look * minf(d, 60), 1 | 2, [get_rid()]))
	if h: # muzzle blocked, or a friend in the way
		if h.collider is Soldier and h.collider.team == team or (team == 0 and h.collider is Player): pause = .35; strafe = to.cross(Vector3.UP) * (1.2 if randf() < .5 else -1.2); return
		if h.collider is not Player and h.collider is not Soldier and o.distance_to(h.position) < minf(3.0, d * .5): pause = .3; hide_t = 0; if randf() < .3: think = 0; return
	if kind == "rpg":
		if d < 14: return
		mag = 0; pause = 1; Rocket.launch(o + look * .9, look, self); _bark("supp", 2); rig.recoil = 1.5; var rk: Node3D = rig.gun.get_node_or_null("rocket"); if rk: rk.visible = false
		return
	if burst <= 0: burst = (randi_range(2, 5) if d > 22 else randi_range(3, 8)) if kind == "rifle" else 1; if not see: burst = randi_range(3, 7)
	mag -= 1; burst -= 1; var D: Dictionary = Guns.DATA[kind]; cool = 60.0 / 640.0 if kind == "rifle" else 1.9; if burst <= 0: pause = randf_range(.35, 1.1) * (1.0 if see else 1.5)
	var dir := (look + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * .0045 * skill).normalized(); var dm: float = (13.0 if kind == "rifle" else 46.0) if team == 1 else 17.0; var end := Ballistics.fire(o, dir, dm, self); var mz: Vector3 = rig.gun.global_transform * (D.muzzle as Vector3) if rig.gun else o
	Sfx.gunshot(mz, "enemy" if team == 1 else "rifle"); Game.noise(global_position, 120, self); if mag % 3 == 0 or kind == "marksman": FX.tracer(mz, end)
	FX.puff(mz, dir, "muzzle"); flash_t = .05; flash.global_transform = Transform3D(_basis(dir), mz + dir * .1); flash.rotation.z = randf() * TAU; rig.recoil = 1.0; aim_err += Vector2(randf_range(-.5, .5), .7) * .006
	for s: Soldier in get_tree().get_nodes_in_group("squad" if team == 1 else "enemies"): _pass(s, o, end)
static func _pass(s: Soldier, a: Vector3, b: Vector3) -> void: if s.alive(): var c := s.center(); var q := Geometry3D.get_closest_point_to_segment(c, a, b); var d := q.distance_to(c); if d < 2.6: s.suppress(d)
static func _basis(n: Vector3) -> Basis: return Basis.looking_at(n, Vector3.UP if absf(n.y) < .95 else Vector3.RIGHT)

# ------------------------------------------------------------------ body
func _process(dt: float) -> void:
	if doll: return
	if dead: return
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(global_position) if cam else 0.0; var behind := cam != null and not cam.is_position_in_frustum(global_position + Vector3(0, 1, 0)) and d > 4
	acc += dt; skip += 1; var every := (1 if d < 38 else (2 if d < 75 else 4)) if not behind else 6
	if skip % every: return
	rig.global_position = global_position; rig.global_rotation = Vector3(0, atan2(-facing.x, -facing.z), 0); rig.vel = velocity; rig.aim = look; rig.stance = stance; rig.limp = limp; rig.recoil = move_toward(rig.recoil, 0, acc * 12)
	rig.lean = lerpf(rig.lean, peek_side * .8 if cover != Vector3.INF and cover_high and peek > 0 and _at_goal() else 0.0, 1 - exp(-acc * 7)); rig.left_free = 0.0
	if throw_t > 0 or reload_t > 0: _left_hand()
	rig.update(minf(acc, .1)); acc = 0
	if getup < 0 and from_pose.size(): # blend out of the ragdoll pose
		var k := smoothstep(0, 1, clampf((getup + 1.0) * 3.4, 0, 1))
		if k < 1: for n in from_pose: rig.skel.set_bone_pose_rotation(rig.id[n], (from_pose[n] as Quaternion).slerp(rig.skel.get_bone_pose_rotation(rig.id[n]), k)); rig.skel.set_bone_pose_position(rig.id.Hips, from_hip.lerp(rig.skel.get_bone_pose_position(rig.id.Hips), k)); rig.global_transform = (rig.get_meta("at") as Transform3D).interpolate_with(rig.global_transform, k)
	elif getup >= 0: from_pose.clear()
func _left_hand() -> void:
	if rig.gun == null: return
	var X := rig.gun.global_transform; var L: Transform3D = X * (rig.hold.Left as Transform3D); var B := rig.global_transform
	if throw_t > 0: var t := 1.0 - throw_t; var back := Transform3D(L.basis, B * Vector3(-.42, 1.62 - stance * .5, .22)); var fw := Transform3D(L.basis, B * Vector3(-.25, 1.70 - stance * .5, -.55)); rig.left_free = 1.0; rig.left_to = ViewArms.key([[0.0, L], [.42, back], [.60, fw], [1.0, L]], t); rig.ready_ = .4; return
	var t := 1.0 - reload_t / (2.7 if kind != "rpg" else 6.0); var mg := X * Guns.grip(false, Vector3(0, -.125, -.075), -.15, .30, 0, .040, .095); var hip := Transform3D(mg.basis, B * Vector3(-.12, 1.02 - stance * .3, -.20)); rig.left_free = 1.0; rig.left_to = ViewArms.key([[0.0, L], [.15, mg], [.24, mg], [.42, hip], [.52, hip], [.72, mg], [.80, mg], [1.0, L]], t)
	var m: Node3D = rig.gun.get_node_or_null("mag"); if m: m.visible = t < .22 or t > .70
	var rk: Node3D = rig.gun.get_node_or_null("rocket"); if rk: rk.visible = t > .72
