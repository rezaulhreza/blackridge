class_name Menu
extends Control
## All menu screens. Built in code, fully usable with a controller, a keyboard or a mouse.
signal picked(what: String, arg: int)
const INK := Color(.93, .94, .92)
const AMBER := Color(.96, .74, .36)
var f_m: Font = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
var f_b: Font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
var box: VBoxContainer
var stack := []          # screens to go back to
var cur := ""
var shade: ColorRect
var capture := {}
var note: Label
var root_name := "main"
var result := {}
const OPT := [
	["head", "Controller"], ["sens_pad", "Stick sensitivity", .3, 2.5, .1], ["aim_assist", "Aim assist", ["Off", "Light", "Strong"]], ["dz_left", "Left stick dead zone", .04, .35, .01], ["dz_right", "Right stick dead zone", .04, .35, .01], ["vibration", "Vibration", 0.0, 1.0, .1], ["invert_y", "Invert look", ["Off", "On"]], ["toggle_aim", "Aim", ["Hold", "Toggle"]],
	["head", "Mouse and view"], ["sens_mouse", "Mouse sensitivity", .2, 3.0, .1], ["fov", "Field of view", 60.0, 95.0, 1.0], ["head_bob", "Head movement", 0.0, 1.0, .1],
	["head", "Picture"], ["quality", "Quality", ["Low", "Medium", "High", "Ultra"]], ["scale", "Render detail", ["Performance", "Balanced", "Sharp", "Full"]], ["fps", "Frame rate", ["Unlocked", "60", "30"]], ["fullscreen", "Display", ["Window", "Full screen"]],
	["head", "Game and sound"], ["difficulty", "Difficulty", ["Recruit", "Regular", "Veteran"]], ["subtitles", "Subtitles", ["Off", "On"]], ["vol_master", "Master volume", 0.0, 1.0, .05], ["vol_music", "Music", 0.0, 1.0, .05], ["vol_sfx", "Effects", 0.0, 1.0, .05], ["vol_voice", "Voices", 0.0, 1.0, .05]]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; set_anchors_and_offsets_preset(PRESET_FULL_RECT); shade = ColorRect.new(); shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT); shade.mouse_filter = MOUSE_FILTER_IGNORE; add_child(shade)
	var sh := Shader.new(); sh.code = "shader_type canvas_item; uniform float k = .8; void fragment(){ COLOR = vec4(.018,.022,.024, mix(k, k * .12, smoothstep(.10,.78,UV.x)) + .22 * smoothstep(.5,1.0,UV.y)); }"; var m := ShaderMaterial.new(); m.shader = sh; shade.material = m
	var th := Theme.new(); th.default_font = f_m; th.default_font_size = 28; theme = th
func px(v: float) -> int: return int(v * get_viewport_rect().size.y / 1080.0)
func show_screen(n: String, push := true) -> void:
	if push and cur != "": stack.append([cur, _focus_index()])
	cur = n; if box: box.get_parent().queue_free() if box.has_meta("scroll") else box.queue_free()
	visible = true; box = VBoxContainer.new(); box.add_theme_constant_override("separation", px(6)); var wide := n in ["settings", "controls"]
	if wide:
		var sc := ScrollContainer.new(); sc.follow_focus = true; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; sc.position = Vector2(px(110), px(230)); sc.size = Vector2(px(900), px(700)); add_child(sc); sc.add_child(box); box.set_meta("scroll", 1); box.custom_minimum_size.x = px(880)
	else: add_child(box); box.position = Vector2(px(110), px({"main": 420, "missions": 330, "pause": 400, "end": 330}.get(n, 400)))
	if note: note.queue_free()
	note = Label.new(); note.add_theme_font_size_override("font_size", px(24)); note.modulate = Color(1, 1, 1, .62); add_child(note); note.position = Vector2(px(112), px(992)); (shade.material as ShaderMaterial).set_shader_parameter("k", .93 if wide else .84); var t := ""
	match n:
		"main":
			t = "BLACKRIDGE"; if Game.cfg.unlocked > 1: _btn("Continue", func(): picked.emit("mission", mini(Game.cfg.unlocked, 3)))
			_btn("Campaign", func(): show_screen("missions")); _btn("Skirmish", func(): picked.emit("mission", 4)); _btn("Settings", func(): show_screen("settings")); _btn("Controls", func(): show_screen("controls")); _btn("Quit", func(): get_tree().quit()); note.text = "%s select" % ("✕" if Game.pad else "Enter")
		"missions":
			t = "CAMPAIGN"
			for i in [1, 2, 3]: var open: bool = i <= Game.cfg.unlocked; var b := _btn("%d   %s" % [i, Mission.INFO[i][0].capitalize()], func(): picked.emit("mission", i)); b.disabled = not open; b.focus_mode = FOCUS_ALL; b.focus_entered.connect(func(): note.text = Mission.INFO[i][1] if open else "Finish the previous mission to open this one.")
			_btn("Back", back)
		"pause": t = "PAUSED"; _btn("Resume", func(): picked.emit("resume", 0)); _btn("Restart from checkpoint", func(): picked.emit("retry", 0)); _btn("Settings", func(): show_screen("settings")); _btn("Controls", func(): show_screen("controls")); _btn("Leave mission", func(): picked.emit("menu", 0))
		"end":
			t = result.title; var l := _label(result.text, 30, Color(.93, .94, .92, .8)); l.custom_minimum_size.y = px(60)
			for q in result.stats: _row_text(q[0], q[1])
			var sp := Control.new(); sp.custom_minimum_size.y = px(26); box.add_child(sp)
			for q in result.buttons: _btn(q[0], func(): picked.emit(q[1], q[2]))
		"settings":
			t = "SETTINGS"
			for o in OPT:
				if o[0] == "head": _label(o[1], 26, AMBER)
				else: _opt(o)
			_btn("Back", back); note.text = "%s back" % ("○" if Game.pad else "Esc")
		"controls": t = "CONTROLS"; _binds()
	var h := Label.new(); h.text = t; h.add_theme_font_override("font", f_b); h.add_theme_font_size_override("font_size", px(118 if n == "main" else 76)); h.modulate = INK; h.name = "title"; for c in get_children(): if c.has_meta("title"): c.queue_free()
	h.set_meta("title", 1); add_child(h); h.position = Vector2(px(106), px(238 if n == "main" else (92 if wide else (230 if n != "end" else 200)))); _wrap.call_deferred(); _focus_first.call_deferred()
func _wrap() -> void: # down from the last entry goes to the first
	var f := box.get_children().filter(func(c: Control): return c.focus_mode == FOCUS_ALL)
	if f.size() > 1: f[-1].focus_neighbor_bottom = f[-1].get_path_to(f[0]); f[0].focus_neighbor_top = f[0].get_path_to(f[-1])
func _focus_index() -> int: var f := get_viewport().gui_get_focus_owner(); return f.get_index() if f and f.get_parent() == box else 0
func _focus_first(i := -1) -> void:
	if i >= 0 and i < box.get_child_count() and box.get_child(i).focus_mode == FOCUS_ALL: box.get_child(i).grab_focus(); return
	for c: Control in box.get_children(): if c.focus_mode == FOCUS_ALL: c.grab_focus(); return
func back() -> void:
	if stack.is_empty():
		if cur == "pause": picked.emit("resume", 0)
	else: var q: Array = stack.pop_back(); show_screen(q[0], false); _focus_first.call_deferred(q[1])
	Sfx.ui("ui_back", -10)
func close() -> void: visible = false; stack.clear(); cur = ""
func _label(s: String, z: float, c: Color) -> Label: var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", px(z)); l.modulate = c; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; l.custom_minimum_size.y = px(z * 1.8); box.add_child(l); return l
func _style(b: Button) -> void:
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	var f := StyleBoxFlat.new(); f.bg_color = Color(.96, .74, .36, .10); f.border_width_left = px(4); f.border_color = AMBER; f.content_margin_left = px(18); b.add_theme_stylebox_override("focus", f); var e := StyleBoxEmpty.new(); e.content_margin_left = px(18); for s in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(s, e)
	b.add_theme_color_override("font_color", Color(.93, .94, .92, .78)); b.add_theme_color_override("font_focus_color", INK); b.add_theme_color_override("font_hover_color", INK); b.add_theme_color_override("font_pressed_color", AMBER); b.add_theme_color_override("font_disabled_color", Color(.9, .9, .9, .28)); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.mouse_entered.connect(b.grab_focus); b.focus_entered.connect(func(): if is_inside_tree(): Sfx.ui("ui_move", -20))
func _btn(s: String, c: Callable) -> Button:
	var b := Button.new(); b.text = s; b.add_theme_font_size_override("font_size", px(40)); b.custom_minimum_size = Vector2(px(560), px(58)); _style(b); b.pressed.connect(func(): Sfx.ui("ui_ok", -12); c.call()); box.add_child(b); return b
func _row_text(a: String, b: String) -> void:
	var h := HBoxContainer.new(); var l := Label.new(); l.text = a; l.custom_minimum_size.x = px(300); l.modulate.a = .6; var r := Label.new(); r.text = b; for x in [l, r]: x.add_theme_font_size_override("font_size", px(30)); h.add_child(x)
	box.add_child(h)
func _val(o: Array) -> String:
	var v = Game.cfg[o[0]]; if o[2] is Array: return o[2][int(v)]
	return str(int(v)) if o[4] >= 1 else ("%d%%" % roundi(v * 100))
func _opt(o: Array) -> void: # left and right change the value
	var b := Button.new(); b.custom_minimum_size = Vector2(px(860), px(48)); b.add_theme_font_size_override("font_size", px(30)); _style(b); b.text = o[1]; var l := Label.new(); l.text = _val(o); l.add_theme_font_size_override("font_size", px(30)); l.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE); l.offset_left = -px(320); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_child(l)
	var ch := func(d: int):
		var v = Game.cfg[o[0]]; if o[2] is Array: var n: int = posmod(int(v) + d, o[2].size()); Game.setv(o[0], bool(n) if v is bool else n)
		else: Game.setv(o[0], clampf(snappedf(v + o[4] * d, o[4]), o[2], o[3]))
		l.text = _val(o); Sfx.ui("ui_move", -14); if o[0] == "vibration": Game.rumble(.5, .5, .15)
	b.pressed.connect(func(): ch.call(1)); b.gui_input.connect(func(e: InputEvent):
		if e.is_action_pressed("ui_left", true): ch.call(-1); b.accept_event()
		elif e.is_action_pressed("ui_right", true): ch.call(1); b.accept_event())
	box.add_child(b)
func _binds() -> void:
	note.text = "Select an action, then press the new key or button."
	for a in Game.ACTIONS:
		if a.begins_with("look_"): continue
		var b := Button.new(); b.custom_minimum_size = Vector2(px(860), px(46)); b.add_theme_font_size_override("font_size", px(28)); _style(b); b.text = Game.ACTIONS[a][0]; var i := 0
		for p in [false, true]: var l := Label.new(); l.text = Game.bind_name(a, p); l.modulate.a = .8; l.add_theme_font_size_override("font_size", px(28)); l.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE); l.offset_left = px(440 + i * 210); l.offset_right = l.offset_left + px(200); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b.add_child(l); i += 1
		b.pressed.connect(func(): if capture.is_empty(): capture = {a = a, b = b, t = Time.get_ticks_msec() + 180}; note.text = "Press the new control for “%s”." % Game.ACTIONS[a][0]); box.add_child(b)
	_btn("Restore defaults", func():
		for a in Game.ACTIONS: Game.binds[a] = [Game.ACTIONS[a][1], Game.ACTIONS[a][2]]
		Game.apply_binds(); Game.save(); show_screen("controls", false))
	_btn("Back", back)
func _input(e: InputEvent) -> void:
	if not visible: return
	if capture.size():
		if Time.get_ticks_msec() < capture.t: get_viewport().set_input_as_handled(); return
		var v = null; var slot := 0
		if e is InputEventKey and e.pressed: v = e.physical_keycode
		elif e is InputEventMouseButton and e.pressed: v = "m%d" % e.button_index
		elif e is InputEventJoypadButton and e.pressed: v = "b%d" % e.button_index; slot = 1
		elif e is InputEventJoypadMotion and absf(e.axis_value) > .7: v = "a%d%s" % [e.axis, "+" if e.axis_value > 0 else "-"]; slot = 1
		if v == null: return
		get_viewport().set_input_as_handled(); var a: String = capture.a; for o in Game.binds: if o != a and typeof(Game.binds[o][slot]) == typeof(v) and Game.binds[o][slot] == v: Game.binds[o][slot] = Game.binds[a][slot] # swap, so nothing is left unbound
		Game.binds[a][slot] = v; Game.apply_binds(); Game.save(); capture = {}; var i := _focus_index(); show_screen("controls", false); _focus_first.call_deferred(i); return
	if e.is_action_pressed("ui_cancel") or (e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE): if cur != "main" and cur != "end": get_viewport().set_input_as_handled(); back()
