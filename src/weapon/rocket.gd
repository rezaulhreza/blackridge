class_name Rocket
extends Node3D
## Shoulder-launched rocket: soft launch, motor lights after 11 m, smoke trail, impact fuse.
var v := Vector3.ZERO
var by: Node3D
var age := 0.0
var trail: GPUParticles3D
var snd: AudioStreamPlayer3D
static func launch(p: Vector3, dir: Vector3, who: Node3D) -> void:
	var r := Rocket.new(); r.by = who; r.v = dir * 62.0; var m := Props.visual("ordnance")
	for x in m.find_children("*", "MeshInstance3D", true, false): if not String(x.name).begins_with("rocket"): x.free()
	r.add_child(m); m.position.z = .5; Game.world.dyn.add_child(r); r.global_transform = Transform3D(Basis.looking_at(dir), p)
	r.trail = FX._make({tex = "smoke", n = 60, life = 1.6, v = [.2, .8], sp = 30, g = .2, s = [.18, .95], col = Color(.70, .69, .66, .42), damp = 1.0}, true); r.trail.reparent(r, false); r.trail.position = Vector3(0, 0, .4); r.trail.emitting = true; FX.puff(p - dir * .9, -dir, "back"); Sfx.boom(p)
	r.snd = AudioStreamPlayer3D.new(); r.snd.stream = Sfx.loop("fire"); r.snd.pitch_scale = 2.1; r.snd.volume_db = 9; r.snd.unit_size = 12; r.snd.bus = "World"; r.add_child(r.snd); r.snd.play()
func _physics_process(dt: float) -> void:
	age += dt; if age > .16: v += v.normalized() * 260.0 * dt * (1.0 if v.length() < 150 else 0.0)
	v.y -= 3.0 * dt; v += Vector3(sin(age * 9) * .8, cos(age * 7) * .6, 0) * dt * 8.0; var a := global_position; var e := a + v * dt; var ex: Array[RID] = []; if by is CollisionObject3D and is_instance_valid(by): ex.append(by.get_rid())
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, e, 1 | 2 | 4 | 32, ex)); look_at_from_position(e, e + v)
	if h or age > 5:
		var p: Vector3 = h.position + h.normal * .2 if h else e; FX.explode(p, 7.5, 170, by); trail.emitting = false; trail.reparent(Game.world.dyn); var tr := trail; get_tree().create_timer(2).timeout.connect(func(): if is_instance_valid(tr): tr.queue_free()); queue_free()
