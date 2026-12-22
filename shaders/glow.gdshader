// Additive glow for VFX (projectiles, shockwaves, particles, runes).
// energy > 1 pushes the colour into HDR so the environment's bloom picks it up.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 3.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;
uniform bool use_vertex_color = false;

void fragment() {
	vec4 c = color;
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb * energy;
	ALPHA = c.a * alpha;
}
