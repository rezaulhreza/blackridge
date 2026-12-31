shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
global uniform float wind; global uniform float wetness; global uniform vec3 player_pos;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform float fade_dist = 55.0;
varying float h; varying vec3 tone;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz; h = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float n = textureLod(noise_t, o.xz / 60.0, 0.0).r; float gust = textureLod(noise_t, o.xz / 34.0 - TIME * vec2(.05,.028) * (1.0 + wind), 0.0).r;
	vec2 dir = vec2(.86,.5); float b = (gust - .35) * wind * 1.1 + sin(TIME * 3.2 + w.x * 2.1 + w.z * 1.7) * .06 * wind;
	vec2 off = dir * b * h * h * .32;
	vec3 d = o - player_pos; float pd = length(d.xz); off += normalize(d.xz + .001) * smoothstep(.95,.1,pd) * step(abs(d.y),1.6) * .38 * h;
	float fd = smoothstep(fade_dist, fade_dist * .62, distance(o, CAMERA_POSITION_WORLD));
	vec3 lo = (inverse(MODEL_MATRIX) * vec4(off.x, -length(off) * .4, off.y, 0.0)).xyz; VERTEX += lo; VERTEX.y *= fd;
	tone = mix(vec3(.138,.138,.080), vec3(.086,.106,.050), n) ; tone = mix(tone, vec3(.170,.142,.082), smoothstep(.45,.8, INSTANCE_CUSTOM.x + (n - .5) * .5) * .75) * mix(.75,1.1, COLOR.r);
	NORMAL = normalize(vec3(NORMAL.x * .3, 1.0, NORMAL.z * .3));
}
void fragment(){ if (!FRONT_FACING) NORMAL = -NORMAL; float ao = mix(.42, 1.0, h); ALBEDO = tone * ao * mix(1.0,.78,wetness); ROUGHNESS = mix(.9,.68,wetness); SPECULAR = .0; BACKLIGHT = tone * .22 * h; AO = ao; AO_LIGHT_AFFECT = .3; }
