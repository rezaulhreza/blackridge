class_name UsePoint
extends Node3D
## Something the player can press or hold: a fuel can, the generator, the relay, an ammunition crate.
var text := ""
var secs := 0.0
var cb: Callable
var on := true
static func make(p: Vector3, t: String, s: float, c: Callable) -> UsePoint:
	var u := UsePoint.new(); u.text = t; u.secs = s; u.cb = c; u.add_to_group("use"); Game.world.dyn.add_child(u); u.global_position = p; return u
func center() -> Vector3: return global_position
func can_use() -> bool: return on
func prompt() -> String: return ("Hold: " if secs > 0 else "") + text
func use_by(_p: Player) -> void:
	if secs <= 0: cb.call()
	else: Game.mission.begin_task(self, secs, cb)
