// Depth tint (port of engine/atmosphere.js): a layer off the play layer fades toward the air's
// colour by how deep it is, a little greyer and darker behind. Optionally a dotted pattern fill in
// world space whose dots grow with nearness (the "dot size by depth" fill). On a Parallax2D whose
// children use their parent's material.
shader_type canvas_item;
uniform vec4 fog : source_color = vec4(0.1, 0.09, 0.15, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float darken : hint_range(0.0, 1.0) = 0.0;
// Pattern fill: 0 off. Dots `dot_size` apart, radius `dot_radius` (share of the spacing), in `dot_color`.
uniform float dot_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dot_size = 10.0;
uniform float dot_radius : hint_range(0.0, 0.75) = 0.3;
uniform vec4 dot_color : source_color = vec4(0.043, 0.039, 0.071, 1.0);
varying vec2 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l), grey) * (1.0 - darken);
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
