// A bank of fog (areas/pieces/fog_bank.gd): slow noise in flat steps, with halftone dots between them, fading
// out at its edges. One small seamless noise picture, read three times.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 color : source_color = vec4(0.75, 0.82, 0.74, 1.0);
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 box = vec2(1280.0, 400.0);  // its size (px)
uniform float amount : hint_range(0.0, 1.0) = 0.8;
uniform float blob = 700.0;  // size of the wisps (px)
uniform vec2 drift = vec2(14.0, 0.0);  // px per second
uniform vec4 fade = vec4(160.0, 160.0, 160.0, 60.0);  // left, right, top, bottom (px)
uniform float steps = 4.0;
uniform float dots = 7.0;  // halftone cell (px); 0: smooth
uniform float seed = 0.0;

varying vec2 at;

void vertex() {
	at = UV * box;
}

void fragment() {
	vec2 p = at + seed * vec2(371.0, 113.0);
	vec2 q = vec2(p.x, p.y * 2.2) / blob;  // (flat, wide wisps)
	vec2 go = drift * TIME / blob;
	float bend = texture(noise, q * 0.5 - go * 0.35).r;
	float n = texture(noise, q - go + bend * 0.22).r * 0.62 + texture(noise, q * 2.1 - go * 1.7 + 0.37).r * 0.38;
	n = smoothstep(0.22, 0.78, n);
	vec4 edge = smoothstep(vec4(0.0), max(fade, vec4(1.0)), vec4(at.x, box.x - at.x, at.y, box.y - at.y));
	float a = edge.x * edge.y * edge.z * edge.w;
	float f = a * (0.35 + 0.65 * n) * steps;
	if (dots > 0.0) {
		vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * at / dots;
		float d = length(fract(g) - 0.5) * 1.42;
		float r = sqrt(fract(f));
		f = floor(f) + smoothstep(d - 0.12, d + 0.12, r);
	}
	COLOR = vec4(color.rgb, clamp(f / steps, 0.0, 1.0) * amount * color.a);
}
