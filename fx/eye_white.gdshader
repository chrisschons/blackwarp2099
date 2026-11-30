// An eye's white and its highlight (plans/eyeballs.md EY1; game/eye.gd). Two passes of one
// shader: part 0 the white (rim shading, ink outline), drawn under the irises; part 1 the
// highlight dots, drawn over them (fixed in the white's space, so the iris slides under them).
// EY2 adds patterns to part 0.
shader_type canvas_item;
#include "res://fx/eye.gdshaderinc"

uniform int part = 0;
uniform float ext = 1.1;
uniform vec4 white_color : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform float rim = 0.45;
uniform vec4 rim_color : source_color = vec4(0.49, 0.46, 0.56, 1.0);
uniform float outline = 0.06; // in shares of the radius
uniform vec4 outline_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec2 highlight_at = vec2(-0.34, -0.38);
uniform float highlight_size = 0.13;
uniform vec4 highlight_color : source_color = vec4(1.0);
uniform vec2 highlight2_at = vec2(-0.14, -0.2);
uniform float highlight2_size = 0.05;

void fragment() {
	vec2 p = eye_space(UV, ext);
	float r = length(p);
	float aa = max(fwidth(r), 0.0005);
	vec4 o;
	if (part == 0) {
		float shade = rim * pow(clamp(r, 0.0, 1.0), 3.0);
		vec3 c = mix(white_color.rgb, rim_color.rgb, shade);
		float inner = 1.0 - smoothstep(1.0 - outline - aa, 1.0 - outline + aa, r);
		c = mix(outline_color.rgb, c, outline > 0.0 ? inner : 1.0);
		float a = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
		o = vec4(c, a);
	} else {
		float d1 = 1.0 - smoothstep(highlight_size - aa, highlight_size + aa, length(p - highlight_at));
		float d2 = highlight2_size > 0.0
			? 1.0 - smoothstep(highlight2_size - aa, highlight2_size + aa, length(p - highlight2_at)) : 0.0;
		o = vec4(highlight_color.rgb, highlight_color.a * max(d1, d2));
	}
	o.rgb = eye_look(o.rgb, SCREEN_UV.y);
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
