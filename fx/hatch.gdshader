// Lamp shadows (plans/light.md L3): halftone dots (or diagonal lines) on a screen grid, drawn opaque
// (or not at all) so overlapping shadow shapes don't darken twice. Solid right behind the terrain,
// falling off fast to nothing at the shadow's far end. Lamps sets the vertex colours: red = where
// the shadow starts (1 at the terrain's edge, 0 at the far end), alpha = closeness to the lamp
// (1 − distance / radius); both are linear along the light's rays, so blending them across each
// shape is exact enough.
shader_type canvas_item;
uniform int pattern = 0; // 0 halftone dots, 1 lines
uniform float spacing = 12.0; // dot grid or line spacing, screen px
uniform float width = 1.5; // dot diameter (or line width) as a share of `spacing` at full shadow; over 1 the dots merge
uniform float contrast = 2.5; // how fast it falls off from the start (1: evenly)
uniform float near_boost = 0.45; // how much more shadow nearer the lamp
uniform vec4 ink : source_color = vec4(0.04, 0.03, 0.08, 1.0);
uniform float strength = 1.0; // the lamp's brightness now (0: no shadow)

void fragment() {
	float start = clamp(COLOR.r, 0.0, 1.0);
	float near = clamp(COLOR.a, 0.0, 1.0);
	float c = pow(start, contrast) * mix(1.0 - near_boost, 1.0, near) * strength;
	vec2 p = FRAGCOORD.xy;
	bool on;
	if (pattern == 0) {
		vec2 g = p / spacing;
		g.x += 0.5 * mod(floor(g.y), 2.0); // offset rows, as print halftone
		on = length(fract(g) - 0.5) < 0.5 * width * sqrt(c);
	} else {
		on = fract((p.x + p.y) / spacing) < min(width * c, 1.0);
	}
	if (!on) {
		discard;
	}
	COLOR = ink;
}
