class_name Player
extends CharacterBody3D
## First-person soldier: weighty movement, stances, lean, vault, stamina, wounds, weapons.

signal died
signal hurt_from(dir: Vector3, dmg: float)

var cam: Camera3D
var view: ViewArms
var body: Rig
var shape: CollisionShape3D
var cap: CapsuleShape3D
var yaw := 0.0
var pitch := 0.0
var t := 0.0
var stance := 0            # 0 stand, 1 crouch, 2 prone
var crouch_k := 0.0        # smoothed stance 0..2
var eye := 1.66
var lean := 0.0
var stride := 0.0
var stamina := 1.0
var winded := false
var aiming := false
var sprinting := false
var trigger := false
var steady := 0.0
var shaky := 0.0
var supp := 0.0            # suppression 0..1
var hp := 100.0
var bleed := 0.0
var leg_hurt := 0.0
var arm_hurt := 0.0
var bandages := 3
var last_hit := 0.0
var dead := false
var frozen := false
var use_was := false
var vault_k := 0.0
var vaulting := false
var ledge := Vector3.ZERO
var v_t := 0.0
var v_len := .6
var v_a := Vector3.ZERO
var v_b := Vector3.ZERO
var v_top := 0.0
var air := 0.0
var fall_v := 0.0
var dip := 0.0
var dip_v := 0.0
var shake := 0.0
var rec := Vector2.ZERO    # recoil still to be given back
var recv := Vector2.ZERO
var last_step := 0.0
var kick_roll := 0.0
var ammo := {"rifle": [30, 150], "pistol": [15, 45]}
var frags := 3
var gun := "rifle"
var next := ""
var cool := 0.0
var auto := true
var held := {}
var prev := {}
var tap := {}
var fake = null            # test bot: action -> strength
var fake_look := Vector2.ZERO
var target: Node3D         # interactable in reach
var torch_on := false
var shots := 0
var hits := 0
var speed_pad := 0.0
var cook := false
var hold_t := {}

func _ready() -> void:
	collision_layer = 2; collision_mask = 1 | 2 | 4 | 64; floor_snap_length = .35; floor_max_angle = deg_to_rad(50); cap = CapsuleShape3D.new(); cap.radius = .30; cap.height = 1.80; shape = CollisionShape3D.new(); shape.shape = cap; shape.position.y = .9; add_child(shape)
	cam = Camera3D.new(); cam.near = .025; cam.far = 900; cam.fov = Game.cfg.fov; add_child(cam); cam.top_level = true; cam.make_current()
	body = Rig.new(); add_child(body); body.setup("player", true); body.top_level = true
	for k in body.meshes: var m: MeshInstance3D = body.meshes[k]; m.visible = k in ["body", "torso"]; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if k == "body" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.gun = Guns.make("rifle"); body.add_child(body.gun); body.hold = Guns.hold("rifle"); for m in body.gun.get_children(): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	body.ground = func(x, z): var y: float = Game.world.h(x, z); return y if absf(y - global_position.y) < .45 else global_position.y
	view = ViewArms.new(); add_child(view); view.top_level = true; view.setup(self)

# ------------------------------------------------------------------ input
func down(a: String) -> bool: return fake.get(a, 0.0) > .5 if fake != null else Input.is_action_pressed(a)
func hit_key(a: String) -> bool: return down(a) and not prev.get(a, false)
func up_key(a: String) -> bool: return not down(a) and prev.get(a, false)
const KEYS := ["sprint", "melee", "aim", "fire", "equipment", "throw", "jump", "crouch", "reload", "switch", "use", "prone", "cmd_move", "cmd_follow", "cmd_hold", "cmd_attack", "firemode"]
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not dead and (not frozen or has_meta("seat")) and fake == null:
		var k: float = .0021 * Game.cfg.sens_mouse * (cam.fov / 74.0); _look(e.relative * k)
func _look(d: Vector2) -> void:
	yaw = wrapf(yaw - d.x, -PI, PI); pitch = clampf(pitch - d.y * (-1.0 if Game.cfg.invert_y else 1.0), -1.45 if stance < 2 else -.5, 1.4 if stance < 2 else .6); view.look(d * 14.0)

func _pad_look(dt: float) -> void:
	var s := Game.stick_look() if fake == null else fake_look; var l := s.length()
	if l < .001: speed_pad = move_toward(speed_pad, 0, dt * 6); return
	var curve := pow(l, 1.75); speed_pad = move_toward(speed_pad, 1.0 if l > .94 else 0.0, dt * 2.6); var rate := lerpf(2.7, 4.6, speed_pad) * curve * float(Game.cfg.sens_pad) * lerpf(1.0, .42, view.aim)
	var slow := 1.0; var pullv := Vector2.ZERO
	if Game.cfg.aim_assist > 0:
		var a := _assist(); if a.size(): var str_: float = [0.0, .75, 1.25][Game.cfg.aim_assist]; slow = 1.0 - .48 * a.k * str_ * .8; pullv = a.v * str_
	_look(s / l * Vector2(rate, rate * .72) * slow * dt + pullv * dt)
func _assist() -> Dictionary: # friction near a visible target, plus a light follow while the stick moves
	var o := cam.global_position; var f := -cam.global_basis.z; var best := {}; var bd := .085
	for s: Soldier in get_tree().get_nodes_in_group("enemies"):
		if s.dead: continue
		var c: Vector3 = s.center(); var d := o.distance_to(c); if d > 70: continue
		var a := f.angle_to(c - o); var w := bd + .35 / maxf(d, 3); if a > w: continue
		if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, c, 1)): continue
		var loc: Vector3 = cam.global_basis.inverse() * (c - o); best = {k = 1.0 - a / w, v = Vector2(clampf(loc.x / -loc.z, -.1, .1), clampf(-loc.y / -loc.z, -.1, .1)) * 1.9 * view.aim}; bd = a
	return best

# ------------------------------------------------------------------ frame
func _physics_process(dt: float) -> void:
	t += dt
	if dead: _dead(dt); return
	if has_meta("seat"): _ride(dt); return
	var s := _stick(); if frozen: s = Vector2.ZERO
	_stance(dt); _stam(dt, s)
	if vaulting: _vault(dt)
	else: _move(dt, s)
	if not frozen: _weapon(dt)
	_health(dt)
	for k in KEYS: hold_t[k] = hold_t.get(k, 0.0) + dt if down(k) else 0.0; prev[k] = down(k)
func _stick() -> Vector2:
	if fake != null: return Vector2(fake.get("right", 0.0) - fake.get("left", 0.0), fake.get("back", 0.0) - fake.get("fwd", 0.0)).limit_length(1)
	return Game.stick_move()

func _ride(_dt: float) -> void: # kneeling in the open left door, free to look round
	var h: Heli = get_meta("seat"); var base := h.yaw + PI * .5; velocity = Vector3.ZERO; global_position = h.global_transform * Vector3(-.52, .28, -1.52)
	if body.visible: yaw = base; pitch = -.16
	else: yaw = base + clampf(angle_difference(base, yaw + h.yaw - seat_yaw), -1.0, 1.0)
	seat_yaw = h.yaw; body.visible = false
var seat_yaw := 0.0
func _process(dt: float) -> void:
	if not dead and (not frozen or has_meta("seat")): _pad_look(dt)
	_camera(dt); if not dead: view.tick(dt); _body(dt)
	RenderingServer.global_shader_parameter_set("player_pos", global_position)

func fits(h: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); var c := CapsuleShape3D.new(); c.radius = .27; c.height = h - .1; q.shape = c; q.transform.origin = global_position + Vector3(0, h * .5 + .07, 0); q.collision_mask = 1; return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
func set_stance(s: int) -> void:
	if s < stance and not fits([1.8, 1.2, .62][s]): return
	stance = s; Sfx.ui("cloth", -12, .8 if s == 2 else 1.0)
func _stance(dt: float) -> void:
	if frozen: return
	if hit_key("prone"): set_stance(0 if stance == 2 else 2)
	if up_key("crouch") and hold_t.get("crouch", 0.0) < .32: set_stance(1 if stance != 1 else 0)
	if down("crouch") and hold_t.get("crouch", 0.0) < .32 and hold_t.get("crouch", 0.0) + dt >= .32: set_stance(2 if stance != 2 else 0)
	crouch_k = lerpf(crouch_k, stance, 1 - exp(-dt * (8.5 if stance < 2 and crouch_k < 1.3 else 4.2))); var h := lerpf(1.8, 1.2, minf(crouch_k, 1)) if crouch_k < 1 else lerpf(1.2, .62, crouch_k - 1); cap.height = maxf(h, .61); shape.position.y = cap.height * .5
	eye = lerpf(1.66, 1.08, crouch_k) if crouch_k < 1 else lerpf(1.08, .34, crouch_k - 1)
	var lw := 0.0
	if down("lean_l"): lw = -1
	elif down("lean_r"): lw = 1
	elif aiming and (Game.pad or fake != null) and not sprinting: lw = _corner()
	if stance == 2 or sprinting: lw *= .35 if stance == 2 else 0.0
	if lw != 0: # never lean into a wall
		var r := global_basis.x if false else Vector3(cos(yaw), 0, -sin(yaw)); var hd := global_position + Vector3(0, eye, 0); var q := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hd, hd + r * lw * .62, 1 | 4)); if q: lw *= clampf((hd.distance_to(q.position) - .22) / .40, 0, 1)
	lean = lerpf(lean, lw, 1 - exp(-dt * 8))
func _corner() -> float: # on a pad, aiming beside a corner leans round it
	var sp := get_world_3d().direct_space_state; var r := Vector3(cos(yaw), 0, -sin(yaw)); var f := Vector3(-sin(yaw), 0, -cos(yaw)); var o := global_position + Vector3(0, eye - .1, 0)
	if sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + f * 1.15, 1)).is_empty(): return lean if absf(lean) > .3 and _wall_side(o, f, r, -signf(lean)) else 0.0
	for s in [1.0, -1.0]: if sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + r * s * .55, o + r * s * .55 + f * 1.6, 1)).is_empty() and sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + r * s * .55, 1)).is_empty(): return s
	return 0.0
func _wall_side(o: Vector3, f: Vector3, r: Vector3, s: float) -> bool: return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + r * s * .35, o + r * s * .35 + f * 1.3, 1)).is_empty()

func _stam(dt: float, s: Vector2) -> void:
	var want := down("sprint") and s.y < -.35 and not aiming and not winded and view.act in ["", "raise"] and not frozen
	if Game.pad and fake == null: # L3 latches until the stick is released
		if hit_key("sprint"): tap.sprint = true
		if s.length() < .4 or aiming or winded: tap.sprint = false
		want = tap.get("sprint", false) and s.y < -.3 and view.act in ["", "raise"]
	if want and stance != 0: set_stance(0)
	sprinting = want and stance == 0 and leg_hurt < .75
	if sprinting: stamina -= dt * .105
	else: stamina += dt * (.10 if s.length() < .1 else .065) * (1.0 if stance else .85)
	steady = 1.0 if aiming and down("sprint") and stamina > .05 else 0.0; if steady > 0: stamina -= dt * .14
	stamina = clampf(stamina, 0, 1); if stamina <= .01: winded = true; Sfx.ui("breath", -10)
	if winded and stamina > .3: winded = false
	shaky = lerpf(shaky, (1.0 - stamina) * 1.3 + arm_hurt * 1.2 + supp * .9 + (0.35 if hp < 40 else 0.0), 1 - exp(-dt * 3))
	if stamina < .45 and fmod(t, 2.1) < dt: Sfx.ui("breath", -20 + (1 - stamina) * 9, randf_range(.94, 1.06), "Voice")

func _move(dt: float, s: Vector2) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var r := Vector3(cos(yaw), 0, -sin(yaw)); var top := 3.35
	if sprinting: top = 6.1
	elif stance == 1: top = 1.85
	elif stance == 2: top = .85
	if aiming: top = minf(top, 1.95)
	if view.act in ["reload", "bandage"]: top = minf(top, 2.6)
	top *= (1.0 - leg_hurt * .38) * (1.0 - .12 * float(winded)); var wish := (f * -s.y + r * s.x * .92); if s.y > 0: wish *= .82
	var tgt := wish * top; var fl := Vector3(velocity.x, 0, velocity.z); var on := is_on_floor()
	if on: # slope and mud slow the legs
		var up_hill := clampf(-get_floor_normal().dot(wish.normalized()) if wish.length() > .1 else 0.0, -.4, .7); tgt *= 1.0 - maxf(up_hill, 0) * .55; if Game.world and Game.world.surface_at(global_position) == "mud": tgt *= .93
	var acc := (9.5 if tgt.length() > fl.length() else 11.0) if on else 1.4; if sprinting: acc = 5.0
	fl = fl.lerp(tgt, 1 - exp(-dt * acc)); velocity.x = fl.x; velocity.z = fl.z
	if on:
		if air > .22: _land()
		air = 0
		if hit_key("jump") and not frozen:
			if stance > 0: set_stance(stance - 1)
			elif not _try_vault(f) and stamina > .12 and leg_hurt < .6: velocity.y = 4.2; stamina -= .10; Sfx.ui("cloth", -8); dip_v -= .8
	else:
		air += dt; velocity.y -= 11.5 * dt; fall_v = velocity.y
		if hit_key("jump") or (down("jump") and air > .1): _try_vault(f)
	var before := velocity; move_and_slide(); if stance < 2 and on and is_on_wall() and before.length() > .6: _step_up(before, dt)
	for i in get_slide_collision_count(): var c := get_slide_collision(i); var o := c.get_collider(); if o is RigidBody3D: o.apply_impulse(-c.get_normal() * clampf(before.length() * 6.0 / maxf(o.mass, 4), 0, 1.4) * minf(o.mass, 30) * dt * 9.0, c.get_position() - o.global_position)
	var sp := Vector3(velocity.x, 0, velocity.z).length()
	if on and sp > .25:
		stride += sp * dt * (PI / (.82 if sprinting else (.70 if stance == 0 else .55))) * (1.0 if stance < 2 else .8)
		if floorf(stride / PI) != floorf(last_step / PI): _step(sp)
		last_step = stride
	else: stride = lerpf(stride, roundf(stride / PI) * PI, 1 - exp(-dt * 5)); last_step = stride
func _step_up(v: Vector3, dt: float) -> void: # thresholds and stairs up to 38 cm
	var m := Vector3(v.x, 0, v.z).normalized() * maxf(.12, Vector3(v.x, 0, v.z).length() * dt); var up := Vector3(0, .38, 0); var x := global_transform
	if test_move(x, up): return
	x.origin += up; var w := KinematicCollision3D.new()
	if test_move(x, m, w): m = m.slide(Vector3(w.get_normal().x, 0, w.get_normal().z).normalized()); if m.length() < .04 or test_move(x, m): return # beside a wall, step along it
	x.origin += m; var c := KinematicCollision3D.new()
	if test_move(x, -up * 1.05, c) and c.get_normal().y > .7: var d := c.get_travel().y; if .38 + d > .02: global_position = x.origin + Vector3(0, d + .005, 0); velocity.x = v.x; velocity.z = v.z; dip += (.38 + d) * .8

func _step(sp: float) -> void:
	var m := floor_mat(); var k := (.55 if stance else 1.0) * (1.25 if sprinting else 1.0); Sfx.ui("step_" + m, linear_to_db(clampf(.16 + sp * .045, .1, .5) * k) - 2, randf_range(.92, 1.08))
	if sprinting or randf() < .3: Sfx.ui("cloth", -22 + (5 if sprinting else 0))
	if m == "mud": Sfx.ui("squelch", -20)
	Game.noise(global_position, (17.0 if sprinting else 9.0) if stance == 0 else 3.0, self); Game.rumble(.03 if not sprinting else .07, 0, .04)
func floor_mat() -> String:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, .3, 0), global_position - Vector3(0, .5, 0), 1 | 4)); if h.is_empty(): return "dirt"
	var m: String = h.collider.get_meta("mat", "concrete"); if m == "terrain": var s: String = Game.world.surface_at(h.position); return s if s != "" else "dirt"
	return {"wood": "wood", "metal": "metal", "dirt": "dirt"}.get(m, "wood" if Sfx.indoor > .5 and m != "concrete" else "concrete")
func _land() -> void:
	var v := -fall_v; dip_v -= clampf(v * .42, 0, 4.2); Sfx.ui("step_" + floor_mat(), -4); Sfx.ui("body", -14 if v < 6 else -6); Game.rumble(.2, clampf(v * .08, 0, .8), .14); Game.noise(global_position, 14, self); shake = maxf(shake, v * .03)
	if v > 8.5: hit(global_position, Vector3.DOWN, (v - 8.0) * 13, null); leg_hurt = minf(1, leg_hurt + .5)
	fall_v = 0

# ------------------------------------------------------------------ vault
func _try_vault(f: Vector3) -> bool:
	if stance == 2 or view.act in ["reload", "throw", "bandage"]: return false
	var sp := get_world_3d().direct_space_state; var o := global_position; var h1 := {}
	for y in [.45, .8, 1.15]: h1 = sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, y, 0), o + Vector3(0, y, 0) + f * 1.05, 1 | 4)); if h1: break
	if h1.is_empty() or absf(h1.normal.y) > .6: return false
	var into: Vector3 = h1.position + f * .16; var top := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(into.x, o.y + 2.05, into.z), Vector3(into.x, o.y + .3, into.z), 1 | 4)); if top.is_empty(): return false
	var ht: float = top.position.y - o.y; if ht < .42 or ht > 1.75: return false
	if sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 1.6, 0), Vector3(o.x, top.position.y + 1.0, o.z), 1)): return false
	# over a thin obstacle, or up on to a deep one
	var far := into + f * 1.0; var dn := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(far.x, top.position.y + .6, far.z), Vector3(far.x, o.y - 1.6, far.z), 1 | 4)); var land: Vector3 = dn.position if dn else top.position
	if absf(land.y - top.position.y) < .15: land = Vector3(into.x, top.position.y, into.z) + f * .30
	var c := PhysicsShapeQueryParameters3D.new(); var s := CapsuleShape3D.new(); s.radius = .26; s.height = 1.1; c.shape = s; c.collision_mask = 1; c.transform.origin = land + Vector3(0, .68, 0); if sp.intersect_shape(c, 1): return false
	var gap := top.position + Vector3(0, .75, 0) as Vector3; c.transform.origin = gap; if sp.intersect_shape(c, 1): return false
	v_a = o; v_b = land + Vector3(0, .03, 0); v_top = top.position.y; v_len = .52 + ht * .24 + leg_hurt * .3; v_t = 0; vaulting = true; ledge = top.position + Vector3(0, .05, 0) - Vector3(cos(yaw), 0, -sin(yaw)) * .24; stamina = maxf(0, stamina - .09); velocity = Vector3.ZERO; Sfx.ui("cloth", -5); Sfx.at("body", ledge, -8); Game.rumble(.1, .3, .12); Game.noise(o, 10, self); return true
func _vault(dt: float) -> void:
	v_t += dt / v_len; var k := smoothstep(0, 1, v_t); var p := v_a.lerp(v_b, clampf(k * 1.15 - .15, 0, 1)); var rise := v_top - v_a.y; var arc := sin(clampf(v_t * 1.05, 0, 1) * PI * .5) if v_t < .55 else 1.0
	var over := v_a.y + rise * smoothstep(0, .5, v_t) * arc * .92; p.y = over if v_t < .5 else lerpf(over, v_b.y, smoothstep(.5, 1, v_t)); global_position = p; vault_k = view.hump(v_t, 0, .18, .62, .95); kick_roll = -.09 * sin(v_t * PI)
	if v_t >= 1: vaulting = false; vault_k = 0; global_position = v_b; velocity = Vector3(-sin(yaw), 0, -cos(yaw)) * 2.2; dip_v -= 1.4; Sfx.ui("step_" + floor_mat(), -4)

# ------------------------------------------------------------------ weapon handling
func data() -> Dictionary: return Guns.DATA[gun]
func _weapon(dt: float) -> void:
	var d := data(); cool = maxf(0, cool - dt); if Game.cfg.toggle_aim and fake == null: if hit_key("aim"): tap.aim = not tap.get("aim", false)
	aiming = (tap.get("aim", false) if Game.cfg.toggle_aim and fake == null else down("aim")) and not sprinting and not vaulting; if sprinting: tap.aim = false
	trigger = down("fire"); var free := view.act in ["", "raise"] and not vaulting; _focus()
	if hit_key("firemode") and gun == "rifle": auto = not auto; Sfx.ui("switch", -8)
	var tapped: bool = up_key("reload") and hold_t.get("reload", 0.0) < .30; var held: bool = down("use") or (down("reload") and hold_t.get("reload", 0.0) + dt >= .30)
	var again: bool = target is UsePoint and target.secs > 0 and Game.mission and Game.mission.task.is_empty() # a hold also counts when it began before the prompt
	var used := held and (again or not use_was); use_was = held and (target != null or use_was)
	if used and target and is_instance_valid(target): _use(target)
	elif tapped and free: reload()
	if hit_key("switch") and free: next = "pistol" if gun == "rifle" else "rifle"; view.start("lower", .24); Sfx.ui("switch", -10)
	if hit_key("melee") and free: view.start("melee", .62); cool = .3; get_tree().create_timer(.14).timeout.connect(_melee)
	if hit_key("throw") and free and frags > 0: view.start("throw", 1.05); Sfx.ui("pin", -4); get_tree().create_timer(1.05 * .58).timeout.connect(_toss)
	if up_key("equipment") and hold_t.get("equipment", 0.0) < .3: torch_on = not torch_on; view.torch.visible = torch_on; Sfx.ui("switch", -12, 1.5)
	if down("equipment") and hold_t.get("equipment", 0.0) > .45 and free and bandages > 0 and (hp < 95 or bleed > 0 or leg_hurt + arm_hurt > .1): view.start("bandage", 2.9); Sfx.ui("cloth", -4, .8)
	for c in ["cmd_move", "cmd_follow", "cmd_hold", "cmd_attack"]: if hit_key(c) and Game.mission: Game.mission.command(c, look_point())
	if trigger and free and cool <= 0 and not sprinting and view.pull < .55 and view.up > .75 and view.spr < .35:
		var am: Array = ammo[gun]
		if am[0] <= 0:
			if hit_key("fire"): Sfx.ui("dry", -6); if am[1] > 0: reload()
		elif (auto and d.auto) or hit_key("fire"): _fire(d)
func reload() -> void:
	var am: Array = ammo[gun]; var d := data(); if am[0] >= d.mag + (1 if am[0] > 0 else 0) or am[1] <= 0 or not view.act in ["", "raise"]: return
	view.start("reload", d.reload if am[0] > 0 else d.empty, am[0] == 0); if Game.mission and randf() < .3: Game.mission.player_reloading()
func mag_event(e: String) -> void:
	var am: Array = ammo[gun]; var d := data(); Game.rumble(.15, 0, .05)
	if e == "in": var had: int = am[0]; var n := mini(d.mag + (1 if had > 0 else 0), had + am[1]); am[1] -= n - had; am[0] = n
	elif e == "out" and view.act_empty: var m: MeshInstance3D = view.gun.get_node_or_null("mag"); if m: var c := MeshInstance3D.new(); c.mesh = m.mesh; FX.debris(c, m.global_transform, velocity - view.gun.global_basis.y * 1.2, .25)
func act_done(a: String) -> void:
	match a:
		"lower": gun = next; view.select(gun); view.bolt_hold = ammo[gun][0] == 0; view.start("raise", .22)
		"bandage": bandages -= 1; bleed = 0; hp = minf(100, hp + 55); leg_hurt *= .35; arm_hurt *= .35; Sfx.ui("cloth", -8)
func _fire(d: Dictionary) -> void:
	var am: Array = ammo[gun]; am[0] -= 1; shots += 1; if Game.mission: Game.mission.hot = 40.0
	cool = 60.0 / d.rpm; var mvs := Vector3(velocity.x, 0, velocity.z).length()
	var sp: float = lerpf(d.hip, d.spread, view.aim) * (1.0 + mvs * .16 + supp * .5) * (1.0 - .25 * minf(crouch_k, 1.5)); var a := randf() * TAU; var r := sqrt(randf()) * sp
	var X := cam.global_basis; var dir := -X.z
	if view.aim > .85: dir = -view.gun.global_basis.z # the round goes where the dot points
	dir = (dir + X.x * cos(a) * r + X.y * sin(a) * r).normalized(); var end := Ballistics.fire(cam.global_position, dir, d.dmg, self)
	for q: Soldier in get_tree().get_nodes_in_group("enemies"): Soldier._pass(q, cam.global_position, end)
	var mz: Vector3 = view.gun.global_transform * (d.muzzle as Vector3); if shots % 4 == 0: FX.tracer(mz, end)
	Sfx.gunshot(mz, d.snd, true); Game.noise(global_position, 130, self); view.shoot(d); view.bolt_hold = am[0] == 0; Game.rumble(.35 if gun == "rifle" else .25, .55, .06)
	var k := (1.0 - .22 * view.aim) * (1.0 - .22 * minf(crouch_k, 2)) * (1.0 + arm_hurt * .5); recv += Vector2(randf_range(-1, 1.15) * d.side, d.up) * k * 12.0; shake = maxf(shake, .10)
func _melee() -> void:
	if dead: return
	var o := cam.global_position; var f := -cam.global_basis.z; var sp := get_world_3d().direct_space_state
	for s: Soldier in get_tree().get_nodes_in_group("enemies"):
		if not s.dead and o.distance_to(s.center()) < 2.1 and f.angle_to(s.center() - o) < .7: s.hit_part("Spine2", s.center(), f, 95, self); Sfx.at("hit_flesh", s.center(), 2); Sfx.ui("body", -4); Game.rumble(.4, .9, .12); shake = .4; return
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + f * 1.7, 1 | 4 | 32)); if h.is_empty(): return
	Sfx.at("hit_" + ("wood" if h.collider.get_meta("mat", "") == "wood" else "concrete"), h.position, -2); Game.rumble(.3, .6, .1); shake = .3
	if h.collider is Door: h.collider.use(o, true); h.collider.hit(h.position, f, 55, self)
	elif h.collider.has_method("hit"): h.collider.hit(h.position, f, 60, self)
func _toss() -> void:
	if dead or frags <= 0: return
	frags -= 1; var f := -cam.global_basis.z; Grenade.toss(cam.global_position + f * .45 - cam.global_basis.x * .12, (f + Vector3(0, .20, 0)).normalized() * (15.5 if stance < 2 else 10.0) + velocity * .6, self); Sfx.ui("cloth", -3)
func look_point() -> Vector3:
	var o := cam.global_position; var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - cam.global_basis.z * 160, 1)); return h.position if h else o - cam.global_basis.z * 40
func _focus() -> void:
	target = null; var o := cam.global_position; var f := -cam.global_basis.z; var bd := .62
	for g in ["use", "doors"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			var c: Vector3 = n.center() if n.has_method("center") else n.global_position; var d := o.distance_to(c); if d > (2.5 if g == "use" else 2.0): continue
			if n.has_method("can_use") and not n.can_use(): continue
			var a := f.angle_to(c - o); if a < bd: bd = a; target = n
func prompt() -> String: return "" if target == null or vaulting or not is_instance_valid(target) else (("Close door" if target.open else "Open door") if target is Door else target.prompt())
func _use(n: Node3D) -> void:
	if n is Door: n.use(global_position, sprinting)
	else: n.use_by(self)

# ------------------------------------------------------------------ damage
func team_of() -> int: return 0
func center() -> Vector3: return global_position + Vector3(0, cap.height * .62, 0)
func hit(p: Vector3, dir: Vector3, dmg: float, by: Node = null) -> void:
	if dead or frozen: return
	dmg *= [.55, .8, 1.15][Game.cfg.difficulty]; hp -= dmg; last_hit = t; var loc := global_basis.inverse() * (p - global_position); if by: hurt_from.emit(-dir, dmg)
	recv += Vector2(randf_range(-.4, .4), randf_range(.2, .5)) * clampf(dmg * .03, 0, 1); kick_roll += signf(loc.x + .01) * .05; shake = maxf(shake, .35); supp = minf(1, supp + .4); Sfx.ui("pain", -6); Sfx.ui("hit_flesh", -6); Game.rumble(.6, 1.0, .2)
	if dmg > 16 and randf() < .55: bleed = minf(3.0, bleed + dmg * .035)
	var hh := (p.y - global_position.y) / cap.height
	if hh < .45 and dmg > 8: leg_hurt = minf(1, leg_hurt + dmg * .012)
	elif hh > .55 and absf(loc.x) > .14: arm_hurt = minf(1, arm_hurt + dmg * .012)
	if hp <= 0: _die(dir)
func blast(p: Vector3, dir: Vector3, dmg: float, by: Node) -> void:
	if dmg > 2: velocity += dir * minf(dmg * .06, 5); hit(center(), dir, dmg * .75, by); Sfx.muffle = maxf(Sfx.muffle, clampf(dmg / 60.0, .2, 1)); shake = maxf(shake, clampf(dmg / 40.0, .3, 1.4))
	else: shake = maxf(shake, clampf(1.0 - p.distance_to(global_position) / 16.0, 0, .6))
func shake_from(p: Vector3, r: float) -> void: var k := clampf(1.0 - p.distance_to(cam.global_position) / r, 0, 1); shake = maxf(shake, k * 1.1); Game.rumble(k * .6, k, .35 * k + .05)
func whiz(p: Vector3, d: float) -> void: Sfx.at("crack", p, -2 - d, randf_range(.9, 1.15), 30, 4); supp = minf(1, supp + .16 * (1.3 - d * .4)); recv += Vector2(randf_range(-.12, .12), randf_range(-.05, .1)) * (1.2 - d * .35)
func _health(dt: float) -> void:
	supp = maxf(0, supp - dt * .34); if bleed > 0: hp -= bleed * dt * .8; bleed = maxf(0, bleed - dt * .05); if hp <= 0: _die(Vector3.FORWARD); return
	if bleed <= 0 and t - last_hit > 7: var cap_ := ceilf(hp / 34.0) * 34.0; hp = minf(minf(cap_, 100), hp + dt * 5)
	leg_hurt = maxf(0, leg_hurt - dt * .006); arm_hurt = maxf(0, arm_hurt - dt * .006); if hp < 35 and fmod(t, .95) < dt: Sfx.ui("heart", -8)
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + Vector3(0, 11, 0), 1)) if Engine.get_physics_frames() % 12 == 0 else {"skip": 1}
	if not h.has("skip"): set_meta("roof", not h.is_empty())
	Sfx.indoor = move_toward(Sfx.indoor, 1.0 if get_meta("roof", false) else 0.0, dt * 2.5)
func _die(dir: Vector3) -> void:
	if dead: return
	dead = true; aiming = false; view.visible = false; body.meshes.torso.visible = false; Sfx.ui("body", 0); Sfx.muffle = 1.0; set_meta("fall", dir); v_t = 0; died.emit()
func _dead(dt: float) -> void: v_t = minf(1, v_t + dt * 1.15); velocity.x *= .92; velocity.z *= .92; velocity.y -= 11 * dt; move_and_slide()

# ------------------------------------------------------------------ camera and body
func _camera(dt: float) -> void:
	recv *= exp(-dt * 13); var give := recv * dt; pitch = clampf(pitch + give.y, -1.5, 1.5); yaw -= give.x; rec += give; var back := rec * (1 - exp(-dt * (4.5 if not trigger else .8))) * .62; pitch -= back.y; yaw += back.x; rec -= back; if not trigger: rec *= exp(-dt * 3)
	dip_v += (-dip * 130.0 - dip_v * 15.0) * dt; dip += dip_v * dt; shake = maxf(0, shake - dt * (1.6 + shake)); kick_roll = lerpf(kick_roll, 0, 1 - exp(-dt * 5)) if not vaulting else kick_roll
	var sp := Vector3(velocity.x, 0, velocity.z).length(); var bob := clampf(sp / 6.0, 0, 1) * float(Game.cfg.head_bob) * (1.0 - view.aim * .72); var r := Vector3(cos(yaw), 0, -sin(yaw)); var side := velocity.dot(r); var n := shake * shake
	var roll := -lean * .20 - clampf(side * .0065, -.03, .03) + sin(stride) * .006 * bob + kick_roll + leg_hurt * sin(stride) * .02 * bob; var px := pitch + sin(stride * 2) * .0055 * bob - dip * .10
	var sw := (.0016 + .0052 * shaky) * (1.0 - .82 * steady) * (1.0 - .25 * minf(crouch_k, 2)) * (.4 + .6 * view.aim); var yx := yaw + (sin(t * .83) + .6 * sin(t * 1.9 + 1)) * sw; px += (sin(t * 1.27) + .5 * sin(t * 2.3)) * sw
	var hd := Vector3(0, eye + dip * .5 + absf(sin(stride)) * .038 * bob - .012 * bob, 0) + r * (lean * .40 + cos(stride) * .018 * bob) - Vector3(0, absf(lean) * .07, 0)
	if dead: var k := 1.0 - pow(1.0 - v_t, 2.0) if v_t < .9 else 1.0; hd.y = lerpf(eye, .19, k); roll = lerpf(0, 1.15, smoothstep(.15, 1, v_t)); px = lerpf(pitch, -.12, k); hd -= Vector3(-sin(yaw), 0, -cos(yaw)) * .4 * k
	var f := .5 * n; cam.global_transform = Transform3D(Basis.from_euler(Vector3(px + sin(t * 47) * .028 * f, yx + sin(t * 41 + 2) * .026 * f, roll + sin(t * 37 + 1) * .035 * f)), _smooth(dt) + hd)
	var z := lerpf(float(Game.cfg.fov), float(Game.cfg.fov) * (.70 if gun == "rifle" else .84) * (1.0 - .16 * steady), smoothstep(0, 1, view.aim)); cam.fov = lerpf(cam.fov, z + (4.0 if sprinting else 0.0), 1 - exp(-dt * 11))
var _sm := Vector3.INF
func _smooth(dt: float) -> Vector3: # stairs and physics steps are eased out of the eye height
	var p := get_global_transform_interpolated().origin if is_physics_interpolated_and_enabled() else global_position
	if _sm == Vector3.INF or _sm.distance_to(p) > 2: _sm = p
	_sm.x = p.x; _sm.z = p.z; _sm.y = lerpf(_sm.y, p.y, 1 - exp(-dt * 20)) if not has_meta("seat") else p.y; return _sm
func _body(dt: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); body.global_position = _sm - f * (.37 + .05 * minf(crouch_k, 1) + clampf(-pitch, 0, 1.2) * .06) + Vector3(cos(yaw), 0, -sin(yaw)) * lean * .12; body.global_rotation = Vector3(0, yaw, 0); body.vel = velocity if is_on_floor() else Vector3.ZERO; body.aim = Vector3(f.x, clampf(sin(pitch), 0.0, .5) * .6, f.z); body.stance = stance; body.ready_ = 1.0 - view.spr; body.sprint = view.spr; body.lean = lean; body.update(dt); body.meshes.torso.visible = crouch_k < 1.35
