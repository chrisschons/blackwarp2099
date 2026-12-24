// 2D adaptation of the supplied Saturn’s Mind fire demo.
shader_type canvas_item;
render_mode unshaded;

// Left side is the edge, right side is the core
uniform sampler2D ramp : source_color, filter_nearest, repeat_disable;
uniform float speed : hint_range(0.0, 3.0) = 1.0;
uniform float elapsed = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 player_gust = vec2(0.0);
uniform vec2 gust_padding = vec2(0.0);
uniform float wind : hint_range(-1.0, 1.0) = 0.0;

// Pushes the flame sideways with round bumps that flip left and right,
// and its stronger the higher you go
float sway(float y, float t) {
	float x = y * 3.0 - t * 6.0;
	float a = fract(x) * 2.0 - 1.0;
	return (1.0 - a * a) * sign(mod(floor(x), 2.0) - 0.5) * 0.12 * y;
}

// How far we are from the flame edge, negative means inside
float flame(vec2 uv, float height, float t) {
	float h = uv.y / height;
	return abs(uv.x - 0.5 - sway(uv.y, t)) - 0.6 * sqrt(h) * (1.0 - h);
}

// Smooth min, melts the two shapes together with a soft neck
float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y); // flip it so y = 0 is at the bottom
	uv = uv * (vec2(1.0) + gust_padding * vec2(2.0, 1.0)) - vec2(gust_padding.x, 0.0);
	uv.y /= 1.0 + player_gust.y * 0.16;
	if (uv.y < 0.0 || uv.y > 1.0) discard;
	uv.x -= wind * uv.y * uv.y * 0.20;
	// Keep the base fixed and send the upper flame with the passing player.
	uv.x -= player_gust.x * pow(uv.y, 2.35) * 0.46;
	float t = elapsed * speed;

	// Tall flame plus a smaller one that pulses and sways out of sync
	float tall = flame(uv, 1.0, t);
	float small = flame(uv, 0.55 + 0.1 * sin(t * 7.0), t + 1.7);
	float d = smin(tall, small, 0.05);

	// Holes going up in rows, one side then the other
	// check the rows next to it too, or the holes get cut in half
	float row = floor(uv.y * 4.0 - t * 10.0);
	for (int i = -1; i <= 1; i++) {
		float r = row + float(i);
		float y = (r + 0.5 + t * 10.0) / 4.0;
		float side = sign(mod(r, 2.0) - 0.5) * 0.2 * (1.0 - y * 0.5);
		vec2 p = uv - vec2(0.5 + sway(y, t) + side, y);
		float size = 0.07 * smoothstep(0.2, 0.45, y);
		float hole = length(p * vec2(1.0, 0.55)) - size;
		d = -smin(-d, hole, 0.05); // cut it smooth
	}

	if (d > 0.0) discard;
	// The deeper inside, the more to the right of the ramp we read
	vec4 ramp_color = texture(ramp, vec2(-d / 0.18, 0.5));
	COLOR = vec4(ramp_color.rgb * 1.8 * tint.rgb, ramp_color.a * tint.a);
}
