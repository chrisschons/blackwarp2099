// The tendril's pink metablob at the player layer (plans/planet-core.md PC6b), animated: a ball on
// the plane shape and five round it (InkTendril.blob_spec: angle, distance, radius, phase each),
// merged as metaballs (Σ rᵢ² / dᵢ², edge at 1). The five drift round (blob_motion of their angle
// and distance, a little of their size) at blob_speed, each on its own phase, so the blob slowly
// changes shape. Drawn on a quad centred on the plane shape (local px).
shader_type canvas_item;
render_mode unshaded;

uniform vec4 balls[6];          // angle (rad), distance (px), radius (px), phase (rad)
uniform float speed = 1.2;      // rad/s
uniform float motion = 0.25;    // share of angle / distance swung
uniform vec4 fill : source_color = vec4(1.0, 0.36, 0.72, 1.0);
uniform vec4 line : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float line_width = 4.0; // px
uniform float hit_flash = 0.0;  // 0..1: a hit on the tendril (CoreField) turns it hit_color
uniform vec4 hit_color : source_color = vec4(1.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

// Where ball k is at time t: (x, y, radius).
vec3 ball(int k, float t) {
	vec4 b = balls[k];
	float ph = b.w;
	float a = b.x + motion * 1.2 * sin(t * speed * (0.7 + 0.1 * float(k)) + ph);
	float d = b.y * (1.0 + motion * sin(t * speed * 1.3 + ph * 2.0));
	float r = b.z * (1.0 + 0.5 * motion * sin(t * speed * 0.9 + ph * 3.0));
	return vec3(cos(a) * d, sin(a) * d, r);
}

void fragment() {
	float f = 0.0;
	for (int k = 0; k < 6; k++) {
		vec3 b = ball(k, TIME);
		vec2 q = local - b.xy;
		f += b.z * b.z / max(dot(q, q), 1e-4);
	}
	f = min(f, 3.0);  // (flat inside: no stray edge marks round the balls' middles)
	// (about the distance to the edge in px, from the field's slope on screen)
	float w = max(fwidth(f), 1e-5);
	float s = (f - 1.0) / w;
	float inside = clamp(s + 0.5, 0.0, 1.0);
	float edge = line_width > 0.0 ? clamp(line_width * 0.5 + 0.5 - abs(s), 0.0, 1.0) : 0.0;
	vec4 c = mix(fill, line, edge);
	c.rgb = mix(c.rgb, hit_color.rgb, clamp(hit_flash, 0.0, 1.0));
	c.a *= max(inside, edge) * COLOR.a;  // (COLOR: the node's modulate, for fading it)
	COLOR = c;
}
