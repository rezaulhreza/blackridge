class_name Ballistics
extends RefCounted
## One bullet: passes glass, punches thin wood, resolves characters limb by limb.

static func fire(from: Vector3, dir: Vector3, dmg: float, by: Node3D, rng := 400.0) -> Vector3:
	var sp := by.get_world_3d().direct_space_state; var a := from; var ex: Array[RID] = []; if by is CollisionObject3D: ex.append(by.get_rid())
	var end := from + dir * rng; var pl := Game.player
	for i in 7:
		var q := PhysicsRayQueryParameters3D.create(a, end, 1 | 2 | 4 | 16 | 32, ex); var h := sp.intersect_ray(q)
		if h.is_empty(): _near(from, end, by, pl); return end
		var o: Node3D = h.collider; var p: Vector3 = h.position
		if o is Soldier:
			var r: Dictionary = o.trace(from, dir)
			if r.is_empty(): ex.append(o.get_rid()); continue
			o.hit_part(r.part, r.pos, dir, dmg, by); FX.impact(r.pos, -dir, "flesh", o, dir); _near(from, r.pos, by, pl); return r.pos
		if o is Player: o.hit(p, dir, dmg, by); return p
		var mat: String = o.get_meta("mat", "concrete"); if mat == "none": ex.append(o.get_rid()); continue
		if o.has_method("hit"): o.hit(p, dir, dmg, by)
		elif o.get_parent() is Ragdoll: o.get_parent().wake(); o.apply_impulse(dir * minf(dmg * .9, 40.0), p - o.global_position)
		elif o is RigidBody3D: o.apply_impulse(dir * minf(dmg * .06, 3.0), p - o.global_position)
		FX.impact(p, h.normal, mat, o, dir)
		if mat == "glass": ex.append(o.get_rid()); a = p; continue
		if mat == "wood" and dmg > 14: # thin timber only: look for the far side within 25 cm
			var b := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + dir * .25, p, 1 | 4)); if b and b.position.distance_to(p) < .22: a = b.position + dir * .01; dmg *= .55; continue
		_near(from, p, by, pl); return p
	return end

static func _near(a: Vector3, b: Vector3, by: Node, pl: Player) -> void:
	if pl == null or by == pl: return
	var c := pl.cam.global_position; var q := Geometry3D.get_closest_point_to_segment(c, a, b); var d := q.distance_to(c)
	if d < 2.6 and a.distance_to(c) > 4 and q.distance_to(b) > .3: pl.whiz(q, d)
