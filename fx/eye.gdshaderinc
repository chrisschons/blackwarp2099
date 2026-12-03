// The eye's shared bits (plans/eyeballs.md EY1; fx/eye_white.gdshader, fx/eye_iris.gdshader):
// the look's light step and haze (same uniform names as the depth shader, set by
// AtmosphereDef.set_look via Area.track_look), so eyes darken at night and fade into far layers.
#include "res://fx/light.gdshaderinc"
#include "res://fx/noise.gdshaderinc"

uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_light_tex = false;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool use_haze_tex = false;
uniform sampler2D haze_tex : filter_linear, repeat_disable;

// EY4's dissolve, the same on every layer (all in the white's space, so they burn as one): the
// fbm grain eats the eye away with a bright rim. GDScript twin: none (a look, not a rule).
uniform float dissolve = 0.0;
uniform float dissolve_scale = 0.35;
uniform float dissolve_edge = 0.08;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.83, 0.28, 1.0);

// The pupil's shape (EyeDef.PupilShape): 0 round, 1 a cat's slit (a vertical lens, pointed at
// both ends, slit_length tall; the pupil size sets how wide it opens).
uniform int pupil_shape = 0;
uniform float slit_length = 0.85;

// How much of the pupil covers q (in the iris's own space, its edge at 1) for pupil size pr.
float pupil_mask(vec2 q, float pr, float aa, float inset) {
	if (pr <= 0.0) {
		return 0.0;
	}
	float sd;
	if (pupil_shape == 1) {
		float w = max(pr * 0.55, 0.004);
		float h = max(slit_length, w);
		float big = (w * w + h * h) / (2.0 * w);
		float c = big - w;
		sd = max(length(q - vec2(c, 0.0)), length(q + vec2(c, 0.0))) - big;
	} else {
		sd = length(q) - pr;
	}
	return 1.0 - smoothstep(-aa, aa, sd + inset);
}

// The marble (EyeDef.MarbleStyle; the white's NOISE pattern and the boss retinas' fill): how much
// of the dark swirl covers a point at uv (in swirl tiles). tile: the eye's px per tile; px: screen
// px per eye px (line widths are the eye's px); style 0 soft, 1 halftone (dots `dot` px apart),
// 2 two-tone (cut at `cut`), 3 lines (`lines` per swirl step, `lw` px wide).
float marble_mask(vec2 uv, float tile, float px, int style, float cut, float dot, float lines, float lw) {
	vec2 w = vec2(fbm(uv + TIME * 0.04), fbm(uv + 5.2 - TIME * 0.03));
	float n = fbm(uv + w * 2.5);
	float v = abs(fract(n * 3.0) - 0.5) * 2.0; // 0..1 across each vein of the swirl
	if (style == 1) { // halftone: dots, bigger where the swirl is darker
		float rr = 0.78 * sqrt(smoothstep(0.05, 1.0, v)); // 0.707: neighbours touch
		float d = dot_r45(uv * tile, dot);
		float daa = fwidth(d) + 0.001;
		return 1.0 - smoothstep(rr - daa, rr + daa, d);
	}
	if (style == 2) { // two-tone: a hard cut
		float vaa = fwidth(v) + 0.0005;
		return smoothstep(cut - vaa, cut + vaa, v);
	}
	if (style == 3) { // lines: even-width contour lines of the swirl
		float x = n * lines;
		float dl = abs(fract(x + 0.5) - 0.5) / max(fwidth(x), 0.00001); // screen px to the line
		float wpx = lw * px;
		return 1.0 - smoothstep(wpx * 0.5 - 0.5, wpx * 0.5 + 0.5, dl);
	}
	return smoothstep(0.35, 0.65, v);
}

// The white's space: `p` in shares of the white's radius (1: its edge) from the quad's UV, which
// spans ±`ext` of it (room for the outline's anti-aliasing).
vec2 eye_space(vec2 uv, float ext) {
	return (uv * 2.0 - 1.0) * ext;
}

// Applies the dissolve at p (white's space) to colour c with alpha a.
vec4 eye_dissolve(vec4 o, vec2 p) {
	if (dissolve <= 0.0) {
		return o;
	}
	float n = fbm(p / dissolve_scale + 3.7);
	float gone = dissolve * 1.15 - 0.08;
	float keep = step(gone, n);
	o.rgb = mix(o.rgb, dissolve_color.rgb, keep * (1.0 - step(gone + dissolve_edge, n)));
	o.a *= keep;
	return o;
}

vec3 eye_look(vec3 c, float sy) {
	sy = clamp(sy, 0.0, 1.0);
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(sy, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(sy, 0.5)).rgb : color.rgb;
	return mix(c, hz, amount);
}
