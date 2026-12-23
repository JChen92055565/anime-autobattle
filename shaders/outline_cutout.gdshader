// The outline for textures with holes in them: no line where the texture is see-through.
// width_texture can make the line thinner in places (VRoid uses it around the eyes and mouth).
// The width is in screen pixels, so the line looks the same in every battle view and in close-ups.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.24, 0.13, 0.14, 1.0);
// Line width in pixels at 1080p (scaled with the window height).
uniform float thickness = 1.6;
// 0 = line in outline_color, 1 = line in a dark version of the colour underneath (anime style).
uniform float tint_from_texture : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D width_texture : hint_default_white;

void vertex() {
	float depth = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.1);
	float model_scale = max(length(MODEL_MATRIX[0].xyz), 0.001);
	// World units per screen pixel at this depth.
	float per_pixel = 2.0 * depth / PROJECTION_MATRIX[1][1] / 1080.0;
	VERTEX += NORMAL * thickness * per_pixel / model_scale * textureLod(width_texture, UV, 0.0).r;
}

void fragment() {
	vec4 picture = texture(albedo_texture, UV);
	ALBEDO = mix(outline_color.rgb, picture.rgb * outline_color.rgb * 1.6, tint_from_texture);
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
