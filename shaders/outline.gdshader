// Inverted-hull outline: draws the back faces slightly pushed out along the
// normals in a flat dark colour. Used as next_pass of the toon material.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.06, 0.04, 0.1, 1.0);
uniform float thickness = 0.022;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
