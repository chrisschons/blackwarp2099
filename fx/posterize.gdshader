// A few flat levels per channel, with dark areas pushed toward ink (print-hit's look).
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float levels : hint_range(2.0, 16.0, 1.0) = 4.0;
uniform float ink : hint_range(0.0, 1.0) = 0.35;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	vec3 p = floor(c.rgb * levels + 0.5) / levels;
	float l = dot(p, vec3(0.299, 0.587, 0.114));
	p = mix(p, vec3(0.043, 0.039, 0.071), ink * step(l, 0.35));
	COLOR = vec4(mix(c.rgb, p, amount), 1.0);
}
