extends Node
## Pooled particles, decals, tracers, casings and rigid debris with hard caps so long firefights stay stable.

var parts := {}
var decals: Array[Decal] = []
var di := 0
var bits: Array[RigidBody3D] = []
var root: Node3D
var tracers := []
var casings: Array[RigidBody3D] = []
var ci := 0
const MAX_DECALS := 72
const MAX_BITS := 80

func reset(parent: Node3D) -> void:
	root = Node3D.new(); parent.add_child(root); parts.clear(); decals.clear(); bits.clear(); tracers.clear(); casings.clear(); di = 0; ci = 0
	for d in DEFS: parts[d] = [0, []]; for i in DEFS[d].get("pool", 5): parts[d][1].append(_make(DEFS[d]))
	for i in 24:
		var m := MeshInstance3D.new(); var q := BoxMesh.new(); q.size = Vector3(.016, .016, 1); m.mesh = q; var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(4.5, 2.7, 1.1); m.material_override = mt; m.visible = false; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(m); tracers.append({m = m, t = 0.0, v = Vector3.ZERO, left = 0.0})
	var k := MeshKit.new(); k.collide = false; k.cyl("brass", Vector3(0, 0, -.019), Vector3(0, 0, .019), .0048, 10); k.cyl("brass", Vector3(0, 0, -.026), Vector3(0, 0, -.019), .0034, 10); var cm := k.mesh()
	for i in 26: var b := RigidBody3D.new(); b.collision_layer = 0; b.collision_mask = 1; b.mass = .02; b.freeze = true; b.visible = false; b.continuous_cd = true; var mi := MeshInstance3D.new(); mi.mesh = cm; b.add_child(mi); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .006; s.height = .042; c.shape = s; c.rotation.x = PI * .5; b.add_child(c); root.add_child(b); casings.append(b)

# tex, n, life, speed, spread, gravity, size0, size1, colour, options
const DEFS := {
	"dust": {tex = "smoke", n = 9, life = 1.5, v = [.5, 2.6], sp = 38, g = -.5, s = [.18, 1.05], col = Color(.58, .54, .47, .42), damp = 3.0, pool = 10},
	"chips": {tex = "dirt", n = 12, life = .75, v = [2, 6], sp = 34, g = -9.8, s = [.05, .10], col = Color(.62, .58, .52, 1), damp = .2, pool = 8},
	"mud": {tex = "dirt", n = 14, life = .8, v = [2, 6.5], sp = 24, g = -9.8, s = [.12, .30], col = Color(.17, .13, .09, 1), damp = .4, pool = 8},
	"splash": {tex = "smoke", n = 10, life = .5, v = [1.5, 4.5], sp = 18, g = -9.8, s = [.06, .22], col = Color(.70, .74, .78, .5), damp = .4, pool = 4},
	"sparks": {tex = "glow", n = 16, life = .38, v = [4, 12], sp = 42, g = -9.8, s = [.022, .012], col = Color(5.5, 2.9, 1.0, 1), damp = .5, add = true, pool = 8, stretch = true},
	"wood": {tex = "dirt", n = 12, life = .8, v = [1.5, 5], sp = 38, g = -9.8, s = [.07, .12], col = Color(.50, .37, .23, 1), damp = .4, pool = 6},
	"spark_glass": {tex = "glow", n = 14, life = .5, v = [1, 5], sp = 50, g = -9.8, s = [.018, .012], col = Color(.8, .9, .95, .8), damp = .2, pool = 4},
	"blood": {tex = "smoke", n = 9, life = .5, v = [.6, 3.2], sp = 26, g = -5, s = [.05, .24], col = Color(.17, .012, .010, .75), damp = 2.4, pool = 8},
	"muzzle": {tex = "smoke", n = 5, life = .85, v = [.8, 3.4], sp = 12, g = .35, s = [.06, .52], col = Color(.62, .62, .62, .13), damp = 4.0, pool = 10},
	"fire": {tex = "flash", n = 14, life = .34, v = [2, 9], sp = 180, g = 0, s = [.7, 2.2], col = Color(4.2, 2.1, .8, 1), damp = 8, add = true, pool = 3},
	"blast": {tex = "smoke", n = 26, life = 3.4, v = [1.5, 9], sp = 80, g = .3, s = [.9, 4.0], col = Color(.20, .185, .17, .80), damp = 5.5, pool = 3},
	"clods": {tex = "dirt", n = 34, life = 1.7, v = [6, 16], sp = 40, g = -9.8, s = [.20, .42], col = Color(.14, .11, .08, 1), damp = .3, pool = 3},
	"back": {tex = "smoke", n = 22, life = 2.2, v = [4, 14], sp = 12, g = .3, s = [.4, 2.6], col = Color(.72, .70, .66, .55), damp = 5, pool = 2},
}
func _make(d: Dictionary, loopd := false) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = d.n; p.lifetime = d.life; p.one_shot = not loopd; p.explosiveness = 0.0 if loopd else .96; p.emitting = false; p.local_coords = false; p.visibility_aabb = AABB(Vector3.ONE * -9, Vector3.ONE * 18) if not loopd else AABB(Vector3(-16, -2, -16), Vector3(32, 46, 32)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new(); m.direction = Vector3(0, 0, -1); m.spread = d.sp; m.initial_velocity_min = d.v[0]; m.initial_velocity_max = d.v[1]; m.gravity = Vector3(0, d.g, 0); m.damping_min = d.damp; m.damping_max = d.damp * 1.3; m.angle_min = -180; m.angle_max = 180; if d.get("stretch", false): m.particle_flag_align_y = true; m.angle_min = 0; m.angle_max = 0
	m.scale_min = .7; m.scale_max = 1.3; var c := CurveTexture.new(); var cv := Curve.new(); cv.max_value = 8; cv.add_point(Vector2(0, d.s[0])); cv.add_point(Vector2(.35, lerpf(d.s[0], d.s[1], .7))); cv.add_point(Vector2(1, d.s[1])); c.curve = cv; m.scale_curve = c
	var gt := GradientTexture1D.new(); gt.use_hdr = true; var gr := Gradient.new(); var col: Color = d.col; gr.set_color(0, col if not loopd else Color(col, 0)); gr.set_color(1, Color(col.r, col.g, col.b, 0)); gr.add_point(.12 if loopd else .3, Color(col.r, col.g, col.b, col.a)); gt.gradient = gr; m.color_ramp = gt; p.process_material = m
	var q := QuadMesh.new(); if d.get("stretch", false): q.size = Vector2(.35, 5)
	var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/gen/%s.png" % d.tex); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.vertex_color_use_as_albedo = true; mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if not d.get("stretch", false) else BaseMaterial3D.BILLBOARD_DISABLED; mt.billboard_keep_scale = true; mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if d.get("add", false): mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else: mt.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; mt.roughness = 1; mt.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; mt.proximity_fade_enabled = d.s[1] > .4; mt.proximity_fade_distance = .4
	q.material = mt; p.draw_pass_1 = q; if root: root.add_child(p)
	return p

func puff(p: Vector3, n: Vector3, kind: String, _s := 1.0) -> void:
	if not parts.has(kind) or root == null: return
	var a: Array = parts[kind]; a[0] = (a[0] + 1) % a[1].size(); var g: GPUParticles3D = a[1][a[0]]; g.global_transform = Transform3D(_look(n), p); g.restart()
static func _look(n: Vector3) -> Basis: n = n.normalized() if n.length_squared() > .001 else Vector3.UP; return Basis.looking_at(n, Vector3.UP if absf(n.y) < .95 else Vector3.RIGHT)
func dust(p: Vector3, n: Vector3, _c: Color, _s: float) -> void: puff(p, n, "dust")

func decal(p: Vector3, n: Vector3, kind: String, size: float, parent: Node3D = null) -> void:
	var d: Decal
	if decals.size() < MAX_DECALS: d = Decal.new(); d.cull_mask = 1; d.distance_fade_enabled = true; d.distance_fade_begin = 28; d.distance_fade_length = 8; decals.append(d)
	else: di = (di + 1) % MAX_DECALS; if not is_instance_valid(decals[di]): decals[di] = Decal.new()
	if d == null: d = decals[di]
	if d.get_parent(): d.get_parent().remove_child(d)
	(parent if parent else root).add_child(d); var i := str(randi() % 3); var path := "res://assets/gen/" + ("scorch.png" if kind == "scorch" else ("blood%s.png" % i if kind == "blood" else "hole_%s%s.png" % [kind, i]))
	d.texture_albedo = load(path); d.texture_normal = load(path.replace(".png", "_n.png")) if kind not in ["scorch", "blood"] else null; d.normal_fade = .35; d.upper_fade = .1; d.lower_fade = .1; d.size = Vector3(size, .16 if kind != "scorch" else 1.2, size); var b := _look(n); d.global_transform = Transform3D(Basis(b.x, -b.z, b.y).rotated(n.normalized(), randf() * TAU), p)

func impact(p: Vector3, n: Vector3, mat: String, target: Node3D, dir: Vector3) -> void:
	var snd := "hit_concrete"; var refl := (dir.bounce(n) + n * 1.4).normalized()
	match mat:
		"terrain":
			var s := Game.world.surface_at(p); puff(p, n, "mud"); snd = "hit_dirt"
			if s in ["mud", "gravel"] and Game.world.weather.wet > .7: puff(p, n, "splash")
			elif Game.world.weather.wet < .7: puff(p, n, "dust")
		"dirt": puff(p, refl, "dust"); puff(p, refl, "mud"); snd = "hit_dirt"
		"wood": puff(p, refl, "wood"); puff(p, refl, "dust"); decal(p, n, "wood", .15, target if target is Door else null); snd = "hit_wood"
		"metal":
			puff(p, refl, "sparks"); decal(p, n, "metal", .11, target if target is Door else null); snd = "hit_metal"
			if randf() < .28: Sfx.at("rico", p, -4)
		"flesh": puff(p, -dir, "blood"); snd = "hit_flesh"
		"glass": return
		_: puff(p, refl, "dust"); puff(p, refl, "chips"); decal(p, n, "concrete", randf_range(.13, .22)); if randf() < .08: Sfx.at("rico", p, -6)
	Sfx.at(snd, p, -3 if mat != "flesh" else -1, 1.0, 60, 5)

func tracer(a: Vector3, b: Vector3) -> void:
	for t in tracers:
		if t.left > 0: continue
		var L := a.distance_to(b); if L < 6: return
		t.v = (b - a) / L; t.left = L - 3.0; t.m.global_transform = Transform3D(_look(t.v), a + t.v * 3.0); t.m.scale = Vector3(1, 1, 3.4); t.m.visible = true; return

func casing(x: Transform3D, v: Vector3) -> void:
	ci = (ci + 1) % casings.size(); var b := casings[ci]; b.visible = true; b.freeze = false; b.global_transform = x; b.linear_velocity = v; b.angular_velocity = Vector3(randf_range(-22, 22), randf_range(-22, 22), randf_range(-9, 9))
	get_tree().create_timer(3.0).timeout.connect(func(): if is_instance_valid(b) and b.linear_velocity.length() < .4: b.freeze = true)

func debris(m: MeshInstance3D, x: Transform3D, v: Vector3, mass: float, size := Vector3.ZERO, off := Vector3.ZERO, life := 40.0) -> void:
	if root == null: m.free(); return
	while bits.size() >= MAX_BITS: var o = bits.pop_front(); if is_instance_valid(o): o.queue_free()
	var b := RigidBody3D.new(); b.collision_layer = 16; b.collision_mask = 1 | 4 | 16; b.mass = maxf(mass, .08); b.set_meta("mat", "wood"); b.add_child(m); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); var bb := m.get_aabb(); s.size = (size if size != Vector3.ZERO else bb.size * .8).max(Vector3.ONE * .015); c.shape = s; c.position = off if size != Vector3.ZERO else bb.get_center(); b.add_child(c); root.add_child(b); b.global_transform = x; b.linear_velocity = v; b.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)); bits.append(b)
	get_tree().create_timer(life).timeout.connect(func(): if is_instance_valid(b): bits.erase(b); b.queue_free())

func explode(p: Vector3, radius: float, dmg: float, by: Node) -> void:
	puff(p, Vector3.UP, "fire"); puff(p, Vector3.UP, "blast"); puff(p, Vector3.UP, "clods"); puff(p, Vector3.UP, "sparks"); Sfx.boom(p); Game.noise(p, 160, by)
	var l := OmniLight3D.new(); l.light_color = Color(1, .62, .28); l.light_energy = 22; l.omni_range = 18; root.add_child(l); l.global_position = p + Vector3.UP; create_tween().tween_property(l, "light_energy", 0.0, .22); get_tree().create_timer(.3).timeout.connect(l.queue_free)
	var sp := root.get_world_3d().direct_space_state; var g := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * .5, p + Vector3.DOWN * 2, 1)); if g: decal(g.position, g.normal, "scorch", radius * .55)
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = radius; q.shape = s; q.transform.origin = p; q.collision_mask = 2 | 4 | 16 | 32; var seen := {}
	for h in sp.intersect_shape(q, 48):
		var o: Node3D = h.collider; if seen.has(o): continue
		seen[o] = 1; var c: Vector3 = o.center() if o.has_method("center") else o.global_position + Vector3(0, .4, 0); var d := maxf(p.distance_to(c), .4); var ry := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, .25, 0), c, 1)); var cover := .22 if ry else 1.0; var k := pow(clampf(1.0 - d / radius, 0, 1), 1.3) * cover; var dr := (c - p).normalized() + Vector3(0, .35, 0)
		if o.has_method("blast"): o.blast(p, dr, dmg * k, by)
		elif o.has_method("hit"): o.hit(c, dr, dmg * k * 1.4, by)
		elif o.get_parent() is Ragdoll: o.get_parent().wake(); o.apply_central_impulse(dr * k * 5.0 * o.mass)
		elif o is RigidBody3D: o.apply_central_impulse(dr * k * 9 * o.mass); o.angular_velocity += Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)) * k
	if Game.player: Game.player.shake_from(p, radius * 3.2)

func column(p: Vector3, s := 1.0, dark := .10, fire := true) -> Node3D: # standing smoke with an ember bed
	var n := Node3D.new(); root.get_parent().add_child(n); n.position = p; var d := {tex = "smoke", n = 34, life = 9.0, v = [1.5, 2.6], sp = 9, g = .12, s = [1.1 * s, 6.5 * s], col = Color(dark, dark, dark * 1.03, .50), damp = .1}; var g := _make(d, true); g.reparent(n, false); g.position = Vector3.ZERO; g.rotation.x = PI * .5; (g.process_material as ParticleProcessMaterial).gravity = Vector3(.32, .12, .16); g.preprocess = 9; g.emitting = true
	if fire:
		var f := _make({tex = "flash", n = 16, life = .7, v = [.5, 1.7], sp = 22, g = 1.5, s = [.75 * s, .22 * s], col = Color(3.4, 1.35, .34, .8), damp = .4, add = true}, true); f.reparent(n, false); f.position = Vector3(0, -.3, 0); f.rotation.x = PI * .5; (f.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; (f.process_material as ParticleProcessMaterial).emission_sphere_radius = .5; f.emitting = true; var l := OmniLight3D.new(); l.light_color = Color(1, .5, .2); l.light_energy = 2.4; l.omni_range = 8; l.position.y = .8; l.distance_fade_enabled = true; l.distance_fade_begin = 60; n.add_child(l); n.set_meta("l", l); fires.append(l)
		var a := AudioStreamPlayer3D.new(); a.stream = Sfx.loop("fire"); a.bus = "World"; a.unit_size = 5; a.max_distance = 45; n.add_child(a); a.play()
	return n
var fires := []
func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * .001
	for l in fires: if is_instance_valid(l): l.light_energy = 2.3 + sin(t * 11 + l.position.x) * .5 + sin(t * 23) * .4
	for q in tracers:
		if q.left > 0 and is_instance_valid(q.m): var s := minf(430 * dt, q.left); q.m.global_position += q.v * s; q.left -= s; if q.left <= .01: q.left = 0; q.m.visible = false
