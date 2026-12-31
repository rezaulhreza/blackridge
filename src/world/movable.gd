class_name Movable
extends RigidBody3D
## Physical prop. With hp it breaks into the pre-fractured pieces made in Blender.

var hp := 0.0
var frac := ""
var kind := "wood"
var loud := 0.0
var broken := false

static func make(n: String, k: String, m: float, health := 0.0, only := "", vis := 70.0) -> Movable:
	var b := Movable.new(); b.kind = k; b.mass = m; b.hp = health; b.frac = n + "_frac" if health > 0 else ""
	var v := Props.visual(n, only); b.add_child(v); var bb := Props.bounds(v)
	if n.to_lower().begins_with("barrel"):
		var c := CollisionShape3D.new(); var s := CylinderShape3D.new(); s.radius = bb.size.x * .49; s.height = bb.size.y; c.shape = s; c.position = bb.get_center(); b.add_child(c)
	else: b.add_child(Props.box_shape(bb, .94))
	for q in v.find_children("*", "MeshInstance3D", true, false): q.visibility_range_end = vis
	b.collision_layer = 4; b.collision_mask = 1 | 2 | 4 | 16; b.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; b.center_of_mass = bb.get_center() - Vector3(0, bb.size.y * .12, 0)
	b.can_sleep = true; b.sleeping = true; b.contact_monitor = true; b.max_contacts_reported = 1; b.set_meta("mat", k); b.set_meta("bb", bb); b.continuous_cd = m < 6; b.linear_damp = .1; b.angular_damp = .4
	var pm := PhysicsMaterial.new(); pm.friction = .7; pm.bounce = .08; b.physics_material_override = pm
	b.body_entered.connect(b._bump); return b

func _bump(_o: Node) -> void:
	var v := linear_velocity.length()
	if v < 1.1 or Time.get_ticks_msec() < loud: return
	loud = Time.get_ticks_msec() + 180; Sfx.at("prop" if kind != "metal" else "hit_metal", global_position, -14 + minf(v, 6) * 1.6, .7 if kind != "metal" else .8)

func hit(p: Vector3, dir: Vector3, dmg: float, _by = null) -> void:
	sleeping = false; apply_impulse(dir * minf(dmg * .10, 9.0), p - global_position)
	if hp <= 0 or broken: return
	hp -= dmg
	if hp <= 0: shatter(p, dir, dmg)

func shatter(p: Vector3, dir: Vector3, dmg: float) -> void:
	broken = true; Sfx.at("wood_break", global_position, 0); FX.dust(p, Vector3.UP, Color(.5, .42, .32), 1.0)
	var s := Props.scene(frac)
	if s:
		var v: Node3D = s.instantiate(); var i := 0
		for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
			var x := global_transform * m.transform; m.get_parent().remove_child(m); m.owner = null; m.transform = Transform3D()
			FX.debris(m, x, linear_velocity + dir * randf_range(.4, 1.6) * minf(dmg / 40.0, 3.0) + Vector3(randf_range(-.8, .8), randf_range(.2, 1.4), randf_range(-.8, .8)), maxf(.4, mass / 9.0)); i += 1
		v.free()
	queue_free()
