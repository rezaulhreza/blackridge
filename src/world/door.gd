class_name Door
extends AnimatableBody3D
## Hinged door: opens away from whoever uses it, takes damage, and leaves its hinges when blown.

var open := false
var target := 0.0
var ang := 0.0
var speed := 0.0
var hp := 90.0
var kind := "wood"
var base: Basis
var w := 1.0
var locked := false

static func make(width: float, height: float, k := "wood") -> Door:
	var d := Door.new(); d.kind = k; d.w = width; d.set_meta("h", height); var kit := MeshKit.new(); kit.grime = .5; kit.expose = .3; var m := "paint_wood" if k == "wood" else "metal_green"; var t := .045
	kit.box(m, Transform3D(Basis(), Vector3(width * .5, height * .5, 0)), Vector3(width, height, t), .004)
	if k == "wood":
		for pn in [[.22, .36], [.70, .42]]:
			for s in [-1, 1]:
				var c := Vector3(width * .5, height * pn[0] + .1, s * (t * .5 + .004)); var sz := Vector3(width * .66, height * pn[1] - .1, .012)
				kit.box(m, Transform3D(Basis(), c), sz, .005); 
				for e in [[Vector3(0, sz.y * .5, 0), Vector3(sz.x + .05, .03, .022)], [Vector3(0, -sz.y * .5, 0), Vector3(sz.x + .05, .03, .022)], [Vector3(sz.x * .5, 0, 0), Vector3(.03, sz.y, .022)], [Vector3(-sz.x * .5, 0, 0), Vector3(.03, sz.y, .022)]]: kit.box(m, Transform3D(Basis(), c + e[0]), e[1], .004)
	else:
		for s in [-1, 1]:
			for y in [.18, .5, .82]: kit.box(m, Transform3D(Basis(), Vector3(width * .5, height * y, s * .03)), Vector3(width * .9, .06, .02), .005)
	for s in [-1, 1]: kit.box("gun_bright", Transform3D(Basis(), Vector3(width - .09, 1.02, s * .03)), Vector3(.035, .16, .012), .004); kit.cyl("gun_bright", Vector3(width - .09, 1.05, s * .03), Vector3(width - .09, 1.05, s * .075), .009, 8); kit.cyl("gun_bright", Vector3(width - .085, 1.05, s * .07), Vector3(width - .20, 1.05, s * .07), .009, 8)
	d.add_child(kit.instance(80)); var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(width, height, t); c.shape = b; c.position = Vector3(width * .5, height * .5, 0); d.add_child(c)
	d.collision_layer = 4; d.collision_mask = 0; d.sync_to_physics = false; d.set_meta("mat", k); d.add_to_group("doors"); return d

func _ready() -> void: base = basis; set_physics_process(false)

func center() -> Vector3: return global_transform * Vector3(w * .5, 1.0, 0)

func use(from: Vector3, hard := false) -> void:
	if locked: Sfx.at("dry", global_position, -4); return
	open = not open
	if open: var side := (global_transform.affine_inverse() * from).z if ang == 0 else 1.0; target = (1.85 if side > 0 else -1.85)
	else: target = 0.0
	speed = 9.0 if hard else 3.2; Sfx.at("door_bang" if hard else "door_open", center(), -2 if hard else -8); set_physics_process(true)
	if hard: Game.noise(center(), 26, self)

func _physics_process(dt: float) -> void:
	ang = move_toward(ang, target, dt * speed * clampf(absf(target - ang) * 1.6 + .25, .25, 1.0)); basis = base * Basis(Vector3.UP, ang)
	if is_equal_approx(ang, target): set_physics_process(false)

func hit(p: Vector3, dir: Vector3, dmg: float, _by = null) -> void:
	hp -= dmg * (.35 if dmg < 60 else 1.4) * (1.0 if kind == "wood" else .4)
	if hp > 0:
		if dmg > 60 and not open: use(p - dir * 2.0, true)
		return
	var m: MeshInstance3D = get_child(0); remove_child(m); Sfx.at("wood_break", center(), 0)
	FX.debris(m, global_transform, dir * 5.0 + Vector3.UP, 14.0, Vector3(w, 2.0, .05), Vector3(w * .5, 1.0, 0)); queue_free()
