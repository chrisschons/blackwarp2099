// "Space" looks shared by the fall's base and the water (FallDef stars / dots; Water.space_from):
// a twinkling starfield fixed to the screen, and a halftone of dots whose size follows slowly
// drifting smooth noise. GDScript twin: FallDef.dot_radius.
#include "res://fx/noise.gdshaderinc"
#include "res://fx/stars.gdshaderinc"

// Stars: fixed to the screen (so what shows them reads as a window), under the dots.
uniform bool stars = false;
uniform int star_layers = 3;
uniform float star_density = 12.0;   // stars per screen height (first layer)
uniform vec4 star_cool : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform vec4 star_pink : source_color = vec4(1.0, 0.6, 0.85, 1.0);
uniform float star_drift = 2.0;      // the stars move with the halftone's dot_drift × this (0: still)
// Halftone: a dot grid in the piece's own space; each dot's size follows two octaves of drifting
// noise. dots 0: off.
uniform float dots = 0.0;            // the biggest dot, as a share of a full cell
uniform vec4 dot_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float dot_size = 7.0;        // grid spacing, px
uniform float dot_angle = 45.0;
uniform float dot_scale = 90.0;      // noise patch size, px (smaller: finer, busier noise)
uniform float dot_density = 0.5;     // how much the dots cover (0 sparse, 1 nearly all)
uniform vec2 dot_drift = vec2(0.0, -12.0);  // how the noise moves, px/s (y up is negative)
uniform float dot_flow = 0.0;        // (falls) 0: the noise stays put; 1: it rides the flow

// The stars over `c` at screen point sp (screen heights, aspect-correct); `sh_per_px`: screen heights
// per world px here (SCREEN_PIXEL_SIZE.y / world px per screen px), so the drift (world px/s) moves them.
vec3 space_stars(vec3 c, vec2 sp, float sh_per_px) {
	if (!stars) {
		return c;
	}
	vec2 move = dot_drift * star_drift * TIME * sh_per_px;
	return star_field(c, sp - move, star_layers, star_density, star_cool.rgb, star_pink.rgb, vec2(0.0));
}

// The halftone over `c`: the grid at `grid` px, the noise read at `at` px (both the piece's space).
vec3 space_dots(vec3 c, vec2 grid, vec2 at) {
	if (dots <= 0.0) {
		return c;
	}
	// FallDef.dot_radius. (The finer octave moves a little slower, so patches change as they travel.)
	vec2 np = (at - dot_drift * TIME) / max(dot_scale, 1.0);
	float n = vnoise(np) * 0.7 + vnoise(np * 2.1 + vec2(5.3, 1.7) + dot_drift * TIME * 0.4 / max(dot_scale, 1.0)) * 0.3;
	float lo = 0.55 - 0.5 * dot_density;
	float rr = dots * 0.75 * smoothstep(lo, lo + 0.5, n);
	float da = radians(dot_angle);
	vec2 g = mat2(vec2(cos(da), -sin(da)), vec2(sin(da), cos(da))) * grid / max(dot_size, 1.0);
	float dd = length(fract(g) - 0.5);
	float aa = max(fwidth(dd), 0.001);
	return mix(c, dot_color.rgb, (1.0 - smoothstep(rr - aa, rr + aa, dd)) * step(0.001, rr));
}
