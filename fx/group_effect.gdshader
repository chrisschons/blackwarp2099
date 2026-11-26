// An effect's own shaders, in one pass (port of shaderlib.js: displace, metaball, fog, bleed,
// dissolve, halftone, posterize, outline). On the effect's CanvasGroup: it reads what the effect
// drew. Each stage is switched on by the effect's shader layers. (Godot can't nest CanvasGroups
// with shaders here, so the chain is one shader.) The group's buffer is premultiplied; so are we.
// Last, its layer's look (AtmosphereDef.set_look, same uniform names as fx/depth.gdshader): the
// light step and the haze, for scenery effects in a depth layer (a CanvasGroup's material replaces
// the layer's, so it carries the look itself). Off (lit false, amount 0) by default: as before.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://fx/fx_common.gdshaderinc"
#include "res://fx/light.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform bool use_displace = false;
uniform float displace_amount = 6.0;
uniform float displace_scale = 40.0;
uniform float displace_speed = 1.0;
uniform bool use_metaball = false;
uniform float blur = 8.0;
uniform float threshold = 0.5;
uniform bool use_fog = false;
uniform float fog_scale = 120.0;
uniform float fog_speed = 0.3;
uniform float fog_density = 1.0;
uniform float fog_soft = 0.0;
uniform bool use_bleed = false;
uniform float bleed_scale = 60.0;
uniform float bleed_edge = 0.05;
uniform float bleed_progress = 0.0;
uniform bool use_dissolve = false;
uniform float dissolve_scale = 20.0;
uniform float dissolve_edge = 0.06;
uniform vec4 dissolve_color : source_color = vec4(1.0, 0.83, 0.28, 1.0);
uniform float dissolve_progress = 0.0;
uniform bool use_halftone = false;
uniform float halftone_size = 7.0;
uniform float halftone_strength = 0.55;
uniform bool halftone_cut = false;
// Cut: how far (in dot spacings) every dot grows past its own size, so the outline's dots reach
// over it more (0–0.25). Dots are always drawn whole, never sliced by the outline.
uniform float halftone_bleed = 0.12;
uniform bool use_posterize = false;
uniform float posterize_levels = 4.0;
uniform float posterize_ink = 0.0;
uniform bool use_outline = false;
uniform float outline_width = 3.0;
uniform vec4 outline_color : source_color = vec4(0.043, 0.039, 0.071, 1.0);
// Inside: the line is the shape's own edge (a rim lit on dark ink), not a ring round it.
uniform bool outline_inside = false;
// The layer's look (as in fx/depth.gdshader).
uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_light_tex = false;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 line_lum = vec2(0.05, 0.25);
uniform vec2 line_sat = vec2(0.10, 0.30);
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool use_haze_tex = false;
uniform sampler2D haze_tex : filter_linear, repeat_disable;

// The drawing at uv, blurred by a disc `r` screen px wide (0: sharp). px: one screen pixel in uv.
vec4 sample_blur(vec2 uv, float r, vec2 px) {
	vec4 sum = textureLod(screen_texture, uv, 0.0);
	if (r <= 0.0) return sum;
	float n = 1.0;
	for (int ring = 1; ring <= 3; ring++) {
		float k = float(ring) / 3.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854 + float(ring) * 0.39;
			sum += textureLod(screen_texture, uv + vec2(cos(a), sin(a)) * px * r * k, 0.0);
			n += 1.0;
		}
	}
	return sum / n;
}

// The wobble (displace) at world point w, in uv.
vec2 displace_at(vec2 w) {
	vec2 q = w / displace_scale;
	vec2 off = vec2(vnoise(q + time * displace_speed), vnoise(q + 31.7 - time * displace_speed)) - 0.5;
	return off * 2.0 * displace_amount * zoom / view_size;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 w = world_at(uv);
	if (use_displace) {  // wobbling edges
		uv += displace_at(w);
	}
	float r = use_metaball ? blur * zoom : (use_fog ? fog_soft * zoom : 0.0);
	vec4 c = sample_blur(uv, r, SCREEN_PIXEL_SIZE);
	vec3 col = c.rgb / max(c.a, 0.0001);
	float a = c.a;
	float ring = 0.0;
	float rim = 0.0;
	float kept = 1.0;  // what fog, bleed and dissolve took away here
	if (use_metaball) {  // blobs that melt together: cut the blur off hard at a level
		float cut = smoothstep(threshold - 0.04, threshold + 0.04, c.a);
		if (use_outline && outline_inside) {  // the rim: just inside the cut
			float band = outline_width * 0.03;
			rim = cut * (1.0 - smoothstep(threshold + band, threshold + band + 0.04, c.a));
		} else if (use_outline) {  // the outline: just outside the cut
			float band = outline_width * 0.03;
			ring = smoothstep(threshold - band - 0.04, threshold - band, c.a) * (1.0 - cut);
		}
		a = cut;
	} else if (use_outline && outline_inside) {  // the rim: where the neighbours thin out
		float far = 1.0;
		for (int i = 0; i < 16; i++) {
			float t = float(i) * 0.3927;
			vec2 d = vec2(cos(t), sin(t)) * SCREEN_PIXEL_SIZE * outline_width;
			far = min(far, textureLod(screen_texture, uv + d, 0.0).a);
		}
		rim = smoothstep(0.3, 0.6, a) * (1.0 - smoothstep(0.3, 0.6, far));
	} else if (use_outline) {  // a line round everything, from the neighbours
		float near = 0.0;
		for (int i = 0; i < 16; i++) {
			float t = float(i) * 0.3927;
			vec2 d = vec2(cos(t), sin(t)) * SCREEN_PIXEL_SIZE * outline_width;
			near = max(near, textureLod(screen_texture, uv + d, 0.0).a);
		}
		ring = smoothstep(0.3, 0.6, near) * (1.0 - a);
	}
	if (use_fog) {  // drifting cloud
		vec2 q = w / fog_scale;
		float n = fbm(q + vec2(time * fog_speed, time * fog_speed * 0.4)) * fbm(q * 0.5 - time * fog_speed * 0.3 + 9.0) * 2.4;
		float f = clamp(n * fog_density, 0.0, 1.0);
		a *= f;
		kept *= f;
	}
	if (use_bleed) {  // a stain seeping in
		float n = fbm(w / bleed_scale);
		float reach = bleed_progress * 1.15 - 0.05;
		float f = 1.0 - smoothstep(reach - bleed_edge, reach + bleed_edge, n);
		a *= f;
		kept *= f;
	}
	if (use_dissolve) {  // eaten away, a bright rim burning through
		float n = fbm(w / dissolve_scale);
		float gone = dissolve_progress * 1.1 - 0.05;
		float keep = step(gone, n);
		col = mix(col, dissolve_color.rgb, keep * (1.0 - step(gone + dissolve_edge, n)));
		a *= keep;
		kept *= keep;
	}
	if (use_halftone) {  // newspaper dots (cut: the drawing itself becomes dots)
		mat2 rot = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071));
		vec2 g = rot * w / halftone_size;
		float d = length(fract(g) - 0.5);
		if (halftone_cut) {
			// The drawing itself becomes dots. Each dot takes its size and colour from the drawing
			// at its own centre and is drawn whole, so the outline is made of dots reaching over
			// it (as in print) and none are sliced flat. Size follows the drawing's opacity; after
			// a metaball cut, the blurred field (big dots in the middle, smaller toward the edge).
			// Dots reach at most 0.75 + bleed spacings, so the 4 nearest centres are all that can
			// cover this pixel.
			mat2 back = transpose(rot);
			vec2 base = floor(g - 0.5) + 0.5;
			float bleed = clamp(halftone_bleed, 0.0, 0.25);
			float best = 0.0;
			vec3 best_col = col;
			for (int j = 0; j < 2; j++) {
				for (int i = 0; i < 2; i++) {
					vec2 cg = base + vec2(float(i), float(j));
					float dd = length(g - cg);
					if (dd > 0.75 + bleed + 0.06) {
						continue;
					}
					vec2 cw = back * cg * halftone_size;
					vec2 cuv = (cw * zoom + shift) / view_size;
					if (use_displace) {
						cuv += displace_at(cw);
					}
					vec4 sc = sample_blur(cuv, r, SCREEN_PIXEL_SIZE);
					float field = use_metaball ? clamp((sc.a - threshold * 0.5) / (1.0 - threshold * 0.5), 0.0, 1.0) : sc.a;
					bool there = use_metaball ? sc.a >= threshold * 0.5 : field > 0.02;
					if (!there) {
						continue;
					}
					float rr = sqrt(field) * 0.75 + bleed;
					float cover = 1.0 - smoothstep(rr - 0.06, rr + 0.06, dd);
					cover *= use_metaball ? 1.0 : mix(1.0, sc.a, 1.0 - halftone_strength);
					if (cover > best) {
						best = cover;
						best_col = sc.rgb / max(sc.a, 0.0001);
					}
				}
			}
			a = best * kept;
			col = best_col;
		} else {
			float dark = 1.0 - dot(col, vec3(0.299, 0.587, 0.114));
			col *= 1.0 - halftone_strength * (1.0 - smoothstep(dark * 0.6 - 0.06, dark * 0.6 + 0.06, d));
		}
	}
	if (use_posterize) {
		col = floor(col * posterize_levels + 0.5) / posterize_levels;
		col *= step(posterize_ink * 0.5, dot(col, vec3(0.299, 0.587, 0.114)));
	}
	float y = clamp(SCREEN_UV.y, 0.0, 1.0);
	vec3 ink = outline_color.rgb;
	if (lit) {  // the time of day (lines, by their key, stay as drawn)
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		col = mix(light_step(col, t, brightness, saturation, shadow, shadow_color.rgb), col, line_key(col, line_lum, line_sat));
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;
	col = mix(col, hz, amount);
	ink = mix(ink, hz, amount);
	col = mix(col, ink, rim);
	vec3 out_rgb = col * a + ink * ring * (1.0 - a);
	float out_a = a + ring * (1.0 - a);
	COLOR = vec4(out_rgb, out_a);
}
