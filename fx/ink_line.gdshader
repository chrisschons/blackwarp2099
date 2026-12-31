// The planet core's tendrils drawn as lines (CoreField.drawing LINES; InkLine builds them): each
// tendril is three Line2Ds (its faded start, back half and front half), built once at full size,
// in plain ink with no outline. The motion is fx/ink_tendril.gdshader's, point for point: parallax
// of `delta` by u, the sway and the big pulse's kick, the break, the start fading in, the halftone
// fade. u along the tendril comes from the line's own UV.x (texture mode stretch) over u_range.
// The width: the line is built once at the shapes' radii (its width curve); the shader billows it
// like the smoke column and swells it with the pulse by pushing each edge vertex along the line's
// normal. The line's gradient (vertex COLOR) carries what that needs at each point: the normal
// (r, g: × 2 − 1, the side UV.y 0 is on) and the radius (b, × half_most px). UV.x runs along it,
// UV.y across (0 on the normal's side, 1 the other).
shader_type canvas_item;
render_mode unshaded;

// The part of the tendril this line draws (u at its start and end).
uniform vec2 u_range = vec2(0.0, 1.0);
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 faded_ink : source_color = vec4(0.5, 0.5, 0.5, 1.0);
// The billowing (InkTendrilDef: Lines; InkLine.billow's twin) and this line's widest radius (px).
uniform float variation = 0.55;
uniform float wave = 420.0;
uniform float wave_speed = 140.0;
uniform float lobes = 0.35;
uniform float plane_hold = 0.7;
uniform float back_variation = 0.3;  // × the billowing before the plane
uniform float end_from = 1.0;        // the end breaks up from here (1: it does not)
uniform float phase = 0.0;
uniform float half_most = 60.0;

uniform vec2 delta = vec2(0.0);
uniform float plane = 0.5;
uniform float front_parallax = 1.15;
uniform float root_fade = 0.06;
uniform float fade = 1.0;
uniform float fade_dot = 4.0;
uniform bool fade_world = true;
uniform float time = 0.0;
uniform float length_px = 1700.0;
uniform vec2 sway_ph = vec2(0.0);
uniform vec2 side = vec2(0.0, 1.0);
uniform float sway_hold = 0.03;
uniform float swell_ease = 0.06;
uniform float heat_front = 0.4;
uniform float heat_behind = 0.3;
uniform float break_t = -1.0;
uniform vec2 break_from = vec2(0.0);
uniform float break_speed = 700.0;
uniform float break_time = 1.4;
uniform float sway = 0.0;
uniform float sway_period = 16.0;
uniform float pulse_speed = 700.0;
uniform float pulse_spacing = 1500.0;
uniform float sharpness = 8.0;
uniform float pulse_color = 0.0;
uniform float swell = 0.0;
uniform float max_crossing_swell = 0.12;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.66, 1.0);
uniform float big_since = -1e9;
uniform float big_speed = 1700.0;
uniform float big_width = 600.0;
uniform float big_strength = 2.2;
uniform float big_shift = 0.0;
uniform float big_ease = 4.0;

varying float u_v;
varying vec2 world;
varying float heat_v;

float sway_weight(float u) {
	return clamp(u, 0.0, 1.0) * smoothstep(sway_hold, sway_hold * 2.5, abs(u - plane));
}

float kick(float since) {
	if (since <= 0.0) {
		return 0.0;
	}
	if (since < 0.6) {
		return smoothstep(0.0, 0.6, since);
	}
	return 1.0 - smoothstep(0.6, 0.6 + big_ease, since);
}

float parallax(float u) {
	if (u <= plane) {
		return u / max(plane, 1e-4);
	}
	return 1.0 + (front_parallax - 1.0) * (u - plane) / max(1.0 - plane, 1e-4);
}

// InkLine.billow's twin: the radius × this at s px along, u, time t.
float billow(float s, float u, float t) {
	float w = 6.28318 * (s - t * wave_speed) / max(wave, 1.0) + phase;
	float sw = 0.6 * sin(w) + 0.28 * sin(w * 1.73 + 0.8) + 0.12 * sin(w * 3.1 + 2.3);
	float lb = 0.5 + 0.5 * sin(w * 2.0 + 0.6);
	lb = lb * sqrt(lb);
	float hold = mix(1.0 - plane_hold, 1.0, smoothstep(sway_hold, sway_hold * 4.0, abs(u - plane)));
	hold *= mix(back_variation, 1.0, smoothstep(plane, plane + 0.1, u));
	if (end_from < 1.0) {
		hold *= 1.0 - smoothstep(end_from - 0.08, end_from, u);
	}
	return max(1.0 + (variation * sw + lobes * (lb - 0.3)) * hold, 0.15);
}

void vertex() {
	float u = mix(u_range.x, u_range.y, UV.x);
	u_v = u;
	float s = u * length_px;
	float b = pow(0.5 + 0.5 * cos(6.28318 * (s - time * pulse_speed) / pulse_spacing), sharpness);
	if (big_since >= 0.0) {
		float d = (s - big_since * big_speed) / big_width;
		b += exp(-d * d) * big_strength;
	}
	heat_v = clamp(b * pulse_color, 0.0, 1.0) * (u >= plane ? heat_front : heat_behind);
	// The width now: each edge vertex pushed out (or in) along the normal.
	float sc = min(1.0 + swell * b, 1.0 + max_crossing_swell + smoothstep(0.0, swell_ease, abs(u - plane)) * 10.0);
	float k = billow(s, u, time) * sc;
	vec2 n = COLOR.rg * 2.0 - 1.0;
	float r = COLOR.b * half_most;
	VERTEX += n * (1.0 - 2.0 * UV.y) * r * (k - 1.0);
	float a = 6.28318 * time / sway_period;
	vec2 sw = vec2(sin(a + sway_ph.x) + 0.4 * sin(a * 2.3 + sway_ph.y), cos(a * 0.83 + sway_ph.y) + 0.4 * sin(a * 1.7 + sway_ph.x)) * sway / 1.4;
	vec2 push = sw + side * big_shift * kick(big_since - s / max(big_speed, 1.0));
	VERTEX += push * sway_weight(u);
	VERTEX += delta * parallax(u);
	if (break_t >= 0.0) {
		vec2 away = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - break_from;
		vec2 dir = length(away) > 1e-3 ? normalize(away) : vec2(1.0, 0.0);
		float t = min(break_t, break_time);
		// (smooth along the line, so the strip tears into a few big pieces rather than spikes)
		float k = 0.6 + 0.8 * (0.5 + 0.5 * sin(u * 37.0 + 1.3));
		VERTEX += dir * break_speed * k * t * (1.0 - 0.3 * t / max(break_time, 1e-3));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = u_v < plane ? faded_ink : ink;
	c.rgb = mix(c.rgb, hot.rgb, heat_v);
	float show = fade * smoothstep(0.0, max(root_fade, 1e-4), u_v);
	if (break_t >= 0.0) {
		show *= 1.0 - smoothstep(0.0, break_time, break_t);
	}
	if (show < 0.999) {
		float an = radians(45.0);
		vec2 hg = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * (fade_world ? world : FRAGCOORD.xy) / fade_dot;
		if (length(fract(hg) - 0.5) > 0.7072 * sqrt(max(show, 0.0))) {
			discard;
		}
	}
	COLOR = c;
}
