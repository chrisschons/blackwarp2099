// Rain streaks (plans/rain.md RN1): drops in a sheared hash grid in world space. The grid's
// columns lean with `slant`; each cell holds at most one drop (random offset, length, brightness)
// and the drops move down their column as `fall` grows. Drawn on a quad covering the view
// (areas/pieces/rain.gd); nothing is simulated per drop.
//
// The maths matches Rain.band_point and Rain.shear_u (tests/test_rain.gd):
//   band point L = center + (world - center) / parallax   (a band at a depth parallaxes like a layer)
//   u = L.x - slant * (L.y - center.y) - shear             (the node moves `shear` with the camera so a
//                                                           drop stays put in the world)
shader_type canvas_item;

uniform float density = 0.3;           // share of cells with a drop
uniform float fall = 0.0;              // how far the rain has fallen (px; the node wraps it)
uniform float fall_speed = 900.0;      // px/s, for the streak length
uniform float shutter = 0.025;         // streak length = speed × shutter
uniform float thickness = 1.5;         // px
uniform float slant = 0.0;             // x per y (tan of the lean)
uniform float shear = 0.0;
uniform vec2 center = vec2(0.0);       // the view's centre, world
uniform float parallax = 1.0;          // the band's depth scale (1: the play layer)
uniform vec4 ink : source_color = vec4(0.09, 0.1, 0.15, 0.9);
uniform vec4 edge : source_color = vec4(0.9, 0.92, 0.97, 0.45);
uniform float edge_width = 0.7;        // px
uniform float opacity = 0.6;
uniform float pattern_seed = 0.0;      // so bands don't match
uniform vec2 cell = vec2(9.0, 90.0); // px; a drop's streak stays inside its cell

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// Hash without sine (Dave Hoskins).
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

void fragment() {
	if (density <= 0.0) {
		discard;
	}
	vec2 L = center + (world - center) / parallax;
	float u = L.x - slant * (L.y - center.y) - shear;
	float ci = floor(u / cell.x);
	float r = hash12(vec2(ci, pattern_seed * 7.31 + 1.7));
	// Speed per column: twentieths from 0.85 to 1.15, so `fall` can wrap (see Rain.ROW_PERIOD).
	float k = (17.0 + floor(r * 7.0)) / 20.0;
	float yy = L.y - fall * k + fract(r * 97.3) * cell.y * 64.0;
	float ri = floor(yy / cell.y);
	vec4 h = hash42(vec2(ci + 0.5, mod(ri, 64.0) + pattern_seed * 131.0));
	if (h.x >= density) {
		discard;
	}
	float len = min(fall_speed * k * shutter * (0.7 + 0.6 * h.z), cell.y * 0.9);
	float top = h.w * (cell.y - len);
	float a = (yy - ri * cell.y - top) / max(len, 0.001);  // 0 at the tail (top), 1 at the head
	if (a < 0.0 || a > 1.0) {
		discard;
	}
	float cx = (0.2 + 0.6 * h.y) * cell.x;
	float d = abs(u - ci * cell.x - cx) / sqrt(1.0 + slant * slant);  // across the streak
	float aa = max(length(fwidth(L)) * 0.7, 0.0001);                    // one screen pixel
	// A brushed dash: thin at both ends, fullest toward the head.
	float profile = sqrt(max(sin(3.14159265 * pow(a, 1.6)), 0.0));
	float w = thickness * profile;
	float cover = clamp(w / aa, 0.0, 1.0);  // thinner than a pixel: fainter, not thinner
	float hw = max(w, aa) * 0.5;
	float core = 1.0 - smoothstep(hw - aa * 0.5, hw + aa * 0.5, d);
	float ew = edge_width * profile;
	float rim = 1.0 - smoothstep(hw + ew - aa * 0.5, hw + ew + aa * 0.5, d);
	float a_core = core * ink.a;
	float a_rim = max(rim - core, 0.0) * edge.a;
	float sum = a_core + a_rim;
	if (sum <= 0.001) {
		discard;
	}
	float bright = 0.55 + 0.45 * fract(h.x * 13.7 + h.y * 7.1);
	float tail = mix(0.5, 1.0, a);
	vec3 col = (ink.rgb * a_core + edge.rgb * a_rim) / sum;
	COLOR = vec4(col, clamp(sum, 0.0, 1.0) * cover * opacity * bright * tail);
}
