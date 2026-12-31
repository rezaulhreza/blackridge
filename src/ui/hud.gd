class_name Hud
extends Control
## Minimal combat display, drawn directly. Everything fades unless it matters right now.
var pl: Player
var f_m: Font = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
var f_b: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
var obj_t := 9.0
var ammo_t := 0.0
var last_ammo := []
var sub := ""
var who := ""
var sub_t := 0.0
var toasts := [] # [text, time]
var hurts := []  # [world direction, time]
var scr: ShaderMaterial
var smear: ColorRect
var veil: ColorRect
var fade := 1.0
var fade_to := 0.0
var u := 1.0
const INK := Color(.93, .94, .92)
const DIM := Color(.93, .94, .92, .58)
const AMBER := Color(.96, .74, .36)
const FOE := Color(.90, .34, .26)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; var c := ColorRect.new(); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE; c.show_behind_parent = true; scr = ShaderMaterial.new(); scr.shader = load("res://shaders/screen.gdshader"); c.material = scr; add_child(c); smear = c; veil = ColorRect.new(); veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT); veil.mouse_filter = MOUSE_FILTER_IGNORE; veil.show_behind_parent = true; var vm := ShaderMaterial.new(); vm.shader = Shader.new(); vm.shader.code = "shader_type canvas_item; uniform float fade = 0.0; void fragment(){ vec2 c = UV - .5; COLOR = vec4(0.0, 0.0, 0.0, max(fade, .20 * smoothstep(.10, .52, dot(c, c)))); }"; veil.material = vm; add_child(veil); Sfx.subtitle.connect(_sub)
func bind(p: Player, m: Mission) -> void:
	pl = p; p.hurt_from.connect(func(d, _x): hurts.append([d, 1.6])); m.toast.connect(func(t): toasts.append([t, 3.6]); if toasts.size() > 3: toasts.pop_front()); m.objective_changed.connect(func(): obj_t = 9.0); obj_t = 9; sub = ""; toasts.clear(); hurts.clear(); fade = 1; fade_to = 0
func _sub(w: String, t: String) -> void: if t != "": who = w; sub = t; sub_t = 2.0 + t.length() * .052
func _process(dt: float) -> void:
	fade = move_toward(fade, fade_to, dt * .9); scr.set_shader_parameter("fade", fade); (veil.material as ShaderMaterial).set_shader_parameter("fade", fade)
	if pl == null or not is_instance_valid(pl): return
	obj_t -= dt; sub_t -= dt; ammo_t -= dt; var am: Array = [pl.gun, pl.ammo[pl.gun][0], pl.ammo[pl.gun][1], pl.frags, pl.bandages]
	if am != last_ammo: last_ammo = am; ammo_t = 4.5
	for q in toasts: q[1] -= dt
	for q in hurts: q[1] -= dt
	toasts = toasts.filter(func(q): return q[1] > 0); hurts = hurts.filter(func(q): return q[1] > 0)
	scr.set_shader_parameter("hurt", clampf(1.0 - pl.hp / 78.0, 0, 1)); scr.set_shader_parameter("supp", pl.supp); scr.set_shader_parameter("shock", clampf(Sfx.muffle * 1.1 - .2, 0, 1) if not pl.dead else 0.0); scr.set_shader_parameter("dead", 1.0 if pl.dead else 0.0); smear.visible = pl.dead or pl.hp < 76 or pl.supp > .03 or Sfx.muffle > .2; veil.visible = not smear.visible; queue_redraw() # the smear copies the whole picture, so it only runs when it shows
	if pl.down("cmd_follow") or pl.torch_on and false: obj_t = maxf(obj_t, 3)
func txt(p: Vector2, s: String, px: float, c: Color, al := 0, bold := false) -> float: # al: 0 left, 1 centre, 2 right
	var f := f_b if bold else f_m; var z := int(px * u); var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x; p.x -= w * [0.0, .5, 1.0][al]; draw_string(f, p + Vector2(1, 1.5) * u, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(0, 0, 0, c.a * .55)); draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c); return w
static func al(c: Color, a: float) -> Color: return Color(c.r, c.g, c.b, c.a * clampf(a, 0, 1))
func _draw() -> void:
	if pl == null or not is_instance_valid(pl) or pl.dead or Game.mission == null or size.y < 50: return
	var W := size.x; var H := size.y; u = H / 1080.0; var M := Game.mission; var mid := size * .5; var mg := 64.0 * u
	# objective
	var oa := clampf(obj_t, 0, 1); if M.objective != "": txt(Vector2(mg, mg + 18 * u), M.objective, 34, al(INK, maxf(oa, .0)), 0, true)
	if M.progress >= 0: txt(Vector2(mid.x, mg + 6 * u), "Signal", 24, DIM, 1); draw_rect(Rect2(mid.x - 150 * u, mg + 18 * u, 300 * u, 4 * u), Color(0, 0, 0, .45)); draw_rect(Rect2(mid.x - 150 * u, mg + 18 * u, 300 * u * clampf(M.progress, 0, 1), 4 * u), AMBER)
	var ty := mg + 58 * u
	for q in toasts: txt(Vector2(mg, ty), q[0], 26, al(AMBER, q[1])); ty += 34 * u
	if M.marker != Vector3.INF: _marker(M.marker, oa)
	# squad
	var sy := H - mg; var n := M.team.size()
	for i in range(n - 1, -1, -1):
		var s: Soldier = M.team[i]; if not is_instance_valid(s) or s.passive: continue
		var st := "Down" if s.state == Soldier.DOWN else ("Wounded" if s.hp < 55 else ("Engaging" if s.state == Soldier.FIGHT else "")); var hot := s.state == Soldier.DOWN; var x := txt(Vector2(mg, sy), s.call_sign, 26, FOE if hot else INK if st != "" else DIM, 0, true); if st != "": txt(Vector2(mg + x + 12 * u, sy), st, 24, al(FOE if hot else DIM, 1))
		sy -= 32 * u; _tag(s, hot)
	# ammunition
	var low: bool = pl.ammo[pl.gun][0] <= pl.data().mag * .25; var aa := maxf(clampf(ammo_t, 0, 1), 1.0 if low or pl.aiming or pl.trigger else 0.0)
	if aa > 0:
		var am: Array = pl.ammo[pl.gun]; var r := W - mg; var w := txt(Vector2(r, H - mg), str(am[1]), 30, al(DIM, aa), 2); txt(Vector2(r - w - 14 * u, H - mg), str(am[0]), 58, al(FOE if am[0] == 0 else (AMBER if low else INK), aa), 2, true)
		txt(Vector2(r, H - mg - 58 * u), "%s%s" % [pl.data().name, "" if pl.gun != "rifle" or pl.auto else "  Single"], 24, al(DIM, aa), 2); txt(Vector2(r, H - mg - 88 * u), "Frag %d   Dressing %d" % [pl.frags, pl.bandages], 24, al(DIM, aa), 2)
	# stance and breath
	if pl.stance > 0: txt(Vector2(mid.x, H - mg), ["", "Crouched", "Prone"][pl.stance], 22, al(DIM, .8), 1)
	if pl.stamina < .6: var k := pl.stamina; draw_rect(Rect2(mid.x - 90 * u * k, H - mg + 14 * u, 180 * u * k, 3 * u), al(AMBER if pl.winded else INK, .75 - k * .6))
	if pl.bleed > 0 or pl.hp < 45: if pl.bandages > 0 and pl.view.act != "bandage": txt(Vector2(mid.x, H - mg - 34 * u), "Bleeding.  Hold %s to dress the wound" % Game.glyph("equipment") if pl.bleed > 0 else "Hold %s to dress the wound" % Game.glyph("equipment"), 26, AMBER, 1)
	# aim point, hits
	if pl.view.aim < .5 and not pl.sprinting and pl.view.act in ["", "raise"] and not pl.frozen: var g := (6.0 + Vector3(pl.velocity.x, 0, pl.velocity.z).length() * 3.0) * u; var ca := al(INK, .62 * (1 - pl.view.aim * 2)); for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]: draw_line(mid + d * g, mid + d * (g + 6 * u), ca, 1.6 * u, true)
	if M.hit_t > 0: var hc := FOE if M.hit_kill else INK; for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(mid + d * 7 * u, mid + d * 13 * u, al(hc, M.hit_t * 8), 2 * u, true)
	for q in hurts: var l: Vector3 = pl.cam.global_basis.inverse() * q[0]; var a := atan2(l.x, -l.z) - PI * .5; draw_arc(mid, 190 * u, a - .22, a + .22, 18, al(FOE, q[1] * .8), 5 * u, true)
	for g: Node3D in get_tree().get_nodes_in_group("live_frags"): if g.global_position.distance_to(pl.global_position) < 9: var l: Vector3 = pl.cam.global_basis.inverse() * (g.global_position - pl.cam.global_position); var a := atan2(l.x, -l.z) - PI * .5; var p := mid + Vector2(cos(a), sin(a)) * 150 * u; draw_circle(p, 13 * u, Color(0, 0, 0, .5)); draw_arc(p, 13 * u, 0, TAU, 24, FOE, 2.5 * u, true); txt(p + Vector2(0, 8 * u), "!", 24, FOE, 1, true)
	# prompt and hold ring
	var pr := pl.prompt(); var tk := M.task_k()
	if pr != "" and not pl.frozen:
		var key := Game.glyph("reload" if Game.pad else "use"); var p := mid + Vector2(0, 150 * u); var w := f_m.get_string_size(pr, HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * u)).x; var x := p.x - w * .5; draw_circle(Vector2(x - 30 * u, p.y - 9 * u), 17 * u, Color(0, 0, 0, .5)); txt(Vector2(x - 30 * u, p.y), key, 24, INK, 1, true); txt(Vector2(x, p.y), pr, 28, INK); if tk >= 0: draw_arc(Vector2(x - 30 * u, p.y - 9 * u), 20 * u, -PI * .5, -PI * .5 + TAU * tk, 32, AMBER, 4 * u, true)
	if sub_t > 0 and Game.cfg.subtitles: _subtitle(Vector2(mid.x, H - 150 * u))
func _subtitle(p: Vector2) -> void: var a := clampf(sub_t * 2, 0, 1); var w1 := f_b.get_string_size(who + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * u)).x; var w := f_m.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * u)).x; var x := p.x - (w + w1) * .5; draw_rect(Rect2(x - 16 * u, p.y - 32 * u, w + w1 + 32 * u, 46 * u), Color(0, 0, 0, .34 * a)); txt(Vector2(x, p.y), who, 30, al(AMBER, a), 0, true); txt(Vector2(x + w1, p.y), sub, 30, al(INK, a))
func _marker(w: Vector3, oa: float) -> void:
	var c := pl.cam; var d := c.global_position.distance_to(w); if d < 4: return
	var back := (w - c.global_position).dot(-c.global_basis.z) < 0; var p := c.unproject_position(w); var e := 70 * u; var low := size.y - 210 * u; if back: p = size - p; p.y = low
	var on := Rect2(e, e, size.x - e * 2, size.y - e * 2).has_point(p) and not back; p = p.clamp(Vector2(e, e), Vector2(size.x - e, low)); var mid := p.distance_to(size * .5) < 170 * u; var a := (.34 if mid or pl.aiming else .85); a = maxf(a, oa * .85) if not pl.aiming else .3
	var r := 7.0 * u; draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), al(AMBER, a)); txt(p + Vector2(0, 32 * u), "%d m" % int(d), 22, al(INK, a), 1); if not on: pass
func _tag(s: Soldier, hot: bool) -> void:
	var c := pl.cam; var w := s.global_position + Vector3(0, 2.05 if not hot else .9, 0); if (w - c.global_position).dot(-c.global_basis.z) < 0: return
	var p := c.unproject_position(w); var d := w.distance_to(c.global_position); if d > 60 and not hot: return
	if hot: txt(p, "+", 40, FOE, 1, true); txt(p + Vector2(0, 24 * u), "%d m" % int(d), 22, FOE, 1)
	elif p.distance_to(size * .5) < 260 * u: txt(p, s.call_sign, 22, al(Color(.66, .80, .92), .8), 1)
