// The Workshop Air bench's line mask: what depth.gdshader keys as line, white on black.
shader_type canvas_item;
#include "res://fx/depth.gdshaderinc"
uniform vec2 line_lum = vec2(0.05, 0.25);
uniform vec2 line_sat = vec2(0.10, 0.30);
void fragment() {
	vec4 c = COLOR;
	COLOR = vec4(vec3(line_key(c.rgb, line_lum, line_sat) * c.a), 1.0);
}
