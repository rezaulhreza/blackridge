class_name ViewArms
extends Node3D
## First-person arms and weapon. Everything is procedural: springs for weight, keyed left-hand paths for reloads.

var pl: Player
var rig: Rig
var guns := {}
var kind := ""
var gun: Node3D
var aim := 0.0
var spr := 0.0
var pull := 0.0            # obstacle pull-back
var up := 0.0              # 0 lowered, 1 raised
var rp := Vector3.ZERO     # recoil position spring
var rpv := Vector3.ZERO
var rr := Vector3.ZERO
var rrv := Vector3.ZERO
var sw := Vector2.ZERO     # look inertia
var swv := Vector2.ZERO
var mv := Vector3.ZERO
var bolt := 0.0
var bolt_hold := false
var trig := 0.0
var flash: Node3D
var flash_t := 0.0
var light: OmniLight3D
var torch: SpotLight3D
var nade: Node3D
var roll: MeshInstance3D
var wrap: MeshInstance3D
var act := ""
var act_t := 0.0
var act_len := 1.0
var act_empty := false
var fired := {}
var mag_out := false
const HIP := {"rifle": Vector3(.115, -.205, -.235), "pistol": Vector3(.085, -.185, -.40)}
const EYE := {"rifle": .205, "pistol": .43}

func setup(p: Player) -> void:
	pl = p; rig = Rig.new(); add_child(rig); rig.setup("player", true); for k in rig.meshes: rig.meshes[k].visible = k == "arms"
	rig.meshes.arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rig.meshes.arms.layers = 2
	for k in ["rifle", "pistol"]:
		var g := Guns.make(k); add_child(g); g.visible = false; guns[k] = g
		for m in g.get_children(): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = 2
	var gl: MeshInstance3D = guns.rifle.get_node_or_null("dot_glass"); if gl: var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/reddot.gdshader"); gl.material_override = sm
	flash = Node3D.new(); add_child(flash)
	for i in 3:
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.30, .30) if i == 0 else Vector2(.10, .36); m.mesh = q; var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/gen/flash.png"); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(4.0, 3.0, 1.9); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.layers = 2
		if i > 0: m.rotation = Vector3(PI * .5, 0, i * PI * .5); m.position.z = -.12
		flash.add_child(m)
	flash.visible = false; light = OmniLight3D.new(); light.light_color = Color(1, .72, .4); light.omni_range = 9; light.light_energy = 0; light.shadow_enabled = false; add_child(light)
	torch = SpotLight3D.new(); torch.light_color = Color(.93, .96, 1); torch.light_energy = 5; torch.spot_range = 34; torch.spot_angle = 21; torch.spot_attenuation = .8; torch.spot_angle_attenuation = .7; torch.shadow_enabled = true; torch.shadow_bias = .05; torch.light_volumetric_fog_energy = 1.4; torch.visible = false; torch.light_cull_mask = 1; add_child(torch)
	nade = Grenade.model(); add_child(nade); nade.visible = false; for m in nade.find_children("*", "MeshInstance3D", true, false): m.layers = 2
	var fill := OmniLight3D.new(); fill.light_cull_mask = 2; fill.light_energy = .55; fill.omni_range = 1.6; fill.light_color = Color(.86, .92, 1.0); fill.light_specular = .4; fill.light_volumetric_fog_energy = 0; pl.cam.add_child(fill); fill.position = Vector3(-.25, .30, .05) # keeps hands and weapon readable in dark rooms
	roll = _gauze(.021, .052); wrap = _gauze(.047, .085)
	select("rifle")
func _gauze(r: float, h: float) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r * 1.04; c.height = h; c.radial_segments = 20; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.66, .62, .53); mt.roughness = 1.0; var n := FastNoiseLite.new(); n.frequency = .09; var t := NoiseTexture2D.new(); t.width = 128; t.height = 128; t.seamless = true; t.as_normal_map = true; t.noise = n; mt.normal_enabled = true; mt.normal_texture = t; mt.normal_scale = .7; mt.uv1_scale = Vector3(3, 1, 1)
	c.material = mt; var m := MeshInstance3D.new(); m.mesh = c; m.layers = 2; m.visible = false; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return m

func select(k: String) -> void:
	if gun: gun.visible = false
	kind = k; gun = guns[k]; gun.visible = true; rig.gun = gun; rig.hold = Guns.hold(k); var c := Guns.curls(k)
	for h in c: rig.fingers(h, c[h][0], c[h][1])
func start(a: String, len_: float, empty := false) -> void: act = a; act_t = 0; act_len = len_; act_empty = empty; fired.clear()
func cue(at_: float, n: String, db := -6.0) -> bool:
	if act_t >= at_ and not fired.has(n + str(at_)): fired[n + str(at_)] = 1; Sfx.ui(n, db) if n != "" else null; return true
	return false

func shoot(d: Dictionary) -> void:
	var a := 1.0 - aim * .38; rpv += Vector3(randf_range(-.12, .12), .10, d.kick * 72.0) * a; rrv += Vector3(d.up * 150.0, randf_range(-1, 1) * d.side * 210.0, randf_range(-1, 1) * 1.8) * a
	bolt = 1.0; flash_t = .045; flash.rotation.z = randf() * TAU; flash.scale = Vector3.ONE * randf_range(.7, 1.15) * (1.0 if kind == "rifle" else .7)
	var g := gun.global_transform; FX.casing(Transform3D(g.basis, g * (d.eject as Vector3)), g.basis * Vector3(randf_range(1.6, 2.5), randf_range(.9, 1.7), randf_range(.0, .7)) + pl.velocity)
	FX.puff(g * (d.muzzle as Vector3), -g.basis.z, "muzzle")
func look(d: Vector2) -> void: swv += d

static func key(ks: Array, t: float) -> Transform3D:
	for i in range(1, ks.size()):
		if t <= ks[i][0]: var a: Transform3D = ks[i - 1][1]; return a.interpolate_with(ks[i][1], smoothstep(0, 1, (t - ks[i - 1][0]) / maxf(ks[i][0] - ks[i - 1][0], .001)))
	return ks[-1][1]
static func hump(t: float, a: float, b: float, c: float, d: float) -> float: return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))

func tick(dt: float) -> void:
	var c := pl.cam; var ct := c.global_transform; var D: Dictionary = Guns.DATA[kind]; var sp := Vector3(pl.velocity.x, 0, pl.velocity.z).length()
	var want_aim := pl.aiming and act in ["", "raise"] and pull < .5
	aim = move_toward(aim, 1.0 if want_aim else 0.0, dt * (4.6 if kind == "rifle" else 6.2)); spr = move_toward(spr, 1.0 if pl.sprinting else 0.0, dt * 4.5); up = move_toward(up, 0.0 if act == "lower" else 1.0, dt * 4.2)
	if act != "": act_t += dt / act_len; if act_t >= 1.0: var done := act; act = ""; pl.act_done(done)
	# springs
	rpv += (-rp * 260.0 - rpv * 21.0) * dt; rp += rpv * dt; rrv += (-rr * 210.0 - rrv * 17.0) * dt; rr += rrv * dt; swv = swv.limit_length(5.0); sw += (swv * dt * 6.0 - sw * dt * 9.0); swv = swv.lerp(Vector2.ZERO, 1 - exp(-dt * 16)); sw = sw.limit_length(.16)
	mv = mv.lerp(c.global_basis.inverse() * pl.velocity, 1 - exp(-dt * 7)); bolt = move_toward(bolt, 1.0 if bolt_hold else 0.0, dt * 22); trig = move_toward(trig, 1.0 if pl.trigger else 0.0, dt * 18)
	var ea := smoothstep(0, 1, aim); var es := smoothstep(0, 1, spr); var loose := 1.0 - ea * .86
	var st: float = pl.stride; var bob := clampf(sp / 5.5, 0, 1); var hp: Vector3 = HIP[kind]; var tt := pl.t
	var pos := hp + Vector3(cos(st) * .016, -absf(sin(st)) * .017, sin(st * 2) * .004) * bob * loose * (1.0 + es) + Vector3(-mv.x * .006, clampf(-mv.y * .012, -.05, .05), mv.z * .004) * loose
	var rot := Vector3(0, .03, .0) + Vector3(-absf(cos(st)) * .018, cos(st) * .02, cos(st) * .022) * bob * loose
	pos += Vector3(sin(tt * 1.1) * .0016, sin(tt * 1.63) * .0026, 0) * (loose + .15 * pl.shaky); pos.y -= pl.crouch_k * .008; rot += Vector3(sin(tt * 1.63) * .003, sin(tt * .9) * .003, 0) * loose
	var ap := Vector3(0, 0, -EYE[kind]) - (D.sight as Vector3); pos = pos.lerp(ap, ea); rot = rot.lerp(Vector3.ZERO, ea); pos.x -= sin(ea * PI) * .012; rot.z += sin(ea * PI) * .06
	# sprint carry, look inertia, obstacle
	if kind == "rifle": pos = pos.lerp(Vector3(.045, -.235, -.225) + Vector3(cos(st) * .032, -absf(sin(st)) * .034, 0), es); rot += Vector3(-.16 + absf(sin(st)) * .05, .74 + cos(st) * .06, .16) * es
	else: pos = pos.lerp(Vector3(.10, -.25, -.30) + Vector3(cos(st) * .03, -absf(sin(st)) * .03, 0), es); rot += Vector3(-.75, .15, 0) * es
	rot += Vector3(-sw.y, -sw.x, -sw.x * .7) * (1.0 - ea * .62); pos += Vector3(-sw.x * .10, sw.y * .08, 0) * loose
	_obstacle(dt, D); pos += Vector3(-.02 * pull, -.05 * pull, .16 * pull); rot += Vector3(.62, .40, .10) * smoothstep(0, 1, pull)
	rot.z += -pl.lean * .10 * (1.0 - ea); var lo := 1.0 - smoothstep(0, 1, up); pos += Vector3(.02, -.30, .06) * lo; rot += Vector3(-.75, .25, .2) * lo; pos.y -= pl.vault_k * .16; rot += Vector3(-.2, .5, .3) * pl.vault_k
	pos += rp * .25 + Vector3(0, 0, 0); pos.z += clampf(rp.z, -.01, .06) * .8; rot += rr * .16
	var left := []; mag_out = false; var mg: MeshInstance3D = gun.get_node_or_null("mag")
	match act:
		"reload": var r := _reload(left, D); pos += r[0] * (1.0 - ea * .4); rot += r[1]
		"melee": var k := hump(act_t, 0, .22, .30, .85); var w := hump(act_t, 0, .14, .16, .30); pos += Vector3(-.06, .05, -.24) * k + Vector3(.02, -.02, .12) * w; rot += Vector3(.25, 1.15, .75) * k; if cue(.02, "melee", -4): pass
		"throw": var k := hump(act_t, 0, .2, .75, 1.0); pos += Vector3(.05, -.07, .03) * k; rot += Vector3(.18, -.28, -.42) * k
		"bandage": var k := hump(act_t, 0, .12, .88, 1.0); pos += Vector3(.10, -.34, .05) * k; rot += Vector3(-.35, -.35, -.45) * k
		"check": var k := hump(act_t, 0, .2, .75, 1.0); pos += Vector3(-.03, .03, .05) * k; rot += Vector3(.2, .5, .75) * k
	var X := ct * Transform3D(Basis.from_euler(rot), pos); gun.global_transform = X; gun.scale = Vector3.ONE
	# moving parts
	for n in [["bolt", Vector3(0, 0, .052)], ["charge", Vector3.ZERO], ["slide", Vector3(0, 0, .036)]]:
		var m: MeshInstance3D = gun.get_node_or_null(n[0]); if m: m.transform = m.get_meta("home"); m.position += n[1] * bolt
	var tr: MeshInstance3D = gun.get_node_or_null("trigger"); if tr: tr.transform = tr.get_meta("home"); tr.position.z += trig * .004
	# hands
	var L: Transform3D = X * (rig.hold.Left as Transform3D); rig.left_free = 0.0; rig.right_free = 0.0; nade.visible = false; roll.visible = false; wrap.visible = false
	match act:
		"reload": rig.left_free = 1.0; rig.left_to = key(left, act_t)
		"throw": var th := Guns.grip(false, Vector3.ZERO, .3, .9, .5, .05, .10); var rel: Array = [[0.0, L], [.24, ct * Transform3D(th.basis, Vector3(-.20, -.20, -.30))], [.50, ct * Transform3D(Basis(Vector3.RIGHT, .7) * th.basis, Vector3(-.30, .06, -.10))], [.62, ct * Transform3D(Basis(Vector3.RIGHT, -.6) * th.basis, Vector3(-.12, .02, -.52))], [.78, ct * Transform3D(th.basis, Vector3(-.22, -.34, -.34))], [1.0, L]]; rig.left_free = 1.0; rig.left_to = key(rel, act_t); nade.visible = act_t > .06 and act_t < .60; nade.global_transform = Transform3D(rig.left_to.basis, rig.left_to.origin + rig.left_to.basis.y * .10 - rig.left_to.basis.x * .045)
		"bandage": # the left forearm comes up, the right hand winds the dressing round it
			var on := hump(act_t, 0, .16, .86, 1.0); var a := act_t * 24.0; var ly := Vector3(.80, .30, -.52).normalized(); var lx := Vector3(0, .35, -.9); lx = (lx - ly * lx.dot(ly)).normalized(); var lh := Vector3(.03, -.115, -.40)
			var u := ly.cross(Vector3.UP).normalized(); var v := u.cross(ly).normalized(); var m := lh - ly * .13; var o := u * cos(a) + v * sin(a)
			var ry := Vector3(-.72, .12, -.68).normalized(); var rx := Vector3(.5, .75, 0); rx = (rx - ry * rx.dot(ry)).normalized()
			rig.left_free = on; rig.left_to = ct * Transform3D(Basis(lx, ly, lx.cross(ly)), lh); rig.right_free = on; rig.right_to = ct * Transform3D(Basis(rx, ry, rx.cross(ry)), m + o * .045 - ry * .125 + rx * .035 + Vector3(.02, .01, 0))
			roll.visible = act_t > .10 and act_t < .90; roll.global_transform = ct * Transform3D(Basis(u, ly, u.cross(ly)), m + o * .062); wrap.visible = act_t > .14; wrap.global_transform = ct * Transform3D(Basis(u, ly, u.cross(ly)).scaled_local(Vector3(1, clampf((act_t - .14) / .5, .15, 1), 1)), m)
	if pl.vault_k > .02 and act == "": rig.left_free = pl.vault_k; rig.left_to = Transform3D(Basis(ct.basis.get_rotation_quaternion()) * Basis(Vector3(0, 1, 0), Vector3(-.25, 0, -.97), Vector3(-.97, 0, .25)), pl.ledge)
	if mg: mg.transform = mg.get_meta("home"); if act == "reload": _mag(mg, X)
	_arms(ct)
	flash_t -= dt; flash.visible = flash_t > 0; light.light_energy = lerpf(4.2, 1.7, Sfx.indoor) if flash_t > .012 else 0.0; var mz := X * (D.muzzle as Vector3); flash.global_transform = Transform3D(X.basis * Basis(Vector3.BACK, flash.rotation.z).scaled(flash.scale), mz) if flash.visible else flash.global_transform; light.global_position = mz + ct.basis * Vector3(0, .05, -.3)
	torch.global_transform = Transform3D(X.basis if act == "" and pull < .3 and spr < .3 else ct.basis.slerp(X.basis, .35), mz)

func _arms(ct: Transform3D) -> void: # shoulders follow the camera, the rest is IK
	rig.global_transform = Transform3D(ct.basis, ct * Vector3(0, -1.62, .10)); rig.begin(); var k := aim * .04; var low := (.05 + aim * .19) if kind == "pistol" else 0.0
	for s in [["Left", -.165, -.215 - k * .4, -.015 - k * 2.0], ["Right", .19, -.215 - k * .3, .06]]: var x := rig.bw(s[0] + "Arm"); rig.setw(s[0] + "Arm", Transform3D(x.basis, ct * Vector3(s[1] * (1.0 + low), s[2] - low, s[3])))
	rig.hands()

func _reload(left: Array, _d: Dictionary) -> Array:
	var X := gun.global_transform; var ct := pl.cam.global_transform; var L: Transform3D = X * (rig.hold.Left as Transform3D); var ri := kind == "rifle"
	var home: Transform3D = Guns.grip(false, Vector3(0, -.125, -.075), -.15, .30, 0, .040, .095) if ri else Guns.grip(false, Vector3(0, -.085, .045), .1, .9, 0, .035, .09); var well := X * home; var down := X * Transform3D(home.basis, home.origin + (Vector3(-.03, -.20, -.02) if ri else Vector3(-.02, -.16, .03))); var vest := ct * Transform3D(Basis(Vector3.RIGHT, -.7) * home.basis, Vector3(-.17, -.52, -.12))
	left.append_array([[0.0, L], [.13, well], [.19, well], [.30, down], [.42, vest], [.50, vest], [.63, down], [.72, well], [.77, well]])
	if act_empty: var bc := X * (Guns.grip(false, Vector3(-.03, .012, -.02), -.9, .1, .2, .03, .155) if ri else Guns.grip(false, Vector3(0, .085, .05), -.6, .4, -1.2, .05, .12)); left.append_array([[.84, bc], [.88, bc], [1.0, L]])
	else: left.append([1.0, L])
	if cue(.17, "mag_out"): pl.mag_event("out")
	if cue(.71, "mag_in"): pl.mag_event("in")
	if act_empty and cue(.86, "bolt_fwd"): bolt_hold = false; pl.mag_event("bolt")
	if cue(.02, "cloth", -14): pass
	var k := hump(act_t, 0, .14, .78, .98); var pl_ := hump(act_t, .17, .24, .26, .36); var ins := hump(act_t, .69, .72, .735, .80); var bt := hump(act_t, .84, .87, .88, .95) if act_empty else 0.0
	return [(Vector3(-.055, .125, -.055) if ri else Vector3(-.03, .075, .02)) * k + Vector3(0, -.018, 0) * pl_ + Vector3(0, .022, 0) * ins, (Vector3(.36, .30, -.66) if ri else Vector3(.42, .22, -.40)) * k + Vector3(-.05, 0, .05) * pl_ + Vector3(.06, 0, -.03) * ins + Vector3(.02, -.08, .06) * bt]

func _mag(m: MeshInstance3D, X: Transform3D) -> void:
	var h: Transform3D = m.get_meta("home"); m.visible = true
	if act_t < .19: return
	if act_t < .30: m.global_transform = (rig.left_to * _in_hand(X, m)) if not act_empty else m.global_transform; m.visible = not act_empty or act_t < .20
	elif act_t < .46: m.visible = not act_empty and act_t < .36; m.global_transform = rig.left_to * _in_hand(X, m)
	elif act_t < .72: m.global_transform = rig.left_to * _in_hand(X, m)
	else: m.transform = h
func _in_hand(_x: Transform3D, m: MeshInstance3D) -> Transform3D:
	var home: Transform3D = Guns.grip(false, Vector3(0, -.125, -.075), -.15, .30, 0, .040, .095) if kind == "rifle" else Guns.grip(false, Vector3(0, -.085, .045), .1, .9, 0, .035, .09); return home.affine_inverse() * (m.get_meta("home") as Transform3D)

func _obstacle(dt: float, D: Dictionary) -> void:
	var c := pl.cam.global_transform; var L: float = D.len; var sp := pl.get_world_3d().direct_space_state; var q := PhysicsRayQueryParameters3D.create(c.origin, c.origin - c.basis.z * L, 1 | 4 | 2, [pl.get_rid()]); var h := sp.intersect_ray(q); var w := 0.0
	if h: w = clampf((L - c.origin.distance_to(h.position)) / .42, 0, 1)
	pull = move_toward(pull, w, dt * 5.0)
