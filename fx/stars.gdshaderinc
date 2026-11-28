// A twinkling starfield (shared by fx/tear.gdshaderinc's other side and the fall's stars):
// up to 3 layers of a hashed grid, one star per lit cell (a third of them), random offset, size and
// colour between `cool` and `pink`; deeper layers have more, smaller stars and are shifted less by
// `parallax`. `sp`: where on the field (screen heights, aspect-correct, for a screen-fixed field).
// Needs fx/noise.gdshaderinc's hash.
#ifndef FX_STARS
#define FX_STARS
vec3 star_field(vec3 c, vec2 sp, int layers, float density, vec3 cool, vec3 pink, vec2 parallax) {
	for (int l = 0; l < 3; l++) {
		if (l >= layers) {
			break;
		}
		float lf = float(l);
		// Deeper layers: more, smaller stars, shifted less by the parallax (slower).
		vec2 pp = (sp - parallax * lf * 0.35) * density * (1.0 + lf * 0.9) + vec2(lf * 17.3);
		vec2 cell = floor(pp);
		vec2 f = fract(pp);
		float h = hash(cell + lf * 13.1);
		if (h < 0.35) {
			vec2 o = vec2(hash(cell + 1.3), hash(cell + 7.7)) * 0.6 + 0.2;
			float size = (0.05 + 0.07 * hash(cell + 3.1)) * (1.0 - lf * 0.3);
			float tw = 0.6 + 0.4 * sin(TIME * (1.0 + h * 4.0) + h * 40.0);
			float s = (1.0 - smoothstep(size * 0.35, size, length(f - o))) * tw;
			c = mix(c, mix(cool, pink, hash(cell + 5.5)), s);
		}
	}
	return c;
}
#endif

// The backdrop's night sky (plans/sky.md SK5; fx/sky.gdshader): like star_field, but each star has
// a brightness rank, and shows once the local strength `s` (0–1) passes it, so the brightest come
// out first. About 1 in 40 is a bright star with a small 4-point glint. Colours: mostly `cool`,
// some `warm`, a rare `pink`. `halftone`: the faintest layer as dots on a grid, sized by brightness
// (the print look). Returns rgb and coverage.
#ifndef FX_SKY_STARS
#define FX_SKY_STARS
vec4 sky_stars(vec2 sp, float density, float s, vec3 cool, vec3 warm, vec3 pink, bool halftone) {
	vec4 acc = vec4(0.0);
	if (s <= 0.0) {
		return acc;
	}
	for (int l = 0; l < 3; l++) {
		float lf = float(l);
		vec2 pp = sp * density * (1.0 + lf * 0.9) + vec2(lf * 17.3);
		vec2 cell = floor(pp);
		vec2 f = fract(pp);
		float h = hash(cell + lf * 13.1);
		if (h >= 0.35) {
			continue;
		}
		float bright = hash(cell + 9.2);
		float vis = clamp((s * 1.25 - (1.0 - bright)) * 5.0, 0.0, 1.0);
		if (vis <= 0.0) {
			continue;
		}
		vec2 o = vec2(hash(cell + 1.3), hash(cell + 7.7)) * 0.6 + 0.2;
		float size = (0.05 + 0.07 * hash(cell + 3.1)) * (1.0 - lf * 0.3) * (0.6 + 0.7 * bright);
		float tw = 0.65 + 0.35 * sin(TIME * (1.0 + h * 4.0) + h * 40.0);
		float st;
		if (halftone && l == 2) {
			st = step(length(f - 0.5), size * 0.9);
		} else {
			vec2 dd = f - o;
			st = 1.0 - smoothstep(size * 0.35, size, length(dd));
			if (bright > 0.975) {
				float ax = (1.0 - smoothstep(0.0, size * 0.22, abs(dd.y))) * (1.0 - smoothstep(size * 0.4, size * 3.4, abs(dd.x)));
				float ay = (1.0 - smoothstep(0.0, size * 0.22, abs(dd.x))) * (1.0 - smoothstep(size * 0.4, size * 3.4, abs(dd.y)));
				st = max(st, max(ax, ay) * 0.85);
			}
		}
		float k = hash(cell + 5.5);
		vec3 col = k < 0.72 ? cool : (k < 0.95 ? warm : pink);
		float a = st * tw * vis * (0.55 + 0.45 * bright);
		if (a > acc.a) {
			acc = vec4(col, a);
		}
	}
	return acc;
}
#endif
