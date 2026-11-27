// Depth tint (AtmosphereDef.look), in order:
// 1. the light step (the time of day: tint × the light gradient at this height on screen, then
//    brightness, saturation and shadow toward shadow_color), weighted by 1 − line key so lines
//    stay as drawn. `lit` off (neutral light): skipped.
// 2. the sun: a rim on edges facing the sun (the picture's outline and the fill just past a line),
//    in sun_color. sun_strength 0: skipped.
// 3. glow (a glow mask's white parts brighten by glow × glow_boost).
// 4. the haze: a layer off the play layer mixes toward its atmosphere colour (or the background
//    gradient at its height) by `amount`.
// Alpha stays. Children draw with their parent's material. As a glow mask (`masked` on, on one
// object's own material), the mask's white parts skip the light and the sun.
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"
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
uniform float sun_strength = 0.0;
uniform vec2 sun_dir = vec2(-1.0, 0.0); // toward the sun (unit)
uniform vec4 sun_color : source_color = vec4(1.0, 0.69, 0.44, 1.0);
uniform float sun_rim = 4.0; // picture pixels
uniform float glow = 0.0;
uniform bool masked = false;
uniform sampler2D glow_mask : hint_default_black, filter_linear;
uniform float glow_boost = 1.0;
// Which part of the screen counts as top (x) to bottom (x + y) for the gradients (the Workshop
// bench maps its picture box here).
uniform vec2 screen_band = vec2(0.0, 1.0);

// Lamps (LampLight, plans/light.md L3): PointLight2Ds whose energy (1–8) picks a row of these, set
// each frame by the area's Lamps. The light's texture alpha is its falloff (1 at the lamp, 0 at its
// radius). Banded with halftone fringes, rims facing the lamp, line treatment per lamp.
uniform float lamp_strength[8];
uniform float lamp_bands[8];
uniform float lamp_edge[8];
uniform float lamp_dot[8];
uniform float lamp_rim[8];
uniform float lamp_line_dist[8];
uniform int lamp_line_mode[8]; // 0 black, 1 colour-hold, 2 bleed
uniform float lamp_hold[8];
// The lamp fringes' dot grid sits in the layer's own space (layer = (canvas − grid_origin) /
// grid_scale, fed each frame by the area's Lamps), so it stays put as the camera moves.
uniform vec2 grid_origin = vec2(0.0);
uniform float grid_scale = 1.0;

// Occlusion's halftone cut (plans/occlusion.md OC3), off unless an Occluder turns it on: up to two
// holes (x, y, radius in framebuffer pixels, amount) where the fill breaks into dots shrinking
// toward the centre. The dot grid is printed on the art (its own space, at its world scale), `occ_dot`
// world px apart at `occ_angle`, so the dots don't crawl over it as the camera and parallax move.
uniform bool occ_on = false;
uniform vec4 occ_holes[2];
uniform float occ_dot = 10.0;
uniform float occ_angle = 0.7854;

varying vec3 drawn; // the colour as drawn (before the time of day): a lamp brings it back
varying float drawn_key; // its line key (glow-mask parts count as line: lamps skip them too)
varying vec2 texel; // TEXTURE_PIXEL_SIZE (the Compatibility renderer has none in light())
varying vec2 grid; // where this is in its layer (for the lamp fringes' dots)
varying vec2 occ_at; // where this is on the art, in world px (the occlusion cut's dots)

void vertex() {
	grid = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - grid_origin) / grid_scale;
	occ_at = VERTEX * length(MODEL_MATRIX[0].xy);
}

void fragment() {
	float y = clamp((SCREEN_UV.y - screen_band.x) / screen_band.y, 0.0, 1.0);
	float m = masked ? texture(glow_mask, UV).r : 0.0;
	vec3 c0 = COLOR.rgb;
	float key = max(line_key(c0, line_lum, line_sat), m);
	drawn = c0;
	drawn_key = key;
	texel = TEXTURE_PIXEL_SIZE;
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		COLOR.rgb = mix(light_step(c0, t, brightness, saturation, shadow, shadow_color.rgb), c0, key);
	}
	if (sun_strength > 0.0) {
		vec2 dir = normalize(sun_dir) * TEXTURE_PIXEL_SIZE * sun_rim * 0.25;
		float clear = 0.0;
		float behind = 0.0;
		for (int i = 1; i <= 4; i++) {
			vec4 s = texture(TEXTURE, UV + dir * float(i));
			clear = max(clear, 1.0 - s.a);
			behind = max(behind, line_key(s.rgb, line_lum, line_sat) * s.a);
		}
		float rim = max(texture(TEXTURE, UV).a * clear, behind);
		COLOR.rgb += c0 * sun_color.rgb * sun_strength * smoothstep(0.35, 0.65, rim) * (1.0 - key);
	}
	COLOR.rgb += COLOR.rgb * m * glow * glow_boost;
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;
	COLOR.rgb = mix(COLOR.rgb, hz, amount);
	if (occ_on) {
		vec2 p = SCREEN_UV / SCREEN_PIXEL_SIZE;
		float ca = cos(occ_angle);
		float sa = sin(occ_angle);
		vec2 g = mat2(vec2(ca, -sa), vec2(sa, ca)) * occ_at / occ_dot;
		float d = length(fract(g) - 0.5);
		float aa = max(fwidth(d), 0.001);
		float keep = 1.0;
		for (int i = 0; i < 2; i++) {
			vec4 h = occ_holes[i];
			if (h.w <= 0.0 || h.z <= 0.0) {
				continue;
			}
			float t = distance(p, h.xy) / h.z;
			if (t >= 1.0) {
				continue;
			}
			float r = 0.72 * smoothstep(0.0, 1.0, t);  // 0.72: a dot that fills its cell
			float k = 1.0 - smoothstep(r - aa, r + aa, d);
			keep = min(keep, mix(1.0, k, h.w));
		}
		COLOR.a *= keep;
	}
}

void light() {
	int s = clamp(int(LIGHT_ENERGY + 0.5) - 1, 0, 7);
	float f = LIGHT_COLOR.a;
	float n = max(lamp_bands[s], 1.0);
	float L = banded(f, n, lamp_edge[s], dot_r(grid, max(lamp_dot[s], 1.0)));
	vec2 to = LIGHT_POSITION.xy - LIGHT_VERTEX.xy;
	float d = length(to);
	if (f > 0.0 && d > 0.5) {
		vec2 dir = to / d * texel;
		float clear = 0.0;
		float behind = 0.0;
		for (int i = 1; i <= 4; i++) {
			clear = max(clear, 1.0 - texture(TEXTURE, UV + dir * lamp_rim[s] * float(i) * 0.25).a);
			vec4 t = texture(TEXTURE, UV + dir * lamp_line_dist[s] * float(i) * 0.25);
			behind = max(behind, line_key(t.rgb, line_lum, line_sat) * t.a);
		}
		float rim = max(texture(TEXTURE, UV).a * clear, behind);
		float up = min(1.0, ceil(min(f, 1.0) * n) / n + 1.0 / n);
		L = max(L, up * smoothstep(0.35, 0.65, rim));
	}
	float k = lamp_strength[s] * L;
	vec3 lc = LIGHT_COLOR.rgb;
	vec3 add = drawn * lc * k * (1.0 - drawn_key);
	if (lamp_line_mode[s] == 1) {
		add += (lc * lamp_hold[s] - COLOR.rgb) * drawn_key * min(L, 1.0);
	} else if (lamp_line_mode[s] == 2) {
		add += lc * k * 0.6 * drawn_key;
	}
	LIGHT = vec4(add, 1.0);
}
