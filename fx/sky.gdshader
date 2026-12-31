// The backdrop's sky pass (plans/sky.md SK3, SK5, SK6; areas/pieces/backdrop.gd): drawn over the
// sky gradient and under the backdrop's picture, screen-fixed (at infinity) but for the stars, which
// scroll like a depth layer (Backdrop.star_depth). Clouds in the depth layers pass in front of it. Not tinted by the area (the light and haze are for things in the air).
// In order: the low glow, the stars, shooting stars, then the sun and moons (opaque discs cover the
// stars). Nothing below `horizon` (the backdrop's horizon, e.g. the water level; 1 without one).
shader_type canvas_item;
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"
#include "res://fx/light.gdshaderinc"
#include "res://fx/sky_cloud_bands.gdshaderinc"

uniform vec2 screen = vec2(1280.0, 720.0); // px
uniform float horizon = 1.0; // share of the screen height from the top
// The low glow (AtmosphereDef.sky_glow: alpha is how much; height a share of the screen, up from
// the horizon).
uniform vec4 glow_color : source_color = vec4(0.0);
uniform float glow_height = 0.12;
// The stars (AtmosphereDef.stars, star_fade; Backdrop's star settings).
uniform float stars = 0.0;
uniform float star_fade = 0.75;
uniform float star_density = 38.0;
uniform vec2 star_offset = vec2(0.0); // the scroll, screen heights (Backdrop.star_scroll)
uniform float star_zoom = 1.0; // how much of the field shows (1: at the area's own view)
uniform bool star_halftone = false;
uniform float star_band = 0.0; // a faint band of denser stars (0: off)
uniform vec3 star_cool : source_color = vec3(0.86, 0.9, 1.0);
uniform vec3 star_warm : source_color = vec3(1.0, 0.88, 0.7);
uniform vec3 star_pink : source_color = vec3(1.0, 0.7, 0.86);
// Up to 3 bodies (SkyBody.uniforms): pos (uv x, uv y, radius px, kind 0 none / 1 sun / 2 moon /
// 3 small moon), color, low (colour near the horizon), glow (rgb, strength), info (glow px, phase,
// path share t, opacity), extra (bite angle, bite size, fragments, outline px), path (unit
// direction it moves on screen, x, y).
uniform vec4 body_pos[3];
uniform vec4 body_color[3];
uniform vec4 body_low[3];
uniform vec4 body_glow[3];
uniform vec4 body_info[3];
uniform vec4 body_extra[3];
uniform vec4 body_path[3];
uniform vec4 ink : source_color = vec4(0.043, 0.039, 0.07, 1.0);
// Shooting stars (ShootingStars.uniforms): head (uv x, y, tail length in screen heights,
// brightness), dir (unit x, y in aspect space, width px, warmth), smoke (start uv x, y, smoke
// alpha, fragments 0–1).
uniform vec4 meteor_head[2];
uniform vec4 meteor_dir[2];
uniform vec4 meteor_smoke[2];

vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	if (a <= 0.0) {
		return vec4(0.0);
	}
	return vec4((src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / a, a);
}

// Stars at screen height y (0 top): 0 below the fade line (star_fade × strength), rising toward
// the top. GDScript twin: Sky.star_at.
float star_at(float y, float s, float fade) {
	float line = fade * s;
	if (y >= line || s <= 0.0) {
		return 0.0;
	}
	return s * clamp((line - y) / max(0.35 * fade, 0.001), 0.0, 1.0);
}

// Screen height y on a sky one screen tall that ends at the horizon (as the colour gradient does), so
// the stars' fade rides the horizon. GDScript twin: SkyBody.sky_y.
float sky_y(float y, float hor) {
	return y - hor + 1.0;
}

// Fewer stars near a lit moon: d in moon widths. GDScript twin: Sky.moon_thin.
float moon_thin(float d, float lit) {
	return 1.0 - lit * 0.85 * (1.0 - smoothstep(1.5, 5.0, d));
}

// The Moon's dark shapes (maria), in unit disc coordinates: 1 inside a mare.
float maria(vec2 q) {
	float m = 0.0;
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(-0.26, -0.34)) / vec2(0.3, 0.24))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(0.12, -0.3)) / vec2(0.17, 0.16))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(0.3, -0.05)) / vec2(0.2, 0.18))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(-0.48, 0.08)) / vec2(0.26, 0.4))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(-0.14, 0.34)) / vec2(0.2, 0.15))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(0.56, -0.22)) / vec2(0.1, 0.09))));
	m = max(m, 1.0 - smoothstep(0.9, 1.0, length((q - vec2(0.36, 0.28)) / vec2(0.14, 0.12))));
	return m;
}

// The small moon's bite: a jagged hexagon (straight walls, broken rock) at `c` with radius `rb`.
// Signed distance, negative inside (exact inside a convex polygon, close outside).
float bite_sd(vec2 q, vec2 c, float rb, float ang) {
	float sd = -1e5;
	float jit[6] = float[6](1.0, 0.82, 1.08, 0.9, 1.12, 0.86);
	for (int i = 0; i < 6; i++) {
		float a0 = ang + float(i) * 1.0471976;
		float a1 = ang + float(i + 1) * 1.0471976;
		vec2 p0 = c + vec2(cos(a0), sin(a0)) * rb * jit[i];
		vec2 p1 = c + vec2(cos(a1), sin(a1)) * rb * jit[(i + 1) % 6];
		vec2 e = normalize(p1 - p0);
		vec2 n = vec2(e.y, -e.x);
		sd = max(sd, dot(q - p0, n));
	}
	return sd;
}

// The lit share of a disc point (q unit coords) at phase ph (0 new, 0.5 full): waxing lights the
// right, waning the left; the terminator is an ellipse.
float phase_lit(vec2 q, float ph, float soft) {
	float e = sqrt(max(0.0, 1.0 - q.y * q.y));
	float c = cos(ph * 6.2831853) * e;
	if (ph < 0.5) {
		return smoothstep(c - soft, c + soft, q.x);
	}
	return 1.0 - smoothstep(-c - soft, -c + soft, q.x);
}

vec4 draw_body(int i, vec2 px, float k, float night) {
	vec4 bp = body_pos[i];
	int kind = int(bp.w + 0.5);
	if (kind == 0) {
		return vec4(0.0);
	}
	vec2 c = bp.xy * screen;
	float r = bp.z * k;
	vec4 info = body_info[i];
	float t = info.z;
	float low = smoothstep(0.55, 1.0, t);
	vec2 p = px - c;
	vec4 out_c = vec4(0.0);
	float aa = 1.0;
	if (kind == 1) {
		// The sun: a flat disc, no outline; reddens and squashes as it sets; banded halo.
		float sq = smoothstep(0.88, 1.0, t);
		vec2 ps = p * vec2(1.0 / (1.0 + 0.08 * sq), 1.0 + 0.16 * sq);
		float d = length(ps);
		vec3 col = mix(body_color[i].rgb, mix(body_color[i].rgb, body_low[i].rgb, 0.55) * vec3(1.05, 0.95, 0.85), smoothstep(0.45, 0.8, t));
		col = mix(col, body_low[i].rgb, smoothstep(0.8, 1.0, t));
		float gs = info.x * k;
		vec2 ph = p * vec2(1.0 / (1.0 + 1.2 * low), 1.0);
		float f = 1.0 - (length(ph) - r) / max(gs, 1.0);
		float band = banded(clamp(f, 0.0, 1.0), 3.0, 0.3, dot_r45(px, 6.0 * k));
		vec3 gc = mix(body_glow[i].rgb, body_low[i].rgb, low);
		out_c = vec4(gc, band * body_glow[i].a * 0.55);
		float disc = 1.0 - smoothstep(r - aa, r + aa, d);
		out_c = over(out_c, vec4(col, disc));
		return vec4(out_c.rgb, out_c.a * info.w);
	}
	// The moons.
	float d = length(p);
	vec2 q = p / r;
	float ph = info.y;
	float lit_share = 0.5 - 0.5 * cos(ph * 6.2831853);
	vec3 base = body_color[i].rgb;
	vec3 col = base;
	float inside = 1.0 - smoothstep(r - aa, r + aa, d);
	if (kind == 2) {
		col = mix(base, base * vec3(0.62, 0.63, 0.68), maria(q) * 0.85);
	} else {
		col = mix(base, base * 0.8, (1.0 - smoothstep(0.9, 1.0, length((q - vec2(0.2, 0.25)) / 0.22))) * 0.6);
	}
	col = mix(col, body_low[i].rgb * (0.6 + 0.4 * dot(col, LUMA)), low * 0.75);
	// The bite (small moon).
	vec4 ex = body_extra[i];
	float wall = 0.0;
	if (kind == 3 && ex.y > 0.0) {
		vec2 bc = vec2(cos(ex.x), sin(ex.x)) * 1.0;
		float sd = bite_sd(q, bc, ex.y, ex.x + 0.4);
		if (sd < 0.0) {
			inside = 0.0;
		}
		wall = 1.0 - smoothstep(0.0, 0.14, sd);
	}
	// The phase's shadow in halftone: across a wide terminator, dark dots (on a grid riding with
	// the disc) grow until they merge into the dark side.
	float dark_k = 1.0 - phase_lit(q, ph, 0.35);
	float cell = max(r / 16.0, 3.0 * k);
	float dr = dot_r45(p, cell);
	float edge = 1.5 / cell;
	float lit = dark_k <= 0.0 ? 1.0 : smoothstep(dark_k * 1.15 - edge, dark_k * 1.15 + edge, dr);
	vec3 dark = vec3(0.045, 0.05, 0.08) + base * 0.04;
	vec3 shade = mix(dark, col, lit);
	shade = mix(shade, shade * 0.5, wall * 0.8);
	float a = inside * mix(lit, 1.0, night);
	vec4 halo = vec4(body_glow[i].rgb, 0.0);
	float gs = info.x * k;
	float f = 1.0 - (d - r) / max(gs, 1.0);
	halo.a = banded(clamp(f, 0.0, 1.0), 2.0, 0.35, dot_r45(px, 5.0 * k)) * body_glow[i].a * lit_share * 0.5 * step(r, d);
	out_c = over(halo, vec4(shade, a));
	// A thin ink outline.
	if (ex.w > 0.0) {
		float ow = ex.w * k;
		float ring = (1.0 - smoothstep(ow * 0.5, ow * 0.5 + aa, abs(d - r))) * mix(0.4, 1.0, night);
		if (kind == 3 && ex.y > 0.0) {
			float sd = bite_sd(q, vec2(cos(ex.x), sin(ex.x)), ex.y, ex.x + 0.4);
			ring *= step(0.0, sd);
		}
		out_c = over(out_c, vec4(ink.rgb, ring));
	}
	// Fragments trailing it (behind, up its path).
	int nf = int(ex.z + 0.5);
	vec2 back = -body_path[i].xy;
	vec2 side = vec2(-back.y, back.x);
	for (int j = 0; j < 5; j++) {
		if (j >= nf) {
			break;
		}
		float fj = float(j);
		vec2 fc = c + (back * (1.7 + fj * 0.95) + side * (hash(vec2(fj, 3.1)) - 0.5) * 0.9) * r;
		float fs = r * (0.22 - fj * 0.03);
		vec2 dq = abs(px - fc);
		float diamond = 1.0 - smoothstep(fs - aa, fs + aa, dq.x * 0.8 + dq.y);
		out_c = over(out_c, vec4(mix(dark, col * 0.85, max(lit_share, night * 0.3)), diamond));
	}
	return vec4(out_c.rgb, out_c.a * info.w);
}

vec4 draw_meteor(int i, vec2 sp, float k, float aspect) {
	vec4 h = meteor_head[i];
	if (h.w <= 0.0) {
		return vec4(0.0);
	}
	vec4 dv = meteor_dir[i];
	vec4 sm = meteor_smoke[i];
	vec2 dir = dv.xy;
	vec2 hp = vec2(h.x * aspect, h.y);
	vec2 rel = sp - hp;
	float along = dot(rel, -dir);
	float across = abs(dot(rel, vec2(-dir.y, dir.x)));
	float wpx = dv.z * k / screen.y;
	vec3 col = mix(vec3(0.85, 0.92, 1.0), vec3(1.0, 0.62, 0.3), dv.w);
	vec4 o = vec4(0.0);
	// The smoke trace (bigger ones): from the start to the tail's end, fading, ending on ink.
	if (sm.z > 0.0) {
		vec2 s0 = vec2(sm.x * aspect, sm.y);
		float total = dot(hp - s0, dir);
		float ts = dot(sp - s0, dir);
		float acr = abs(dot(sp - s0, vec2(-dir.y, dir.x)));
		if (ts > 0.0 && ts < total - h.z) {
			float kk = ts / max(total, 0.0001);
			float sa = sm.z * (1.0 - smoothstep(wpx * 1.2, wpx * 2.4, acr)) * (0.4 + 0.6 * kk);
			o = over(o, vec4(mix(vec3(0.32, 0.3, 0.4), ink.rgb, 0.4), sa));
		}
	}
	if (along > 0.0 && along < h.z) {
		float kk = 1.0 - along / h.z;
		float w = wpx * (0.3 + 0.7 * kk);
		float a = (1.0 - smoothstep(w * 0.4, w, across)) * pow(kk, 1.5) * h.w;
		o = over(o, vec4(col, a));
	}
	float hd = length(rel);
	o = over(o, vec4(mix(col, vec3(1.0), 0.6), (1.0 - smoothstep(wpx * 0.6, wpx * 2.0, hd)) * h.w));
	// A fireball breaking up near its end.
	if (sm.w > 0.0) {
		vec2 side = vec2(-dir.y, dir.x);
		for (int j = 0; j < 3; j++) {
			float fj = float(j) - 1.0;
			vec2 fp = hp + side * fj * sm.w * wpx * 5.0 - dir * abs(fj) * sm.w * wpx * 4.0;
			float fd = length(sp - fp);
			o = over(o, vec4(col, (1.0 - smoothstep(wpx * 0.3, wpx * 1.1, fd)) * h.w * sm.w));
		}
	}
	return o;
}

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * screen;
	float aspect = screen.x / max(screen.y, 1.0);
	float k = screen.y / 540.0;
	if (uv.y > horizon) {
		COLOR = vec4(0.0);
	} else {
		vec4 o = vec4(0.0);
		if (glow_color.a > 0.0) {
			float g = 1.0 - smoothstep(0.0, max(glow_height, 0.001), horizon - uv.y);
			o = vec4(glow_color.rgb, g * g * glow_color.a);
		}
		// Stars, thinned near lit moons.
		float s = star_at(sky_y(uv.y, horizon), stars, star_fade);
		if (s > 0.0) {
			float thin = 1.0;
			float most = 0.0;
			for (int i = 0; i < 3; i++) {
				int kind = int(body_pos[i].w + 0.5);
				if (kind >= 2) {
					float lit = (0.5 - 0.5 * cos(body_info[i].y * 6.2831853)) * body_info[i].w;
					vec2 dd = (uv - body_pos[i].xy) * vec2(aspect, 1.0);
					float widths = length(dd) * screen.y / max(2.0 * body_pos[i].z * k, 1.0);
					thin *= moon_thin(widths, lit);
					most = max(most, lit);
				}
			}
			vec2 mid = vec2(aspect * 0.5, 0.5);
			vec2 sp = (vec2(uv.x * aspect, uv.y) - mid) * star_zoom + mid + star_offset;
			float band = 0.0;
			if (star_band > 0.0) {
				float bd = abs(dot(vec2(uv.x * aspect, uv.y) - vec2(aspect * 0.5, 0.35), normalize(vec2(0.45, 1.0))));
				band = (1.0 - smoothstep(0.02, 0.16, bd)) * (0.6 + 0.4 * fbm(sp * 6.0)) * star_band;
				o = over(o, vec4(star_cool * 0.5, band * 0.08 * s));
			}
			vec4 st = sky_stars(sp, star_density, s * thin, star_cool, star_warm, star_pink, star_halftone);
			if (band > 0.0) { // more, smaller stars in the band (its own field: a varying density would smear as it scrolls)
				vec4 more = sky_stars(sp + 31.7, star_density * 2.5, s * thin * band, star_cool, star_warm, star_pink, star_halftone);
				st = more.a > st.a ? more : st;
			}
			st.a *= 1.0 - 0.25 * most;
			o = over(o, st);
		}
		vec2 sp2 = vec2(uv.x * aspect, uv.y);
		for (int i = 0; i < 2; i++) {
			o = over(o, draw_meteor(i, sp2, k, aspect));
		}
		float night = clamp(stars * 1.6, 0.0, 1.0);
		for (int i = 0; i < 3; i++) {
			o = over(o, draw_body(i, px, k, night));
		}
		if (cloud_bands) {
			o = over(o, draw_cloud_bands(vec2((uv.x - 0.5) * aspect, uv.y), screen.y, night));
		}
		COLOR = o;
	}
}
