// A ball of living fire on a flat square that always faces the camera (Foxfire Dominion).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.7, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float lick = noise(vec2(p.x * 3.5, p.y * 2.5 + TIME * 3.2)) * 0.6 + noise(vec2(p.x * 8.0, p.y * 6.0 + TIME * 6.0)) * 0.4;
	vec2 q = vec2(p.x * (1.0 + 0.7 * max(-p.y, 0.0)), p.y > 0.0 ? p.y : p.y * 0.62);
	float r = length(q) + (lick - 0.5) * 0.45 * smoothstep(0.35, -0.7, p.y);
	float fire = smoothstep(0.62, 0.2, r);
	float core = smoothstep(0.34, 0.08, length(p));
	float halo = pow(max(1.0 - length(p), 0.0), 2.5) * 0.35;
	ALBEDO = (color.rgb * (fire + halo) + core_color.rgb * core * 1.4) * energy * amount;
}
