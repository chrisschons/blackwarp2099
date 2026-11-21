// A wobbling metablob printed as pink halftone dots: a few drifting balls melt into one shape,
// dots are big in its middle and shrink to nothing at its edge. Dots sit in world space, so the
// blob moves through a fixed print grid. For a ColorRect centred on what it sits behind.
shader_type canvas_item;

uniform vec4 color : source_color = vec4(1.0, 0.42, 0.72, 1.0);
// Dot grid spacing in world units.
uniform float size : hint_range(2.0, 40.0, 0.5) = 5.0;
uniform float angle : hint_range(0.0, 90.0, 1.0) = 45.0;
// Each ball's radius and how far the balls drift from the centre, as shares of the rect's half-size.
uniform float radius : hint_range(0.05, 1.0, 0.01) = 0.32;
uniform float drift : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float speed : hint_range(0.0, 5.0, 0.05) = 0.8;
// Field level of the blob's edge; higher is a tighter blob.
uniform float threshold : hint_range(0.1, 4.0, 0.05) = 1.0;
// Dot radius at the blob's core, as a share of the spacing (0.5 = dots touch).
uniform float dot_max : hint_range(0.0, 0.75, 0.01) = 0.55;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME * speed;
	float field = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i);
		vec2 c = drift * vec2(sin(t * (0.7 + 0.13 * k) + k * 1.9), cos(t * (0.9 + 0.11 * k) + k * 2.7));
		vec2 d = p - c;
		field += radius * radius / max(dot(d, d), 1e-4);
	}
	// 0 at the edge, 1 well inside.
	float inside = smoothstep(threshold, threshold * 2.5, field);
	float a = radians(angle);
	vec2 g = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * world / size;
	float d = length(fract(g) - 0.5);
	float r = dot_max * inside;
	float aa = fwidth(d);
	float dot_ = (1.0 - smoothstep(r - aa, r + aa, d)) * step(0.001, r);
	COLOR = vec4(color.rgb, color.a * dot_);
}
