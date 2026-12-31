shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Collimated sight: the dot sits at infinity along the bore axis, so it stays on target when the eye moves.
uniform float glow = 5.0;
varying mat3 inv;
void vertex(){ inv = inverse(mat3(MODELVIEW_MATRIX)); }
void fragment(){
	vec3 d = normalize(inv * VERTEX); vec2 p = d.xy / max(-d.z, .001);
	float r = length(p); float px = fwidth(r); float dot_ = 1.0 - smoothstep(.0011, .0011 + px * 1.2, r); float halo = exp(-r * 420.0) * .22;
	float ring = (1.0 - smoothstep(.0007, .0007 + px * 1.2, abs(r - .0135))) * .55;
	float k = clamp(dot_ + halo + ring, 0.0, 1.0);
	ALBEDO = mix(vec3(.10,.13,.16), vec3(1.0,.055,.03) * glow, k); ALPHA = max(k, .055);
}
