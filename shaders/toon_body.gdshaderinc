// The shared part of the toon shaders: toon (solid), toon_cutout (holes in the texture)
// and toon_blend (soft see-through edges, for eyes and lashes). Edit the look here.

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 shadow_color : source_color = vec4(0.56, 0.5, 0.72, 1.0);
uniform float band_offset : hint_range(-1.0, 1.0) = 0.0;
uniform float band_smooth : hint_range(0.001, 0.5) = 0.2;
// How much warm colour sits on the edge between light and shadow. 0 turns it off.
uniform float edge_warmth : hint_range(0.0, 1.0) = 0.3;
uniform float specular_size : hint_range(0.0, 0.5) = 0.06;
uniform float specular_strength = 0.4;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.9, 1.0);
uniform float rim_strength = 0.5;
uniform float rim_width : hint_range(0.0, 1.0) = 0.28;
// 0 = rim in rim_color, 1 = rim in a brighter version of the surface's own colour (anime heroes).
uniform float rim_from_base : hint_range(0.0, 1.0) = 0.0;
// 1 = the rim only shows on the side facing the sun, like a light catching the edge.
uniform float rim_lit_side : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength = 0.0;
// How dark cast shadows are (from other objects and from the model's own parts). Anime heroes
// use less, so a coat or hair doesn't plunge their legs or face into darkness.
uniform float cast_shadow_strength : hint_range(0.0, 1.0) = 1.0;

// Set per object from code (hit flash) without duplicating the material.
instance uniform float flash = 0.0;
// Direction the sun shines (world space). Set once for every toon material by Main.
global uniform vec3 sun_direction;

void fragment() {
	vec4 picture = texture(albedo_texture, UV);
	vec3 base = albedo.rgb * picture.rgb;
	ALBEDO = base;
#ifdef CUTOUT
	ALPHA = albedo.a * picture.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;  // smooth hair tips with MSAA instead of jagged steps
#endif
#ifdef BLEND
	ALPHA = albedo.a * picture.a;
#endif
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.04, fres);
	// Which side the sun is on, in view space (the sun is the first directional light).
	vec3 sun_dir = normalize((VIEW_MATRIX * vec4(-sun_direction, 0.0)).xyz);
	rim *= mix(1.0, smoothstep(-0.1, 0.3, dot(NORMAL, sun_dir)), rim_lit_side);
	vec3 rim_tint = mix(rim_color.rgb, base * 1.6 + 0.08, rim_from_base);
	EMISSION = base * emission_strength
		+ rim_tint * rim * rim_strength * 0.5
		+ vec3(flash) * 2.5;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float shadow = mix(1.0, smoothstep(0.4, 0.6, ATTENUATION), cast_shadow_strength);
		float lit = smoothstep(band_offset, band_offset + band_smooth, ndl) * shadow;
		vec3 tone = mix(shadow_color.rgb, vec3(1.0), lit);
		tone += vec3(1.0, 0.4, 0.25) * edge_warmth * lit * (1.0 - lit);
		DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
		vec3 h = normalize(VIEW + LIGHT);
		float spec = smoothstep(1.0 - specular_size, 1.0 - specular_size + 0.01, dot(NORMAL, h)) * lit;
		SPECULAR_LIGHT += spec * specular_strength * LIGHT_COLOR / PI;
	} else {
		float lit = smoothstep(0.0, 0.08, ndl) * ATTENUATION;
		DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;
	}
}
