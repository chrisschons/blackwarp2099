// The eye's shared bits (plans/eyeballs.md EY1; fx/eye_white.gdshader, fx/eye_iris.gdshader):
// the look's light step and haze (same uniform names as the depth shader, set by
// AtmosphereDef.set_look via Area.track_look), so eyes darken at night and fade into far layers.
#include "res://fx/light.gdshaderinc"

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

// The white's space: `p` in shares of the white's radius (1: its edge) from the quad's UV, which
// spans ±`ext` of it (room for the outline's anti-aliasing).
vec2 eye_space(vec2 uv, float ext) {
	return (uv * 2.0 - 1.0) * ext;
}

vec3 eye_look(vec3 c, float sy) {
	sy = clamp(sy, 0.0, 1.0);
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(sy, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(sy, 0.5)).rgb : color.rgb;
	return mix(c, hz, amount);
}
