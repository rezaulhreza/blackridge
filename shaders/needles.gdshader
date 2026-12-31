shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
global uniform float wind; global uniform float wetness;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0); uniform float cut = .42; uniform float sway = 1.0;
varying float shade; varying float dk;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz; float t = TIME * (.7 + wind * .9);
	float ph = o.x * .13 + o.z * .17;
	float big = sin(t * .8 + ph) + .5 * sin(t * 1.7 + ph * 2.3);
	vec3 off = vec3(big, 0.0, big * .55) * pow(max(VERTEX.y,0.0) / 18.0, 1.6) * .32 * wind;
	off += vec3(sin(t*3.1+VERTEX.x*2.0+ph), sin(t*2.7+VERTEX.z*2.0+ph*3.0), cos(t*2.9+VERTEX.y+ph)) * COLOR.r * .07 * wind;
	VERTEX += off * sway; shade = COLOR.g; dk = COLOR.b;
	NORMAL = normalize(NORMAL);
}
void fragment(){
	vec4 c = texture(tex, UV); c.rgb *= mix(vec3(.82,.80,.74), vec3(.50,.50,.46), dk);
	float a = c.a; // sharpen by mip to keep density at distance
	vec2 ts = vec2(textureSize(tex,0)) ; vec2 dx = dFdx(UV) * ts, dy = dFdy(UV) * ts; float mip = max(0.0, .5 * log2(max(dot(dx,dx), dot(dy,dy))));
	a *= 1.0 + mip * .28;
	ALPHA = a; ALPHA_SCISSOR_THRESHOLD = cut;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0,1,0,0)).xyz, .35));
	ALBEDO = c.rgb * tint * shade * mix(1.0,.8,wetness); ROUGHNESS = .8; BACKLIGHT = c.rgb * tint * .22 * shade; AO = shade; AO_LIGHT_AFFECT = .25;
}
