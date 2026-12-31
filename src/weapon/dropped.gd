class_name Dropped
extends RigidBody3D
## A weapon left on the ground: falls, clatters, and can be searched for ammunition.
var kind := "rifle"
var used := false
func take(g: Node3D, v: Vector3, from: Vector3) -> void:
	var x := g.global_transform; var sp := Game.world.get_world_3d().direct_space_state
	for z in [-.6, 0.0, .3]: if sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, x * Vector3(0, 0, z), 1)): x.origin = from; break # never let go inside a wall
	if g.get_parent(): g.get_parent().remove_child(g)
	add_child(g); g.transform = Transform3D(); global_transform = Transform3D(x.basis.orthonormalized(), x.origin); collision_layer = 16; collision_mask = 1 | 4; mass = 3.4; continuous_cd = true; var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(.05, .16, .85) if kind != "launcher" else Vector3(.1, .14, 1.0); c.shape = b; c.position = Vector3(0, .0, -.1); add_child(c); linear_velocity = v; angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)); set_meta("mat", "metal"); add_to_group("use"); contact_monitor = true; max_contacts_reported = 1; body_entered.connect(func(_o): if linear_velocity.length() > .8: Sfx.at("bounce", global_position, -4, .6, 30))
func can_use() -> bool: var a: Array = Game.player.ammo.rifle; return not used and kind != "launcher" and a[1] < 210
func prompt() -> String: return "Take ammunition"
func use_by(p: Player) -> void:
	used = true; p.ammo.rifle[1] = mini(210, p.ammo.rifle[1] + randi_range(18, 30)); if randf() < .25: p.frags = mini(4, p.frags + 1)
	Sfx.ui("mag_in", -6); Sfx.ui("cloth", -8)
