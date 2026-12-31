extends Node
## Dev: works through every menu with synthetic controller events, then plays, pauses, dies and retries. args: ui
var main: Node
var n := 0
func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS; main = get_parent(); _run()
func say(s: String) -> void: print("QA ui ", s)
func check(ok: bool, s: String) -> void: say(("ok   " if ok else "FAIL ") + s)
func idle(s := .25) -> void: await get_tree().create_timer(s, true, false, true).timeout
func pad(b: int) -> void:
	for d in [true, false]:
		var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = b; e.pressed = d; e.pressure = 1.0 if d else 0.0; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
	await idle(.12)
func snap(nm: String) -> void: n += 1; await Game.photo("res://shots/p_%02d_%s.png" % [n, nm])
func focus() -> String: var f := get_viewport().gui_get_focus_owner(); return f.text if f is Button else "none"
func to(t: String) -> void:
	for i in 40:
		if focus() == t: return
		await pad(JOY_BUTTON_DPAD_DOWN)
	check(false, "reach " + t + ", stopped on " + focus())
func reach(st: String) -> void:
	for i in 200:
		if main.state == st: return
		await idle(.1)
func _run() -> void:
	var M: Menu = main.menu; await idle(1.5); await snap("main"); check(focus() != "none", "main menu has focus: " + focus())
	await to("Campaign"); await pad(JOY_BUTTON_A); check(M.cur == "missions", "campaign opens"); await snap("missions"); await pad(JOY_BUTTON_B); check(M.cur == "main", "circle goes back"); check(focus() == "Campaign", "focus returns to Campaign: " + focus())
	await to("Settings"); await pad(JOY_BUTTON_A); await snap("settings"); check(M.cur == "settings", "settings opens"); await to("Aim assist"); var v0 = Game.cfg.aim_assist; await pad(JOY_BUTTON_DPAD_RIGHT); check(Game.cfg.aim_assist != v0, "right changes aim assist %s to %s" % [v0, Game.cfg.aim_assist]); await pad(JOY_BUTTON_DPAD_LEFT); check(Game.cfg.aim_assist == v0, "left restores it")
	await to("Subtitles"); await idle(.3); await snap("settings_low"); await pad(JOY_BUTTON_B)
	await to("Controls"); await pad(JOY_BUTTON_A); await snap("controls"); check(M.cur == "controls", "controls opens")
	var nm: String = Game.ACTIONS.melee[0]; var old = Game.binds.melee[1]; var other = Game.binds["throw"][1] if Game.binds.has("throw") else null; await to(nm); await pad(JOY_BUTTON_A); await idle(.3); await pad(JOY_BUTTON_DPAD_UP); check(Game.binds.melee[1] == "b%d" % JOY_BUTTON_DPAD_UP, "melee remapped %s to %s" % [old, Game.binds.melee[1]]); await snap("remap")
	var seen := {}; var dup := ""
	for a in Game.binds:
		var k := str(Game.binds[a][1]); if k != "" and seen.has(k): dup += "%s=%s(%s) " % [a, seen[k], k]
		seen[k] = a
	say("shared pad inputs: " + dup); await to("Restore defaults"); await pad(JOY_BUTTON_A); check(Game.binds.melee[1] == old, "defaults restored"); await pad(JOY_BUTTON_B); check(M.cur == "main", "back at main")
	await to("Campaign"); await pad(JOY_BUTTON_A); await pad(JOY_BUTTON_A); await reach("play")
	check(main.state == "play", "mission starts from the pad"); await idle(2); var mi := Game.mission; await pad(JOY_BUTTON_START); check(main.state == "pause" and get_tree().paused, "options pauses"); var c0: float = mi.clock; await idle(.5); check(is_equal_approx(mi.clock, c0), "clock stops in pause"); await snap("pause"); await pad(JOY_BUTTON_B); check(main.state == "play" and not get_tree().paused, "circle resumes")
	Mission.saved = {mission = 1, cp = 1, ammo = Game.player.ammo.duplicate(true), frags = 1, bandages = 2}; await idle(.5); Game.player.hit(Game.player.global_position, Vector3.FORWARD, 400, null); await reach("end")
	check(main.state == "end", "death ends the mission"); await idle(.3); await snap("end"); check(focus() == "Try again", "end screen focus: " + focus()); await pad(JOY_BUTTON_A); await reach("play")
	check(main.state == "play" and Game.mission.cp == 1 and not Game.player.dead, "retry starts at checkpoint 1"); check(Game.player.frags == 1, "retry keeps the saved equipment"); await idle(1.5); await snap("retry")
	await pad(JOY_BUTTON_START); await to("Leave mission"); await pad(JOY_BUTTON_A); await idle(1.0); check(main.state == "menu" and M.cur == "main", "main menu from pause"); await snap("menu_again"); main.play(4); await idle(.3)
	while main.state != "play": await idle(.1)
	await idle(3); check(Game.mission.id == 4 and Game.mission.team.size() == 2, "skirmish starts"); await snap("skirmish"); say("done"); get_tree().quit()
