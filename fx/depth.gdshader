// Depth tint (port of engine/atmosphere.js): a layer off the play layer fades toward the air's
// colour by how deep it is, a little greyer and darker behind. Optionally a dotted pattern fill in
// world space whose dots grow with nearness (the "dot size by depth" fill). On a Parallax2D whose
// children use their parent's material.
// Inked lines (milestone A): `line_amount` swaps dark, colourless pixels (black line art) for
// `line_color`; `lift` lifts the darks toward `shadow` (black → shadow, white stays). Both 0 by
// default, so nothing changes. Order: grey/darken → line recolour → lift → dots → fog. The line
// key reads the drawing's own colour (before grey), so greying doesn't turn fills into lines.
shader_type canvas_item;
#include "res://fx/depth.gdshaderinc"
uniform vec4 fog : source_color = vec4(0.1, 0.09, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float darken : hint_range(0.0, 1.0) = 0.0;
uniform float lift : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shadow : source_color = vec4(0.1, 0.09, 0.15, 1.0);
uniform float line_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 line_lum = vec2(0.05, 0.25);  // luminance: fully line below x, not line above y
uniform vec2 line_sat = vec2(0.10, 0.30);  // saturation (max - min channel), the same way
// Pattern fill: 0 off. Dots `dot_size` apart, radius `dot_radius` (share of the spacing), in `dot_color`.
uniform float dot_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dot_size = 10.0;
uniform float dot_radius : hint_range(0.0, 0.75) = 0.3;
uniform vec4 dot_color : source_color = vec4(0.043, 0.039, 0.071, 1.0);
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec4 c = COLOR;
	float key = line_amount > 0.0 ? line_key(c.rgb, line_lum, line_sat) : 0.0;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l), grey) * (1.0 - darken);
	c.rgb = mix(c.rgb, line_color.rgb, key * line_amount);
	c.rgb = lift_color(c.rgb, shadow.rgb, lift);
	if (dot_amount > 0.0) {
		vec2 g = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * world / dot_size;
		float d = length(fract(g) - 0.5);
		float aa = fwidth(d);
		float dot_ = 1.0 - smoothstep(dot_radius - aa, dot_radius + aa, d);
		c.rgb = mix(c.rgb, dot_color.rgb, dot_ * dot_amount);
	}
	c.rgb = mix(c.rgb, fog.rgb, amount);
	COLOR = c;
}
