// One iris and its pupil (plans/eyeballs.md EY1; game/eye.gd), drawn on a quad over the whole
// white and clipped to the inside of its outline, so an iris rolled to the edge goes round the
// side. The iris sits at `iris_at` (white's space), flattened along `squash_dir` by `squash_k`
// (1: round). Chris's greyscale art goes through a ramp (black → dark, white → light, or
// `ramp`); with no art, placeholder streaks. The pupil is a disc of `pupil` × the iris radius.
shader_type canvas_item;
#include "res://fx/eye.gdshaderinc"

uniform float ext = 1.1;
uniform float clip_r = 0.94;
uniform vec2 iris_at = vec2(0.0);
uniform float iris_r = 0.5;
uniform vec2 squash_dir = vec2(1.0, 0.0);
uniform float squash_k = 1.0;
uniform bool use_tex = false;
uniform sampler2D iris_tex : filter_linear, repeat_disable;
uniform vec4 iris_dark : source_color = vec4(0.11, 0.21, 0.31, 1.0);
uniform vec4 iris_light : source_color = vec4(0.5, 0.72, 0.84, 1.0);
uniform bool use_ramp = false;
uniform sampler2D ramp : filter_linear, repeat_disable;
uniform float pupil = 0.42;
uniform vec4 pupil_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform float seed = 0.0;
// EY5: a placeholder blob's lumpiness (0 round); how much of the iris shows (fading out, dying).
uniform float blob = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = eye_space(UV, ext);
	float aa = max(fwidth(length(p)), 0.0005);
	float clip = 1.0 - smoothstep(clip_r - aa, clip_r + aa, length(p));
	vec2 q = p - iris_at;
	vec2 perp = vec2(-squash_dir.y, squash_dir.x);
	vec2 u = (dot(q, squash_dir) / max(squash_k, 0.05)) * squash_dir + dot(q, perp) * perp;
	u /= iris_r; // the iris's own space: its edge at 1
	float ur = length(u);
	float uaa = max(fwidth(ur), 0.001);
	float g;
	float a;
	if (use_tex) {
		vec4 t = texture(iris_tex, u * 0.5 + 0.5);
		g = t.r;
		a = t.a * step(max(abs(u.x), abs(u.y)), 1.0);
	} else {
		vec2 ang = u / max(ur, 0.0001);
		float streak = vnoise(ang * 7.0 + seed) * 0.6 + vnoise(ang * 19.0 + ur * 2.0 + seed) * 0.4;
		g = mix(0.25, 1.0, streak) * (0.55 + 0.45 * smoothstep(0.2, 0.75, ur));
		g *= 1.0 - 0.75 * smoothstep(0.78, 1.0, ur); // a dark limbal ring
		float edge = 1.0;
		if (blob > 0.0) {
			edge += blob * (vnoise(ang * 1.6 + seed + TIME * 0.15) - 0.5) * 1.6;
		}
		a = 1.0 - smoothstep(edge - uaa, edge + uaa, ur);
	}
	vec3 c = use_ramp ? texture(ramp, vec2(g, 0.5)).rgb : mix(iris_dark.rgb, iris_light.rgb, g);
	float pk = 1.0 - smoothstep(pupil - uaa * 1.5, pupil + uaa * 1.5, ur);
	c = mix(c, pupil_color.rgb, pk);
	a = max(a, pk);
	vec4 o = eye_dissolve(vec4(c, a * clip * fade), p);
	COLOR = vec4(eye_look(o.rgb, SCREEN_UV.y), o.a * COLOR.a);
}
