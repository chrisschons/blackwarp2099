// Rain streaks (plans/rain.md RN1, RN2): drops in a sheared hash grid in a depth band. The grid's
// columns lean with the wind; each cell holds at most one drop (random offset, length, brightness)
// and the drops move down their column as `fall` grows. Drawn on a quad covering the view
// (areas/pieces/rain.gd, one per band); nothing is simulated per drop.
//
// The wind comes in as a row across the view (`wind_row`: wind x, wind y, gust factor, sampled
// from Area.wind_at by Rain.wind_row), so the rain's gusts are the smoke's gusts. Its fourth
// channel is the water's surface under each column (world y − center.y; Rain.NO_WATER: none):
// the rain stops there, it doesn't fall on behind the water. Where the gust
// factor is high and `sheet` is on, density and lean grow (a sheet) and a veil of the haze colour
// shows. Last, the band's light and haze (AtmosphereDef.set_look, the depth shader's names).
//
// The maths matches Rain.band_point and Rain.shear_u (tests/test_rain.gd):
//   band point L = center + (world - center) / parallax   (a band at a depth parallaxes like a layer)
//   u = L.x - slant * (L.y - center.y) - shear             (the node moves `shear` with the camera so a
//                                                           drop stays put in the world)
shader_type canvas_item;

#include "res://fx/light.gdshaderinc"

uniform float density = 0.3;           // share of cells with a drop
uniform float fall = 0.0;              // how far the rain has fallen (px; the node wraps it)
uniform float fall_speed = 900.0;      // px/s, for the streak length and the lean
uniform float shutter = 0.025;         // streak length = speed × shutter
uniform float thickness = 1.5;         // px
uniform float drift = 1.0;             // share of the wind across the drops take
uniform float shear = 0.0;
uniform vec2 center = vec2(0.0);       // the view's centre, world
uniform float parallax = 1.0;          // the band's depth scale (1: the play layer)
uniform vec4 ink : source_color = vec4(0.09, 0.1, 0.15, 0.9);
uniform vec4 edge : source_color = vec4(0.9, 0.92, 0.97, 0.45);
uniform float edge_width = 0.7;        // px
uniform float opacity = 0.6;
uniform float soft = 0.0;              // extra blur, screen px
uniform float pattern_seed = 0.0;      // so bands don't match
uniform vec2 cell = vec2(9.0, 90.0);   // px; a drop's streak stays inside its cell
uniform sampler2D wind_row : filter_linear, repeat_disable;
uniform vec2 row_x = vec2(0.0, 1.0);   // the row's first x and width, band space
uniform float sheet = 0.0;             // how much the gusts carry sheets (RainLook.sheet_strength)
uniform float veil = 0.0;
uniform bool veil_halftone = false;
// The look (AtmosphereDef.set_look).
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

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Hash without sine (Dave Hoskins).
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

// The drop at band point L (lean `s`, density `dens`): rgb and alpha (0: none).
vec4 drop(vec2 L, float s, float dens, float aa, vec3 edge_rgb) {
	float u = L.x - s * (L.y - center.y) - shear;
	float ci = floor(u / cell.x);
	float r = hash12(vec2(ci, pattern_seed * 7.31 + 1.7));
	// Speed per column: twentieths from 0.85 to 1.15, so `fall` can wrap (see Rain.ROW_PERIOD).
	float k = (17.0 + floor(r * 7.0)) / 20.0;
	float yy = L.y - fall * k + fract(r * 97.3) * cell.y * 64.0;
	float ri = floor(yy / cell.y);
	vec4 h = hash42(vec2(ci + 0.5, mod(ri, 64.0) + pattern_seed * 131.0));
	float there = clamp((dens - h.x) / 0.06, 0.0, 1.0);  // fades in and out as a sheet passes
	if (there <= 0.0) {
		return vec4(0.0);
	}
	float len = min(fall_speed * k * shutter * (0.7 + 0.6 * h.z), cell.y * 0.9);
	float top = h.w * (cell.y - len);
	float a = (yy - ri * cell.y - top) / max(len, 0.001);  // 0 at the tail (top), 1 at the head
	if (a < 0.0 || a > 1.0) {
		return vec4(0.0);
	}
	float cx = (0.2 + 0.6 * h.y) * cell.x;
	float d = abs(u - ci * cell.x - cx) / sqrt(1.0 + s * s);  // across the streak
	// A brushed dash: thin at both ends, fullest toward the head.
	float profile = sqrt(max(sin(3.14159265 * pow(a, 1.6)), 0.0));
	float w = thickness * profile;
	float cover = clamp(w / aa, 0.0, 1.0);  // thinner than a pixel: fainter, not thinner
	float hw = max(w, aa) * 0.5;
	float core = 1.0 - smoothstep(hw - aa * 0.5, hw + aa * 0.5, d);
	float ew = edge_width * profile;
	float rim = 1.0 - smoothstep(hw + ew - aa * 0.5, hw + ew + aa * 0.5, d);
	float a_core = core * ink.a;
	float a_rim = max(rim - core, 0.0) * edge.a;
	float sum = a_core + a_rim;
	if (sum <= 0.001) {
		return vec4(0.0);
	}
	float bright = 0.55 + 0.45 * fract(h.x * 13.7 + h.y * 7.1);
	float tail = mix(0.5, 1.0, a);
	vec3 col = (ink.rgb * a_core + edge_rgb * a_rim) / sum;
	return vec4(col, clamp(sum, 0.0, 1.0) * cover * opacity * bright * tail * there);
}

void fragment() {
	vec2 L = center + (world - center) / parallax;
	vec4 wr = texture(wind_row, vec2(clamp((L.x - row_x.x) / max(row_x.y, 1.0), 0.0, 1.0), 0.5));
	float g = mix(1.0, wr.z, sheet);                       // the sheet here (1: none)
	float s = wr.x * drift / max(fall_speed, 1.0) * g;     // tan of the lean
	float dens = clamp(density * g, 0.0, 1.0);
	float aa = max(length(fwidth(L)) * (0.7 + soft), 0.0001);  // one screen pixel (and the blur)

	float y = clamp(SCREEN_UV.y, 0.0, 1.0);
	vec3 edge_rgb = edge.rgb;
	if (lit) {  // the paper edge takes the light; the ink is a line and stays
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		edge_rgb = light_step(edge_rgb, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;

	vec4 dr = density > 0.0 ? drop(L, s, dens, aa, edge_rgb) : vec4(0.0);
	dr.rgb = mix(dr.rgb, hz, amount);

	// The veil: a wash (or dots) of the haze colour where a sheet is.
	float va = veil * sheet * clamp(wr.z - 1.0, 0.0, 1.0);
	if (veil_halftone && va > 0.0) {
		float px = 6.0;
		vec2 f = mod(FRAGCOORD.xy, px) - px * 0.5;
		float rad = px * 0.5 * sqrt(min(va * 3.0, 1.0));
		va = (1.0 - smoothstep(rad - 0.7, rad + 0.7, length(f))) * 0.5;
	}
	float above = clamp((center.y + wr.a - world.y) / 2.0, 0.0, 1.0);  // the water's surface cuts it
	dr.a *= above;
	va *= above;
	float a = dr.a + va * (1.0 - dr.a);
	if (a <= 0.002) {
		discard;
	}
	COLOR = vec4((dr.rgb * dr.a + hz * va * (1.0 - dr.a)) / a, a);
}
