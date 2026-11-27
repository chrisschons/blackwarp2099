// A waterfall's sheet (plans/waterfall.md WF1/WF1b, areas/pieces/waterfall.gd): flat colour, cel shaded.
// Included by fx/fall.gdshader and fx/fall_refract.gdshader (that one defines REFRACT first).
// The mesh's UV is the fall's own space: UV.x px across from the centre line, UV.y px below the
// lip, so the pattern sticks to the piece and doesn't swim when the camera moves.
// One foam field: a few layers of tall value noise riding the flow (different speeds, sideways
// drifts and offsets) averaged into one value, plus white terms at the sides, the lip and the
// bottom, cut hard into white foam. Between the foam: the base, see-through, fading in below the lip.
// GDScript twins: FallDef.speed_at, travel_time, rise, edge_term, foam_field, tone_at and
// base_alpha_at (tests/test_waterfall.gd).
#include "res://fx/fx_common.gdshaderinc"
#include "res://fx/light.gdshaderinc"
#ifdef REFRACT
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
#endif

// The shape (from the piece).
uniform float width = 60.0;    // at the lip
uniform float spread = 20.0;   // wider by this at the bottom
uniform float fall_length = 300.0;  // px from the lip to where it ends

// The look (from the FallDef).
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 0.96, 1.0);
uniform vec4 base_color : source_color = vec4(0.25, 0.56, 0.65, 1.0);
uniform float base_alpha = 0.35;
uniform float top_fade = 60.0;
uniform float speed = 160.0;
uniform float accel = 900.0;
uniform int foam_layers = 3;
uniform float foam_cut = 0.6;
uniform float foam_width = 9.0;
uniform float foam_length = 40.0;
uniform float layer_drift = 0.06;
uniform float edge_foam = 7.0;
uniform float edge_wobble = 4.0;
uniform float lip_band = 12.0;
uniform float foam_band = 22.0;
uniform float under_alpha = 0.0;
uniform vec4 light_color : source_color = vec4(0.62, 0.88, 0.9, 1.0);
uniform float under_speed = 1.6;
uniform float crust = 0.0;
uniform vec4 crust_color : source_color = vec4(0.16, 0.08, 0.06, 1.0);
uniform float crust_size = 40.0;
uniform float outline = 0.0;   // screen px
uniform vec4 ink_color : source_color = vec4(0.04, 0.06, 0.09, 1.0);
uniform bool self_lit = false;
uniform float refract = 0.0;   // screen px
uniform float clear = 0.0;
// Where bodies blocked the water (WF3): x, half width, y (the sheet's UV space), t0; block_ends: t1
// (the clock) and x1 (where it was at t1: the gap slides from x to x1). The gap is the water that
// would have passed y between t0 and t1 (FallDef.blocked).
uniform vec4 blocks[24];
uniform vec4 block_ends[24];  // t1, x1, and 1 where the body's next / previous block carries straight on
uniform int block_count = 0;
uniform float gap_reach = 280.0;  // the gap narrows and shuts this far below the body (FallDef.gap_width)
uniform float gap_rim = 4.0;
// Far falls (WF3): a flat mist this tall at the bottom, in foam colour at mist_alpha (0: off).
uniform float far_mist = 0.0;
uniform float mist_alpha = 0.5;

// The layer's look (as in fx/depth.gdshader, fed by Area.track_look).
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

const float PINCH = 0.3;     // FallDef.PINCH
const float PINCH_Y = 40.0;  // FallDef.PINCH_Y

// FallDef.travel_time: how long the flow takes to fall y px.
float travel(float y) {
	y = max(y, 0.0);
	if (accel <= 0.0001) {
		return y / max(speed, 0.0001);
	}
	return (sqrt(speed * speed + 2.0 * accel * y) - speed) / accel;
}

// FallDef.rise.
float rise(float d, float w) {
	if (w <= 0.0) {
		return 0.0;
	}
	float t = clamp(1.0 - d / w, 0.0, 1.0);
	return t * t;
}

// One noise layer riding the flow at `s` × its speed, drifting `drift` px sideways per px fallen.
float layer(float xn, float y, float tr, float s, float drift, float o) {
	float f = (tr - time * s) * max(speed, 1.0);
	return vnoise(vec2((xn - drift * y) / foam_width + o, f / foam_length + o * 1.7));
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float px = max(fwidth(x), 0.0001);  // own px per screen px
	float tr = travel(y);
	float flow = (tr - time) * max(speed, 1.0);
	float half_w = width * 0.5 + spread * 0.5 * clamp(y / max(fall_length, 1.0), 0.0, 1.0);
	// The sides waver (riding the flow; still at the lip).
	float wk = edge_wobble * smoothstep(0.0, 30.0, y) * 2.0;
	float wl = wk * (vnoise(vec2(3.1, flow / 55.0)) - 0.5);
	float wr = wk * (vnoise(vec2(17.9, flow / 55.0 + 4.0)) - 0.5);
	float edge = min(x + half_w + wl, half_w + wr - x);
	float xn = x / half_w * width * 0.5;  // fans out with the spread
	// The field's noise: up to three layers averaged (left, none, right drift).
	float n = layer(xn, y, tr, 1.0, 0.0, 0.0);
	if (foam_layers > 1) {
		n += layer(xn, y, tr, 1.12, -layer_drift, 37.1);
	}
	if (foam_layers > 2) {
		n += layer(xn, y, tr, 0.9, layer_drift, 71.3);
	}
	n /= float(clamp(foam_layers, 1, 3));
	// The bottom breaks up.
	float end = fall_length + 6.0 * (vnoise(vec2(x / 14.0, time * 2.0)) - 0.5) * 2.0;
	float bottom = end - y;
	// The silhouette is cut from the noise too, so the outside is as ragged as the foam.
	float out_edge = edge + (n - 0.5) * edge_foam;
	float cover = clamp(out_edge / px + 0.5, 0.0, 1.0) * clamp(bottom / px + 0.5, 0.0, 1.0);
	// The far mist: a flat dome over the bottom, a little wider than the sheet.
	float mist = 0.0;
	if (far_mist > 0.0) {
		float above = fall_length - y;
		float mh = far_mist * (0.75 + 0.5 * vnoise(vec2(x / 22.0, time * 0.3)));
		float reach = half_w + far_mist * 0.8 * clamp(1.0 - above / max(mh, 1.0), 0.0, 1.0);
		mist = (above > -6.0 && above < mh && abs(x) < reach) ? 1.0 : 0.0;
	}
	// Gaps: the water bodies blocked, below them, falling away with the flow; edged with white.
	// Distance (px, negative inside): across to the sides; up and down from the flow (time × speed).
	float gap = 1e6;
	float rim_k = 1.0;  // the rim thins with the gap it edges
	float v_here = sqrt(speed * speed + 2.0 * accel * max(y, 0.0));
	for (int i = 0; i < 24; i++) {
		if (i >= block_count) {
			break;
		}
		vec4 b = blocks[i];
		float passed = time - (tr - travel(b.z));
		vec4 e = block_ends[i];
		// Ends shared with the body's next or previous block are pushed out a little (along the
		// same line), so the hand-over has no edge across the cut.
		float over = (gap_rim + 6.0) / max(v_here, 1.0);
		float d0 = (b.w - passed) - (e.z > 0.5 ? over : 0.0);
		float d1 = (passed - e.x) - (e.w > 0.5 ? over : 0.0);
		float dy = max(d0, d1) * v_here;
		float k = e.x < 1e8 && e.x > b.w ? (passed - b.w) / (e.x - b.w) : 0.0;
		float w = b.y * sqrt(clamp(1.0 - (y - b.z) / max(gap_reach, 1.0), 0.0, 1.0));
		float g = max(max(abs(x - mix(b.x, e.y, k)) - w, dy), b.z - y);
		if (g < gap) {
			gap = g;
			rim_k = w / max(b.y, 0.0001);
		}
	}
	// Smooth edges (anti-aliased, no noise): a thin diagonal cut with hard edges stair-steps.
	float rim = gap_rim * rim_k;
	cover *= clamp(gap / px + 0.5, 0.0, 1.0);
	float rim_a = gap < 1e5 ? clamp((rim - gap) / px + 0.5, 0.0, 1.0) : 0.0;
	if (cover <= 0.0 && mist <= 0.0) {
		discard;
	}
	// FallDef.foam_field.
	float pinch = edge_foam * mix(PINCH, 1.0, smoothstep(0.0, PINCH_Y, y));
	float field = clamp(n + rise(edge, pinch) + rise(y, lip_band) + rise(bottom, foam_band), 0.0, 1.0);
	bool crusty = vnoise(vec2(xn / crust_size, flow / crust_size)) > 1.0 - crust;

	// FallDef.tone_at / alpha_of.
	vec3 c;
	float a;
	if (cover <= 0.0) {  // only the far mist here
		c = foam_color.rgb;
		a = mist_alpha;
		cover = 1.0;
	} else if (outline > 0.0 && out_edge < outline * px) {
		c = ink_color.rgb;
		a = 1.0;
	} else if (field > foam_cut) {
		c = foam_color.rgb;
		a = 1.0;
	} else if (crust > 0.0 && crusty) {
		c = crust_color.rgb;
		a = 1.0;
	} else {
		a = top_fade > 0.0 ? base_alpha * smoothstep(0.0, top_fade, y) : base_alpha;
		c = base_color.rgb;
		if (under_alpha > 0.0 && layer(xn, y, tr, under_speed, 0.0, 113.9) > foam_cut) {
			// The under layer over the base (both see-through).
			c = mix(c, light_color.rgb, under_alpha / max(under_alpha + a * (1.0 - under_alpha), 0.0001));
			a = under_alpha + a * (1.0 - under_alpha);
		}
		if (mist > 0.0) {
			c = mix(c, foam_color.rgb, mist_alpha / max(mist_alpha + a * (1.0 - mist_alpha), 0.0001));
			a = mist_alpha + a * (1.0 - mist_alpha);
		}
	}

	// The gap's white rim, blended over its anti-aliased edge.
	c = mix(c, foam_color.rgb, rim_a);
	a = mix(a, 1.0, rim_a);

	float sy = clamp(SCREEN_UV.y, 0.0, 1.0);
	if (lit && !self_lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(sy, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(sy, 0.5)).rgb : color.rgb;
	c = mix(c, hz, amount);
#ifdef REFRACT
	if (refract > 0.0) {
		vec2 off = vec2(vnoise(vec2(xn / 30.0, flow / 40.0)), vnoise(vec2(xn / 30.0 + 9.0, flow / 40.0))) - 0.5;
		vec3 behind = textureLod(screen_texture, SCREEN_UV + off * 2.0 * refract * SCREEN_PIXEL_SIZE, 0.0).rgb;
		c = mix(c, behind, clear);
	}
#endif
	COLOR = vec4(c, a * cover);
}
