// The far sea (areas/pieces/far_sea.gd): open water seen from far off, only its surface. A band from
// the horizon (UV.y 0) down `depth` (UV.y 1): the base gradient (FarSea.gradient); long thin
// streaks in rows that crowd toward the horizon and stretch nearer (drifting slowly); a glitter
// path under the brightest sky body above the horizon (glint_*, from Backdrop.glint each frame)
// that widens toward the viewer, and the body's mirror image in it: a column as wide as its disc,
// its edges warped by slow waves, with soft ripple lines across it (it breaks a little near the horizon). The body and streaks take the look's light step
// and `haze` × the layer's haze (set_look); the glitter is light, so it skips both.
// GDScript twins: FarSea.row_at, FarSea.glitter_width.
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"
#include "res://fx/noise.gdshaderinc"

// The look (AtmosphereDef.set_look).
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool use_haze_tex = false;
uniform sampler2D haze_tex : filter_linear, repeat_disable;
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
// The sea (FarSea).
uniform sampler2D base_tex : source_color, filter_linear, repeat_disable; // the base gradient, horizon (u 0) to bottom (u 1)
uniform vec4 streak_color : source_color = vec4(0.82, 0.9, 0.95, 1.0);
uniform vec4 line_color : source_color = vec4(0.1, 0.12, 0.2, 1.0);
uniform float line_px = 1.5; // the ink line along the horizon (screen-ish px; 0: none)
uniform float rows = 22.0; // streak rows from the horizon to the bottom of the band
uniform float streak_amount = 0.45; // share of each row's slots with a streak
uniform float streak_length = 140.0; // px, nearest row (rows toward the horizon are shorter)
uniform float streak_thick = 0.18; // share of a row's height
uniform float streak_speed = 6.0; // px a second, nearest row
uniform float glitter = 1.0; // the reflection's strength (× the body's)
uniform float glitter_width = 0.05; // half width at the horizon, screen heights (it widens down)
uniform float glitter_spread = 4.0; // how much wider it is at the band's bottom than at the horizon
uniform float sparkle = 1.0; // the glitter streaks in the path (× glitter; 0: none)
uniform float ripple_lines = 1.0; // the soft ripple lines across the column (0: a solid shape)
uniform float column_width = 1.0; // × the body's disc radius (0: no column)
uniform float ripple = 0.3; // sideways slide of the bands, share of the column's width
uniform float ripple_rows = 34.0;
uniform float ripple_speed = 1.2;
uniform float column_length = 0.85; // share of the band's depth before it fades out
uniform float scale = 1.0; // × local px for streak sizes
uniform float surface = 0.0; // the horizon's local y
uniform float haze = 0.4; // × the layer's haze (the far sea keeps more of its own colour)

// The brightest body above the horizon (FarSea from Backdrop.glint): screen uv, strength, colour.
uniform vec2 glint_uv = vec2(0.5, 0.0);
uniform float glint_strength = 0.0;
uniform vec4 glint_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float glint_radius = 0.05; // the body's disc radius, share of the screen height
uniform vec2 glint_span = vec2(0.0, 1.0); // the part of the disc it mirrors: middle, half width (radii)
uniform float glint_t = 0.0; // the body's share of its way down (1: at the horizon)

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// A row of streaks: 1 on a stroke. `r` the row coordinate (FarSea.row_at), `x` local px, `near`
// 0 at the horizon .. 1 at the bottom (sizes grow with it), `amt` the share of slots with a stroke.
float streaks(float r, float x, float near, float amt, float len, float thick, float seed) {
	float i = floor(r);
	float fy = fract(r);
	float l = len * (0.15 + 0.85 * near);
	float xs = x / l + hash12(vec2(i, seed)) * 37.0 + TIME * streak_speed * (0.2 + 0.8 * near) / l;
	float slot = floor(xs);
	float h = hash12(vec2(slot, i + seed * 7.0));
	if (h >= amt) {
		return 0.0;
	}
	float fx = fract(xs);
	float a = 0.1 + 0.3 * hash12(vec2(slot + 3.1, i));
	float b = a + 0.3 + 0.5 * hash12(vec2(slot + 7.7, i));
	float t = thick * (0.6 + 0.8 * hash12(vec2(slot + 1.3, i + 2.0)));
	// Tapered ends: thinnest at both tips.
	float along = clamp((fx - a) / max(b - a, 0.001), 0.0, 1.0);
	float taper = sin(along * 3.14159265);
	float w = t * 0.5 * taper;
	float dy = abs(fy - 0.5);
	float aa = fwidth(r) * 0.75 + 0.0001;
	float inside = step(a, fx) * step(fx, b);
	return inside * (1.0 - smoothstep(w - aa, w + aa, dy));
}

void fragment() {
	float v = clamp(UV.y, 0.0, 1.0);
	float near = v;
	// Rows crowd toward the horizon (perspective).
	float r = rows * sqrt(v);
	vec3 c0 = texture(base_tex, vec2(v, 0.5)).rgb;
	float s = streaks(r, local.x * scale, near, streak_amount, streak_length, streak_thick, 1.0);
	c0 = mix(c0, streak_color.rgb, s * (0.35 + 0.65 * near));
	vec3 c = c0;
	if (lit) {
		vec3 tn = tint.rgb;
		if (use_light_tex) {
			tn *= texture(light_tex, vec2(SCREEN_UV.y, 0.5)).rgb;
		}
		c = light_step(c0, tn, brightness, saturation, shadow, shadow_color.rgb);
	}
	// The horizon line.
	if (line_px > 0.0) {
		float py = (local.y - surface) * scale;
		float lw = line_px * 0.5;
		float aa = fwidth(py);
		c = mix(c, line_color.rgb, 1.0 - smoothstep(lw - aa, lw + aa, abs(py)));
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(SCREEN_UV.y, 0.5)).rgb : color.rgb;
	c = mix(c, hz, amount * haze);
	// The glitter path under the brightest body (light: over the haze): denser, brighter streaks in
	// a column.
	if (glint_strength > 0.0 && glitter > 0.0) {
		float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		float dx = abs(SCREEN_UV.x - glint_uv.x) * aspect;
		float w = glitter_width * (1.0 + (glitter_spread - 1.0) * v);
		float k = 1.0 - smoothstep(w * 0.4, w, dx);
		if (k > 0.0 && sparkle > 0.0) {
			float g = streaks(r * 1.6, local.x * scale, near, 0.25 + 0.6 * k, streak_length * 0.35, streak_thick * 1.4, 5.0);
			float glow = k * k * 0.25;
			float lv = clamp(glint_strength * glitter, 0.0, 1.0);
			c = mix(c, glint_color.rgb, clamp((g * k + glow) * lv * sparkle, 0.0, 1.0));
		}
		// The mirror image: one column as wide as the disc, its edges pushed about by slow waves (each
		// side on its own, so the shape warps rather than slides), with soft ripple lines across it
		// that drift toward the viewer and break it a little near the horizon.
		if (column_width > 0.0) {
			float lv2 = clamp(glint_strength * glitter * 2.5, 0.0, 1.0);
			// As wide as the mirrored part × column_width while high, exactly that as it reaches the horizon.
			float reach = smoothstep(0.6, 1.0, glint_t);
			float cw = glint_radius * glint_span.y * mix(column_width, 1.0, reach) * (1.0 + 0.3 * v);
			float rb = ripple_rows * sqrt(v); // perspective: waves crowd toward the horizon
			float t = TIME * ripple_speed;
			float amp = ripple * cw;
			float sway = sin(rb * 0.45 - t * 0.7) * 0.6;
			float dl = sin(rb * 1.1 - t) * 0.5 + (vnoise(vec2(rb * 0.8, t * 0.5)) - 0.5) * 1.6;
			float dr = sin(rb * 1.3 - t * 1.2 + 2.0) * 0.5 + (vnoise(vec2(rb * 0.8 + 17.0, t * 0.5)) - 0.5) * 1.6;
			float x = (SCREEN_UV.x - glint_uv.x) * aspect - glint_span.x * glint_radius + sway * amp;
			float aa = SCREEN_PIXEL_SIZE.y * 1.5;
			float left = -cw - dl * amp;
			float right = cw + dr * amp;
			float across = smoothstep(left - aa, left + aa, x) * (1.0 - smoothstep(right - aa, right + aa, x));
			// Soft ripple lines across it (darker, not gaps), cutting through only near the horizon.
			float wave = sin(rb * 6.2831853 - t * 2.0 + vnoise(vec2(x * 30.0, rb)) * 2.5);
			// Fade the lines where they get thinner than a few px (they'd flicker).
			float lines = ripple_lines * (1.0 - smoothstep(0.15, 0.4, fwidth(rb)));
			float shade = 1.0 - 0.18 * lines * (1.0 - wave);
			float cut = smoothstep(0.7, 0.95, -wave) * (1.0 - smoothstep(0.0, 0.5, v)) * 0.9 * lines;
			float down = 1.0 - smoothstep(column_length * 0.4, column_length, v);
			float a = across * (1.0 - cut) * down * lv2;
			vec3 hot = mix(glint_color.rgb, vec3(1.0), 0.2) * shade; // the disc's colour, a touch brighter
			// A soft glow around it, then the column.
			float halo = exp(-pow(x / (cw * 2.5), 2.0)) * 0.45 * down * lv2;
			c = mix(c, glint_color.rgb, clamp(halo, 0.0, 1.0));
			c = mix(c, hot, clamp(a, 0.0, 1.0));
		}
	}
	COLOR = vec4(c, 1.0);
}
