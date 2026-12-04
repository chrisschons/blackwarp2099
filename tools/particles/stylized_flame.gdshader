shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;
uniform float wind : hint_range(-1.0, 1.0) = 0.0;

const vec3 EDGE = vec3(0.63, 0.10, 0.09);
const vec3 BODY = vec3(1.0, 0.33, 0.07);
const vec3 CORE = vec3(1.0, 0.83, 0.35);

float flame_shape(vec2 point, float width, float height) {
	float rise = clamp(point.y / height, 0.0, 1.0);
	float taper = pow(1.0 - rise, 0.85);
	float foot = smoothstep(-0.055, 0.10, point.y);
	float sides = abs(point.x) - width * taper * mix(0.56, 1.0, foot);
	return max(sides, max(-point.y - 0.045, point.y - height));
}

void fragment() {
	vec2 point = vec2(UV.x - 0.5, 1.0 - UV.y - 0.06);
	float rise = max(point.y, 0.0);
	float sway = sin(elapsed * 5.2 - rise * 9.0) * rise * 0.11;
	point.x -= wind * rise * rise * 0.42 + sway;

	// Rising elliptical cutouts pinch the sides into tapered tongues.
	float cutout = 1.0;
	for (int i = 0; i < 6; i++) {
		float lane = float(i);
		float phase = fract(elapsed * (0.61 + lane * 0.037) + lane * 0.618);
		float side = mod(lane, 2.0) * 2.0 - 1.0;
		float x = side * mix(0.31, 0.035, phase)
			+ sin(elapsed * 4.0 + lane * 3.0) * 0.034;
		vec2 offset = point - vec2(x, mix(0.07, 0.99, phase));
		vec2 ellipse = vec2(offset.x, offset.y * 0.54);
		float radius = (0.054 + mod(lane, 3.0) * 0.016) * sin(phase * PI);
		cutout = min(cutout, length(ellipse) - radius);
	}

	float tip = 0.86 + 0.055 * sin(elapsed * 7.1) + 0.035 * sin(elapsed * 11.7);
	float silhouette = max(flame_shape(point, 0.29, tip), -cutout);
	float middle = max(flame_shape(point, 0.239, tip * 0.86), 0.020 - cutout);
	vec2 core_point = point - vec2(0.035 * sin(elapsed * 6.3 + rise * 8.0), 0.0);
	float core = max(flame_shape(core_point, 0.166, tip * 0.62), 0.039 - cutout);

	float edge = 0.004;
	vec3 color = mix(EDGE, BODY, 1.0 - smoothstep(-edge, edge, middle));
	color = mix(color, CORE, 1.0 - smoothstep(-edge, edge, core));
	COLOR = vec4(color, 1.0 - smoothstep(-edge, edge, silhouette));
}
