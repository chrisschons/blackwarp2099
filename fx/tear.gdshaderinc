// A tear in reality (plans/oil-and-tears.md TR1, areas/pieces/tear.gd), from fx/metablob.gdshader:
// drifting balls melted into one wobbling shape with a ragged, crawling edge. Its edge breaks into
// halftone dots on the world grid (so the tear moves through the print); each dot is a hole onto the
// other side, which is fixed to the screen (aspect-correct screen position + parallax_offset), so
// it reads as a hole rather than a sticker: posterized drifting fog, layers of twinkling stars,
// rare four-point sparkles. Black fringe dots; where they merge a solid black rim, then a solid
// inner ring that pulses and crawls more than the rest, then the window. `open` 0..1 sets the threshold: 0 nothing, low a scatter of dots, 1 the whole tear.
// TR2: with HALO defined (fx/tear_halo.gdshader) a halo outside the edge shows what's behind it
// pulled toward the tear (the screen sampled with an offset along the field's gradient).
// Included by fx/tear.gdshader and fx/tear_halo.gdshader (that one defines HALO first).
// GDScript twins: TearDef.threshold_for, inside_at, dot_radius, other_side, halo_bend.
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"
#ifdef HALO
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
#endif

uniform vec2 rect_size = vec2(320.0);
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform vec2 parallax_offset = vec2(0.0);
// Shape.
uniform int blobs = 5;
uniform float ball_radius = 0.3;
// Each ball's own size: fixed differences (size_spread: up to ± that share) and a slow swell and
// shrink (size_pulse: ± that share, at size_pulse_speed, each ball at its own rate and phase).
// Each ball's shape: a regular polygon with this many sides (0: a circle).
uniform int sides = 7;
// Per ball (Tear sets them): its sides (0: use `sides`) and its turn now (radians).
uniform int ball_sides[8];
uniform float ball_rot[8];
uniform float size_spread = 0.0;
uniform float size_pulse = 0.0;
uniform float size_pulse_speed = 0.6;
uniform float drift = 0.32;
uniform float speed = 0.5;
uniform float threshold = 1.0;
uniform float edge_softness = 1.2;
uniform float wobble = 0.45;
uniform float wobble_scale = 3.0;
uniform float wobble_speed = 0.3;
// The print.
uniform float dot_size = 6.0;
uniform float angle = 45.0;
uniform vec4 dot_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Two solid rings where the dots merge, in field-level units (field / the edge's level): the outer
// one (rim) rim_width each side of the merge, then the inner one inner_width further in.
uniform float rim_width = 0.1;
uniform vec4 rim_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float inner_width = 0.25;
uniform vec4 inner_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// The inner ring moves more than the rest: its width pulses (inner_pulse × its width, at
// inner_pulse_speed) and crawls along the edge with its own faster noise (inner_wobble).
uniform float inner_pulse = 0.6;
uniform float inner_pulse_speed = 2.2;
uniform float inner_wobble = 0.8;
uniform float inner_wobble_scale = 4.0;
// Bits of the inner ring break off into the window: lumps of noise drifting inward, joined to the
// ring at its edge and shrinking to nothing `break_reach` (field-level units) in. 0: none.
uniform float break_reach = 0.9;
uniform int break_style = 0;  // 0 streaks along the curve, 1 lumps drifting inward
uniform float break_scale = 5.0;
uniform float break_speed = 0.9;
// The other side.
uniform vec4 fog_a : source_color = vec4(0.07, 0.04, 0.16, 1.0);
uniform vec4 fog_b : source_color = vec4(0.36, 0.17, 0.46, 1.0);
uniform float fog_scale = 2.5;
uniform float fog_speed = 0.03;
uniform int fog_tones = 3;
uniform int star_layers = 3;
uniform float star_density = 9.0;
uniform vec4 star_cool : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform vec4 star_pink : source_color = vec4(1.0, 0.6, 0.85, 1.0);
uniform float sparkle_rate = 0.6;
uniform float brightness = 1.0;  // the other side × this (colours past 1 for glow, where it shows)
uniform float halo = 0.0;        // screen px (HALO only)
uniform float halo_reach = 0.5;  // the halo reaches out to this × the edge's field level
// The halo shows the screen from before falls and water are drawn, so it cuts them away; a thick
// black border runs along its outer edge where it crosses one of these (world rects x, y, w, h; the
// Tear sets them), so the cut reads as meant.
uniform vec4 cut_rects[6];
uniform int cut_count = 0;
uniform float cut_border = 8.0;  // screen px
// Ink streaks inside the cut, radiating from the border toward the tear and drawn in toward it
// (cut_streaks: how much; 0 off). How many around, how fast they're drawn in, how far in they reach
// (share of the halo's band).
uniform float cut_streaks = 0.7;
uniform float cut_streak_count = 14.0;
uniform float cut_streak_speed = 0.6;
uniform float cut_streak_reach = 0.8;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// TearDef.threshold_for: open 1 is the tear's own threshold; smaller opens raise it (only the
// balls' cores reach it); 0: nothing reaches it.
float threshold_for(float o) {
	return o <= 0.0 ? 1e9 : threshold / (o * o);
}

// TearDef.poly_len: a distance whose level lines are regular n-gons (circumradius = the value).
float poly_len(vec2 d, int n, float rot) {
	float l = length(d);
	if (n < 3) {
		return l;
	}
	float seg = 6.28318 / float(n);
	float m = mod(atan(d.y, d.x) + rot, seg) - seg * 0.5;
	return l * cos(m) / cos(seg * 0.5);
}

float field_at(vec2 p, float t) {
	float f = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= blobs) {
			break;
		}
		float k = float(i);
		vec2 c = drift * vec2(sin(t * (0.7 + 0.13 * k) + k * 1.9), cos(t * (0.9 + 0.11 * k) + k * 2.7));
		vec2 d = p - c;
		// TearDef.ball_radius_at.
		float hk = hash(vec2(k, 7.1));
		float rk = ball_radius * (1.0 + size_spread * (hk * 2.0 - 1.0))
			* (1.0 + size_pulse * sin(TIME * size_pulse_speed * (0.7 + 0.6 * hash(vec2(k, 3.3))) + k * 2.3));
		rk = max(rk, 0.0);
		int n = ball_sides[i] > 0 ? ball_sides[i] : sides;
		float dl = poly_len(d, n, ball_rot[i]);
		f += rk * rk / max(dl * dl, 1e-4);
	}
	return f * (1.0 + wobble * (vnoise(p * wobble_scale + vec2(TIME * wobble_speed, -TIME * wobble_speed * 0.7)) - 0.5));
}

// TearDef.other_side: fog, stars and sparkles at screen point sp (screen heights; aspect-correct).
vec3 other_side(vec2 sp) {
	vec2 fp = sp * fog_scale;
	float ft = TIME * fog_speed;
	vec2 q = vec2(fbm(fp + vec2(ft, 0.0)), fbm(fp + vec2(4.7, 2.1) - vec2(0.0, ft)));
	float fog = clamp((fbm(fp + 1.8 * q + vec2(ft * 0.6)) - 0.25) / 0.5, 0.0, 1.0);
	if (fog_tones > 0) {
		float n = float(fog_tones);
		fog = min(floor(fog * n), n - 1.0) / max(n - 1.0, 1.0);
	}
	vec3 c = mix(fog_a.rgb, fog_b.rgb, fog);
	c = star_field(c, sp, star_layers, star_density, star_cool.rgb, star_pink.rgb, parallax_offset);
	vec2 gp = sp * star_density * 0.35 + vec2(91.7);
	vec2 gc = floor(gp);
	float gh = hash(gc + 2.2);
	if (gh < 0.25) {
		vec2 d = fract(gp) - (vec2(hash(gc + 4.4), hash(gc + 6.6)) * 0.5 + 0.25);
		float flash = pow(max(sin(TIME * sparkle_rate * (1.0 + gh * 3.0) + gh * 60.0), 0.0), 40.0);
		float w = 0.012 + 0.03 * flash;
		float arms = max(max(0.0, 1.0 - abs(d.y) / w) * max(0.0, 1.0 - abs(d.x) / 0.22),
			max(0.0, 1.0 - abs(d.x) / w) * max(0.0, 1.0 - abs(d.y) / 0.22));
		c = mix(c, star_cool.rgb, clamp(arms * flash * 1.5, 0.0, 1.0));
	}
	return c * brightness;
}

void fragment() {
	if (open <= 0.0) {
		discard;
	}
	vec2 p = (UV * 2.0 - 1.0) * rect_size / max(min(rect_size.x, rect_size.y), 1.0);
	float t = TIME * speed;
	float field = field_at(p, t);
	float thr = threshold_for(open);
	// TearDef.inside_at: 0 at the edge, 1 past the band (edge_softness × the threshold wide).
	float inside = smoothstep(thr, thr * (1.0 + edge_softness), field);
	// TearDef.dot_radius: the dots grow through the band and merge solid (past ~0.71 of a cell).
	float r = inside * 0.78;
	float a = radians(angle);
	vec2 g = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * world / dot_size;
	float d = length(fract(g) - 0.5);
	float aa = max(fwidth(d), 0.001);
	float hole = (1.0 - smoothstep(r - aa, r + aa, d)) * step(0.001, r);
	// TearDef.bands: the dots (outside the rim), the solid rim, the solid inner ring, the window.
	float q = field / thr;
	float aq = max(fwidth(q), 0.0001);
	float q_rim = 1.0 + edge_softness * 0.92;
	float r_in = q_rim - rim_width;
	float r_out = q_rim + rim_width;
	// TearDef.inner_width_now.
	float pulse = sin(TIME * inner_pulse_speed + vnoise(p * 1.3) * 3.0);
	float crawl = vnoise(p * inner_wobble_scale + vec2(TIME * 0.9, -TIME * 0.6)) * 2.0 - 1.0;
	float i_out = r_out + max(inner_width * (1.0 + inner_pulse * pulse + inner_wobble * crawl), 0.0);
	float past_in = smoothstep(r_in - aq, r_in + aq, q);
	float past_out = smoothstep(r_out - aq, r_out + aq, q);
	float past_inner = smoothstep(i_out - aq, i_out + aq, q);
	float dots = hole * (1.0 - past_in);
	float rim = past_in - past_out;
	float ring = past_out - past_inner;
	float window = past_inner;
	float u = q - i_out;
	if (break_reach > 0.0 && window > 0.0 && u < break_reach) {
		// TearDef.break_cut: the noise level a lump needs, low at the ring, past 1 at the reach.
		// (Only within the reach: deeper in, the field climbs so fast the noise would alias.)
		float cut = mix(0.42, 1.02, smoothstep(0.0, break_reach, u));
		float n;
		if (break_style == 0) {
			// Streaks: the noise follows the field's level, so the bits are brush strokes along the curve.
			n = vnoise(p * break_scale + vec2(1.7, -1.3) * (u * 4.0 - TIME * break_speed));
		} else {
			// Lumps: noise drifting toward the middle, so blobs leave the ring and travel inward.
			vec2 outward = p / max(length(p), 0.001);
			n = vnoise(p * break_scale + outward * TIME * break_speed + vec2(3.7, 1.9));
		}
		float an = max(fwidth(n), 0.001);
		float lump = smoothstep(cut - an, cut + an, n) * window;
		ring += lump;
		window -= lump;
	}
	float cover = dots + rim + ring + window;
	if (cover <= 0.001) {
#ifdef HALO
		// TearDef.halo_bend: strongest at the edge, nothing at halo_reach × its level.
		float bend = halo * smoothstep(thr * halo_reach, thr, field);
		float f_edge = thr * halo_reach;
		bool in_cut = false;
		for (int i = 0; i < 6; i++) {
			if (i >= cut_count) {
				break;
			}
			vec4 r = cut_rects[i];
			in_cut = in_cut || (world.x >= r.x && world.x <= r.x + r.z && world.y >= r.y && world.y <= r.y + r.w);
		}
		// TearDef.on_cut_border: within cut_border screen px inside the halo's outer edge.
		float edge_px = (field - f_edge) / max(fwidth(field), 0.00001);
		// TearDef.streak_cut: radial ink streaks, thick at the border, thinning toward the tear.
		float ink = 0.0;
		if (in_cut && cut_streaks > 0.0 && field >= f_edge) {
			float u = clamp((field - f_edge) / max(thr - f_edge, 0.0001), 0.0, 1.0);  // 0 border, 1 tear's edge
			vec2 dir = p / max(length(p), 0.0001);
			float sn = vnoise(dir * cut_streak_count + vec2(7.1, 3.3) * (u * 2.0 - TIME * cut_streak_speed)) * 0.75
				+ vnoise(dir * cut_streak_count * 2.3 + vec2(1.9, 8.4) * (u * 3.0 - TIME * cut_streak_speed * 1.3)) * 0.25;
			sn = clamp((sn - 0.5) * 2.2 + 0.5, 0.0, 1.0);
			float scut = mix(mix(0.85, 0.3, cut_streaks), 1.02, clamp(u / max(cut_streak_reach, 0.001), 0.0, 1.0));
			float sa = max(fwidth(sn), 0.001);
			ink = smoothstep(scut - sa, scut + sa, sn);
		}
		if (in_cut && field >= f_edge && edge_px < cut_border) {
			COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		} else if (ink > 0.5) {
			COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		} else if (bend > 0.01) {
			float e = 0.01;
			vec2 grad = vec2(field_at(p + vec2(e, 0.0), t) - field_at(p - vec2(e, 0.0), t),
				field_at(p + vec2(0.0, e), t) - field_at(p - vec2(0.0, e), t));
			vec2 dir = grad / max(length(grad), 1e-5);  // toward the tear
			vec3 behind = textureLod(screen_texture, SCREEN_UV - dir * bend * SCREEN_PIXEL_SIZE, 0.0).rgb;
			COLOR = vec4(behind, 1.0);
		} else {
			discard;
		}
#else
		discard;
#endif
	} else {
		vec3 c = dot_color.rgb * dots + rim_color.rgb * rim + inner_color.rgb * ring;
		if (window > 0.0) {
			vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y) + parallax_offset;
			c += other_side(sp) * window;
		}
		COLOR = vec4(c / cover, min(cover, 1.0));
	}
}
