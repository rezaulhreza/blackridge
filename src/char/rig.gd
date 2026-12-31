class_name Rig
extends Node3D
## Soldier body: samples walk and run by phase, turns the legs to the travel direction, bends for stance, aims the
## spine, plants the feet and puts both hands on whatever weapon is held. The owner drives it through the fields below.

const SRC := "res://assets/chars/soldier.glb"
const B := "mixamorig_"
const LOWER := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
static var clips := {}      # name -> {len, tracks: {bone: track}, hip, shift, anim}
static var parts := {}      # split meshes
static var mats := {}

var skel: Skeleton3D
var id := {}
var gun: Node3D
var hold := {}              # grip transforms in gun space
var meshes := {}
# --- drive
var vel := Vector3.ZERO     # world velocity
var aim := Vector3.FORWARD  # world aim direction
var stance := 0.0           # 0 stand, 1 crouch, 2 prone
var ready_ := 1.0           # 0 low carry, 1 shouldered
var sprint := 0.0
var lean := 0.0
var ground := Callable()    # (x, z) -> height, optional
var left_free := 0.0        # 1 takes the left hand off the weapon
var left_to := Transform3D()
var right_free := 0.0
var right_to := Transform3D()
var recoil := 0.0
var kick := Vector3.ZERO    # spring rotation from impacts, world axis * angle
var kick_v := Vector3.ZERO
var limp := 0.0
var fatigue := 0.0
# --- state
var phase := 0.0
var speed := 0.0
var legs := 0.0
var crouch := 0.0
var body_yaw := 0.0
var foot_y := [0.0, 0.0]
var t := 0.0
var first := true
var rests := {}
var hinge := {}

static func load_clips(sk: Skeleton3D, ap: AnimationPlayer, to_rig: Basis) -> void:
	for n in ["Idle", "Walk", "Run"]:
		var a := ap.get_animation(n); var tr := {}; var hip := -1
		for i in a.get_track_count():
			var bn := a.track_get_path(i).get_concatenated_subnames().trim_prefix(B)
			if a.track_get_type(i) == Animation.TYPE_ROTATION_3D and bn in LOWER: tr[bn] = i
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and bn == "Hips": hip = i
		clips[n] = {a = a, len = a.length, tr = tr, hip = hip, shift = 0.0}
	# phase zero is the moment the left foot is furthest forward, so walk and run blend in step
	for n in ["Walk", "Run"]:
		var best := -1e9; var c: Dictionary = clips[n]
		for k in 48:
			var ph := k / 48.0; var d := -(to_rig * (_foot(sk, c, ph, "Left") - _foot(sk, c, ph, "Right"))).z
			if d > best: best = d; c.shift = ph
		c.stride = best * 2.0

static func _foot(sk: Skeleton3D, c: Dictionary, ph: float, s: String) -> Vector3:
	var x := Transform3D(Basis(c.a.rotation_track_interpolate(c.tr.Hips, ph * c.len)), Vector3.ZERO)
	for b in ["UpLeg", "Leg", "Foot"]: var i := sk.find_bone(B + s + b); x = x * Transform3D(Basis(c.a.rotation_track_interpolate(c.tr[s + b], ph * c.len)), sk.get_bone_rest(i).origin)
	return x.origin

static var scene: PackedScene
func setup(uniform: String, split := false) -> void:
	if scene == null: scene = load(SRC) # kept, so a later squad never waits for the disk
	var src: Node3D = scene.instantiate(); add_child(src); skel = src.find_children("*", "Skeleton3D", true, false)[0]; var ap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	if clips.is_empty(): load_clips(skel, ap, transform_in_rig().basis)
	ap.free()
	for i in skel.get_bone_count(): id[skel.get_bone_name(i).trim_prefix(B)] = i
	var mt := material(uniform); var n := 0
	for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		m.material_override = mt if not String(m.name).to_lower().contains("visor") else visor(); m.custom_aabb = AABB(Vector3(-160, -160, -40), Vector3(320, 320, 280)); meshes["visor" if String(m.name).to_lower().contains("visor") else "body"] = m; n += 1
	if split:
		if parts.is_empty(): parts = split_mesh(meshes.body, skel)
		for k in parts: var mi := MeshInstance3D.new(); mi.mesh = parts[k]; mi.skin = meshes.body.skin; meshes.body.get_parent().add_child(mi); mi.skeleton = meshes.body.skeleton; mi.material_override = mt; mi.custom_aabb = meshes.body.custom_aabb; meshes[k] = mi
	for s in ["Left", "Right"]: # anatomical hinge axes measured once from the rest pose
		_hinge(s + "Arm", s + "ForeArm", Vector3(0, 0, -1)); _hinge(s + "ForeArm", s + "Hand", Vector3(0, 0, -1)); _hinge(s + "UpLeg", s + "Leg", Vector3(0, 0, -1)); _hinge(s + "Leg", s + "Foot", Vector3(0, 0, -1))

func _hinge(a: String, b: String, front: Vector3) -> void:
	var ga := _rest(a); var gb := _rest(b); var y := (gb.origin - ga.origin).normalized(); var x := y.cross(front).normalized(); var z := x.cross(y); hinge[a] = (Basis(x, y, z).inverse() * ga.basis).orthonormalized()
func _rest(n: String) -> Transform3D: # rest pose in rig space (metres)
	var x := transform_in_rig() * skel.get_bone_global_rest(id[n]); return Transform3D(x.basis.orthonormalized(), x.origin)
func transform_in_rig() -> Transform3D:
	var x := Transform3D(); var q: Node = skel
	while q != self: x = (q as Node3D).transform * x; q = q.get_parent()
	return x

static func material(u: String) -> Material:
	if mats.has(u): return mats[u]
	var src: BaseMaterial3D = null; var s: Node = load(SRC).instantiate()
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): if not String(m.name).to_lower().contains("visor"): src = m.mesh.surface_get_material(0)
	s.free(); var d: StandardMaterial3D = src.duplicate(); var p := "res://assets/gen/uni_%s.png" % u; if ResourceLoader.exists(p): d.albedo_texture = load(p)
	d.metallic = 0.0; d.metallic_texture = null; d.roughness = .86; d.roughness_texture = null; d.metallic_specular = .32; d.emission_enabled = false
	mats[u] = d; return d
static func visor() -> Material:
	if not mats.has("visor"): var m := StandardMaterial3D.new(); m.albedo_color = Color(.03, .035, .035); m.roughness = .12; m.metallic_specular = .7; mats["visor"] = m
	return mats["visor"]

## Triangles go to arms, head or body by the bone that owns most of their weight.
static func split_mesh(m: MeshInstance3D, sk: Skeleton3D) -> Dictionary:
	var a := m.mesh.surface_get_arrays(0); var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var vc: int = a[Mesh.ARRAY_VERTEX].size(); var st := bo.size() / vc; var own := PackedByteArray(); own.resize(vc)
	for v in vc:
		var arm := 0.0; var head := 0.0
		for k in st:
			var b := m.skin.get_bind_name(bo[v * st + k]); if b == "": b = sk.get_bone_name(m.skin.get_bind_bone(bo[v * st + k]))
			if b.contains("Arm") or b.contains("Hand"): arm += we[v * st + k]
			elif b.contains("Head") or b.contains("Neck"): head += we[v * st + k]
		own[v] = 1 if arm > .5 else (2 if head > .5 else 0)
	var out := {arms = PackedInt32Array(), torso = PackedInt32Array(), head = PackedInt32Array()}
	for i in range(0, ix.size(), 3):
		var o := [own[ix[i]], own[ix[i + 1]], own[ix[i + 2]]]; var k := "torso"
		if o.count(1) >= 1: k = "arms"
		if o.count(2) >= 1: k = "head"
		out[k].append_array([ix[i], ix[i + 1], ix[i + 2]])
	var res := {}
	for k in out:
		var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = out[k]
		for c in 4: b[Mesh.ARRAY_CUSTOM0 + c] = null
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if st == 8 else 0); res[k] = am
	return res

# ------------------------------------------------------------------ bone helpers in world space
var _s := Transform3D(); var _si := Transform3D(); var _k := 1.0
func begin() -> void: _s = skel.global_transform; _si = _s.affine_inverse(); _k = _s.basis.get_scale().x
func bw(n: String) -> Transform3D: var x := _s * skel.get_bone_global_pose(id[n]); return Transform3D(x.basis.orthonormalized(), x.origin)
func setw(n: String, x: Transform3D) -> void: skel.set_bone_global_pose(id[n], _si * Transform3D(x.basis.scaled_local(Vector3.ONE * _k), x.origin))
func turn(n: String, q: Quaternion) -> void: var x := bw(n); setw(n, Transform3D(Basis(q) * x.basis, x.origin))

## Two-bone reach. The bend stays in the plane of the pole, and each segment keeps its measured hinge axis, so elbows and knees only fold the way they can.
func reach(a: String, b: String, c: String, to: Vector3, pole: Vector3) -> void:
	var A := bw(a).origin; var l1 := A.distance_to(bw(b).origin); var l2 := bw(b).origin.distance_to(bw(c).origin); var d := to - A; var L := clampf(d.length(), absf(l1 - l2) + .02, (l1 + l2) * .998); var dn := d.normalized()
	var side := (pole - A); side = (side - dn * side.dot(dn)).normalized(); var ca := clampf((l1 * l1 + L * L - l2 * l2) / (2.0 * l1 * L), -1, 1); var E := A + dn * l1 * ca + side * l1 * sqrt(1.0 - ca * ca); var C := A + dn * L
	setw(a, Transform3D(_seg(E - A, C - A, side, a), A)); setw(b, Transform3D(_seg(C - E, C - A, side, b), E))
func _seg(y: Vector3, line: Vector3, side: Vector3, n: String) -> Basis:
	y = y.normalized(); var f := -side if n.contains("Arm") else side; var x := y.cross(f).normalized(); if x.length_squared() < .5: x = line.cross(f).normalized()
	return Basis(x, y, x.cross(y)) * hinge[n]

func fingers(s: String, curl: Array, thumb := Vector3(.35, .2, .3)) -> void: # curl: index, middle, ring, pinky in 0..1
	var i := 0
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for k in 3:
			if not id.has(s + "Hand" + f + str(k + 1)): continue
			var q := id[s + "Hand" + f + str(k + 1)] as int; skel.set_bone_pose_rotation(q, skel.get_bone_rest(q).basis.get_rotation_quaternion() * Quaternion(Vector3.BACK, curl[i] * [1.15, 1.55, 1.0][k]))
		i += 1
	for k in 3:
		if not id.has(s + "HandThumb" + str(k + 1)): continue
		var q := id[s + "HandThumb" + str(k + 1)] as int; var sg := 1.0 if s == "Right" else -1.0; skel.set_bone_pose_rotation(q, skel.get_bone_rest(q).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(thumb.x * sg * [1, .4, .3][k], thumb.y * sg * [1, 0, 0][k], thumb.z * [.6, 1, 1][k])))

func hands() -> void: # both hands onto the weapon grips, forearms take half of the wrist roll
	if gun == null: return
	var g := gun.global_transform; var c := bw("Spine2"); var up := c.basis.y
	for s in ["Right", "Left"]:
		var h: Transform3D = g * (hold[s] as Transform3D); if s == "Left" and left_free > 0: h = h.interpolate_with(left_to, smoothstep(0, 1, left_free))
		if s == "Right" and right_free > 0: h = h.interpolate_with(right_to, smoothstep(0, 1, right_free))
		var sh := bw(s + "Arm").origin; var sd := 1.0 if s == "Right" else -1.0; var rt := global_basis.x
		if s == "Left" and left_free < .01: # slide back along the fore-end when the arm is too short
			var rch := .462; var gz := g.basis.z.normalized(); var k := 0
			while sh.distance_to(h.origin) > rch and k < 12: h.origin += gz * .015; k += 1
		reach(s + "Arm", s + "ForeArm", s + "Hand", h.origin, sh + rt * sd * (.30 if s == "Right" else .16) - up * .55 - global_basis.z * -.1)
		_wrist(s, h.basis.orthonormalized())
func _wrist(s: String, hb: Basis) -> void:
	var f := bw(s + "ForeArm"); var h := bw(s + "Hand"); var y := f.basis.y
	var a := h.basis.x - y * h.basis.x.dot(y); var b := hb.x - y * hb.x.dot(y)
	if a.length() > .1 and b.length() > .1: var w := a.normalized().signed_angle_to(b.normalized(), y); setw(s + "ForeArm", Transform3D(Basis(y, w * .55) * f.basis, f.origin))
	setw(s + "Hand", Transform3D(hb, bw(s + "Hand").origin))

# ------------------------------------------------------------------ pose
func _sample(n: String, ph: float, w: float, acc: Dictionary) -> Vector3:
	var c: Dictionary = clips[n]; var tt := fposmod(ph + c.shift, 1.0) * float(c.len); var a: Animation = c.a
	for b in c.tr:
		var q := a.rotation_track_interpolate(c.tr[b], tt)
		if acc.has(b): acc[b][1] += w; acc[b][0] = (acc[b][0] as Quaternion).slerp(q, w / acc[b][1])
		else: acc[b] = [q, w]
	return a.position_track_interpolate(c.hip, tt) * w

func update(dt: float) -> void:
	t += dt; var flat := Vector3(vel.x, 0, vel.z); var v := flat.length(); speed = lerpf(speed, v, 1.0 - exp(-dt * 9)); crouch = lerpf(crouch, stance, 1.0 - exp(-dt * (7 if stance < 1.5 and crouch < 1.4 else 3.6)))
	var fwd := Vector3(aim.x, 0, aim.z).normalized(); if fwd.length() < .5: fwd = -global_basis.z
	var yaw := atan2(-fwd.x, -fwd.z); var rel := 0.0; var rev := 1.0
	if v > .25: # legs follow travel, walking backwards rather than turning round
		rel = wrapf(atan2(-flat.x, -flat.z) - yaw, -PI, PI)
		if absf(rel) > 1.9: rel = wrapf(rel + PI, -PI, PI); rev = -1.0
	legs = lerp_angle(legs, clampf(rel, -1.35, 1.35), 1.0 - exp(-dt * 7)); body_yaw = yaw
	var acc := {}; var run := smoothstep(2.4, 4.4, speed); var mv := smoothstep(.12, .9, speed); var stride: float = lerpf(clips.Walk.stride, clips.Run.stride * 1.35, run); phase = fposmod(phase + rev * speed * dt / maxf(stride, .4), 1.0)
	var hip := _sample("Idle", t / clips.Idle.len, 1.0 - mv, acc) if mv < .999 else Vector3.ZERO
	if mv > .001: hip += _sample("Walk", phase, mv * (1.0 - run), acc) if run < .999 else Vector3.ZERO; hip += _sample("Run", phase, mv * run, acc) if run > .001 else Vector3.ZERO
	for b in acc: skel.set_bone_pose_rotation(id[b], acc[b][0])
	skel.set_bone_pose_position(id.Hips, hip); begin()
	var up := Vector3.UP; var base := global_position; var cr := clampf(crouch, 0, 1); var pr := clampf(crouch - 1, 0, 1)
	var H := bw("Hips"); var feet := [bw("LeftFoot"), bw("RightFoot")]; var turn_l := Basis(up, legs + yaw - global_rotation.y)
	for i in 2: feet[i] = Transform3D(turn_l * feet[i].basis, base + turn_l * (feet[i].origin - base))
	var hb := turn_l * H.basis; var ho := base + turn_l * (H.origin - base)
	if pr > .001: _prone(pr, cr, fwd, hb, ho, feet); return
	# crouch lowers the pelvis and pushes it back over the heels while the feet stay where the stride puts them
	var drop := cr * (.40 - .12 * mv); ho += up * -drop - fwd * cr * .10
	var side := fwd.cross(up); ho += side * (lean * .10) + side * sin(phase * TAU) * limp * .04 - up * absf(sin(phase * PI)) * limp * .05
	hb = Basis(side, -cr * .32 - run * .06) * hb; setw("Hips", Transform3D(hb, ho))
	for i in 2:
		var s: String = ["Left", "Right"][i]; var f: Transform3D = feet[i]; var g := base.y
		if ground.is_valid(): g = ground.call(f.origin.x, f.origin.z)
		foot_y[i] = g - base.y if first else lerpf(foot_y[i], clampf(g - base.y, -.35, .35), 1.0 - exp(-dt * 16)); f.origin.y += foot_y[i]
		if mv < .5 and cr > .3: f.origin += fwd * ((.20 if i == 0 else -.24) * cr * (1.0 - mv)) # staggered crouch, one knee low
		reach(s + "UpLeg", s + "Leg", s + "Foot", f.origin, bw(s + "UpLeg").origin + fwd * 1.0 + side * (-.16 if i == 0 else .16) * (1.0 + cr)); setw(s + "Foot", Transform3D(f.basis, bw(s + "Foot").origin))
	var low := minf(foot_y[0], foot_y[1]); if low < -.02: pass
	# spine: undo the leg turn, blade the shoulders to the weapon, then share the aim pitch over three joints
	var pitch := asin(clampf(aim.normalized().y, -.95, .95)); var blade := -.50 * ready_ * (1.0 - sprint); var un := -legs + blade
	var bend := pitch * .85 + cr * .26 - .10 * ready_ + run * .02 - fatigue * .18; var j := 0
	for b in ["Spine", "Spine1", "Spine2"]:
		var w: float = [.28, .34, .38][j]; j += 1; var sq := Quaternion(up, un * w) * Quaternion(side, bend * w) * Quaternion(fwd, -lean * .34 * w)
		turn(b, sq)
	_kick(dt)
	turn("Neck", Quaternion(up, -blade * .5) * Quaternion(side, pitch * .1)); turn("Head", Quaternion(up, -blade * .42) * Quaternion(side, pitch * .12 - .10 * ready_) * Quaternion(fwd, -.16 * ready_ * (1.0 - sprint)))
	_weapon(dt, fwd, side, pitch); hands(); first = false

func _kick(dt: float) -> void: # damped spring: impacts twist the torso and it recovers
	kick_v += (-kick * 90.0 - kick_v * 11.0) * dt; kick += kick_v * dt; var l := kick.length()
	if l > .002: for b in ["Spine", "Spine2"]: turn(b, Quaternion(kick / l, minf(l, .7) * .5))

func _weapon(_dt: float, fwd: Vector3, side: Vector3, _pitch: float) -> void:
	if gun == null: return
	var ab := Basis.looking_at(aim.normalized(), Vector3.UP); var r := smoothstep(0, 1, ready_); var sh := bw("RightArm").origin; var ln: float = hold.get("butt", .335)
	var up_x := Transform3D(ab, sh + ab * Vector3(-.055, .035 + float(hold.get("rise", 0.0)) + .008 * sin(t * 1.7), -.045) - ab * Vector3(0, .02, ln) + ab.z * recoil * .035)
	var lb := Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)) * Basis.from_euler(Vector3(-.62, .62, .0)); var bob := sin(phase * TAU) * .02 * smoothstep(.5, 4, speed)
	var low := Transform3D(lb, sh + side * -.10 - Vector3.UP * (.20 + bob) + fwd * .10 - lb * Vector3(0, .02, ln * .72))
	if sprint > .01: var sb := Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)) * Basis.from_euler(Vector3(.25, 1.05, .15)); low = low.interpolate_with(Transform3D(sb, sh + side * -.14 - Vector3.UP * (.19 + bob * 1.6) + fwd * .20 - sb * Vector3(0, .02, ln * .60)), sprint)
	gun.global_transform = low.interpolate_with(up_x, r * (1.0 - sprint))

func _prone(pr: float, cr: float, fwd: Vector3, hb: Basis, ho: Vector3, feet: Array) -> void:
	var up := Vector3.UP; var side := fwd.cross(up); var base := global_position; var slope := 0.0
	if ground.is_valid(): slope = atan2(ground.call(base.x + fwd.x * .8, base.z + fwd.z * .8) - ground.call(base.x - fwd.x * .8, base.z - fwd.z * .8), 1.6)
	var e := smoothstep(0, 1, pr); var flat := Basis(side, -PI * .5 * e * .97 + slope * e) * hb; var hp := ho.lerp(base + up * .17 - fwd * .28, e) - up * (.40 * cr * (1.0 - e)); setw("Hips", Transform3D(flat, hp)); var crawl := smoothstep(.1, .8, speed) * e
	for i in 2:
		var s: String = ["Left", "Right"][i]; var sg := -1.0 if i == 0 else 1.0; var ph := sin(phase * TAU + (0.0 if i == 0 else PI)); var tgt: Vector3 = (feet[i] as Transform3D).origin.lerp(hp - fwd * (.80 - crawl * maxf(ph, 0) * .22) + side * sg * (.20 + crawl * maxf(ph, 0) * .12) - up * .08, e)
		if ground.is_valid(): tgt.y = lerpf(tgt.y, ground.call(tgt.x, tgt.z) + .07, e)
		reach(s + "UpLeg", s + "Leg", s + "Foot", tgt, bw(s + "UpLeg").origin + (fwd * (1.0 - e) + side * sg * e * .9 - up * e * .5)); var fb: Basis = (feet[i] as Transform3D).basis; setw(s + "Foot", Transform3D(Basis(side, -1.45 * e) * fb, bw(s + "Foot").origin))
	var pitch := asin(clampf(aim.normalized().y, -.9, .9)); var lift := (.52 + pitch * .7 - slope) * e; var j := 0
	for b in ["Spine", "Spine1", "Spine2"]: turn(b, Quaternion(up, -legs * [.28, .34, .38][j]) * Quaternion(side, lift * [.28, .34, .38][j])); j += 1
	_kick(.016); turn("Neck", Quaternion(side, .42 * e)); turn("Head", Quaternion(side, .48 * e)); _weapon(0, fwd, side, pitch); hands(); first = false

func impact(dir: Vector3, power: float) -> void: kick_v += Vector3.UP.cross(dir).normalized() * power + Vector3.UP * randf_range(-.5, .5) * power
func eye() -> Vector3: begin(); var h := bw("Head"); return h.origin + h.basis.y * .10
func part(n: String) -> Vector3: begin(); return bw(n).origin
