// Faux lighting (plans/light.md). Used by the Workshop's Light bench (light_bench.gdshader, in
// fragment()); written as plain functions so L1's depth shader and L3's light() can share them.
// GDScript twins: AtmosphereDef.line_key, LightStep.shade / LightStep.lit (tests/test_light.gd).

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

// How much a colour reads as an inked line: dark and colourless. 1 below the low ends of both
// ranges, 0 above the high ends, soft between so anti-aliased edges blend.
float line_key(vec3 c, vec2 lum_k, vec2 sat_k) {
	float lum = dot(c, LUMA);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	return (1.0 - smoothstep(lum_k.x, lum_k.y, lum)) * (1.0 - smoothstep(sat_k.x, sat_k.y, sat));
}

// The light step: multiply by the tint, then brightness, saturation, and shadow depth (the darker
// a colour, the more it deepens toward shadow_col; black: it just darkens). Neutral (white, 1, 1,
// 0) returns c.
vec3 light_step(vec3 c, vec3 tint, float brightness, float saturation, float shadow, vec3 shadow_col) {
	vec3 o = c * tint * brightness;
	o = mix(vec3(dot(o, LUMA)), o, saturation);
	o = mix(o, shadow_col, shadow * (1.0 - dot(c, LUMA)));
	return max(o, vec3(0.0));
}

// A screen-space halftone cell: 0 at a dot's centre, 1 at the cell's corner.
float dot_r(vec2 frag, float size) {
	vec2 f = fract(frag / size) - 0.5;
	return length(f) * 1.41421356;
}

// dot_r on a grid turned 45° (the print look's screen angle).
float dot_r45(vec2 frag, float size) {
	return dot_r(mat2(vec2(0.70710678, -0.70710678), vec2(0.70710678, 0.70710678)) * frag, size);
}

// A falloff f (1 at the light, 0 at its radius) as n bands: 1/n .. 1 inside, 0 outside. The outer
// `edge` share of each band is a halftone fringe into the band beyond it (r from dot_r).
float banded(float f, float n, float edge, float r) {
	if (f <= 0.0) {
		return 0.0;
	}
	float x = min(f, 1.0) * n;
	float k = ceil(x);
	float t = edge > 0.0 ? clamp((x - (k - 1.0)) / edge, 0.0, 1.0) : 1.0;
	return (r < t ? k : k - 1.0) / n;
}

// Rims (the picture's own edge facing a light, and the fill just past a line toward it) read the
// picture at 4 points toward the light. Passing TEXTURE into a function isn't supported by the
// Compatibility renderer, so each shader samples inline and combines with these:
// rim_outline = alpha here × max over the samples of (1 − alpha there);
// rim_lines = max over the samples of line_key(there) × alpha there.
