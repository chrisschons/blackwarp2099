// The planet core's ink tendrils (plans/planet-core.md PC7–PC9, areas/pieces/core_field.gd): each
// tendril's mesh (InkTendril.mesh_of) is built once; this moves it. CUSTOM0 per vertex: its shape's
// middle (x, y), u along the tendril, tear (0–1). A point at u moves parallax(u) of `delta` (the
// camera's offset from the tendril's reference view): 0 at the origin (on the globe), 1 at the plane
// (pinned to its anchor), front_parallax at the end. The start fades in from behind the globe.
shader_type canvas_item;

uniform vec2 delta = vec2(0.0);
uniform float plane = 0.5;
uniform float front_parallax = 1.15;
uniform float root_fade = 0.06;

varying float u_v;
varying float tear_v;

// CoreInk.parallax.
float parallax(float u) {
	if (u <= plane) {
		return u / max(plane, 1e-4);
	}
	return 1.0 + (front_parallax - 1.0) * (u - plane) / max(1.0 - plane, 1e-4);
}

void vertex() {
	float u = CUSTOM0.z;
	u_v = u;
	tear_v = CUSTOM0.w;
	VERTEX += delta * parallax(u);
}

void fragment() {
	COLOR.a *= smoothstep(0.0, max(root_fade, 1e-4), u_v);
}
