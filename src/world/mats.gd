class_name Mats
extends RefCounted
## Material library. Names map to PBR sets with per-use scale and tint.

const T := "res://assets/tex/"
const DEF := { # name: [texture, metres per tile, tint, options]
	"plaster": ["painted_plaster_wall", 3.4, Color(.74, .72, .64), {layer = .40, l2 = "red_brick_03", s2 = 1.7, t2 = Color(.95, .84, .76)}],
	"plaster_ochre": ["painted_plaster_wall", 3.4, Color(.70, .58, .38), {layer = .43, l2 = "red_brick_03", s2 = 1.7, t2 = Color(.95, .84, .76)}],
	"plaster_green": ["painted_plaster_wall", 3.4, Color(.46, .54, .42), {layer = .39, l2 = "brick_wall_10", s2 = 1.7, t2 = Color(1.2, 1.1, 1.0)}],
	"plaster_blue": ["painted_plaster_wall", 3.4, Color(.42, .50, .55), {layer = .42, l2 = "red_brick_03", s2 = 1.7, t2 = Color(.95, .84, .76)}],
	"brick_old": ["red_brick_plaster_patch_02", 2.6, Color(.80, .74, .70), {desat = .3}],
	"brick": ["red_brick_03", 1.9, Color(.82, .78, .76), {desat = .2}],
	"brick_dark": ["brick_wall_10", 2.0, Color(1.1, 1.05, 1.0), {desat = .3}],
	"concrete": ["concrete_wall_008", 3.0, Color(.72, .72, .70), {}],
	"block": ["concrete_block_wall", 3.2, Color(1.5, 1.5, 1.5), {desat = .3}],
	"precast": ["precast_concrete_wall", 2.6, Color(.8, .8, .78), {}],
	"conc_floor": ["damaged_concrete_floor", 3.0, Color(1.5, 1.5, 1.5), {desat = .5}],
	"slab": ["hangar_concrete_floor", 4.0, Color(2.0, 2.0, 1.95), {desat = .3}],
	"rubble": ["concrete_debris", 2.0, Color(.68, .66, .62), {}],
	"wood_floor": ["old_wooden_floor_01", 2.2, Color(.82, .74, .66), {desat = .6, outdoor = 0.0}],
	"lino": ["old_linoleum_flooring_01", 2.0, Color(.48, .46, .42), {desat = .4, outdoor = 0.0}],
	"tiles": ["dirty_tiles", 2.0, Color(1.1, 1.1, 1.05), {desat = .4, outdoor = 0.0}],
	"wallpaper": ["decrepit_wallpaper", 2.6, Color(.98, .93, .80), {layer = .36, l2 = "rough_plaster_broken", s2 = 1.0, t2 = Color(.6, .56, .5), outdoor = 0.0, desat = .5}],
	"int_paint": ["painted_plaster_wall", 3.0, Color(.60, .64, .56), {layer = .35, l2 = "plastered_wall_04", s2 = 1.0, t2 = Color(.62, .60, .56), outdoor = 0.0, grime = .8, desat = .35}],
	"ceiling": ["plastered_wall_04", 3.0, Color(.85, .83, .78), {outdoor = 0.0, grime = .7}],
	"planks": ["weathered_planks", 2.0, Color(1.05, 1.02, .98), {}],
	"planks_grey": ["wood_planks_grey", 1.7, Color(1.1, 1.08, 1.05), {}],
	"paint_wood": ["wood_planks_grey", 1.1, Color(1.35, 1.32, 1.20), {desat = .75, grime = .7}],
	"ply": ["plywood", 2.0, Color(.62, .56, .48), {}],
	"roof_grey": ["grey_roof_tiles", 2.4, Color(.72, .70, .68), {desat = .45, grime = .25}],
	"roof_red": ["clay_roof_tiles_02", 2.6, Color(.52, .46, .42), {desat = .35, grime = .4}],
	"corr": ["worn_corrugated_iron", 2.4, Color(.72, .74, .74), {}],
	"corr_grey": ["corrugated_iron_02", 2.2, Color(1.15, 1.2, 1.2), {grime = .8}],
	"corr_rust": ["rusty_corrugated_iron", 2.2, Color(.85, .8, .78), {}],
	"rust": ["rusty_metal_02", 1.6, Color(.42, .34, .30), {desat = .25}],
	"metal_green": ["green_metal_rust", 1.6, Color(.62, .66, .56), {desat = .45}],
	"metal_red": ["rusty_painted_metal", 1.8, Color(.7, .7, .68), {desat = .2}],
	"tread": ["metal_plate", 1.2, Color(1.1, 1.1, 1.1), {desat = .5}],
	"grate": ["metal_grate_rusty", 1.0, Color(.6, .58, .56), {desat = .5}],
	"asphalt": ["worn_asphalt", 3.0, Color(1.4, 1.4, 1.45), {desat = .4}],
	"bark": ["pine_bark", .9, Color(.72, .64, .58), {grime = 0.0, desat = .2, scale_v = .5}],
	"sandbag": ["hessian", .28, Color(.82, .78, .70), {grime = .7}],
	"canvas": ["hessian", .22, Color(.34, .38, .26), {grime = .5}],
	"gun": ["gunmetal", .12, Color(1, 1, 1), {grime = 0.0, outdoor = .5}],
	"gun_bright": ["gunmetal", .10, Color(3.4, 3.3, 3.2), {grime = 0.0, rough_mul = .7}],
	"poly": ["polymer", .05, Color(1, 1, 1), {grime = 0.0, outdoor = .4}],
	"poly_tan": ["polymer", .05, Color(4.2, 3.7, 2.7), {grime = 0.0, outdoor = .4}],
	"burnt": ["rusty_metal_02", 1.9, Color(.13, .11, .10), {desat = .55, grime = 0.0}],
	"dark": ["polymer", .3, Color(.45, .45, .45), {grime = 0.0}],
	"rubber": ["polymer", .2, Color(.8, .78, .75), {grime = .6}],
	"heli": ["green_metal_rust", 5.0, Color(.34, .36, .30), {desat = .6, grime = .2}],
}
static var cache := {}
static var noise_t: Texture2D

static func tex(n: String) -> Texture2D:
	return load(n) if ResourceLoader.exists(n) else null

static func get_mat(k: String) -> Material:
	if cache.has(k): return cache[k]
	if noise_t == null: noise_t = load("res://assets/gen/noise.png")
	var m: Material
	if DEF.has(k):
		var d: Array = DEF[k]; var s := ShaderMaterial.new(); s.shader = load("res://shaders/surface.gdshader")
		s.set_shader_parameter("diff", tex(T + d[0] + "_diff.jpg")); s.set_shader_parameter("nor", tex(T + d[0] + "_nor.jpg")); s.set_shader_parameter("arm", tex(T + d[0] + "_arm.jpg"))
		s.set_shader_parameter("noise_t", noise_t); s.set_shader_parameter("tint", d[2]); s.set_shader_parameter("scale", Vector2(1.0 / d[1], d[3].get("scale_v", 1.0) / d[1]))
		for o in ["grime", "outdoor", "rough_mul", "metal_mul", "nor_depth", "desat"]:
			if d[3].has(o): s.set_shader_parameter(o, d[3][o])
		if d[3].has("layer"):
			for q in [["diff2", "_diff"], ["nor2", "_nor"], ["arm2", "_arm"]]: s.set_shader_parameter(q[0], tex(T + d[3].l2 + q[1] + ".jpg"))
			s.set_shader_parameter("layer", d[3].layer); s.set_shader_parameter("scale2", d[3].s2); s.set_shader_parameter("tint2", d[3].t2)
		m = s
	else:
		var s := StandardMaterial3D.new(); m = s
		match k:
			"black": s.albedo_color = Color(.012, .012, .012); s.roughness = .9
			"white_emit": s.emission_enabled = true; s.emission = Color(1, .93, .78); s.emission_energy_multiplier = 5.0
			"red_emit": s.emission_enabled = true; s.emission = Color(1, .06, .03); s.emission_energy_multiplier = 6.0
			"glass": s.albedo_color = Color(.55, .62, .62, .16); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = .06; s.metallic_specular = .8; s.cull_mode = BaseMaterial3D.CULL_DISABLED
			"dirty_glass": s.albedo_color = Color(.10, .11, .10, .93); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.roughness = .18; s.metallic_specular = .8
			"brass": s.albedo_color = Color(.50, .36, .17); s.metallic = 1; s.roughness = .38
			"lens": s.albedo_color = Color(.02, .03, .05); s.metallic = .6; s.roughness = .06
			"flag_red": s.albedo_color = Color(.35, .05, .04); s.roughness = .9
			_: s.albedo_color = Color(.3, .3, .3); push_warning("no material " + k)
	cache[k] = m
	return m
