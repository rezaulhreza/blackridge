extends Node
## Settings, input map, remapping, vibration and the shared noise channel that AI hearing listens to.

signal noise_made(pos: Vector3, radius: float, source: Node)
signal settings_changed

const PATH := "user://settings.cfg"
var defaults := {sens_pad = 1.0, sens_mouse = 1.0, invert_y = false, dz_left = .14, dz_right = .10, aim_assist = 1, vibration = 1.0, vol_master = 1.0, vol_music = .7, vol_sfx = 1.0, vol_voice = 1.0, quality = 1, scale = 1, fps = 0, fullscreen = true, difficulty = 1, subtitles = true, fov = 74.0, toggle_aim = false, head_bob = 1.0, unlocked = 1}
var cfg := {}
var pad := false # last device used was a controller
var world: World
var player: Player
var mission: Mission
var shot_mode := false

# action: [label, key or mouse, pad button or axis]
const ACTIONS := {
	"fwd": ["Move forward", KEY_W, "a1-"], "back": ["Move back", KEY_S, "a1+"], "left": ["Move left", KEY_A, "a0-"], "right": ["Move right", KEY_D, "a0+"],
	"look_up": ["Look up", 0, "a3-"], "look_down": ["Look down", 0, "a3+"], "look_left": ["Look left", 0, "a2-"], "look_right": ["Look right", 0, "a2+"],
	"sprint": ["Sprint / steady aim", KEY_SHIFT, "b7"], "melee": ["Melee", KEY_V, "b8"], "aim": ["Aim", "m2", "a4+"], "fire": ["Fire", "m1", "a5+"],
	"equipment": ["Torch / hold to bandage", KEY_F, "b9"], "throw": ["Grenade", KEY_G, "b10"], "jump": ["Jump / vault", KEY_SPACE, "b0"], "crouch": ["Crouch / hold for prone", KEY_C, "b1"],
	"reload": ["Reload / hold to interact", KEY_R, "b2"], "switch": ["Switch weapon", KEY_Q, "b3"], "use": ["Interact", KEY_E, ""], "lean_l": ["Lean left", KEY_Z, ""], "lean_r": ["Lean right", KEY_X, ""], "prone": ["Prone", KEY_CTRL, ""],
	"cmd_move": ["Squad: move there", KEY_1, "b11"], "cmd_follow": ["Squad: regroup", KEY_2, "b12"], "cmd_hold": ["Squad: hold", KEY_3, "b13"], "cmd_attack": ["Squad: suppress", KEY_4, "b14"], "firemode": ["Fire mode", KEY_B, ""], "pause": ["Pause", KEY_ESCAPE, "b6"]}
const PAD_NAMES := {"b0": "Cross", "b1": "Circle", "b2": "Square", "b3": "Triangle", "b4": "Create", "b6": "Options", "b7": "L3", "b8": "R3", "b9": "L1", "b10": "R1", "b11": "D-pad Up", "b12": "D-pad Down", "b13": "D-pad Left", "b14": "D-pad Right", "a4+": "L2", "a5+": "R2", "a0-": "Left stick", "a0+": "Left stick", "a1-": "Left stick", "a1+": "Left stick", "a2-": "Right stick", "a2+": "Right stick", "a3-": "Right stick", "a3+": "Right stick", "b20": "Touchpad"}
var binds := {}

func _enter_tree() -> void:
	process_mode = PROCESS_MODE_ALWAYS; cfg = defaults.duplicate(); var f := ConfigFile.new()
	if f.load(PATH) == OK:
		for k in defaults: cfg[k] = f.get_value("s", k, defaults[k])
	for a in ACTIONS: binds[a] = [f.get_value("k", a, ACTIONS[a][1]), f.get_value("p", a, ACTIONS[a][2])]
	apply_binds()

func save() -> void:
	var f := ConfigFile.new()
	for k in cfg: f.set_value("s", k, cfg[k])
	for a in binds: f.set_value("k", a, binds[a][0]); f.set_value("p", a, binds[a][1])
	if not shot_mode: f.save(PATH)
func setv(k: String, v) -> void: cfg[k] = v; save(); apply(); settings_changed.emit()

func apply_binds() -> void:
	for a in binds:
		if not InputMap.has_action(a): InputMap.add_action(a, .2)
		InputMap.action_erase_events(a)
		for b in binds[a]:
			var e := make_event(b); if e: InputMap.action_add_event(a, e)
	for q in [["ui_accept", "b0"], ["ui_cancel", "b1"], ["ui_up", "b11"], ["ui_down", "b12"], ["ui_left", "b13"], ["ui_right", "b14"]]:
		var e := make_event(q[1]); if not InputMap.action_has_event(q[0], e): InputMap.action_add_event(q[0], e)
func make_event(b) -> InputEvent:
	if b is int:
		if b == 0: return null
		var k := InputEventKey.new(); k.physical_keycode = b; return k
	if b == "": return null
	if b[0] == "m": var m := InputEventMouseButton.new(); m.button_index = int(b.substr(1)); return m
	if b[0] == "b": var j := InputEventJoypadButton.new(); j.button_index = int(b.substr(1)); j.device = -1; return j
	var x := InputEventJoypadMotion.new(); x.axis = int(b.substr(1, b.length() - 2)); x.axis_value = 1.0 if b.ends_with("+") else -1.0; x.device = -1; return x
func bind_name(a: String, p: bool) -> String:
	var b = binds[a][1 if p else 0]
	if b is int: return OS.get_keycode_string(b) if b else "Unbound"
	if b == "": return "Unbound"
	if b[0] == "m": return {"m1": "Left mouse", "m2": "Right mouse", "m3": "Middle mouse"}.get(b, "Mouse " + b.substr(1))
	return PAD_NAMES.get(b, b)
func glyph(a: String) -> String:
	var n := bind_name(a, pad); return {"Cross": "✕", "Circle": "○", "Square": "□", "Triangle": "△"}.get(n, n)

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > .3): pad = true
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and e.relative.length() > 2): pad = false

static func dead(v: Vector2, dz: float) -> Vector2: # radial dead zone, rescaled so motion starts from zero
	var l := v.length(); return Vector2.ZERO if l < dz else v / l * clampf((l - dz) / (.96 - dz), 0, 1)
func stick_move() -> Vector2: return dead(Vector2(Input.get_action_raw_strength("right") - Input.get_action_raw_strength("left"), Input.get_action_raw_strength("back") - Input.get_action_raw_strength("fwd")), cfg.dz_left).limit_length(1)
func stick_look() -> Vector2: return dead(Vector2(Input.get_action_raw_strength("look_right") - Input.get_action_raw_strength("look_left"), Input.get_action_raw_strength("look_down") - Input.get_action_raw_strength("look_up")), cfg.dz_right)
func rumble(weak: float, strong: float, t: float) -> void:
	if pad and cfg.vibration > 0:
		for d in Input.get_connected_joypads(): Input.start_joy_vibration(d, clampf(weak * cfg.vibration, 0, 1), clampf(strong * cfg.vibration, 0, 1), t)
func noise(p: Vector3, radius: float, src: Node = null) -> void: noise_made.emit(p, radius, src)

func apply() -> void:
	var vp := get_viewport(); var q: int = cfg.quality; var win := get_window()
	if not shot_mode: win.mode = Window.MODE_FULLSCREEN if cfg.fullscreen else Window.MODE_WINDOWED
	Engine.max_fps = [0, 60, 30][cfg.fps]
	# The panel is far denser than the M2 can shade at 60 fps, so 3D renders at a target height and MetalFX rebuilds it.
	var out: float = minf([1080.0, 1080.0, 1400.0, 4000.0][q], win.size.y); win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT; win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND; win.content_scale_size = Vector2i(roundi(win.size.x * out / maxf(win.size.y, 1)), int(out))
	var target: float = [600.0, 720.0, 900.0, 1100.0][cfg.scale]; vp.scaling_3d_scale = clampf(target / maxf(out, 1), .3, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if OS.get_name() == "macOS" and RenderingServer.get_current_rendering_driver_name() == "metal" else Viewport.SCALING_3D_MODE_FSR2
	vp.msaa_3d = Viewport.MSAA_DISABLED; vp.use_taa = false; vp.fsr_sharpness = .3; vp.mesh_lod_threshold = [3.0, 1.6, 1.0, .7][q]; vp.positional_shadow_atlas_size = [1024, 2048, 2048, 4096][q]
	RenderingServer.directional_shadow_atlas_set_size([1536, 2048, 3072, 4096][q], true); RenderingServer.directional_soft_shadow_filter_set_quality([1, 2, 2, 3][q])
	if world and world.env:
		world.env.volumetric_fog_enabled = q > 0; world.env.ssao_enabled = q > 0; world.env.ssil_enabled = q > 2; world.env.ssr_enabled = q > 2; world.sun.directional_shadow_max_distance = [50, 80, 110, 140][q]; world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		RenderingServer.environment_set_volumetric_fog_volume_size([48, 56, 64, 96][q], [32, 40, 48, 64][q]); RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW if q < 2 else RenderingServer.ENV_SSAO_QUALITY_LOW, true, .5, 2, 50, 300)
		var k: float = [.62, 1.0, 1.25, 1.6][q]
		for n: MultiMeshInstance3D in get_tree().get_nodes_in_group("grass"): n.visibility_range_end = ([24.0, 66.0][n.get_meta("lod")] if n.has_meta("lod") else 52.0) * k; n.visibility_range_begin = 24.0 * k if n.get_meta("lod", 0) == 1 else 0.0; n.multimesh.visible_instance_count = int(n.multimesh.instance_count * [.5, .85, 1.0, 1.0][q])
		for n: MultiMeshInstance3D in get_tree().get_nodes_in_group("veg"): var l: int = n.get_meta("veg"); n.visibility_range_begin = [0.0, 52.0, 118.0][l] * minf(k, 1.3); n.visibility_range_end = [52.0, 118.0, 0.0][l] * minf(k, 1.3)
	for b in [["Master", "vol_master"], ["Music", "vol_music"], ["World", "vol_sfx"], ["Voice", "vol_voice"]]:
		var i := AudioServer.get_bus_index(b[0]); if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(cfg[b[1]], .0001)))

func photo(path: String) -> void: # dev: also works while another window covers this one, when macOS stops the normal drawing
	if DisplayServer.get_name() == "headless": return
	if DisplayServer.window_can_draw():
		await get_tree().process_frame; await get_tree().process_frame
	else:
		for i in 10: RenderingServer.force_draw(false, .016)
	get_viewport().get_texture().get_image().save_png(path)
