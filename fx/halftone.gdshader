// Newspaper dots over the whole picture: darker areas get bigger dots (port of theblackwarp
// engine/gfx/shaders.js `halftone`). Goes on a full-screen ColorRect in a CanvasLayer above the
// world and below the HUD.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// Dot grid spacing, in pixels of a 720-high view, so it looks the same at any window size or
// display scale. (The JS measured it in the canvas's own pixels.)
uniform float size : hint_range(2.0, 40.0, 0.5) = 7.0;
uniform float strength : hint_range(0.0, 1.0, 0.01) = 0.55;
// The grid's turn, in degrees.
uniform float angle : hint_range(0.0, 90.0, 1.0) = 45.0;

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 px = SCREEN_UV * vec2(720.0 * aspect, 720.0);
	float a = radians(angle);
	vec2 turned = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * px / size;
	float d = length(fract(turned) - 0.5);
	float dark = 1.0 - dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float dot_ = 1.0 - smoothstep(dark * 0.6 - 0.06, dark * 0.6 + 0.06, d);
	COLOR = vec4(c.rgb * (1.0 - strength * dot_), 1.0);
}
