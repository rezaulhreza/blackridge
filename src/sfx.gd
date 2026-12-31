extends Node
## Pooled spatial audio. Buses switch between outdoor echo and indoor reverb; gunfire layers near, crack, tail and distance.

var lib := {}
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var ix := 0
var fx := 0
var beds := {}
var music := {}
var mood := ""
var radio: AudioStreamPlayer
var radio_q := []
var lines := {}
var indoor := 0.0
var muffle := 0.0
var spoke := {}
signal subtitle(who: String, text: String)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in ["Music", "Voice", "World", "Verb"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.set_bus_send(AudioServer.get_bus_index("Verb"), "World"); var w := AudioServer.get_bus_index("World"); var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 20500; AudioServer.add_bus_effect(w, lp); var cp := AudioEffectCompressor.new(); cp.threshold = -14; cp.ratio = 3.5; cp.attack_us = 400; cp.release_ms = 140; AudioServer.add_bus_effect(w, cp); var lm := AudioEffectHardLimiter.new(); lm.ceiling_db = -.5; AudioServer.add_bus_effect(0, lm)
	var rv := AudioEffectReverb.new(); rv.room_size = .35; rv.damping = .55; rv.wet = .30; rv.dry = 1.0; rv.hipass = .1; AudioServer.add_bus_effect(AudioServer.get_bus_index("Verb"), rv)
	for d in ["res://assets/audio/", "res://assets/audio/vo/"]:
		for f in ResourceLoader.list_directory(d): if f.ends_with(".wav"): lib[f.get_basename()] = load(d + f)
	if FileAccess.file_exists("res://assets/audio/vo/lines.json"): lines = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/vo/lines.json"))
	for i in 52: var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.panning_strength = 1.0; add_child(p); pool.append(p)
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); flat.append(p)
	radio = AudioStreamPlayer.new(); radio.bus = "Voice"; add_child(radio)
	for n in ["wind", "birds", "rain", "rain_roof"]: beds[n] = _bed(n, "World")
	for n in ["mus_menu", "mus_tense", "mus_action"]: music[n] = _bed(n, "Music")

func _bed(n: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = loop(n); p.bus = bus; p.volume_db = -80; add_child(p); return p
func loop(n: String) -> AudioStream:
	var s: AudioStreamWAV = lib.get(n); if s: s = s.duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
	return s
func pick(n: String) -> AudioStream:
	if lib.has(n): return lib[n]
	var c := 0
	while lib.has(n + str(c)): c += 1
	return lib[n + str(randi() % c)] if c else null

func at(n: String, p: Vector3, db := 0.0, pitch := 1.0, dist := 90.0, unit := 6.0) -> AudioStreamPlayer3D:
	var cam := get_viewport().get_camera_3d(); if cam == null or cam.global_position.distance_to(p) > dist: return null
	var s := pick(n); if s == null: return null
	var q := pool[ix]; for i in pool.size():
		ix = (ix + 1) % pool.size(); if not pool[ix].playing: q = pool[ix]; break
	q.stream = s; q.global_position = p; q.volume_db = db; q.pitch_scale = pitch * randf_range(.96, 1.04); q.max_distance = dist; q.unit_size = unit; q.bus = "Verb" if indoor > .5 else "World"; q.attenuation_filter_cutoff_hz = 5000; q.attenuation_filter_db = -20
	var hidden := false
	if cam.global_position.distance_to(p) > 5 and dist > 30: # sources behind walls lose their highs
		var r := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, .3, 0), 1); var h := cam.get_world_3d().direct_space_state.intersect_ray(r); hidden = not h.is_empty() and h.position.distance_to(p) > 1.2
	if hidden: q.volume_db -= 5; q.attenuation_filter_cutoff_hz = 1500
	q.play(); return q
func ui(n: String, db := 0.0, pitch := 1.0, bus := "World") -> void:
	var s := pick(n); if s == null: return
	fx = (fx + 1) % flat.size(); var q := flat[fx]; q.stream = s; q.volume_db = db; q.pitch_scale = pitch; q.bus = bus; q.play()

## Sound reaches the listener after its travel time; far shots lose their crack.
func gunshot(p: Vector3, kind: String, own := false) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	if own: ui("%s" % kind, -5, randf_range(.97, 1.03)); ui("tail_in" if indoor > .5 else "tail_out", -10 if indoor > .5 else -11, randf_range(.95, 1.05)); return
	var d := cam.global_position.distance_to(p); var f := func():
		if d < 130: at("enemy" if kind != "pistol" else "pistol", p, 6 - d * .02, randf_range(.94, 1.05), 300, 16)
		if d > 25: at("dist", p, 4 + minf(d, 160) * .03, randf_range(.92, 1.08), 700, 40)
	if d < 14: f.call()
	else: get_tree().create_timer(d / 343.0).timeout.connect(f)
func boom(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(p) if cam else 0.0
	get_tree().create_timer(d / 343.0 + .001).timeout.connect(func(): at("explo", p, 12, randf_range(.9, 1.08), 600, 26); at("explo_far", p, 4, 1.0, 900, 60))
	if d < 14: ui("ring", -8 - d); muffle = maxf(muffle, 1.0 - d / 16.0)

func say(who: Node3D, key: String, pr := 0) -> void: # spoken in the world, one line per speaker, light global throttle
	if not lib.has(key): return
	var t := Time.get_ticks_msec(); var id := who.get_instance_id(); if t < spoke.get(id, 0) or (pr == 0 and t < spoke.get("g", 0)): return
	spoke[id] = t + 2600; spoke["g"] = t + 700; var q := at(key, who.global_position + Vector3(0, 1.6, 0), 5, who.get_meta("pitch", 1.0), 75, 9); if q: q.bus = "Verb" if indoor > .5 else "World"
	if q and Game.cfg.subtitles and lines.has(key) and (key.begins_with("voss") or key.begins_with("dek")): subtitle.emit("Voss" if key.begins_with("voss") else "Dekker", lines[key])
const WHO := {"cmd": "Overwatch"}
func speak(key: String, who := "Overwatch") -> void: radio_q.append([key, who]) # mission dialogue, queued
func stop_speech() -> void: radio_q.clear(); radio.stop()

func ambience(w: String) -> void:
	var v := {"overcast": [-17, -15, -80, -80], "storm": [-9, -80, -11, -80], "dawn": [-19, -11, -80, -80]}.get(w, [-17, -80, -80, -80]) as Array; var i := 0
	for n in ["wind", "birds", "rain", "rain_roof"]: beds[n].set_meta("v", float(v[i])); if not beds[n].playing: beds[n].play()
	for n in ["wind", "birds", "rain", "rain_roof"]: beds[n].set_meta("v", float(v[i])); i += 1
func set_mood(m: String) -> void:
	if m == mood: return
	mood = m; if music.has("mus_" + m) and not music["mus_" + m].playing: music["mus_" + m].play()

func _process(dt: float) -> void:
	if not radio.playing and radio_q.size() and not get_tree().paused:
		var q: Array = radio_q.pop_front(); if lib.has(q[0]): radio.stream = lib[q[0]]; radio.volume_db = -2; radio.play(); subtitle.emit(q[1], lines.get(q[0], ""))
	for n in beds: var t: float = beds[n].get_meta("v", -80.0); if n in ["wind", "birds", "rain"]: t -= indoor * (9 if n != "rain" else 7); beds[n].volume_db = move_toward(beds[n].volume_db, t, dt * 30)
	if beds.has("rain_roof"): beds.rain_roof.volume_db = -14 if indoor > .5 and beds.rain.get_meta("v", -80.0) > -40 else -80
	for n in music:
		var tgt: float = {"menu": -9.0, "tense": -14.0, "action": -11.0}.get(mood, -80.0) if n == "mus_" + mood else -80.0; var c: float = music[n].volume_db; music[n].volume_db = move_toward(c, tgt, dt * (24 if tgt > c else 16)); if music[n].volume_db < -78 and music[n].playing and n != "mus_" + mood: music[n].stop()
	muffle = move_toward(muffle, 0, dt * .28); var f: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("World"), 0); f.cutoff_hz = lerpf(20500, 650, pow(clampf(muffle, 0, 1), .5))
