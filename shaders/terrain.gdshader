shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
global uniform float wetness; global uniform float rain;
uniform sampler2D hmap : filter_nearest, repeat_disable;
uniform sampler2D nmap : filter_linear_mipmap, repeat_disable;
uniform sampler2D splat : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D d0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D n0 : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D a0 : filter_linear_mipmap;
uniform sampler2D d1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D n1 : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D a1 : filter_linear_mipmap;
uniform sampler2D d2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D n2 : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D a2 : filter_linear_mipmap;
uniform sampler2D d3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D n3 : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D a3 : filter_linear_mipmap;
varying vec3 wp;
void vertex(){
	vec3 w = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float h = texelFetch(hmap, ivec2(clamp(round(w.xz + 320.0), vec2(0.0), vec2(640.0))), 0).r;
	VERTEX.y = h + VERTEX.y;
	wp = vec3(w.x, h, w.z);
	NORMAL = vec3(0,1,0); TANGENT = vec3(1,0,0); BINORMAL = vec3(0,0,1);
}
void fragment(){
	vec2 uv = (wp.xz + 320.5) / 641.0;
	vec4 s = texture(splat, uv);
	vec3 mac = texture(noise_t, wp.xz / 47.0).rgb; vec3 fine = texture(noise_t, wp.xz / 6.0).rgb;
	vec2 dx = dFdx(wp.xz), dy = dFdy(wp.xz);
	float hn = (fine.b - .5) * .7 + (fine.g - .5) * .5;
	float m = smoothstep(.28,.62, s.r + hn * .6), g = smoothstep(.25,.75, s.g + hn), v = smoothstep(.35,.65, s.b + hn * .5);
	g *= (1.0 - m) * (1.0 - v); v *= 1.0 - m * .55; m *= 1.0 - v * .6;
	float f = max(0.0, 1.0 - m - g - v);
	float t = m + g + v + f; m/=t; g/=t; v/=t; f/=t;
	vec3 al = vec3(0.0), nn = vec3(0.0), ar = vec3(0.0); vec2 u;
	if (f > .01) { u = wp.xz * .36; al += f * textureGrad(d0,u,dx*.36,dy*.36).rgb * mix(vec3(.36,.31,.24), vec3(.56,.48,.38), mac.r); nn += f * textureGrad(n0,u,dx*.36,dy*.36).rgb; ar += f * textureGrad(a0,u,dx*.36,dy*.36).rgb; }
	if (g > .01) { u = wp.xz * .42; al += g * textureGrad(d1,u,dx*.42,dy*.42).rgb * mix(vec3(.145,.160,.108), vec3(.222,.224,.156), mac.g); nn += g * textureGrad(n1,u,dx*.42,dy*.42).rgb; ar += g * textureGrad(a1,u,dx*.42,dy*.42).rgb; }
	if (m > .01) { u = wp.xz * .40; al += m * textureGrad(d2,u,dx*.4,dy*.4).rgb * mix(vec3(.72,.62,.52), vec3(.95,.82,.68), mac.b); nn += m * textureGrad(n2,u,dx*.4,dy*.4).rgb; ar += m * textureGrad(a2,u,dx*.4,dy*.4).rgb; }
	if (v > .01) { u = wp.xz * .33; al += v * textureGrad(d3,u,dx*.33,dy*.33).rgb * mix(vec3(.62), vec3(.85), mac.r); nn += v * textureGrad(n3,u,dx*.33,dy*.33).rgb; ar += v * textureGrad(a3,u,dx*.33,dy*.33).rgb; }
	al *= mix(.78, 1.12, mac.r);
	float pud = smoothstep(.60,.72, s.a * (.62 + wetness * .52) + (fine.g - .5) * .55 + (mac.g - .5) * .5 - (ar.r - .7) * .3) * smoothstep(.02,.25, wetness);
	float wet = clamp(wetness * (.75 + .5 * m) , 0.0, 1.0);
	al *= mix(1.0, .56, wet); float rough = mix(ar.g, ar.g * .55, wet * (.45 + .55 * max(m, v)));
	al = mix(al, vec3(.030,.026,.020), pud * .82); rough = mix(rough, .04, pud);
	vec3 base = texture(nmap, uv).rgb * 2.0 - 1.0; // x, z, y
	vec3 bn = normalize(vec3(base.x, base.z, base.y));
	vec3 tn = nn * 2.0 - 1.0; tn.z = sqrt(max(0.0, 1.0 - dot(tn.xy, tn.xy)));
	vec2 rip = vec2(0.0);
	if (rain > .01 && pud > .05) { vec2 c = wp.xz * 5.0; vec2 id = floor(c); vec2 q = fract(c) - .5; float r = fract(sin(dot(id, vec2(12.98,78.23))) * 43758.5); float ph = fract(TIME * 1.4 + r); float d = length(q); rip = q / max(d,.01) * sin((d - ph * .5) * 60.0) * smoothstep(.06,.0,abs(d - ph * .5)) * (1.0 - ph) * .35 * rain; }
	vec2 dn = mix(tn.xy * 1.15, rip, pud);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bn + vec3(dn.x, 0.0, -dn.y)), 0.0)).xyz);
	ALBEDO = al; ROUGHNESS = clamp(rough, .04, 1.0); METALLIC = 0.0; SPECULAR = mix(mix(.10, .24, m), .5, pud); // low, or slopes facing the sun glare white AO = mix(ar.r, 1.0, pud); AO_LIGHT_AFFECT = .3;
}
