// Surge: an ink wash over the screen and a palette flip. The picture goes two-tone (ink and paper,
// lights and darks swapped) with a hot accent kept for what's brightest, and ink creeping in from
// the edges. `amount` fades it in and out.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.043, 0.039, 0.071, 1.0);
uniform vec4 paper : source_color = vec4(0.925, 0.894, 0.816, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.247, 0.498, 1.0);

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 flipped = mix(paper.rgb, ink.rgb, smoothstep(0.08, 0.6, l));  // darks to paper, lights to ink
	float hot = smoothstep(0.55, 0.9, max(c.r, max(c.g, c.b)) - l * 0.4);
	flipped = mix(flipped, accent.rgb, hot * 0.8);
	vec2 d = SCREEN_UV - 0.5;  // ink creeping in from the edges, wobbling
	float edge = length(d * vec2(1.3, 1.0)) + sin(atan(d.y, d.x) * 9.0 + TIME * 3.0) * 0.02;
	float wash = smoothstep(0.55, 0.75, edge);
	vec3 col = mix(flipped, ink.rgb, wash * 0.6);
	COLOR = vec4(mix(c.rgb, col, amount), 1.0);
}
