// The black sun of Total Eclipse, drawn on a flat square: a dark disc with a burning rim.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.4, 1.0, 0.9, 1.0);
// 0 = nothing there, 1 = the whole eclipse.
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 4.0;

float ripple(float angle, float speed) {
	return sin(angle * 7.0 + TIME * speed) * 0.5 + sin(angle * 13.0 - TIME * speed * 1.7) * 0.3 + sin(angle * 29.0 + TIME * speed * 2.3) * 0.2;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float disc = smoothstep(0.462, 0.45, r);
	float rim = exp(-abs(r - 0.46) * 38.0) * 2.2;
	float rays = exp(-max(r - 0.45, 0.0) * (7.5 - 2.2 * ripple(angle, 0.7)));
	float glow = (rim + rays * 0.55) * (1.0 - disc) * smoothstep(1.0, 0.6, r);
	ALBEDO = color.rgb * glow * energy * amount;
	ALPHA = disc * amount;
}
