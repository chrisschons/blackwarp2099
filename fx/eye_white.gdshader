// An eye's white and what sits over the irises (plans/eyeballs.md EY1, EY2, EY4; game/eye.gd).
// Two passes of one shader: part 0 the white (its pattern, rim shading, ink outline), drawn under
// the irises; part 1 the highlight dots and, dying, the X, drawn over them (fixed in the white's
// space, so the iris slides under them).
// The pattern's coordinates: GDScript twin EyeDef.pattern_coord (tests/test_eye.gd).
shader_type canvas_item;
#include "res://fx/eye.gdshaderinc"

uniform int part = 0;
uniform float ext = 1.1;
uniform float radius = 40.0;
uniform vec4 white_color : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform float rim = 0.45;
uniform vec4 rim_color : source_color = vec4(0.49, 0.46, 0.56, 1.0);
uniform float outline = 0.06; // in shares of the radius
uniform vec4 outline_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform float ink_width = 0.0;
uniform float ink_interval = 0.75;
uniform vec2 highlight_at = vec2(-0.34, -0.38);
uniform float highlight_size = 0.13;
uniform vec4 highlight_color : source_color = vec4(1.0);
uniform vec2 highlight2_at = vec2(-0.14, -0.2);
uniform float highlight2_size = 0.05;
// The pattern (EyeDef.PatternMode / PatternSpace).
uniform int pattern_mode = 0;
uniform int pattern_space = 0;
uniform sampler2D pattern_tex : filter_linear, repeat_enable;
uniform vec4 pattern_color : source_color = vec4(0.72, 0.08, 0.1, 0.9);
uniform float pattern_scale = 24.0;
uniform vec2 pattern_scroll = vec2(0.0);
uniform float pattern_spin = 0.0;
uniform float veins_amount = 0.45;
uniform float veins_count = 11.0;
uniform float pattern_follows = 1.0;
uniform vec2 look = vec2(0.0); // the iris's offset, shares of the radius
// The marble's style (EyeDef.MarbleStyle): 0 soft, 1 halftone, 2 two-tone, 3 lines.
uniform int marble_style = 0;
uniform float marble_threshold = 0.5;
uniform float marble_dot = 6.0;
uniform float marble_lines = 6.0;
uniform float marble_line_width = 1.5;
// Topographic (mode 6): contour lines of a smooth height field. topo_weight: 0 even, 1 thin to
// thick (each line's width grows with its height), 2 random (each line its own width, swelling
// and thinning along it). topo_index: every Nth line bold (0 off).
uniform float topo_lines = 14.0;
uniform float topo_width = 1.2;
uniform float topo_width_max = 3.5;
uniform int topo_weight = 0;
uniform int topo_index = 0;
uniform float topo_drift = 0.02;
uniform float seed = 0.0;
// The X (part 1): how much (0 none, 1 full), its scale, a texture (Chris's x.svg) or strokes.
uniform float x_amount = 0.0;
uniform float x_scale = 1.0;
uniform vec4 x_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform bool use_x_tex = false;
uniform sampler2D x_tex : filter_linear, repeat_disable;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec2 sphere(vec2 p) {
	float l = length(p);
	float r = min(l, 0.999);
	return l < 0.0001 ? p : p / l * asin(r) / 1.5707963 * 1.5;
}

vec2 rot(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// Screen px per px of the eye's own space here (the camera's zoom × the eye's scale), so line
// widths given in the eye's px stay the same size on the eye however it's zoomed.
float px_scale(vec2 p) {
	return 1.0 / max(length(dFdx(p)) * radius, 0.00001);
}

// The pattern over white colour c at p (white's space): returns the new colour.
vec3 pattern(vec3 c, vec2 p, float r, vec2 frag) {
	if (pattern_mode == 0) {
		return c;
	}
	vec2 eye_p = sphere(p) - look * pattern_follows * 1.2;
	vec2 uv;
	if (pattern_space == 1) {
		uv = world / pattern_scale;
	} else if (pattern_space == 2) {
		uv = frag / pattern_scale;
	} else {
		uv = eye_p * radius / pattern_scale;
	}
	uv = rot(uv, TIME * pattern_spin) - TIME * pattern_scroll / pattern_scale;
	float k = pattern_color.a;
	if (pattern_mode == 1) { // texture
		vec4 t = texture(pattern_tex, uv);
		return mix(c, t.rgb * pattern_color.rgb, t.a * k);
	}
	if (pattern_mode == 2) { // veins: wavy lines from the rim inward, forking, thinning
		float reach = smoothstep(1.0 - veins_amount, 1.0, r);
		vec2 q = eye_p;
		float a = atan(q.y, q.x) / 6.2831853 + 0.5;
		float warp = (fbm(q * 3.0 + seed) - 0.5) * 0.35;
		float v1 = abs(fract(a * veins_count + warp) - 0.5);
		float v2 = abs(fract(a * veins_count * 2.3 + warp * 2.0 + 0.37) - 0.5);
		float aa = fwidth(a * veins_count) + 0.0001;
		float w1 = 0.05 + 0.12 * reach;
		float w2 = 0.04 + 0.1 * smoothstep(1.0 - veins_amount * 0.6, 1.0, r);
		float line = max((1.0 - smoothstep(w1 - aa, w1 + aa, v1)) * reach,
			(1.0 - smoothstep(w2 - aa * 2.3, w2 + aa * 2.3, v2)) * smoothstep(1.0 - veins_amount * 0.6, 1.0, r));
		float blush = reach * 0.25;
		return mix(c, pattern_color.rgb, clamp(line + blush, 0.0, 1.0) * k);
	}
	if (pattern_mode == 3) { // halftone: dots, bigger toward the rim
		float dark = 0.12 + 0.75 * r * r;
		float d = dot_r45(uv * pattern_scale, pattern_scale);
		float aa = 0.08;
		float m = 1.0 - smoothstep(sqrt(dark) - aa, sqrt(dark) + aa, d);
		return mix(c, pattern_color.rgb, m * k);
	}
	if (pattern_mode == 4) { // noise: a slow marbled swirl
		float m = marble_mask(uv, pattern_scale, px_scale(p), marble_style, marble_threshold,
			marble_dot, marble_lines, marble_line_width);
		return mix(c, pattern_color.rgb, m * k);
	}
	if (pattern_mode == 6) { // topographic contours
		vec2 tq = uv * 0.55 + TIME * topo_drift;
		tq += 0.45 * vec2(vnoise(tq * 0.7 + 5.3), vnoise(tq * 0.7 + 9.1)); // a warp: no grid
		float h = vnoise(tq) * 0.56
			+ vnoise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * tq * 1.93 + 11.3) * 0.3
			+ vnoise(mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * tq * 3.71 + 4.1) * 0.14;
		float x = h * topo_lines;
		float line = floor(x + 0.5); // which contour is nearest
		float dl = abs(fract(x + 0.5) - 0.5) / max(fwidth(x), 0.00001); // px to it
		float w = topo_width;
		if (topo_weight == 1) {
			w = mix(topo_width, topo_width_max, clamp(line / topo_lines, 0.0, 1.0));
		} else if (topo_weight == 2) {
			float rnd = hash(vec2(line, seed + 3.7));
			float along = vnoise(uv * 1.7 + line * 7.31);
			w = mix(topo_width, topo_width_max, clamp(rnd * 0.7 + along * 0.6 - 0.15, 0.0, 1.0));
		}
		if (topo_index > 0 && int(mod(line, float(topo_index))) == 0) {
			w = max(w, topo_width_max);
		}
		w *= px_scale(p); // the eye's px to screen px
		float m = 1.0 - smoothstep(w * 0.5 - 0.5, w * 0.5 + 0.5, dl);
		return mix(c, pattern_color.rgb, m * k);
	}
	// stars: the white becomes a window onto a sky of pattern_color with twinkling stars
	vec3 sky = mix(pattern_color.rgb, pattern_color.rgb * 0.4, smoothstep(0.0, 1.0, fbm(uv * 0.3)));
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float h = hash(cell + seed);
	float star = 0.0;
	if (h > 0.82) {
		vec2 at = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.7 + 0.15;
		float size = 0.04 + 0.1 * hash(cell + 1.3);
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + 3.0 * h) + h * 40.0);
		star = (1.0 - smoothstep(size * 0.5, size, length(f - at))) * tw;
	}
	return mix(c, mix(sky, vec3(1.0), star), k);
}

float x_strokes(vec2 p) {
	vec2 q = p / max(x_scale, 0.01);
	float w = 0.13;
	float len = 0.62;
	float d1 = abs(q.x - q.y) * 0.7071;
	float d2 = abs(q.x + q.y) * 0.7071;
	float along = max(abs(q.x + q.y), abs(q.x - q.y)) * 0.7071;
	float d = min(d1, d2);
	float aa = fwidth(d) + 0.002;
	return (1.0 - smoothstep(w - aa, w + aa, d)) * (1.0 - smoothstep(len - aa, len + aa, along));
}

float ink_edge(vec2 direction, float t) {
	vec2 q = direction * 4.2 + seed;
	float lobes = vnoise(q + vec2(t * 0.49, -t * 0.22));
	float ripples = vnoise(direction * 10.5 - vec2(t * 0.68, t * 0.36) + seed);
	return 1.0 + ink_width * (0.38 + lobes * lobes * 1.21 + ripples * 0.36);
}

float ink_coverage(vec2 p, float r, float aa) {
	float outer = ink_edge(p / max(r, 0.0001), TIME);
	float a = 1.0 - smoothstep(outer - aa, outer + aa, r);
	float tick = TIME / ink_interval;
	for (int i = 0; i < 2; i++) {
		float event = floor(tick) - float(i);
		float age = (tick - event) / 1.7;
		if (age < 0.0 || age >= 1.0) {
			continue;
		}
		float angle = 6.2831853 * hash(vec2(event, seed));
		vec2 direction = vec2(cos(angle), sin(angle));
		float start = ink_edge(direction, event * ink_interval) - ink_width * 0.18;
		float travel = mix(2.0, 3.6, hash(vec2(seed + 3.0, event)));
		float spread = ink_width * travel * pow(age, 1.38);
		vec2 q = p - direction * (start + spread);
		float stretch = 1.0 + 0.7 * sin(age * 3.14159265);
		float distance_to_drop = length(vec2(dot(q, direction) / stretch, dot(q, vec2(-direction.y, direction.x))));
		float size = ink_width * mix(0.22, 0.40, hash(vec2(event, seed + 7.0)));
		size *= 1.0 - smoothstep(0.48, 1.0, age);
		a = max(a, 1.0 - smoothstep(size - aa, size + aa, distance_to_drop));
	}
	return a;
}

void fragment() {
	vec2 p = eye_space(UV, ext);
	float r = length(p);
	float aa = max(fwidth(r), 0.0005);
	vec4 o;
	if (part == 0) {
		vec3 c = pattern(white_color.rgb, p, r, FRAGCOORD.xy);
		float shade = rim * pow(clamp(r, 0.0, 1.0), 3.0);
		c = mix(c, rim_color.rgb, shade);
		float inner = 1.0 - smoothstep(1.0 - outline - aa, 1.0 - outline + aa, r);
		c = mix(ink_width > 0.0 ? vec3(0.0) : outline_color.rgb, c, outline > 0.0 ? inner : 1.0);
		float a = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
		if (ink_width > 0.0) {
			float with_border = max(a, ink_coverage(p, r, aa));
			o = vec4(c * (a / max(with_border, 0.0001)), with_border);
		} else {
			o = vec4(c, a);
		}
	} else {
		float d1 = 1.0 - smoothstep(highlight_size - aa, highlight_size + aa, length(p - highlight_at));
		float d2 = highlight2_size > 0.0
			? 1.0 - smoothstep(highlight2_size - aa, highlight2_size + aa, length(p - highlight2_at)) : 0.0;
		o = vec4(highlight_color.rgb, highlight_color.a * max(d1, d2) * (1.0 - x_amount));
		if (x_amount > 0.0) {
			float xm;
			if (use_x_tex) {
				vec2 xuv = p / (max(x_scale, 0.01) * 1.5) * 0.5 + 0.5;
				vec4 xt = texture(x_tex, xuv);
				xm = xt.a * step(abs(xuv.x - 0.5), 0.5) * step(abs(xuv.y - 0.5), 0.5);
			} else {
				xm = x_strokes(p);
			}
			xm *= x_amount;
			o = vec4(mix(o.rgb, x_color.rgb, xm), max(o.a, xm));
		}
	}
	o = eye_dissolve(o, p);
	o.rgb = eye_look(o.rgb, SCREEN_UV.y);
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
