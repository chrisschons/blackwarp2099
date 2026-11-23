// Shared by depth.gdshader and the Workshop's line mask (line_mask.gdshader). The GDScript twins
// are AtmosphereDef.line_key and AtmosphereDef.lift_color (tested in tests/test_air.gd).

// How much a colour reads as an inked line: dark and colourless. 1 below the low ends of both
// ranges, 0 above the high ends, soft between so anti-aliased edges blend.
float line_key(vec3 c, vec2 lum_k, vec2 sat_k) {
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	return (1.0 - smoothstep(lum_k.x, lum_k.y, lum)) * (1.0 - smoothstep(sat_k.x, sat_k.y, sat));
}

// Fog on the darks: black becomes `shadow`, white stays white, everything between moves in
// proportion; `lift` says how far.
vec3 lift_color(vec3 c, vec3 shadow, float lift) {
	return mix(c, mix(shadow, vec3(1.0), c), lift);
}
