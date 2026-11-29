// The planet core's ink tendrils (plans/planet-core.md PC7–PC9, areas/pieces/core_field.gd; also
// InkTendril on its own, at rest): each tendril's mesh (InkTendril.mesh_of) is built once; this
// moves it and draws its tear. CUSTOM0 per vertex: its shape's middle (x, y), u along the tendril,
// tear (0–1, fill only). UV.y: 0 at the shape's middle, 1 at its edge.
// Motion: a point at u moves parallax(u) of `delta` (the camera's offset from the tendril's
// reference view): 0 at the origin (on the globe), 1 at the plane (pinned to its anchor),
// front_parallax at the end. The start fades in from behind the globe.
// The tear (PC8): a window onto elsewhere (fog and stars, fixed to the screen so it reads as a hole)
// ringed by a black rim, then halftone dots (more holes, on the world grid) fading out toward the
// shape's edge; the edges crawl. Weaker tears: a smaller window, fewer dots.
shader_type canvas_item;
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"

uniform vec2 delta = vec2(0.0);
uniform float plane = 0.5;
uniform float front_parallax = 1.15;
uniform float root_fade = 0.06;
uniform float tear_window = 0.62;
uniform float tear_band = 0.3;
uniform float tear_dot = 6.0;
uniform float tear_crawl = 0.1;
uniform vec4 fog_a : source_color = vec4(0.07, 0.04, 0.16, 1.0);
uniform vec4 fog_b : source_color = vec4(0.36, 0.17, 0.46, 1.0);

varying float u_v;
varying float tear_v;
varying vec2 world;

// CoreInk.parallax.
float parallax(float u) {
	if (u <= plane) {
		return u / max(plane, 1e-4);
	}
	return 1.0 + (front_parallax - 1.0) * (u - plane) / max(1.0 - plane, 1e-4);
}

// The other side (as fx/tear.gdshaderinc's, fewer knobs) at screen point sp (screen heights).
vec3 other_side(vec2 sp) {
	vec2 fp = sp * 2.5;
	float ft = TIME * 0.03;
	vec2 q = vec2(fbm(fp + vec2(ft, 0.0)), fbm(fp + vec2(4.7, 2.1) - vec2(0.0, ft)));
	float fog = clamp((fbm(fp + 1.8 * q + vec2(ft * 0.6)) - 0.25) / 0.5, 0.0, 1.0);
	fog = min(floor(fog * 3.0), 2.0) / 2.0;
	vec3 c = mix(fog_a.rgb, fog_b.rgb, fog);
	return star_field(c, sp, 3, 9.0, vec3(0.85, 0.92, 1.0), vec3(1.0, 0.6, 0.85), vec2(0.0));
}

void vertex() {
	float u = CUSTOM0.z;
	u_v = u;
	tear_v = CUSTOM0.w;
	VERTEX += delta * parallax(u);
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR;
	if (tear_v > 0.001) {
		float px = 1.0 / max(length(vec2(dFdx(world.x), dFdy(world.x))), 1e-4);  // screen px per world px
		float r = UV.y + (vnoise(world / 45.0 + vec2(TIME * 0.35, -TIME * 0.27)) - 0.5) * tear_crawl * 2.0;
		float win_r = tear_window * tear_v;
		float lvl = clamp(1.0 - (r - win_r) / max(tear_band, 1e-3), 0.0, 1.0) * tear_v;
		float an = radians(45.0);
		vec2 g = mat2(vec2(cos(an), -sin(an)), vec2(sin(an), cos(an))) * world * px / tear_dot;
		float dd = length(fract(g) - 0.5);
		float rr = lvl * 0.62;
		float aa = 1.2 / tear_dot;
		float dots = (1.0 - smoothstep(rr - aa, rr + aa, dd)) * step(0.02, rr);
		float aw = fwidth(r);
		float rim = 1.0 - smoothstep(win_r - aw, win_r + aw, r);
		float win = 1.0 - smoothstep(win_r - 0.05 - aw, win_r - 0.05 + aw, r);
		vec2 sp = vec2(SCREEN_UV.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, SCREEN_UV.y);
		vec3 other = other_side(sp);
		c.rgb = mix(c.rgb, other, dots * (1.0 - rim));
		c.rgb = mix(c.rgb, vec3(0.0), rim);
		c.rgb = mix(c.rgb, other, win);
		c.a = 1.0;
	}
	c.a *= smoothstep(0.0, max(root_fade, 1e-4), u_v);
	COLOR = c;
}
