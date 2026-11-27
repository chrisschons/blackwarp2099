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
