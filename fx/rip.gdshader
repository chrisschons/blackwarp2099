// A tear the Ripper leaves (game/rip_tear.gd): a long, pointed slit with ragged edges. From outside
// in: halftone dots on the world grid, a black ink edge, a thin bright rim, then the other side (dark
// fog and stars, fixed to the screen like the areas' tears, fx/tear.gdshaderinc).
shader_type canvas_item;
render_mode unshaded;
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"

uniform vec2 rect_size = vec2(152.0, 56.0);
uniform vec2 slit = vec2(120.0, 24.0);  // length and width, px
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;  // how much of the length is ripped, from the left
uniform float flash : hint_range(0.0, 1.0) = 0.0;  // the cut: all white
uniform float seed = 0.0;
uniform vec4 rim_color : source_color = vec4(0.85, 0.72, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 fog_a : source_color = vec4(0.07, 0.04, 0.16, 1.0);
uniform vec4 fog_b : source_color = vec4(0.36, 0.17, 0.46, 1.0);
uniform float ink = 4.0;     // px
uniform float rim = 2.0;     // px
uniform float fringe = 9.0;  // px of dots outside the ink
uniform float dot_size = 4.5;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = (UV - 0.5) * rect_size;
	float s = (p.x + slit.x * 0.5) / max(slit.x * grow, 1.0);  // 0 to 1 along what is ripped
	float taper = pow(max(sin(clamp(s, 0.0, 1.0) * PI), 0.0), 0.7);
	// It writhes a little: the middle line wanders, the edges are ragged.
	float mid = (vnoise(vec2(p.x / 26.0 + seed, TIME * 0.7)) - 0.5) * 9.0 * taper;
	float y = p.y - mid;
	float rag = vnoise(vec2(p.x / 6.0 + seed * 3.0, TIME * 1.6 + (y > 0.0 ? 9.0 : 0.0)));
	float half_w = slit.y * 0.5 * taper * open * (0.65 + 0.6 * rag);
	float d = half_w - abs(y);  // px inside the edge
	float edge = taper * open;  // the ink and dots thin out toward the points too
	float body = smoothstep(-0.7, 0.7, d + ink * edge) * step(0.02, edge);
	float bright = smoothstep(-0.7, 0.7, d);
	float window = smoothstep(-0.7, 0.7, d - rim);

	// The dots, shrinking away from the ink.
	vec2 g = mat2(vec2(0.7071, -0.7071), vec2(0.7071, 0.7071)) * world / dot_size;
	float out_px = -(d + ink * edge);
	float r = 0.6 * (1.0 - clamp(out_px / max(fringe * edge, 0.01), 0.0, 1.0));
	float gd = length(fract(g) - 0.5);
	float aa = max(fwidth(gd), 0.001);
	float dots = (1.0 - smoothstep(r - aa, r + aa, gd)) * step(0.02, r) * step(0.02, edge);

	vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y);
	float fog = floor(clamp(fbm(sp * 7.0 + vec2(TIME * 0.12, -TIME * 0.08)) * 1.6 - 0.3, 0.0, 0.99) * 3.0) / 2.0;
	vec3 other = star_field(mix(fog_a.rgb, fog_b.rgb, fog), sp, 2, 26.0, vec3(0.85, 0.92, 1.0), vec3(1.0, 0.6, 0.85), vec2(0.0));

	vec3 c = mix(ink_color.rgb, rim_color.rgb, bright);
	c = mix(c, other, window);
	c = mix(c, vec3(1.0), flash * body);
	COLOR = vec4(c, max(body, dots) * COLOR.a);
}
