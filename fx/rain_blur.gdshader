shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The rain's blur on the layers behind the play layer (plans/rain.md, areas/pieces/rain.gd): drawn
// over the view right after the last layer with depth < 0, it puts a soft copy of what's on screen
// so far back in place. A golden-angle disc of taps, weighted to the middle.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
// The blur's radius in px at 720 high (scaled to the window).
uniform float radius = 2.0;

const int TAPS = 24;
const float GOLDEN = 2.39996323;

void fragment() {
	float px = radius * (1.0 / SCREEN_PIXEL_SIZE.y) / 720.0;
	vec2 step = SCREEN_PIXEL_SIZE * px;
	vec4 sum = textureLod(screen_texture, SCREEN_UV, 0.0);
	float total = 1.0;
	for (int i = 1; i <= TAPS; i++) {
		float r = sqrt(float(i) / float(TAPS));
		float a = float(i) * GOLDEN;
		float w = exp(-2.0 * r * r);
		sum += textureLod(screen_texture, SCREEN_UV + vec2(cos(a), sin(a)) * r * step, 0.0) * w;
		total += w;
	}
	COLOR = vec4((sum / total).rgb, 1.0);
}
