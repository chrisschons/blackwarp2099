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
#include "res://fx/oil.gdshaderinc"
#include "res://fx/stars.gdshaderinc"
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
// The gaps under bodies (plans/waterfall-gap.md): each body's trail through the sheet, oldest first:
// x, y (the sheet's UV space), s (its phase: travel(y) - t), r (the gap's half width). Body k's
// samples are trail[trail_start[k]] .. + trail_count[k] (FallDef.gap_center / gap_distance).
uniform vec4 trail[48];
uniform int trail_start[2];
uniform int trail_count[2];
uniform float gap_reach = 280.0;  // the gap narrows and shuts this far below the body
uniform float gap_round = 1.0;  // the gap's top arches down toward the walls by this × its half width
// Halftone over the base (FallDef dots): a dot grid in the sheet's own space whose dots grow with
// slowly drifting smooth noise, in dot_color. dots 0: off.
uniform float dots = 0.0;            // the biggest dot, as a share of a full cell
uniform vec4 dot_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float dot_size = 7.0;        // grid spacing, px
uniform float dot_angle = 45.0;
uniform float dot_scale = 90.0;      // noise patch size, px (smaller: finer, busier noise)
uniform float dot_density = 0.5;     // how much of the base the dots cover (0 sparse, 1 nearly all)
uniform vec2 dot_drift = vec2(0.0, -12.0);  // how the noise moves, px/s (y up is negative)
uniform float dot_flow = 0.0;        // 0: the noise stays put; 1: it rides the flow
// Brushy edges (FallDef brush_*): strokes along the flow at the sides (and the gaps' walls), in the
// foam colour: thin, long noise riding the flow, cut by a level that rises away from the edge, so
// strokes are thick at the edge and break up `brush_width` px in and `brush_out` px out. 0: off.
uniform float brush_width = 0.0;
uniform float brush_out = 0.0;
uniform float brush_thin = 3.0;    // stroke width, px
uniform float brush_long = 70.0;   // stroke length, px
uniform float brush_fill = 0.5;    // how solid the strokes are at the edge (1: a solid band)
// Stars in the base (FallDef stars): a twinkling starfield fixed to the screen (like the tear's other
// side, without its fog), so the fall reads as a window it pours past. Under the halftone dots.
uniform bool stars = false;
uniform int star_layers = 3;
uniform float star_density = 12.0;   // stars per screen height (first layer)
uniform vec4 star_cool : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform vec4 star_pink : source_color = vec4(1.0, 0.6, 0.85, 1.0);
// Far falls (WF3): a flat mist this tall at the bottom, in foam colour at mist_alpha (0: off).
uniform float far_mist = 0.0;
uniform float mist_alpha = 0.5;

// Oil (plans/oil-and-tears.md OS2; FallDef film_*, creep_*, seam): the film on the fall, stretched
// down it and dragged by the flow, below a ragged creep line (the slick climbing out of the pool);
// in the bottom `seam` share the fall blends into the pool's own top (oily_top at the same world
// point), so there's no join. film_on off: none of it (water falls).
uniform bool film_on = false;
uniform float film_strength = 0.9;
uniform float creep_height = 0.35;   // share of the fall's length, from the bottom
uniform float creep_fingers = 0.5;   // how far the fingers dip below it (share of the creep)
uniform float creep_speed = 0.15;
uniform float seam = 0.12;           // share of the fall's length
uniform bool pool_on = false;        // it lands in an oily pool
uniform vec3 pool_color : source_color = vec3(0.1);
uniform float pool_film = 0.85;
uniform vec3 pool_churn = vec3(0.0);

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

const float CREEP_BAND = 24.0;  // FallDef.CREEP_BAND
const float FILM_SQUASH = 0.25;  // FallDef.FILM_SQUASH

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// FallDef.creep_line: the creep line's height above the bottom (px) at x, time t.
float creep_line(float x, float t, float len) {
	if (creep_height <= 0.0) {
		return 0.0;
	}
	float n = vnoise(vec2(x / 14.0, t * creep_speed)) * 0.6 + vnoise(vec2(x / 5.0 + 9.1, t * creep_speed * 1.7)) * 0.4;
	float breathe = 0.5 + 0.5 * sin(t * 0.4);
	return creep_height * len * (1.0 - creep_fingers * n) * (1.0 - 0.08 * breathe);
}

// FallDef.film_share: how much film shows `above` px over the bottom, under a creep line at `line`.
float film_share(float above, float line) {
	if (line <= 0.0) {
		return 0.0;
	}
	return 1.0 - smoothstep(line, line + CREEP_BAND, above);
}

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

// FallDef.catmull.
vec2 catmull(vec2 p0, vec2 p1, vec2 p2, vec2 p3, float u) {
	float u2 = u * u;
	return 0.5 * (2.0 * p1 + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u2 * u);
}

// FallDef.gap_center: where body k was when its phase was sp (the smooth curve through its trail).
vec2 trail_at(int st, int cnt, float sp) {
	if (cnt == 1 || sp >= trail[st].z) {
		return trail[st].xy;
	}
	if (sp <= trail[st + cnt - 1].z) {
		return trail[st + cnt - 1].xy;
	}
	int i = 0;
	for (int j = 0; j < 23; j++) {
		if (i >= cnt - 2 || trail[st + i + 1].z <= sp) {
			break;
		}
		i++;
	}
	vec4 a = trail[st + max(i - 1, 0)];
	vec4 b = trail[st + i];
	vec4 c = trail[st + i + 1];
	vec4 d = trail[st + min(i + 2, cnt - 1)];
	float u = (b.z - sp) / max(b.z - c.z, 0.000001);
	return catmull(a.xy, b.xy, c.xy, d.xy, u);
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
	float side = min(x + half_w + wl, half_w + wr - x);
	// The gaps under bodies (FallDef.gap_distance; px, negative inside): their walls are edges too,
	// so they get the same wobbly outline and white flowing border as the sides.
	float v_here = sqrt(speed * speed + 2.0 * accel * max(y, 0.0));
	float sp = tr - time;
	float gap = 1e6;
	for (int k = 0; k < 2; k++) {
		int cnt = trail_count[k];
		if (cnt <= 0) {
			continue;
		}
		int st = trail_start[k];
		// Water that passed earlier has a larger phase.
		float top = (trail[st + cnt - 1].z - sp) * v_here;  // the water hasn't reached it / passed after it left
		float bot = (sp - trail[st].z) * v_here;  // passed before it came
		if (top > 80.0 || bot > 80.0) {
			continue;
		}
		float r = trail[st].w;
		vec2 cc = trail_at(st, cnt, sp);
		float h = r / max(v_here, 1.0);
		float wide = 0.5 * abs(trail_at(st, cnt, sp + h).x - trail_at(st, cnt, sp - h).x);
		float w = (r + wide) * sqrt(clamp(1.0 - (y - cc.y) / max(gap_reach, 1.0), 0.0, 1.0));
		float kx = clamp(abs(x - cc.x) / max(w, 0.0001), 0.0, 1.0);
		top += gap_round * (r + wide) * kx * kx;  // the top arches
		gap = min(gap, max(max(abs(x - cc.x) - w, top), bot));
	}
	float edge = min(side, gap);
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
	// The brush strokes (FallDef.brush_cut): inside and just outside the edge.
	float brush = 0.0;
	if (brush_width > 0.0 || brush_out > 0.0) {
		// Along the flow in px at the fall's average speed (the flow's own px are squeezed where it's slow).
		float v_avg = fall_length / max(travel(fall_length), 0.0001);
		float along = (tr - time) * v_avg;
		float bn = vnoise(vec2(xn / max(brush_thin, 0.5), along / max(brush_long, 1.0))) * 0.7
			+ vnoise(vec2(xn / max(brush_thin * 0.5, 0.5) + 9.1, along / max(brush_long * 0.6, 1.0) + 3.3)) * 0.3;
		bn = clamp((bn - 0.5) * 2.2 + 0.5, 0.0, 1.0);  // (averaged noise sits near 0.5: spread it out)
		float b0 = mix(0.85, 0.2, brush_fill);
		float bcut = out_edge >= 0.0 ? mix(b0, 1.02, clamp(out_edge / max(brush_width, 0.001), 0.0, 1.0))
			: mix(b0, 1.02, clamp(-out_edge / max(brush_out, 0.001), 0.0, 1.0));
		float ba = max(fwidth(bn), 0.001);
		brush = smoothstep(bcut - ba, bcut + ba, bn);
		if (out_edge < 0.0) {
			cover = max(cover, brush * clamp(bottom / px + 0.5, 0.0, 1.0));
		}
	}
	// The far mist: a flat dome over the bottom, a little wider than the sheet.
	float mist = 0.0;
	if (far_mist > 0.0) {
		float above = fall_length - y;
		float mh = far_mist * (0.75 + 0.5 * vnoise(vec2(x / 22.0, time * 0.3)));
		float reach = half_w + far_mist * 0.8 * clamp(1.0 - above / max(mh, 1.0), 0.0, 1.0);
		mist = (above > -6.0 && above < mh && abs(x) < reach) ? 1.0 : 0.0;
	}
	if (cover <= 0.0 && mist <= 0.0) {
		discard;
	}
	// FallDef.foam_field.
	float pinch = edge_foam * mix(PINCH, 1.0, smoothstep(0.0, PINCH_Y, y));
	// (No lip pinch on the gaps' walls: the full edge_foam.)
	float field = clamp(n + max(rise(side, pinch), rise(gap, edge_foam)) + rise(y, lip_band) + rise(bottom, foam_band), 0.0, 1.0);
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
	} else if (field > foam_cut || brush > 0.5) {
		c = foam_color.rgb;
		a = 1.0;
	} else if (crust > 0.0 && crusty) {
		c = crust_color.rgb;
		a = 1.0;
	} else {
		a = top_fade > 0.0 ? base_alpha * smoothstep(0.0, top_fade, y) : base_alpha;
		c = base_color.rgb;
		if (stars) {
			vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y);
			c = star_field(c, sp, star_layers, star_density, star_cool.rgb, star_pink.rgb, vec2(0.0));
		}
		if (dots > 0.0) {
			// FallDef.dot_radius: noise (two octaves, drifting) → the dot's radius here.
			vec2 np = (vec2(xn, mix(y, flow, dot_flow)) - dot_drift * TIME) / max(dot_scale, 1.0);
			// (The finer octave moves a little slower, so the patches change as they travel.)
			float n = vnoise(np) * 0.7 + vnoise(np * 2.1 + vec2(5.3, 1.7) + dot_drift * TIME * 0.4 / max(dot_scale, 1.0)) * 0.3;
			float lo = 0.55 - 0.5 * dot_density;
			float rr = dots * 0.75 * smoothstep(lo, lo + 0.5, n);
			float da = radians(dot_angle);
			vec2 g = mat2(vec2(cos(da), -sin(da)), vec2(sin(da), cos(da))) * vec2(xn, y) / max(dot_size, 1.0);
			float dd = length(fract(g) - 0.5);
			float aa = max(fwidth(dd), 0.001);
			c = mix(c, dot_color.rgb, (1.0 - smoothstep(rr - aa, rr + aa, dd)) * step(0.001, rr));
		}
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

	if (film_on && !(outline > 0.0 && out_edge < outline * px)) {
		float above = fall_length - y;
		float k = film_share(above, creep_line(xn, TIME, fall_length)) * film_strength;
		if (k > 0.0) {
			vec2 fw = vec2(world_pos.x, flow * FILM_SQUASH);
			c = mix(c, film_color(film_thickness(fw, TIME)), k);
			a = mix(a, 1.0, k);
		}
		if (pool_on && seam > 0.0) {
			float s = 1.0 - clamp(above / max(seam * fall_length, 1.0), 0.0, 1.0);
			if (s > 0.0) {
				vec3 pool = mix(pool_color, oily_top(pool_color, world_pos, pool_churn), clamp(pool_film, 0.0, 1.0));
				c = mix(c, pool, s);
				a = mix(a, 1.0, s);
			}
		}
	}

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
