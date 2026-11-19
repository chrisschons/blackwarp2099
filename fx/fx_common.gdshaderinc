// Shared by the effect shaders (port of engine/gfx/shaderlib.js HEAD): where a pixel is in the
// world (so noise sticks to the world, not the screen), and hash / value noise / fbm.
uniform vec2 shift = vec2(0.0);  // where the world's (0, 0) is on screen
uniform float zoom = 1.0;        // screen units per world unit
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float time = 0.0;        // seconds since the effect began
uniform float progress = 0.0;    // 0..1 across the shader layer's run

vec2 world_at(vec2 screen_uv) { return (screen_uv * view_size - shift) / zoom; }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p = p * 2.03 + 17.1; a *= 0.5; }
	return v;
}
