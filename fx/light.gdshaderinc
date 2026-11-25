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
// a colour, the more it deepens). Neutral (white, 1, 1, 0) returns c.
vec3 light_step(vec3 c, vec3 tint, float brightness, float saturation, float shadow) {
	vec3 o = c * tint * brightness;
	o = mix(vec3(dot(o, LUMA)), o, saturation);
	o *= 1.0 - shadow * (1.0 - dot(c, LUMA));
	return max(o, vec3(0.0));
}

// A screen-space halftone cell: 0 at a dot's centre, 1 at the cell's corner.
float dot_r(vec2 frag, float size) {
	vec2 f = fract(frag / size) - 0.5;
	return length(f) * 1.41421356;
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

// The picture's own edge facing the light: opaque here, clear toward the light within `width`
// pixels. dir: the unit direction to the light times TEXTURE_PIXEL_SIZE.
float rim_outline(sampler2D tex, vec2 uv, vec2 dir, float width) {
	float clear = 0.0;
	for (int i = 1; i <= 4; i++) {
		clear = max(clear, 1.0 - texture(tex, uv + dir * width * float(i) * 0.25).a);
	}
	return texture(tex, uv).a * clear;
}

// The fill just inside a line that faces the light: a keyed line toward the light within `dist`
// pixels.
float rim_lines(sampler2D tex, vec2 uv, vec2 dir, float dist, vec2 lum_k, vec2 sat_k) {
	float k = 0.0;
	for (int i = 1; i <= 4; i++) {
		vec4 s = texture(tex, uv + dir * dist * float(i) * 0.25);
		k = max(k, line_key(s.rgb, lum_k, sat_k) * s.a);
	}
	return k;
}
