class_name Guns
extends RefCounted
## Weapon data and models. Gun space: -Z muzzle, +Y up, origin above the grip. Hands are bone transforms in gun space.

const DATA := {
	"rifle": {name = "KV-7", mag = 30, dmg = 34.0, rpm = 690.0, v = 820.0, auto = true, up = .0105, side = .0042, kick = .034, spread = .0009, hip = .020, reload = 2.55, empty = 3.25, muzzle = Vector3(0, .055, -.60), eject = Vector3(.025, .064, -.045), sight = Vector3(0, .1355, -.035), snd = "rifle", len = .75},
	"pistol": {name = "P-9", mag = 15, dmg = 26.0, rpm = 420.0, v = 360.0, auto = false, up = .019, side = .006, kick = .030, spread = .0022, hip = .016, reload = 1.75, empty = 2.15, muzzle = Vector3(0, .066, -.180), eject = Vector3(.012, .072, -.03), sight = Vector3(0, .087, -.02), snd = "pistol", len = .30},
	"marksman": {name = "M-54", mag = 5, dmg = 78.0, rpm = 38.0, v = 850.0, auto = false, up = .03, side = .008, kick = .05, spread = .0004, hip = .03, reload = 3.2, empty = 3.2, muzzle = Vector3(0, .05, -.87), eject = Vector3(.02, .07, -.05), sight = Vector3(0, .1, 0), snd = "rifle", len = .8},
}
## Bone frame: Y runs wrist to knuckles, the palm faces -X. Right index is +Z, left index is -Z.
static func grip(right: bool, centre: Vector3, yaw: float, pitch: float, roll: float, palm: float, along: float) -> Transform3D:
	var b := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)) if right else Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))
	b = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll) * b; return Transform3D(b, centre - b.y * along + b.x * palm)
static func hold(k: String) -> Dictionary:
	if k == "pistol": return {Right = grip(true, Vector3(0, .012, .038), .30, -.10, 0, .036, .104), Left = grip(false, Vector3(-.004, -.002, .030), -.62, -.30, 0, .046, .100), butt = -.20}
	if k == "launcher": return {Right = grip(true, Vector3(0, -.078, -.224), .25, -.12, 0, .038, .104), Left = grip(false, Vector3(0, -.082, -.080), -.25, -.05, 0, .038, .100), butt = .04, rise = .12}
	if k == "marksman": return {Right = grip(true, Vector3(0, -.012, .070), .34, -.45, 0, .034, .104), Left = grip(false, Vector3(0, .012, -.250), -.9, .55, -1.2, .040, .09), butt = .36}
	return {Right = grip(true, Vector3(0, -.032, .080), .34, -.22, 0, .040, .104), Left = grip(false, Vector3(0, -.006, -.262), -.42, .12, -.34, .043, .098), butt = .335}
static func curls(k: String) -> Dictionary:
	if k == "pistol": return {Right = [[.30, .78, .80, .82], Vector3(-.1, -.3, .35)], Left = [[.62, .64, .66, .68], Vector3(-.2, -.35, .1)]}
	return {Right = [[.34, .80, .82, .84], Vector3(.1, -.2, .5)], Left = [[.66, .72, .76, .80], Vector3(-.1, -.3, .25)]}

static func make(k: String) -> Node3D:
	var r := Node3D.new()
	if k == "pistol":
		var s := Props.scene("service_pistol").instantiate() as Node3D; var tr := Transform3D(Basis(Vector3.UP, PI * .5), Vector3.ZERO)
		for q in [["pistol_a", "body"], ["slide_a", "slide"], ["hammer_a", "hammer"], ["trigger_a", "trigger"], ["magazine_loaded", "mag"]]:
			for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
				if not String(m.name).contains(q[0]): continue
				if r.has_node(q[1] as String): continue
				var n := MeshInstance3D.new(); n.mesh = m.mesh; n.name = q[1]; var o := m.position; if q[1] == "mag": o = Vector3(-.018, .003, 0)
				var x := tr * Transform3D(Basis(), o); if q[1] == "mag": x.basis = x.basis * Basis(Vector3.BACK, -.0)
				n.transform = x; n.set_meta("home", x); r.add_child(n)
		s.free(); return r
	if k == "launcher":
		var o := Props.visual("ordnance")
		for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
			var nm := String(m.name).get_slice(".", 0)
			if nm in ["launcher", "rocket"]: var n := MeshInstance3D.new(); n.mesh = m.mesh; n.name = nm; r.add_child(n)
		o.free(); return r
	if k == "marksman": return _marksman(r)
	var v := Props.visual("rifle" if k == "rifle" else k)
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var n := MeshInstance3D.new(); n.mesh = m.mesh; n.name = String(m.name).get_slice(".", 0).get_slice("_0", 0); n.transform = m.transform; n.set_meta("home", m.transform); r.add_child(n)
	v.free(); return r
static func _marksman(r: Node3D) -> Node3D: # library rifle, turned to gun space with the trigger just ahead of the origin
	var v := Props.visual("bolt_action_rifle_7_62"); var n := Node3D.new(); n.name = "body"; r.add_child(n)
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false): if m.name.contains("bullet") or m.name.ends_with("bolt_b"): m.free()
	n.add_child(v); n.transform = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(0, .01, -.275)); return r
