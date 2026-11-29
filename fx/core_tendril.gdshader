// The planet core's tendrils (plans/planet-core.md PC6–PC9; CoreField feeds it).
// Each tendril is a chain of rings (centre, radius, height, cross-section). Every ring adds a dome
// over its cross-section; the field is the highest dome at a pixel (the dome between two rings is
// taken at the nearest point of the segment joining them, so the tube is smooth). The field is
// drawn as topographic contour lines (every contour_step), the tube's edge as the outline, a body
// fill under them; behind the plane (f 0) see-through and thin, past it (f 1) bold and filled. The
// last step of a tendril is a warp tear: its edge breaks into halftone dots, a black rim, and a
// window onto the other side (fog and stars fixed to the screen).
//
// Drawn as chunks: quads that each cover a few segments. A chunk looks at every segment that can
// reach its quad (lo..hi) and only draws the pixels whose highest dome is one of its own
// (own_start..own_end), so every pixel of a tendril is drawn once.
//
// rings: 4 texels per ring (512 rings a row):
//   0: x, y (world), radius (world), height (depth part)
//   1: rotation (radians), profile row, plane factor f, alpha
//   2: colour rgb (haze included), tear (0–1)
//   3: depth fade (0–1), heat (pulse, 0–1), contour lines' opacity (1), -
// profiles: 64 samples per profile, 8 profiles a row (R float).
shader_type canvas_item;
render_mode blend_mix, unshaded;

#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"

uniform sampler2D rings : filter_nearest, repeat_disable;
uniform sampler2D profiles : filter_nearest, repeat_disable;
uniform float px = 1.0;               // world px per screen px
uniform float contour_step = 12.0;
uniform float dome = 1.0;
uniform float profile_max = 2.6;
uniform float body_behind = 0.10;
uniform float body_front = 0.62;
uniform float line_behind = 1.1;
uniform float line_front = 2.4;
uniform float outline_behind = 1.6;
uniform float outline_front = 6.0;
uniform float front_darken = 0.3;
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.66, 1.0);
uniform vec4 haze : source_color = vec4(0.5, 0.2, 0.2, 1.0);
uniform bool bw = false;
uniform bool debug_chunks = false;    // each chunk in its own colour (checking the ownership)              // the black-and-white debug look
uniform int tear_style = 0;           // 0 summit, 1 cut
uniform float tear_size = 0.6;        // share of the radius at the tip
uniform float tear_band = 22.0;       // screen px
uniform float tear_dot = 6.0;         // screen px
uniform vec4 fog_a : source_color = vec4(0.07, 0.04, 0.16, 1.0);
uniform vec4 fog_b : source_color = vec4(0.36, 0.17, 0.46, 1.0);

varying vec2 wpos;
varying flat vec4 span;  // own_start, own_end, lo, hi (segment indices)

void vertex() {
	wpos = VERTEX;
	// (each value is n × 256 + offset + 0.5, so rounding in the interpolation can't cross a boundary)
	float os = floor(UV.x / 256.0);
	float oe = floor(UV.y / 256.0);
	span = vec4(os, oe, os - floor(UV.x - os * 256.0), oe + floor(UV.y - oe * 256.0));
}

vec4 ring(int g, int i) {
	return texelFetch(rings, ivec2((g % 512) * 4 + i, g / 512), 0);
}

float prof(float row, float a) {
	int p = int(row + 0.5);
	float f = fract(a / 6.2831853) * 64.0;
	int i0 = int(f) % 64;
	int x = (p % 8) * 64;
	int y = p / 8;
	float v0 = texelFetch(profiles, ivec2(x + i0, y), 0).r;
	float v1 = texelFetch(profiles, ivec2(x + (i0 + 1) % 64, y), 0).r;
	return mix(v0, v1, fract(f));
}

// The other side of a tear (as fx/tear.gdshaderinc's other_side, fewer knobs): posterized drifting
// fog and twinkling stars at screen point sp (screen heights, aspect-correct).
vec3 other_side(vec2 sp) {
	vec2 fp = sp * 2.5;
	float ft = TIME * 0.03;
	vec2 q = vec2(fbm(fp + vec2(ft, 0.0)), fbm(fp + vec2(4.7, 2.1) - vec2(0.0, ft)));
	float fog = clamp((fbm(fp + 1.8 * q + vec2(ft * 0.6)) - 0.25) / 0.5, 0.0, 1.0);
	fog = min(floor(fog * 3.0), 2.0) / 2.0;
	vec3 c = mix(fog_a.rgb, fog_b.rgb, fog);
	return star_field(c, sp, 3, 9.0, vec3(0.85, 0.92, 1.0), vec3(1.0, 0.6, 0.85), vec2(0.0));
}

// One ring's own dome at p (as the winner: segment `seg` at `t`).
void ring_dome(vec2 p, vec4 r0, vec4 r1, float tr, int seg, float t, inout float best, inout int arg,
		inout float bt, inout float grad, inout float edge, inout float tedge) {
	vec2 d = p - r0.xy;
	float dist = length(d);
	if (dist >= r0.z * profile_max) {
		return;
	}
	float rb = r0.z * prof(r1.y, atan(d.y, d.x) - r1.x);
	edge = max(edge, (rb - dist) / px);
	if (tr > 0.0) {
		tedge = max(tedge, (rb * tr * tear_size - dist) / px);
	}
	float q = dist / max(rb, 1e-4);
	if (q < 1.0) {
		float s1 = sqrt(1.0 - q * q);
		float h = r0.w + r0.z / px * dome * s1;
		if (h > best) {
			best = h;
			arg = seg;
			bt = t;
			grad = dome * (r0.z / max(rb, 1e-4)) * q / max(s1, 0.03);
		}
	}
}

void fragment() {
	int os = int(span.x + 0.5);
	int oe = int(span.y + 0.5);
	int lo = int(span.z + 0.5);
	int hi = int(span.w + 0.5);
	vec2 p = wpos;
	float best = -1e9;
	int arg = -1;
	float bt = 0.0;
	float edge = -1e9;  // screen px inside the tube's edge (the union of every dome)
	float tedge = -1e9; // screen px inside the tear (each ring's tear × tear_size of its shape)
	float grad = 0.0;   // the field's slope at the winner (height units per screen px)
	vec4 a0 = ring(lo, 0);
	vec4 a1 = ring(lo, 1);
	float a2t = ring(lo, 2).a;
	// Ring lo's own dome (it belongs to the segment before it, which may be another chunk's).
	ring_dome(p, a0, a1, a2t, lo > 0 ? lo - 1 : 0, lo > 0 ? 1.0 : 0.0, best, arg, bt, grad, edge, tedge);
	for (int k = lo; k <= hi; k++) {
		vec4 b0 = ring(k + 1, 0);
		vec4 b1 = ring(k + 1, 1);
		float b2t = ring(k + 1, 2).a;
		// The dome swept between the two rings, at the pixel's nearest point on the segment.
		vec2 sg = b0.xy - a0.xy;
		float l2 = dot(sg, sg);
		float t = l2 > 1e-6 ? dot(p - a0.xy, sg) / l2 : -1.0;
		if (t > 0.0 && t < 1.0) {
			float R = mix(a0.z, b0.z, t);
			vec2 d = p - (a0.xy + sg * t);
			float dist = length(d);
			if (dist < R * profile_max) {
				float ang = atan(d.y, d.x);
				float rb = R * mix(prof(a1.y, ang - a1.x), prof(b1.y, ang - b1.x), t);
				edge = max(edge, (rb - dist) / px);
				float tr = mix(a2t, b2t, t);
				if (tr > 0.0) {
					tedge = max(tedge, (rb * tr * tear_size - dist) / px);
				}
				float q = dist / max(rb, 1e-4);
				if (q < 1.0) {
					float s1 = sqrt(1.0 - q * q);
					float h = mix(a0.w, b0.w, t) + R / px * dome * s1;
					if (h > best) {
						best = h;
						arg = k;
						bt = t;
						float gd = dome * (R / max(rb, 1e-4)) * q / max(s1, 0.03);
						float ga = abs(b0.w - a0.w) * px / sqrt(l2);
						grad = sqrt(gd * gd + ga * ga);
					}
				}
			}
		}
		// Ring k + 1's own dome (so rings stacked toward the camera give rings of contours).
		ring_dome(p, b0, b1, b2t, k, 1.0, best, arg, bt, grad, edge, tedge);
		a0 = b0;
		a1 = b1;
		a2t = b2t;
	}
	if (arg < os || arg > oe) {
		discard;
	}
	vec4 r1 = mix(ring(arg, 1), ring(arg + 1, 1), bt);
	vec4 r2 = mix(ring(arg, 2), ring(arg + 1, 2), bt);
	vec4 r3 = mix(ring(arg, 3), ring(arg + 1, 3), bt);
	float f = r1.z;
	float alpha = r1.w;
	vec3 tint = r2.rgb;
	float tear = r2.a;
	float fade = r3.x;
	float heat = r3.y;
	float lines = r3.z;

	// Contour lines: distance to the nearest level in screen px (from the slope); where they crowd
	// closer than about two widths they blend into an even tone instead of aliasing.
	float lw = mix(line_behind, line_front, f);
	float spacing = contour_step / max(grad, 1e-4);
	float dl = abs(fract(best / contour_step + 0.5) - 0.5) * spacing;
	float ln = 1.0 - smoothstep(lw * 0.5 - 0.5, lw * 0.5 + 0.5, dl);
	ln = mix(ln, clamp(lw / max(spacing, 1e-3), 0.0, 1.0), smoothstep(lw * 3.0, lw * 1.5, spacing));
	float ow = mix(outline_behind, outline_front, f);
	float ol = 1.0 - smoothstep(ow - 0.75, ow + 0.25, edge);

	vec3 fill;
	float fa;
	vec3 lc;
	float la;
	if (bw) {
		fill = vec3(1.0);
		fa = 0.92 * f;
		lc = vec3(0.62 * (1.0 - f));
		la = 1.0;
	} else {
		fill = mix(tint * (1.0 - front_darken * f), hot.rgb, heat * f * 0.6);
		fa = mix(body_behind, body_front, f);
		lc = mix(vec3(0.03), haze.rgb, fade * (1.0 - f) * 0.8);
		lc = mix(lc, hot.rgb, heat * mix(0.8, 0.25, f));
		la = mix(1.0 - fade * 0.5, 1.0, f);
	}
	// (the lines fade out as they meet the tear's edge)
	float meet = tedge > -1e8 ? smoothstep(-tear_band * 0.5, -tear_band * 2.0, tedge) : 1.0;
	float cl = max(ln * la * lines * meet, ol);
	float A = fa * (1.0 - cl) + cl;
	vec3 C = (fill * fa * (1.0 - cl) + lc * cl) / max(A, 1e-4);

	if (tear > 0.001) {
		// The tear: halftone dots on the world grid along its edge, a black rim, then the window.
		float crawl = (vnoise(p / (28.0 * px) + vec2(TIME * 0.35, -TIME * 0.25)) - 0.5) * tear_band * 0.6;
		float lvl = tear_style == 0
			? clamp((tedge + crawl) / tear_band, 0.0, 1.0)
			: clamp(tear * 1.15 - 0.1 + (vnoise(p / (40.0 * px)) - 0.5) * 0.35, 0.0, 1.0);
		float an = radians(45.0);
		vec2 g = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * p / (tear_dot * px);
		float dd = length(fract(g) - 0.5);
		float rr = smoothstep(0.0, 0.5, lvl) * 0.78;
		float aa = 1.2 / tear_dot;
		float dots = (1.0 - smoothstep(rr - aa, rr + aa, dd)) * step(0.001, rr);
		float rim = smoothstep(0.46, 0.5, lvl);
		float win = smoothstep(0.62, 0.66, lvl);
		vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y);
		vec3 tc = bw ? vec3(win * 0.85) : other_side(sp) * win;
		float tcov = max(dots, rim);
		C = mix(C, tc, tcov);
		A = mix(A, 1.0, tcov);
		if (tear_style == 1) {  // (the cut: the tube's sides keep their outline)
			C = mix(C, lc, ol);
			A = max(A, ol);
		}
	}
	COLOR = vec4(C, A * alpha * clamp(edge + 0.5, 0.0, 1.0));
	if (debug_chunks) {
		COLOR = vec4(hash(vec2(float(os), 1.0)), hash(vec2(float(os), 2.0)), hash(vec2(float(arg), 3.0)), 1.0);
	}
}
