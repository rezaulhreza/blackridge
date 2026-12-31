class_name Heli
extends Node3D
## Extraction helicopter: flies a path of points, banks into turns, flares, and beats the ground with its downwash.
var rotor: Node3D
var tail: Node3D
var spin := 26.0
var v := Vector3.ZERO
var to := Vector3.ZERO
var top := 40.0
var landing := false
var down := false
var snd: AudioStreamPlayer3D
var yaw := 0.0
var t := 0.0
static func make(p: Vector3) -> Heli:
	var o := Heli.new(); var m := Props.visual("heli"); o.add_child(m); Game.world.dyn.add_child(o); o.global_position = p; o.to = p
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		n.extra_cull_margin = 4; if n.name.begins_with("rotor"): o.rotor = n
		elif n.name.begins_with("tail_rotor"): o.tail = n
		else: var b := StaticBody3D.new(); b.set_meta("mat", "metal"); var c := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(2.4, 2.4, 6.5); c.shape = bx; c.position = Vector3(0, 2.1, -.8); b.add_child(c); o.add_child(b)
	o.snd = AudioStreamPlayer3D.new(); o.snd.stream = Sfx.loop("heli"); o.snd.unit_size = 30; o.snd.max_distance = 900; o.snd.volume_db = 7; o.snd.bus = "World"; o.add_child(o.snd); o.snd.play(); return o
func fly(p: Vector3, speed: float) -> void: to = p; top = speed; landing = false; down = false
func land(p: Vector3) -> void: to = p; top = 13; landing = true
func _physics_process(dt: float) -> void:
	t += dt; if rotor: rotor.rotate_object_local(Vector3.UP, spin * dt)
	if tail: tail.rotate_object_local(Vector3.RIGHT, spin * 2.4 * dt)
	if down: return
	var d := to - global_position; var flat := Vector3(d.x, 0, d.z); var L := flat.length(); var want := flat.normalized() * minf(top, L * .42 + .15)
	if landing: want.y = clampf(d.y * .5, -3.2, 3) if L < 7 else clampf((to.y + 13 - global_position.y) * .4, -5, 5)
	else: want.y = clampf(d.y * .4, -7, 7)
	var a := (want - v).limit_length(9.0 if not landing else 6.0); v += a * dt * 1.1; global_position += v * dt
	if v.length() > 3 and L > 9: yaw = lerp_angle(yaw, atan2(-v.x, -v.z), 1 - exp(-dt * 1.1))
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var r := Vector3(cos(yaw), 0, -sin(yaw)); var k := clampf(L / 25.0, 0, 1); rotation = Vector3(lerpf(rotation.x, clampf(-a.dot(f) * .03 - v.dot(f) * .004, -.22, .24) * k, dt * 1.6), yaw, lerpf(rotation.z, clampf(-a.dot(r) * .035, -.3, .3) * k, dt * 1.6))
	var g: float = Game.world.h(global_position.x, global_position.z); var hgt := global_position.y - g
	if hgt < 16 and fmod(t, .16) < dt: var an := randf() * TAU; FX.puff(Vector3(global_position.x + cos(an) * 5, g + .2, global_position.z + sin(an) * 5), Vector3(cos(an), .15, sin(an)), "dust")
	if landing and L < 1.2 and global_position.y <= to.y + .12: down = true; v = Vector3.ZERO; global_position.y = to.y; rotation.x = 0; rotation.z = 0; Sfx.at("body", global_position, 2)
