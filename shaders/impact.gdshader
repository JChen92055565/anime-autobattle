// The flash where a blow lands (HitFX): a drawn shape on a flat square that faces the camera.
// kind 0 = slash, 1 = spiky burst, 2 = magic ring, 3 = healing sparkle.
// Every flash shares one material; what differs is set per instance.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float energy = 1.5;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float kind = 1.0;
instance uniform float seed = 0.0;
instance uniform float angle = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

float rand(float n) {
	return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

// Every shape returns how far inside it a point is: 0 at the edge, 1 in the middle.

// A curved cut, sharp at both ends. It is drawn from one end to the other, then thins out.
float slash(vec2 p) {
	float along = p.x * 0.5 + 0.5;
	float drawn = smoothstep(0.0, 0.3, progress) * 1.15;
	float gone = smoothstep(0.25, 1.0, progress);
	float thick = 0.15 * sin(clamp(along, 0.0, 1.0) * PI) * (1.0 - gone);
	float off = abs(p.y - 0.28 * (p.x * p.x - 0.4));
	return along < drawn ? 1.0 - off / max(thick, 0.0001) : -1.0;
}

// Spikes of different lengths that shoot out and break up from the middle.
float burst(vec2 p) {
	float r = length(p);
	float turn = (atan(p.y, p.x) / TAU + 0.5) * 11.0;
	float n = mod(floor(turn), 11.0);
	float side = abs(fract(turn) - 0.5) * 2.0;
	float reach = mix(0.45, 1.0, rand(n)) * mix(0.55, 1.0, smoothstep(0.0, 0.35, progress));
	float edge = mix(reach, 0.2, pow(side, 0.55));
	float hole = smoothstep(0.2, 1.0, progress) * 1.05;
	return min((edge - r) / 0.22, (r - hole) / 0.12 + step(hole, 0.0001));
}

// A ring that grows and thins, with a four-pointed star inside it.
float ring(vec2 p) {
	float r = length(p);
	float size = mix(0.25, 0.88, 1.0 - pow(1.0 - progress, 3.0));
	// Thick on some sides and thin on others, like a brush stroke.
	float brush = 0.25 + 0.75 * abs(sin(atan(p.y, p.x) * 1.5 + seed * TAU + progress * 2.0));
	float thick = 0.17 * (1.0 - progress) * brush;
	float circle = 1.0 - abs(r - size) / max(thick, 0.0001);
	float star = 1.0 - (sqrt(abs(p.x)) + sqrt(abs(p.y))) / max(0.95 * (1.0 - progress), 0.0001);
	return max(circle, star * 2.0);
}

// Little four-pointed stars that rise and go out one after another.
float sparkle(vec2 p) {
	float inside = -1.0;
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		float life = clamp(progress * 1.6 - rand(n + 9.0) * 0.6, 0.0, 1.0);
		vec2 spot = vec2(rand(n) - 0.5, rand(n + 4.0) * 0.9 - 0.75 + life * 0.6) * 1.2;
		vec2 q = abs(p - spot);
		float size = 0.62 * sin(life * PI);
		inside = max(inside, 1.0 - (sqrt(q.x) + sqrt(q.y)) / max(size, 0.0001));
	}
	return inside * 2.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	p = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * p;
	float inside;
	if (kind < 0.5) {
		inside = slash(p);
	} else if (kind < 1.5) {
		inside = burst(p);
	} else if (kind < 2.5) {
		inside = ring(p);
	} else {
		inside = sparkle(mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p);
	}
	// Drawn like in anime: a white middle with an edge in the hero's colour, no blur.
	float core = smoothstep(0.45, 0.6, inside);
	ALBEDO = mix(tint.rgb * energy, vec3(1.0) * energy, core);
	ALPHA = smoothstep(0.0, 0.12, inside) * (1.0 - smoothstep(0.75, 1.0, progress));
}
