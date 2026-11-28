// WaterBackdrop's fill (areas/pieces/water_backdrop.gd): its gradient (vertex colours) through the
// look's light step, so it darkens with the time of day, but no haze (it stands in for deep water
// seen from below, not for a far layer). Same uniform names as the depth shader (set_look).
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"

uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_light_tex = false;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec3 c = COLOR.rgb;
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(SCREEN_UV.y, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	COLOR = vec4(c, COLOR.a);
}
