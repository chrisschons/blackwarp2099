// The Workshop Light bench (plans/light.md L0): a picture through the light step (the time of
// day) and one point light, in fragment() with the maths from light.gdshaderinc.
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"

uniform int view = 0; // 0 lit, 1 as drawn, 2 line mask, 3 light only
uniform vec2 line_lum = vec2(0.05, 0.25);
uniform vec2 line_sat = vec2(0.10, 0.30);

group_uniforms step;
uniform vec4 tint : source_color = vec4(1.0);
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;

group_uniforms point;
uniform bool light_on = true;
uniform vec2 light_uv = vec2(0.5);
uniform vec4 light_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float strength = 0.8;
uniform float radius = 400.0; // picture pixels
uniform float rim_width = 6.0;
uniform float line_dist = 6.0;
uniform float bands = 3.0;
uniform float edge = 0.25;
uniform float dot_size = 6.0; // screen pixels
uniform int line_mode = 0; // 0 black, 1 colour-hold, 2 bleed
uniform float hold = 0.4;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float key = line_key(c.rgb, line_lum, line_sat);
	float L = 0.0;
	if (light_on) {
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		vec2 to = light_uv / TEXTURE_PIXEL_SIZE - px;
		float d = length(to);
		float f = 1.0 - d / max(radius, 1.0);
		float r = dot_r(FRAGCOORD.xy, dot_size);
		L = banded(f, bands, edge, r);
		if (f > 0.0 && d > 0.5) {
			vec2 dir = to / d * TEXTURE_PIXEL_SIZE;
			float clear = 0.0;
			float behind = 0.0;
			for (int i = 1; i <= 4; i++) {
				clear = max(clear, 1.0 - texture(TEXTURE, UV + dir * rim_width * float(i) * 0.25).a);
				vec4 s = texture(TEXTURE, UV + dir * line_dist * float(i) * 0.25);
				behind = max(behind, line_key(s.rgb, line_lum, line_sat) * s.a);
			}
			float rim = max(c.a * clear, behind);
			float up = min(1.0, ceil(min(f, 1.0) * bands) / bands + 1.0 / bands);
			L = max(L, up * smoothstep(0.35, 0.65, rim));
		}
	}
	vec3 stepped = light_step(c.rgb, tint.rgb, brightness, saturation, shadow, vec3(0.0));
	vec3 fill = stepped + c.rgb * light_color.rgb * strength * L;
	vec3 line = c.rgb;
	if (line_mode == 1) {
		line = mix(c.rgb, light_color.rgb * hold, min(L, 1.0));
	} else if (line_mode == 2) {
		line = c.rgb + light_color.rgb * strength * L * 0.6;
	}
	if (view == 1) {
		COLOR = c;
	} else if (view == 2) {
		COLOR = vec4(vec3(key * c.a), 1.0);
	} else if (view == 3) {
		COLOR = vec4(light_color.rgb * L * (1.0 - key) * c.a, 1.0);
	} else {
		COLOR = vec4(mix(fill, line, key), c.a);
	}
}
