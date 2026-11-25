// Hatched shadows (plans/light.md L3): diagonal lines in world space that thin out away from the
// lamp, drawn opaque (or not at all) so overlapping shadow shapes don't darken twice.
shader_type canvas_item;
uniform vec2 light_pos; // world
uniform float radius = 320.0;
uniform float spacing = 7.0;
uniform float width = 0.45; // share of `spacing` a line covers next to the lamp
uniform vec4 ink : source_color = vec4(0.04, 0.03, 0.08, 1.0);
uniform float strength = 1.0; // the lamp's brightness now (0: no shadow)
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float f = clamp(1.0 - length(world - light_pos) / radius, 0.0, 1.0) * strength;
	float u = fract((world.x + world.y) / spacing);
	if (u > width * f) {
		discard;
	}
	COLOR = ink;
}
