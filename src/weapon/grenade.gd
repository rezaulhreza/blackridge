class_name Grenade
extends RigidBody3D
## Fragmentation grenade: bounces, rolls, warns soldiers nearby, then bursts.
var fuse := 3.6
var by: Node3D
var warned := false
static func toss(p: Vector3, v: Vector3, who: Node3D, f := 3.6) -> Grenade:
	var g := Grenade.new(); g.add_to_group("live_frags"); g.by = who; g.fuse = f; g.mass = .4; g.collision_layer = 16; g.collision_mask = 1 | 4 | 32; g.continuous_cd = true; var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = .034; c.shape = s; g.add_child(c); g.add_child(model())
	var pm := PhysicsMaterial.new(); pm.bounce = .32; pm.friction = .7; g.physics_material_override = pm; g.angular_damp = 2.5; g.contact_monitor = true; g.max_contacts_reported = 1; g.body_entered.connect(g._bump)
	Game.world.dyn.add_child(g); g.global_position = p; g.linear_velocity = v; g.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9)); return g
static func model() -> Node3D:
	var v := Props.visual("ordnance")
	for m in v.find_children("*", "MeshInstance3D", true, false): if not String(m.name).begins_with("grenade"): m.free()
	v.rotation.x = PI * .5; return v
func _bump(o: Node) -> void:
	if o.has_method("hit") and o is Glass: o.hit(global_position, linear_velocity.normalized(), 4, by); return
	if linear_velocity.length() > .8: Sfx.at("bounce", global_position, -4, 1.0, 40)
	Game.noise(global_position, 9, by)
func _physics_process(dt: float) -> void:
	fuse -= dt
	if not warned and fuse < 2.6: warned = true; get_tree().call_group("soldiers", "grenade_near", self)
	if fuse <= 0: FX.explode(global_position + Vector3(0, .1, 0), 8.5, 150, by); queue_free()
