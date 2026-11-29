// The planet core's ink tendrils (plans/planet-core.md PC7–PC9, areas/pieces/core_field.gd; also
// InkTendril on its own, at rest): each tendril's mesh (InkTendril.mesh_of) is built once; this
// moves it and draws its tear. CUSTOM0 per vertex: its shape's middle (x, y), u along the tendril,
// tear (0–1, fill only). UV.y: 0 at the shape's middle, 1 at its edge.
// Motion: a point at u moves parallax(u) of `delta` (the camera's offset from the tendril's
// reference view): 0 at the origin (on the globe), 1 at the plane (pinned to its anchor),
// front_parallax at the end. The start fades in from behind the globe.
// The tear (PC8): a window onto elsewhere (fog and stars, fixed to the screen so it reads as a hole)
// ringed by a black rim, then halftone dots (more holes, on the world grid) fading out toward the
// shape's edge; the edges crawl. Weaker tears: a smaller window, fewer dots.
// Motion (PC9, content/core/pulse.tres; PulseDef's maths): a slow sway and the big pulse's kick
// (sideways, `side`) added along the tendril (CoreInk.sway_weight: none at the origin or round the
// plane); waves running out from the core along s = u × length swell each shape about its middle
// (capped round the plane: CoreInk.swell_cap) and heat its colour toward `hot`.
shader_type canvas_item;
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"

uniform vec2 delta = vec2(0.0);
uniform float plane = 0.5;
uniform float front_parallax = 1.15;
uniform float root_fade = 0.06;
// How much of the tendril shows (CoreField's stretch fade) and the halftone it fades through (screen
// px between dots). Fading drops whole pixels on one screen-fixed dot grid, the same for every
// shape, so the tendril fades as one (no see-through shapes showing their overlaps).
uniform float fade = 1.0;
uniform float fade_dot = 4.0;
// fade_world: the dot grid is fixed in the world (world px), so it moves with the world as you fly
// instead of staying put on the screen.
uniform bool fade_world = true;
uniform float tear_window = 0.62;
uniform float tear_band = 0.3;
uniform float tear_dot = 6.0;
uniform float tear_crawl = 0.1;
uniform vec4 fog_a : source_color = vec4(0.07, 0.04, 0.16, 1.0);
uniform vec4 fog_b : source_color = vec4(0.36, 0.17, 0.46, 1.0);
// Motion: time (CoreField's clock), this tendril's length, sway phases and kick side.
uniform float time = 0.0;
uniform float length_px = 1700.0;
uniform vec2 sway_ph = vec2(0.0);
uniform vec2 side = vec2(0.0, 1.0);
uniform float sway_hold = 0.03;
uniform float swell_ease = 0.06;
uniform float heat_front = 0.4;
uniform float heat_behind = 0.3;
// Hits and the break (CoreField; TendrilTarget): hit_flash (0..1) turns it hit_color; once broken
// (break_t ≥ 0, seconds since), every shape flies straight out from break_from (where the screen's
// middle was, world px) at break_speed × 0.6–1.4 (its own), slowing a little, and the tendril fades
// out through the halftone over break_time.
uniform float hit_flash = 0.0;
uniform vec4 hit_color : source_color = vec4(1.0, 0.36, 0.72, 1.0);
uniform float break_t = -1.0;
uniform vec2 break_from = vec2(0.0);
uniform float break_speed = 700.0;
uniform float break_time = 1.4;
// PulseDef (zero sway and swell: still).
uniform float sway = 0.0;
uniform float sway_period = 16.0;
uniform float pulse_speed = 700.0;
uniform float pulse_spacing = 1500.0;
uniform float sharpness = 8.0;
uniform float pulse_color = 0.0;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.66, 1.0);
uniform float swell = 0.0;
uniform float max_crossing_swell = 0.12;
uniform float big_since = -1e9;  // seconds since the last big pulse started
uniform float big_speed = 1700.0;
uniform float big_width = 600.0;
uniform float big_strength = 2.2;
uniform float big_shift = 0.0;
uniform float big_ease = 4.0;

varying float u_v;
varying float tear_v;
varying vec2 world;
varying float heat_v;

float hash1(float x) {
	return fract(sin(x * 127.1 + 311.7) * 43758.5453);
}

// CoreInk.sway_weight.
float sway_weight(float u) {
	return clamp(u, 0.0, 1.0) * smoothstep(sway_hold, sway_hold * 2.5, abs(u - plane));
}

// PulseDef.kick.
float kick(float since) {
	if (since <= 0.0) {
		return 0.0;
	}
	if (since < 0.6) {
		return smoothstep(0.0, 0.6, since);
	}
	return 1.0 - smoothstep(0.6, 0.6 + big_ease, since);
}

// CoreInk.parallax.
float parallax(float u) {
	if (u <= plane) {
		return u / max(plane, 1e-4);
	}
	return 1.0 + (front_parallax - 1.0) * (u - plane) / max(1.0 - plane, 1e-4);
}

// The other side (as fx/tear.gdshaderinc's, fewer knobs) at screen point sp (screen heights).
vec3 other_side(vec2 sp) {
	vec2 fp = sp * 2.5;
	float ft = TIME * 0.03;
	vec2 q = vec2(fbm(fp + vec2(ft, 0.0)), fbm(fp + vec2(4.7, 2.1) - vec2(0.0, ft)));
	float fog = clamp((fbm(fp + 1.8 * q + vec2(ft * 0.6)) - 0.25) / 0.5, 0.0, 1.0);
	fog = min(floor(fog * 3.0), 2.0) / 2.0;
	vec3 c = mix(fog_a.rgb, fog_b.rgb, fog);
	return star_field(c, sp, 3, 9.0, vec3(0.85, 0.92, 1.0), vec3(1.0, 0.6, 0.85), vec2(0.0));
}

void vertex() {
	float u = CUSTOM0.z;
	u_v = u;
	tear_v = CUSTOM0.w;
	vec2 mid = CUSTOM0.xy;
	float s = u * length_px;
	// The pulse (PulseDef.bump, big_bump): swell about the shape's middle, capped round the plane.
	float b = pow(0.5 + 0.5 * cos(6.28318 * (s - time * pulse_speed) / pulse_spacing), sharpness);
	if (big_since >= 0.0) {
		float d = (s - big_since * big_speed) / big_width;
		b += exp(-d * d) * big_strength;
	}
	float sc = min(1.0 + swell * b, 1.0 + max_crossing_swell + smoothstep(0.0, swell_ease, abs(u - plane)) * 10.0);
	VERTEX = mid + (VERTEX - mid) * sc;
	heat_v = clamp(b * pulse_color, 0.0, 1.0) * (u >= plane ? heat_front : heat_behind);
	// Sway (PulseDef.sway_at) and the big pulse's kick.
	float a = 6.28318 * time / sway_period;
	vec2 sw = vec2(sin(a + sway_ph.x) + 0.4 * sin(a * 2.3 + sway_ph.y), cos(a * 0.83 + sway_ph.y) + 0.4 * sin(a * 1.7 + sway_ph.x)) * sway / 1.4;
	vec2 push = sw + side * big_shift * kick(big_since - s / max(big_speed, 1.0));
	VERTEX += push * sway_weight(u);
	VERTEX += delta * parallax(u);
	if (break_t >= 0.0) {
		vec2 mid_now = mid + push * sway_weight(u) + delta * parallax(u);
		vec2 away = (MODEL_MATRIX * vec4(mid_now, 0.0, 1.0)).xy - break_from;
		vec2 dir = length(away) > 1e-3 ? normalize(away) : vec2(1.0, 0.0);
		float t = min(break_t, break_time);
		VERTEX += dir * break_speed * (0.6 + 0.8 * hash1(u * 977.0)) * t * (1.0 - 0.3 * t / max(break_time, 1e-3));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	c.rgb = mix(c.rgb, hot.rgb, heat_v);
	if (tear_v > 0.001) {
		float px = 1.0 / max(length(vec2(dFdx(world.x), dFdy(world.x))), 1e-4);  // screen px per world px
		float r = UV.y + (vnoise(world / 45.0 + vec2(TIME * 0.35, -TIME * 0.27)) - 0.5) * tear_crawl * 2.0;
		float win_r = tear_window * tear_v;
		float lvl = clamp(1.0 - (r - win_r) / max(tear_band, 1e-3), 0.0, 1.0) * tear_v;
		float an = radians(45.0);
		vec2 g = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * world * px / tear_dot;
		float dd = length(fract(g) - 0.5);
		float rr = lvl * 0.62;
		float aa = 1.2 / tear_dot;
		float dots = (1.0 - smoothstep(rr - aa, rr + aa, dd)) * step(0.02, rr);
		float aw = fwidth(r);
		float rim = 1.0 - smoothstep(win_r - aw, win_r + aw, r);
		float win = 1.0 - smoothstep(win_r - 0.05 - aw, win_r - 0.05 + aw, r);
		vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y);
		vec3 other = other_side(sp);
		c.rgb = mix(c.rgb, other, dots * (1.0 - rim));
		c.rgb = mix(c.rgb, vec3(0.0), rim);
		c.rgb = mix(c.rgb, other, win);
		c.a = 1.0;
	}
	c.rgb = mix(c.rgb, hit_color.rgb, clamp(hit_flash, 0.0, 1.0));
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
