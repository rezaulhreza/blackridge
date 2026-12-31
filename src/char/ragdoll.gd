class_name Ragdoll
extends Node3D
## Active ragdoll. Bodies are jointed in the rest pose so limits are anatomical, then moved to the live pose.
## Muscle tone holds that pose for a moment and drains away, so a man folds at the knees instead of switching off.

# name: [bone, tip bone, radius, mass, parent, joint]
const DEF := {
	"pelvis": ["Hips", "Spine1", .125, 15.0, "", ""], "chest": ["Spine2", "Neck", .150, 24.0, "pelvis", "spine"], "head": ["Head", "", .105, 5.0, "chest", "neck"],
	"l_arm": ["LeftArm", "LeftForeArm", .050, 2.6, "chest", "shoulder"], "l_fore": ["LeftForeArm", "LeftHand", .042, 1.9, "l_arm", "elbow"], "r_arm": ["RightArm", "RightForeArm", .050, 2.6, "chest", "shoulder"], "r_fore": ["RightForeArm", "RightHand", .042, 1.9, "r_arm", "elbow"],
	"l_leg": ["LeftUpLeg", "LeftLeg", .078, 8.0, "pelvis", "hip"], "l_shin": ["LeftLeg", "LeftFoot", .056, 4.4, "l_leg", "knee"], "r_leg": ["RightUpLeg", "RightLeg", .078, 8.0, "pelvis", "hip"], "r_shin": ["RightLeg", "RightFoot", .056, 4.4, "r_leg", "knee"]}
var rig: Rig
var b := {}
var off := {}
var rel := {}
var tone := 1.0
var fade := 1.1
var age := 0.0
var still := 0.0
var settled := false
var keep := false # knockdown: stay simulated until the owner takes over

func start(r: Rig, vel: Vector3, at: String, imp: Vector3, tone_time := 1.1) -> void:
	rig = r; fade = tone_time; rig.begin(); var live := {}; var rest := {}; var base := rig.global_transform; base.basis = Basis(Vector3.UP, rig.body_yaw)
	for n in DEF: live[n] = rig.bw(DEF[n][0]); rest[n] = base * rig._rest(DEF[n][0])
	for n in DEF:
		var d: Array = DEF[n]; var o := RigidBody3D.new(); o.collision_layer = 16; o.collision_mask = 1 | 4; o.mass = d[3]; o.linear_damp = .12; o.angular_damp = 1.6; o.set_meta("mat", "flesh"); o.can_sleep = true; var pm := PhysicsMaterial.new(); pm.friction = .85; pm.bounce = .02; o.physics_material_override = pm; o.continuous_cd = n in ["head", "pelvis"]
		var c := CollisionShape3D.new(); var L := .2
		if d[1] == "": var s := SphereShape3D.new(); s.radius = d[2]; c.shape = s; c.position = Vector3(0, .09, .02)
		else:
			var tip: Vector3 = rest[n].affine_inverse() * (base * rig._rest(d[1])).origin; L = tip.length()
			if n == "pelvis": var s := CapsuleShape3D.new(); s.radius = d[2]; s.height = .36; c.shape = s; c.transform = Transform3D(Basis(Vector3.BACK, PI * .5), Vector3(0, .02, 0))
			elif n == "chest": var s := BoxShape3D.new(); s.size = Vector3(.33, .34, .23); c.shape = s; c.position = tip * .35
			else: var s := CapsuleShape3D.new(); s.radius = d[2]; s.height = L + d[2] * (1.0 if not n.ends_with("fore") else 3.0); c.shape = s; c.transform = Transform3D(Basis(Quaternion(Vector3.UP, tip.normalized())), tip * (.5 if not n.ends_with("fore") else .72))
		o.add_child(c); add_child(o); o.global_transform = rest[n]; b[n] = o
	var fwd := -base.basis.z; var rt := base.basis.x
	for n in DEF:
		var d: Array = DEF[n]; if d[4] == "": continue
		var pos: Vector3 = rest[n].origin; var dir: Vector3 = (base * rig._rest(d[1])).origin - pos if d[1] != "" else Vector3.UP; dir = dir.normalized(); var j: Joint3D
		if d[5] in ["knee", "elbow"]:
			var h := HingeJoint3D.new(); h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true); h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(-4)); h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(140 if d[5] == "elbow" else 132)); j = h
			var bend := fwd if d[5] == "elbow" else -fwd; var ax := bend.cross(dir).normalized() # right-hand turn about ax carries dir toward bend with the sign Jolt uses
			add_child(j); j.global_transform = Transform3D(Basis(dir, ax.cross(dir), ax), pos)
		else:
			var g := Generic6DOFJoint3D.new(); j = g; var lim: Array = {"spine": [[-25, 25], [-25, 25], [-18, 48]], "neck": [[-50, 50], [-32, 32], [-35, 42]], "shoulder": [[-55, 55], [-85, 50], [-95, 60]], "hip": [[-28, 28], [-32, 32], [-22, 105]]}[d[5]]
			var ax := rt if d[5] != "shoulder" else Vector3.UP; ax = (ax - dir * ax.dot(dir)).normalized(); add_child(j); j.global_transform = Transform3D(Basis(dir, ax.cross(dir), ax), pos)
			for k in 3: var lo := deg_to_rad(lim[k][0]); var hi := deg_to_rad(lim[k][1]); var sg := 1.0; if d[5] == "hip" and k == 2: sg = 1.0
			for k in 3:
				var lo := deg_to_rad(lim[k][0]); var hi := deg_to_rad(lim[k][1])
				match k:
					0: g.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo); g.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)
					1: g.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo); g.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)
					2: g.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lo); g.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, hi)
		j.exclude_nodes_from_collision = true; j.node_a = j.get_path_to(b[d[4]]); j.node_b = j.get_path_to(b[n])
	for n in DEF: b[n].global_transform = live[n]; b[n].linear_velocity = vel * (1.0 if n != "l_shin" and n != "r_shin" else .6)
	for n in DEF: if DEF[n][4] != "": rel[n] = (live[DEF[n][4]].basis.inverse() * live[n].basis).get_rotation_quaternion()
	push(at, imp)

func push(at: String, imp: Vector3, p := Vector3.INF) -> void:
	wake(); var o: RigidBody3D = b.get(at, b.chest); o.apply_central_impulse(imp) if p == Vector3.INF else o.apply_impulse(imp, p - o.global_position)
func wake() -> void: # a settled body still reacts to later hits and blasts
	settled = false; still = 0.0; age = maxf(minf(age, 6.0), 0.0)
	for n in b: b[n].freeze = false
static func body_for(bone: String) -> String:
	if bone.begins_with("Head") or bone == "Neck": return "head"
	if bone.begins_with("Spine"): return "chest"
	if bone == "Hips": return "pelvis"
	var s := "l_" if bone.begins_with("Left") else "r_"; return s + ("fore" if bone.contains("ForeArm") or bone.contains("Hand") else ("arm" if bone.contains("Arm") else ("leg" if bone.contains("UpLeg") else "shin")))

func _physics_process(dt: float) -> void:
	if settled: return
	age += dt; tone = maxf(0.0, 1.0 - age / fade); var mx := 0.0
	if tone > 0:
		for n in rel:
			var o: RigidBody3D = b[n]; var p: RigidBody3D = b[DEF[n][4]]; var e: Quaternion = (p.global_basis.get_rotation_quaternion() * (rel[n] as Quaternion)) * o.global_basis.get_rotation_quaternion().inverse(); if e.w < 0: e = -e
			var a := e.get_angle(); if a < .02: continue
			var w := e.get_axis() * minf(a, 1.0) * 9.0; var k: float = tone * tone * (.30 if DEF[n][5] in ["hip", "knee"] else .45); o.angular_velocity = o.angular_velocity.lerp(p.angular_velocity + w, k)
	for n in b: mx = maxf(mx, b[n].linear_velocity.length())
	still = still + dt if mx < .12 else 0.0; _pose()
	if (still > .7 or age > 9.0) and not keep:
		settled = true
		for n in b: b[n].freeze = true
func _pose() -> void:
	rig.begin(); var h: Transform3D = b.pelvis.global_transform; var c: Transform3D = b.chest.global_transform; rig.setw("Hips", h.orthonormalized())
	var q0 := h.basis.get_rotation_quaternion(); var q1 := c.basis.get_rotation_quaternion(); var i := 1
	for s in ["Spine", "Spine1"]: var x := rig.bw(s); rig.setw(s, Transform3D(Basis(q0.slerp(q1, i / 3.0)), x.origin.lerp(h.origin.lerp(c.origin, i / 3.0), .5))); i += 1
	for n in ["chest", "head", "l_arm", "l_fore", "r_arm", "r_fore", "l_leg", "l_shin", "r_leg", "r_shin"]: var g: Transform3D = b[n].global_transform; rig.setw(DEF[n][0], g.orthonormalized())
func centre() -> Vector3: return b.pelvis.global_position
func face_up() -> bool: return b.chest.global_basis.z.y < 0.0
