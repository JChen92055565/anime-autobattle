// The throat of Final Supper, drawn on a flat square on the ground: a whirlpool into the dark.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.2, 0.35, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 3.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float swirl = sin(angle * 5.0 + 9.0 * log(r + 0.05) + TIME * 9.0) * 0.5 + 0.5;
	float fine = sin(angle * 11.0 + 16.0 * log(r + 0.05) + TIME * 14.0) * 0.5 + 0.5;
	float edge = smoothstep(1.0, 0.93, r);
	float depth = smoothstep(0.12, 0.95, r);
	float light = pow(swirl, 4.0) * 0.55 * depth + pow(fine, 7.0) * 0.4 * depth + exp(-abs(r - 0.93) * 26.0) * 1.6;
	ALBEDO = color.rgb * light * energy * edge * amount;
	ALPHA = edge * amount;
}
