shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
global uniform float wetness;
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D diff2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D nor2 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D arm2 : filter_linear_mipmap, repeat_enable;
uniform float layer = 0.0; uniform float scale2 = 1.0; uniform vec3 tint2 : source_color = vec3(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 scale = vec2(1.0);
uniform float grime = .5; uniform float outdoor = 1.0; uniform float rough_mul = 1.0; uniform float metal_mul = 1.0; uniform float nor_depth = 1.0; uniform float desat = 0.0;
varying vec3 wp; varying float up; varying vec4 col;
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; up = (MODEL_MATRIX * vec4(NORMAL,0.0)).y; col = COLOR; UV *= scale; }
void fragment(){
	vec3 a = texture(diff, UV).rgb; vec3 r = texture(arm, UV).rgb;
	vec3 n1 = texture(noise_t, (wp.xz + wp.y * vec2(.7,.31)) / 9.0).rgb; vec3 n2 = texture(noise_t, vec2(wp.x + wp.z, wp.y * .35) / 3.1).rgb;
	vec3 nt = texture(nor, UV).rgb; float rim = 0.0; float lk = 0.0;
	a = mix(a, vec3(dot(a, vec3(.3,.59,.11))), desat) * tint * mix(.80, 1.12, n1.r);
	if (layer > 0.0) { // render coat broken away to the wall behind
		float k = texture(noise_t, UV * .19 + .13).r * .55 + texture(noise_t, UV * .53).g * .33 + texture(noise_t, UV * 2.6).b * .12 - (1.0 - smoothstep(0.0,.9,col.g*4.0)) * .10;
		float th = layer; lk = 1.0 - smoothstep(th - .008, th + .008, k); rim = (1.0 - smoothstep(0.0,.035,abs(k - th)));
		vec2 u2 = UV * scale2; vec3 b = texture(diff2, u2).rgb * tint2; vec3 r2 = texture(arm2, u2).rgb; a = mix(a, b, lk); r = mix(r, r2, lk); nt = mix(nt, texture(nor2, u2).rgb, lk); nt.xy += vec2(dFdx(k), -dFdy(k)) * rim * 2.5; a *= 1.0 - rim * .42 * lk; }
	float streak = smoothstep(.45,.9, n2.g + n1.g * .35) * grime * (1.0 - abs(up)); // water runs down walls only
	float foot = (1.0 - smoothstep(0.0, .55 + n1.b * .6, col.g * 4.0)) * grime * col.r; // splashback near the ground
	a = mix(a, a * vec3(.46,.42,.36), streak * .65); a = mix(a, vec3(.075,.060,.043), foot * .72);
	float w = wetness * outdoor * col.b; a *= mix(1.0, .62, w);
	ALBEDO = a; ROUGHNESS = clamp(mix(r.g, r.g * .5, w * clamp(.45 + up * .6, .25, 1.0)) * rough_mul, .05, 1.0); METALLIC = r.b * metal_mul; AO = r.r; AO_LIGHT_AFFECT = .3;
	NORMAL_MAP = nt; NORMAL_MAP_DEPTH = nor_depth; SPECULAR = .42;
}
