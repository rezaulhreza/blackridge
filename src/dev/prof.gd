extends Node
## Dev: pauses a mission at its start and times the same view with one feature off at a time. args: mission=N,cp prof
func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS; _go()
func ms(k: int) -> float:
	for i in 8: await get_tree().process_frame
	var a := Time.get_ticks_usec(); for i in k: await get_tree().process_frame
	return (Time.get_ticks_usec() - a) / 1000.0 / k
func t(n: String, off: Callable, on: Callable) -> void:
	var a := await ms(20); off.call(); var b := await ms(30); var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); on.call(); var c := await ms(20)
	print("QA prof %-18s %5.1f ms, saves %5.1f   %d k prims %d draws" % [n, b, (a + c) * .5 - b, pr / 1000, dc])
func _go() -> void:
	while get_parent().state != "play": await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout; get_tree().paused = true; var g := Game; var w := Game.world; var e := w.env; var vp := get_viewport(); var hud: Control = get_parent().hud; var no := func(): pass
	print("QA prof size ", get_window().size, " out ", vp.get_visible_rect().size, " scale ", snappedf(vp.scaling_3d_scale, .01), " mode ", vp.scaling_3d_mode)
	await ms(120); await t("base", no, no)
	var sh := func(on: bool): w.sun.shadow_enabled = on
	var gr := func(on: bool): for n in get_tree().get_nodes_in_group("grass"): n.visible = on
	var tr := func(on: bool): for n in get_tree().get_nodes_in_group("veg"): n.visible = on
	var fo := func(on: bool): e.volumetric_fog_enabled = on
	var ao := func(on: bool): e.ssao_enabled = on
	var gl := func(on: bool): e.glow_enabled = on; e.adjustment_enabled = on
	var pb := func(on: bool): for p in w.probes: p.visible = on
	var hd := func(on: bool): hud.visible = on
	var all := {"sun shadow": sh, "grass": gr, "trees": tr, "vol fog": fo, "ssao": ao, "glow and lut": gl, "probes": pb, "hud": hd}
	for k in all: all[k].call(false); print("QA prof cumulative without %s: %.1f ms" % [k, await ms(30)])
	for k in all: all[k].call(true)
	await ms(60)
	var m := vp.scaling_3d_mode; var s := vp.scaling_3d_scale
	await t("bilinear", func(): vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR, func(): vp.scaling_3d_mode = m)
	await t("scale x.5", func(): vp.scaling_3d_scale = s * .5, func(): vp.scaling_3d_scale = s)
	await t("lod x4", func(): vp.mesh_lod_threshold *= 4, func(): vp.mesh_lod_threshold /= 4)
	await t("4 to 2 splits", func(): w.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, func(): w.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	for k in all: await t("no " + k, all[k].bind(false), all[k].bind(true))
	get_tree().quit()
