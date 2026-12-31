class_name Glass
extends StaticBody3D
## Window pane: a bullet stars it first, then it falls in shards.

var size := Vector2.ONE
var hits := 0

static func make(s: Vector2) -> Glass:
	var g := Glass.new(); g.size = s; g.add_to_group("panes"); g.collision_layer = 32; g.collision_mask = 0; g.set_meta("mat", "glass"); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = s; m.mesh = q; m.material_override = Mats.get_mat("glass"); m.layers = 4; m.visibility_range_end = 70; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(m)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(s.x, s.y, .02); c.shape = b; g.add_child(c); return g

func hit(p: Vector3, dir: Vector3, dmg: float, _by = null) -> void:
	Sfx.at("glass", global_position, 2 if dmg > 5 else -4); Game.noise(global_position, 22, self)
	var n := int(clampf(size.x * size.y * 9, 6, 14))
	for i in n:
		var a := Vector2(randf_range(-.5, .5), randf_range(-.5, .5)) * size; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.BACK); var r := randf_range(.06, .17)
		for k in 3: st.add_vertex(Vector3(cos(k * 2.1 + i) * r * randf_range(.6, 1.3), sin(k * 2.1 + i) * r * randf_range(.6, 1.4), 0))
		var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = Mats.get_mat("glass"); var x := global_transform * Transform3D(Basis(), Vector3(a.x, a.y, 0))
		FX.debris(m, x, dir * randf_range(.5, 2.6) + Vector3(randf_range(-.4, .4), randf_range(-.4, .6), randf_range(-.4, .4)), .15, Vector3(r, r, .012), Vector3.ZERO, 14.0)
	FX.puff(p, dir, "spark_glass"); queue_free()
