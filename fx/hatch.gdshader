// Lamp shadows (plans/light.md L3): halftone dots (or diagonal lines) on a screen grid, shrinking
// away from the lamp, drawn opaque (or not at all) so overlapping shadow shapes don't darken twice.
// How close to the lamp a pixel is comes in the vertex colour's alpha (Lamps sets 1 − distance /
// radius at each corner; it's linear along the light's rays, so blending it across the shape is
// exact enough).
shader_type canvas_item;
uniform int pattern = 0; // 0 halftone dots, 1 lines
uniform float spacing = 8.0; // dot grid or line spacing, screen px
uniform float width = 0.9; // dot diameter (or line width) as a share of `spacing`, next to the lamp
uniform vec4 ink : source_color = vec4(0.04, 0.03, 0.08, 1.0);
uniform float strength = 1.0; // the lamp's brightness now (0: no shadow)

void fragment() {
	float f = clamp(COLOR.a, 0.0, 1.0) * strength;
	vec2 p = FRAGCOORD.xy;
	bool on;
	if (pattern == 0) {
		vec2 g = p / spacing;
		g.x += 0.5 * mod(floor(g.y), 2.0); // offset rows, as print halftone
		on = length(fract(g) - 0.5) < 0.5 * width * sqrt(f);
	} else {
		on = fract((p.x + p.y) / spacing) < width * f;
	}
	if (!on) {
		discard;
	}
	COLOR = ink;
}
