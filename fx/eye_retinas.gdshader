// A boss eye's retinas (plans/eyeballs.md EY5), procedural, like the warp tear's balls: each
// retina a full circle that melds into its neighbours where they come close (a metaball field:
// Σ r² / d², the edge at 1, so one alone is exactly its circle). Two passes of one shader, both
// clipped to the inside of the white's outline: part 0 the merged retinas, with either blended
// individual fills or a single marble pattern across the field; part 1 the pupils, melding over them.
shader_type canvas_item;
#include "res://fx/eye.gdshaderinc"

uniform int part = 0;
uniform float ext = 1.1;
uniform float clip_r = 0.94;
uniform int count = 0;
// x, y: middle (white's space), z: radius, w: weight (0 gone, 1 full).
uniform vec4 balls[8];
uniform vec4 dark[8];
uniform vec4 light[8];
uniform float pupils[8]; // share of each retina's radius
uniform vec4 pupil_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform float spin = 0.0; // the streaks turn with the orbit (radians)
uniform float seed = 0.0;
uniform float fade = 1.0;
uniform float pupil_k = 1.0;
uniform float radius = 40.0; // the white's, in the eye's px
// EyeDef.RetinaFill: 0 per-retina streaks, 1 per-retina marble, 2 shared marble in eye space.
uniform int fill = 0;
uniform float fill_scale = 24.0; // the eye's px per swirl
uniform vec4 shared_dark : source_color = vec4(0.227, 0.051, 0.063, 1.0);
uniform vec4 shared_light : source_color = vec4(0.878, 0.510, 0.227, 1.0);
uniform int marble_style = 0;
uniform float marble_threshold = 0.5;
uniform float marble_dot = 6.0;
uniform float marble_lines = 6.0;
uniform float marble_line_width = 1.5;

void fragment() {
	vec2 p = eye_space(UV, ext);
	float aa0 = max(fwidth(length(p)), 0.0005);
	float clip = 1.0 - smoothstep(clip_r - aa0, clip_r + aa0, length(p));
	vec4 o = vec4(0.0);
	if (part == 0) {
		float f = 0.0;
		vec3 col = vec3(0.0);
		float px = 1.0 / max(length(dFdx(p)) * radius, 0.00001); // screen px per eye px
		for (int i = 0; i < 8; i++) {
			if (i >= count) {
				break;
			}
			vec4 b = balls[i];
			vec2 q = p - b.xy;
			float d2 = max(dot(q, q), 0.000001);
			float k = b.w * b.z * b.z / d2;
			f += k;
			if (fill == 2) {
				continue;
			}
			float fi = float(i) * 17.3 + seed;
			if (fill == 1) {
				float sa = spin + fi;
				vec2 rq = vec2(cos(sa) * q.x - sin(sa) * q.y, sin(sa) * q.x + cos(sa) * q.y);
				vec2 uv = rq * radius / fill_scale + fi;
				float m = marble_mask(uv, fill_scale, px, marble_style, marble_threshold, marble_dot,
					marble_lines, marble_line_width);
				col += mix(light[i].rgb, dark[i].rgb, m) * k;
				continue;
			}
			float ur = sqrt(d2) / max(b.z, 0.0001);
			vec2 ang = q / sqrt(d2);
			ang = vec2(cos(spin) * ang.x - sin(spin) * ang.y, sin(spin) * ang.x + cos(spin) * ang.y);
			float streak = vnoise(ang * 7.0 + fi) * 0.6 + vnoise(ang * 19.0 + ur * 2.0 + fi) * 0.4;
			float g = mix(0.25, 1.0, streak) * (0.55 + 0.45 * smoothstep(0.2, 0.75, ur));
			col += mix(dark[i].rgb, light[i].rgb, g) * k;
		}
		if (fill == 2) {
			vec2 uv = p * radius / fill_scale + seed;
			float m = marble_mask(uv, fill_scale, px, marble_style, marble_threshold, marble_dot,
				marble_lines, marble_line_width);
			col = mix(shared_light.rgb, shared_dark.rgb, m);
		} else {
			col /= max(f, 0.0001);
			col *= 1.0 - 0.6 * (1.0 - smoothstep(1.0, 1.5, f)); // a dark rim where the field thins
		}
		float aa = max(fwidth(f), 0.001);
		o = vec4(col, smoothstep(1.0 - aa, 1.0 + aa, f) * fade);
	} else {
		// The pupils melt together too: their own field, each 1 at its edge (round: r² / d²; a
		// slit: a lens, |x| / w + (y / h)², pointed at both ends).
		float f = 0.0;
		for (int i = 0; i < 8; i++) {
			if (i >= count) {
				break;
			}
			vec4 b = balls[i];
			float pr = pupils[i] * pupil_k * b.w * b.z; // in the white's space
			if (pr <= 0.0) {
				continue;
			}
			vec2 q = p - b.xy;
			float g;
			if (pupil_shape == 1) {
				float w = max(pr * 0.55, 0.002);
				float h = max(slit_length * b.z, w);
				g = abs(q.x) / w + (q.y / h) * (q.y / h);
			} else {
				g = dot(q, q) / (pr * pr);
			}
			f += 1.0 / max(g, 0.0001);
		}
		float aa = max(fwidth(f), 0.001);
		o = vec4(pupil_color.rgb, smoothstep(1.0 - aa, 1.0 + aa, f) * fade);
	}
	o.a *= clip;
	o = eye_dissolve(o, p);
	COLOR = vec4(eye_look(o.rgb, SCREEN_UV.y), o.a * COLOR.a);
}
