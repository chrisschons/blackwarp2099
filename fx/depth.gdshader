// Depth tint (AtmosphereDef.look): the light step (the time of day, weighted by 1 − line key so
// lines stay as drawn), then the haze: a layer off the play layer mixes toward its atmosphere
// colour by `amount`. `lit` off (neutral light): no light step at all. Alpha stays. Children draw
// with their parent's material.
// As a glow mask (`masked` on, on one object's own material): the mask's white parts skip the light
// and brighten by glow × glow_boost (`glow` follows the time of day).
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec2 line_lum = vec2(0.05, 0.25);
uniform vec2 line_sat = vec2(0.10, 0.30);
uniform float glow = 0.0;
uniform bool masked = false;
uniform sampler2D glow_mask : hint_default_black, filter_linear;
uniform float glow_boost = 1.0;
void fragment() {
	float m = masked ? texture(glow_mask, UV).r : 0.0;
	if (lit) {
		float key = max(line_key(COLOR.rgb, line_lum, line_sat), m);
		COLOR.rgb = mix(light_step(COLOR.rgb, tint.rgb, brightness, saturation, shadow), COLOR.rgb, key);
	}
	COLOR.rgb += COLOR.rgb * m * glow * glow_boost;
	COLOR.rgb = mix(COLOR.rgb, color.rgb, amount);
}
