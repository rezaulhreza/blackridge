shader_type canvas_item;
// Wounds, suppression and shock on screen: desaturation, dark edges, light smear. No red paint over the view.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float hurt = 0.0; uniform float supp = 0.0; uniform float shock = 0.0; uniform float fade = 0.0; uniform float dead = 0.0;
void fragment(){
	vec2 c = UV - .5; float r = dot(c, c); vec2 o = c * r * (supp * .020 + shock * .05 + dead * .03);
	vec3 a = vec3(texture(scr, SCREEN_UV + o * 1.4).r, texture(scr, SCREEN_UV).g, texture(scr, SCREEN_UV - o * 1.4).b);
	float b = (supp * .5 + shock + dead * .8) * smoothstep(.02, .3, r) * .008; if (b > .0002) { for (int i = 0; i < 8; i++) { float t = float(i) * .785; a += texture(scr, SCREEN_UV + vec2(cos(t), sin(t)) * b).rgb; } a /= 9.0; }
	float l = dot(a, vec3(.3, .59, .11)); a = mix(a, vec3(l) * vec3(1.02, .98, .96), clamp(hurt * .62 + dead * .75, 0.0, .85));
	float edge = smoothstep(.10, .52, r * (1.0 + .06 * sin(TIME * 5.0) * hurt)); a *= 1.0 - edge * (.20 + hurt * .62 + supp * .34 + dead * .5); a = mix(a, a * vec3(1.0, .52, .46), edge * hurt * .75);
	COLOR = vec4(a * (1.0 - fade), 1.0);
}
