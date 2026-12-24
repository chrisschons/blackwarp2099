// A live tentacle (areas/pieces/tentacle_arm.gd, defs/tentacle_def.gd): one instance per bead, drawn
// root to tip, each over the last, so it lies over itself properly where it loops.
// INSTANCE_CUSTOM: the way to the next bead (x, y), this bead's radius, the next one's.
// COLOR: px along the arm here and at the next bead (the halftone's dots ride on it).
// RINGS draws a lined disc per bead. FLESH and PRINTED draw the tapered piece between two beads: its
// outline goes on its sides and front only, so the next piece covers the front and no seam shows. BLACK is
// those pieces with no outline.
shader_type canvas_item;

uniform int look = 0;
uniform float beads = 64.0;
uniform float turn = 0.0; // the arm's rotation, so the light stays put in the world
uniform vec2 light = vec2(-0.45, -0.89);
uniform vec4 fill : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec4 shade : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec4 line : source_color = vec4(0.95, 0.93, 0.89, 1.0);
uniform float line_width = 1.6;
uniform float shade_share = 0.36;
uniform float dot_px = 7.0;
uniform vec4 hot : source_color = vec4(1.0, 0.25, 0.5, 1.0);
uniform float pulse = -1.0; // where the pulse is, 0 root to 1 tip; under 0: none
uniform float flash = 0.0;
// The shadow pass: the same beads, flat halftone, shifted more toward the tip.
uniform bool is_shadow = false;
uniform vec4 shadow : source_color = vec4(0.0);
uniform vec2 shadow_root = vec2(0.0);
uniform vec2 shadow_tip = vec2(0.0);

varying vec2 p;
varying vec2 to_next;
varying vec2 radii;
varying vec2 along;
varying float u;
varying vec2 world;

vec2 rot(vec2 v, float a) {
	return vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y);
}

void vertex() {
	to_next = INSTANCE_CUSTOM.xy;
	radii = INSTANCE_CUSTOM.zw;
	along = COLOR.xy;
	u = float(INSTANCE_ID) / max(beads - 1.0, 1.0);
	// (the quad's corners are ±1: room for the piece, its outline and the edge's smoothing)
	float reach = max(radii.x, radii.y) + length(to_next) + line_width + 2.0;
	p = VERTEX * reach;
	VERTEX = p;
	if (is_shadow) {
		VERTEX += rot(mix(shadow_root, shadow_tip, u), -turn);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float dots(vec2 at, float share) {
	vec2 g = rot(at, 0.785398) / dot_px;
	float d = length(fract(g) - 0.5);
	float r = 0.72 * sqrt(clamp(share, 0.0, 1.0));
	float aa = fwidth(g.x) + 0.02;
	return (1.0 - smoothstep(r - aa, r + aa, d)) * step(0.01, share);
}

void fragment() {
	float aa = max(fwidth(p.x), 0.0001) * 0.75;
	vec4 c = vec4(0.0);
	float len2 = max(dot(to_next, to_next), 0.0001);
	float t = dot(p, to_next) / len2;
	float h = clamp(t, 0.0, 1.0);
	float r = mix(radii.x, radii.y, h);
	float sd = length(p - to_next * h) - r;
	if (is_shadow) {
		// The dots sit on one world grid, so overlapping beads land on the same dots.
		float m = 1.0 - smoothstep(-aa, aa, sd);
		c = vec4(shadow.rgb, step(0.5, m) * dots(world, 0.42) * shadow.a);
	} else if (look == 3) {
		vec3 body = mix(fill.rgb, hot.rgb, pulse < 0.0 ? 0.0 : exp(-pow((u - pulse) / 0.07, 2.0)));
		c = vec4(mix(body, vec3(1.0), flash), 1.0 - smoothstep(-aa, aa, sd));
	} else if (look == 0) {
		float d = length(p) - radii.x;
		// A brushed line: heavier on the side away from the light.
		vec2 n = rot(p / max(length(p), 0.001), turn);
		float w = line_width * (1.0 - 0.45 * dot(n, light));
		float ink = 1.0 - smoothstep(-w - aa, -w + aa, d);
		vec3 body = mix(fill.rgb, hot.rgb, pulse < 0.0 ? 0.0 : exp(-pow((u - pulse) / 0.07, 2.0)));
		body = mix(body, vec3(1.0), flash);
		c = vec4(mix(line.rgb, body, ink), 1.0 - smoothstep(-aa, aa, d));
	} else {
		vec2 dir = to_next / sqrt(len2);
		float v = (dir.x * p.y - dir.y * p.x) / max(r, 0.001); // −1 to 1 across it
		float lam = dot(rot(vec2(-dir.y, dir.x) * v, turn), light);
		float edge = 1.0 - 2.0 * shade_share; // the shade starts where lam < −edge
		float s = mix(along.x, along.y, t);
		vec3 body = fill.rgb;
		if (shade_share <= 0.0) {
			body = fill.rgb;
		} else if (look == 1) {
			float la = fwidth(lam) + 0.001;
			body = mix(shade.rgb, fill.rgb, smoothstep(-edge - la, -edge + la, lam));
		} else {
			float dark = smoothstep(-edge + 0.55, -edge - 0.45, lam);
			body = mix(fill.rgb, shade.rgb, dots(vec2(s, v * r), dark));
		}
		body = mix(body, hot.rgb, pulse < 0.0 ? 0.0 : 0.85 * exp(-pow((u - pulse) / 0.07, 2.0)));
		body = mix(body, vec3(1.0), flash);
		float inner = 1.0 - smoothstep(-line_width - aa, -line_width + aa, sd);
		if (t < 0.0) { // behind its start: body only, to fill the joint
			c = vec4(body, inner);
		} else {
			c = vec4(mix(line.rgb, body, inner), 1.0 - smoothstep(-aa, aa, sd));
		}
	}
	COLOR = c;
}
