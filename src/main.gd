extends Node3D
## Boot, menus, loading and mission flow.
var world: World
var menu: Menu
var hud: Hud
var layer: CanvasLayer
var load_l: Label
var load_bar: ColorRect
var load_box: Control
var cam: Camera3D
var id := 0
var state := "boot"
var t := 0.0

func _ready() -> void:
	Game.shot_mode = OS.get_cmdline_user_args().size() > 0; process_mode = PROCESS_MODE_ALWAYS; layer = CanvasLayer.new(); add_child(layer); hud = Hud.new(); hud.process_mode = PROCESS_MODE_PAUSABLE; layer.add_child(hud); hud.visible = false; _loading(); menu = Menu.new(); layer.add_child(menu); menu.visible = false; menu.picked.connect(_pick); Game.apply()
	world = World.new(); world.process_mode = PROCESS_MODE_PAUSABLE; add_child(world); Game.world = world; FX.reset(world); await world.build_all(func(k, m): await _load(k, m))
	cam = Camera3D.new(); cam.fov = 52; cam.far = 900; add_child(cam); await _load(.96, "Preparing the graphics"); await _warm(); await _load(1, "Ready"); var a := OS.get_cmdline_user_args()
	if a.is_empty() or not a[0].begins_with("mission="):
		_menu_scene()
		if a.has("ui"): var u: Node = load("res://src/dev/uitest.gd").new(); add_child(u)
	else:
		var v := a[0].substr(8).split(","); play(int(v[0]), int(v[1]) if v.size() > 1 else 0)
		if a.has("prof"): add_child(load("res://src/dev/prof.gd").new())
		elif a.size() > 1: var b: Node = load("res://src/dev/bot.gd").new(); b.args = a; add_child(b)
func _warm() -> void: # draw one of everything behind the loading screen, so nothing stutters the first time it appears
	cam.make_current(); cam.global_position = world.gp(Vector2(-88, 60), 1.7); cam.look_at(world.gp(Vector2(-88, 50), 1.2)); var f := -cam.global_basis.z; var r := cam.global_basis.x; var o := cam.global_position; var bin := Node3D.new(); world.add_child(bin); var i := 0
	for k in [["rifle", 0], ["rifle", 1], ["marksman", 1], ["rpg", 1]]:
		var s := Soldier.spawn(o + f * 5.0 + r * (i * 1.1 - 1.8) - Vector3(0, 1.5, 0), k[1], k[0]); s.process_mode = PROCESS_MODE_DISABLED; s.flash.visible = true; s.rig.global_position = s.global_position; i += 1
		for g in ["soldiers", "enemies", "squad"]: s.remove_from_group(g)
		if i == 2: s._limp_body(Vector3.BACK, "Spine2", .5); s.doll.process_mode = PROCESS_MODE_DISABLED
		s.reparent(bin); if s.doll: s.doll.reparent(bin)
	for g in ["pistol", "rifle", "launcher", "marksman"]: var n := Guns.make(g); bin.add_child(n); n.global_position = o + f * 1.6 + r * (i * .2 - 1.2) - Vector3(0, .5, 0); i += 1
	var gr := Grenade.model(); bin.add_child(gr); gr.global_position = o + f * 1.2
	for k in FX.parts: FX.puff(o + f * 6.0, Vector3.UP, k)
	for k in ["wood", "metal", "concrete", "scorch"]: FX.decal(world.gp(Vector2(-88, 54)), Vector3.UP, k, .3)
	for w in ["overcast", "storm", "dawn"]:
		world.set_weather(w); world.set_power(w == "storm", false)
		for j in 4: await get_tree().process_frame
	bin.queue_free(); await get_tree().process_frame
func _loading() -> void:
	load_box = Control.new(); load_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(load_box); var bg := ColorRect.new(); bg.color = Color(.022, .026, .028); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); load_box.add_child(bg); var h := get_viewport().get_visible_rect().size.y / 1080.0
	var ti := Label.new(); ti.text = "BLACKRIDGE"; ti.add_theme_font_override("font", load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")); ti.add_theme_font_size_override("font_size", int(118 * h)); ti.position = Vector2(106, 760) * h; load_box.add_child(ti)
	load_l = Label.new(); load_l.add_theme_font_override("font", load("res://assets/fonts/BarlowCondensed-Medium.ttf")); load_l.add_theme_font_size_override("font_size", int(28 * h)); load_l.position = Vector2(112, 905) * h; load_l.modulate.a = .7; load_box.add_child(load_l); load_bar = ColorRect.new(); load_bar.color = Color(.96, .74, .36); load_bar.position = Vector2(112, 960) * h; load_bar.size = Vector2(0, 3 * h); load_box.add_child(load_bar)
func _load(k: float, m: String) -> void:
	if Game.shot_mode: print("QA load %.2f %s at %d ms" % [k, m, Time.get_ticks_msec()])
	load_l.text = m; load_bar.size.x = get_viewport().get_visible_rect().size.x * .5 * k; await get_tree().process_frame
func _menu_scene() -> void:
	state = "menu"; load_box.visible = false; hud.visible = false; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; world.set_power(false); world.set_weather("dawn"); Game.apply(); cam.make_current(); Sfx.stop_speech(); Sfx.set_mood("menu"); menu.close(); menu.show_screen("main")
func clear() -> void:
	get_tree().paused = false
	for n in [Game.player, Game.mission]: if n and is_instance_valid(n): n.queue_free()
	Game.player = null; Game.mission = null; Soldier.claimed.clear()
	for g in ["soldiers", "bodies", "enemies", "squad", "live_frags"]: for s in get_tree().get_nodes_in_group(g): s.process_mode = PROCESS_MODE_DISABLED; s.remove_from_group(g)
	Sfx.muffle = 0; Sfx.indoor = 0
func play(n: int, cp := 0) -> void:
	id = n; state = "load"; menu.close(); load_box.visible = true; hud.visible = false; await _load(.3, Mission.INFO[n][0].capitalize()); clear(); await get_tree().process_frame; world.restore(); if FX.root and is_instance_valid(FX.root): FX.root.queue_free()
	FX.reset(world); await _load(.7, Mission.INFO[n][1]); await get_tree().physics_frame; var p := Player.new(); p.process_mode = PROCESS_MODE_PAUSABLE; add_child(p); Game.player = p; var m := Mission.launch(n, cp); m.process_mode = PROCESS_MODE_PAUSABLE; add_child(m); hud.bind(p, m); m.finished.connect(_end); m.begin()
	for i in 12: await get_tree().process_frame # shaders and probes settle behind the loading screen
	load_box.visible = false; hud.visible = true; state = "play"; if not Game.shot_mode: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _end(won: bool, why: String) -> void:
	var m := Game.mission; var p := Game.player; hud.fade_to = 1.0; await get_tree().create_timer(1.6).timeout; if state != "play": return
	state = "end"; hud.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; get_tree().paused = true; Sfx.stop_speech(); Sfx.set_mood("menu"); if won and id < 4 and Game.cfg.unlocked < id + 1: Game.cfg.unlocked = mini(id + 1, 3); Game.save()
	var acc := "%d%%" % (100.0 * p.hits / p.shots) if p.shots else "No shots fired"; var st := [["Time", "%d:%02d" % [int(m.clock) / 60, int(m.clock) % 60]], ["Enemies stopped", str(m.kills)], ["Accuracy", acc]]; if id == 4: st.push_front(["Wave", str(m.wave)])
	var bt := [["Try again", "retry", 0], ["Main menu", "menu", 0]] if not won else ([["Next mission", "mission", id + 1]] if id < 3 else []) + [["Main menu", "menu", 0], ["Play again", "mission", id]]
	menu.result = {title = "MISSION COMPLETE" if won else ("SKIRMISH OVER" if id == 4 else "MISSION FAILED"), text = why if not won else ["", "Sable is safe. The compound is next.", "The valley can hear you again.", "Anvil is out of Blackridge."][id], stats = st, buttons = bt}; menu.show_screen("end", false)
func _pick(w: String, a: int) -> void:
	match w:
		"mission": Mission.saved = {}; play(a)
		"retry": play(id, Mission.saved.get("cp", 0) if Mission.saved.get("mission", 0) == id else 0)
		"resume": resume()
		"menu": state = "menu"; clear(); world.restore(); _menu_scene()
func pause() -> void: state = "pause"; get_tree().paused = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; menu.stack.clear(); menu.cur = ""; menu.show_screen("pause")
func resume() -> void: menu.close(); get_tree().paused = false; state = "play"; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _unhandled_input(e: InputEvent) -> void: if e.is_action_pressed("pause") and state == "play" and not Game.player.dead: pause(); get_viewport().set_input_as_handled()
func _notification(w: int) -> void: if w == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and not Game.shot_mode: pause()
func _process(dt: float) -> void:
	t += dt; if state == "menu" and cam and world: var a := t * .012 - .4; var c := Vector2(-84, 46) + Vector2(cos(a + 1.9), sin(a + 1.9)) * 46.0; cam.global_position = world.gp(c, 5.2); cam.look_at(world.gp(Vector2(-80, 46), 4.4) + cam.global_basis.x * -9.0)
