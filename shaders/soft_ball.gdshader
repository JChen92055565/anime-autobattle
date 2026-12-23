// A soft ball of light on a flat square that always faces the camera (bursts in cutscenes).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 3.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float soft = pow(max(1.0 - r, 0.0), 1.6);
	ALBEDO = mix(color.rgb, vec3(1.0), smoothstep(0.55, 0.0, r) * 0.7) * soft * energy * amount;
}
