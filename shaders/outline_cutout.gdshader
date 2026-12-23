// The outline for textures with holes in them: no line where the texture is see-through.
// width_texture can make the line thinner in places (VRoid uses it around the eyes and mouth).
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.24, 0.13, 0.14, 1.0);
uniform float thickness = 0.011;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D width_texture : hint_default_white;

void vertex() {
	VERTEX += NORMAL * thickness * textureLod(width_texture, UV, 0.0).r;
}

void fragment() {
	ALBEDO = outline_color.rgb;
	ALPHA = texture(albedo_texture, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
