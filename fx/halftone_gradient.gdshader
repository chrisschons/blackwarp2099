// A backdrop: a vertical colour gradient with a halftone gradient over it. The dots grow from
// dot_min at `from` to dot_max at `to` (fractions of the rect's height). Dots sit in world space,
// so they move with the room; with screen_space on they sit in the rect's own space instead (still
// on screen, as on the talk screen). For a ColorRect.
shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.11, 0.11, 0.16, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.24, 0.15, 0.22, 1.0);
uniform vec4 dot_color : source_color = vec4(0.05, 0.04, 0.08, 1.0);
// Dot grid spacing in world units.
uniform float size : hint_range(2.0, 80.0, 0.5) = 14.0;
uniform float angle : hint_range(0.0, 90.0, 1.0) = 45.0;
// Dot radius as a share of the spacing (0.5 = dots touch; 0.71 = solid).
uniform float dot_min : hint_range(0.0, 0.75, 0.01) = 0.0;
uniform float dot_max : hint_range(0.0, 0.75, 0.01) = 0.6;
uniform float from : hint_range(0.0, 1.0, 0.01) = 0.1;
uniform float to : hint_range(0.0, 1.0, 0.01) = 1.0;
// On: dots in the rect's local space (they don't move with the camera). Off: world space.
uniform bool screen_space = false;

varying vec2 world;

void vertex() {
	world = screen_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = UV.y;
	vec3 base = mix(top_color.rgb, bottom_color.rgb, t);
	float a = radians(angle);
	vec2 p = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * world / size;
	float d = length(fract(p) - 0.5);
	float r = mix(dot_min, dot_max, smoothstep(from, to, t));
	float aa = fwidth(d);
	float dot_ = 1.0 - smoothstep(r - aa, r + aa, d);
	COLOR = vec4(mix(base, dot_color.rgb, dot_ * dot_color.a), 1.0);
}
