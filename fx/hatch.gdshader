// Lamp shadows (plans/light.md L3): halftone dots (or diagonal lines) on a world grid, so they stay
// put as the camera moves. Opaque ink (so overlapping shadow shapes don't darken twice). Solid
// right behind the terrain, falling off fast to nothing at the shadow's far end. On a lamp's
// CanvasGroup (areas/lamps.gd), whose shadow shapes draw fx/hatch_mask.gdshader into it: red =
// where the shadow starts (1 at the terrain's edge, 0 at the far end), green = closeness to the
// lamp (1 − distance / radius), blue = the terrain itself (full shadow, so the dots meet it without
// gaps, but they don't reach out past it).
// Each dot takes its size from the shadow at its own centre and is drawn whole, so the shadow's
// edges are made of dots reaching over them (as in print), not dots sliced flat by the shape.
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform int pattern = 0; // 0 halftone dots, 1 lines
uniform float spacing = 12.0; // dot grid or line spacing, world px (screen px at zoom 1)
uniform float width = 1.5; // dot diameter (or line width) as a share of `spacing` at full shadow; over 1 the dots merge
uniform float contrast = 2.5; // how fast it falls off from the start (1: evenly)
uniform float near_boost = 0.45; // how much more shadow nearer the lamp
uniform vec4 ink : source_color = vec4(0.04, 0.03, 0.08, 1.0);
uniform float strength = 1.0; // the lamp's brightness now (0: no shadow)
uniform float soft = 28.0; // how far the edges fade, world px (dots shrink toward the edge and a bit past it)
// Where the world is on screen (Fx.feed_group, each frame), so the grid sticks to the world.
uniform vec2 shift = vec2(0.0);
uniform float zoom = 1.0;
uniform vec2 view_size = vec2(1280.0, 720.0);

const int SOFT_TAPS = 16;

vec2 uv_of(vec2 w) {
	return (w * zoom + shift) / view_size;
}

float shade_of(vec4 m) {
	return pow(m.r, contrast) * mix(1.0 - near_boost, 1.0, m.g) * strength;
}

// How much shadow for a dot centred at world point `w` (-1: none). With `soft`, it's the shadow
// around the centre (a disc `soft` wide) times how much of that disc is in shadow, so dots shrink
// across the edge: half size-ish on it, nothing `soft` px outside. A dot centred in the terrain
// only counts where this pixel is in the shadow or the terrain (`here`), and the terrain only
// counts toward a dot centred in the shadow, so no dots poke out on the lit side.
float shade_at(vec2 w, bool here) {
	vec4 m = textureLod(screen_texture, uv_of(w), 0.0);
	bool inside = m.a > 0.5;
	if (inside && m.b > 0.5 && !here) {
		return -1.0;
	}
	if (soft <= 0.0) {
		return inside ? shade_of(m) : -1.0;
	}
	float cover = 0.0;
	float sum = 0.0;
	for (int i = 0; i < SOFT_TAPS; i++) {
		float f = (float(i) + 0.5) / float(SOFT_TAPS);
		float ang = float(i) * 2.39996;
		vec4 s = textureLod(screen_texture, uv_of(w + vec2(cos(ang), sin(ang)) * soft * sqrt(f)), 0.0);
		if (s.a > 0.5 && (inside || s.b < 0.5)) {
			cover += 1.0;
			sum += shade_of(s);
		}
	}
	if (cover < 0.5) {
		return -1.0;
	}
	float k = cover / float(SOFT_TAPS);
	return sum / cover * smoothstep(0.0, 1.0, k);
}

void fragment() {
	vec2 p = (SCREEN_UV * view_size - shift) / zoom;  // this pixel in the world
	bool here = textureLod(screen_texture, SCREEN_UV, 0.0).a > 0.5;
	bool on = false;
	if (pattern == 0) {
		// Rows offset by half a dot, as print halftone. A dot reaches at most 0.5 × width (0.75 at
		// the default) spacings from its centre, so the two nearest centres in this row and the
		// rows above and below are all that can cover this pixel (for width up to 2).
		vec2 g = p / spacing;
		float row = floor(g.y);
		float reach = 0.5 * width;
		for (int j = -1; j <= 1; j++) {
			float ry = row + float(j);
			float sx = 0.5 * mod(ry, 2.0);
			float gx = g.x + sx;
			float c0 = floor(gx - 0.5) + 0.5;
			for (int i = 0; i <= 1; i++) {
				vec2 cg = vec2(c0 + float(i), ry + 0.5);
				float d = length(vec2(gx, g.y) - cg);
				if (on || d >= reach) {
					continue;
				}
				float c = shade_at(vec2(cg.x - sx, cg.y) * spacing, here);
				on = c > 0.0 && d < reach * sqrt(c);
			}
		}
	} else {
		// Each line's width comes from the shadow where the line starts (back along it).
		float f = fract((p.x + p.y) / spacing);
		float c = shade_at(p - vec2(f * spacing * 0.5), here);
		on = c > 0.0 && f < min(width * c, 1.0);
	}
	float k = on ? ink.a : 0.0;
	COLOR = vec4(ink.rgb * k, k);
}
