shader_type canvas_item;
render_mode unshaded;
// The planet core's globe (areas/pieces/core_globe.gd): a flat glowing disc with a soft halo, over
// the whole screen. No lighting: a hot centre fading to the rim colour, then the halo outside.

uniform vec2 center = vec2(0.5, 0.5);   // on screen (0-1)
uniform float radius = 0.2;             // share of the screen's height
uniform float aspect = 1.7778;          // screen width / height
uniform vec4 core_color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.36, 0.16, 1.0);
uniform vec4 halo_color : source_color = vec4(0.95, 0.25, 0.18, 1.0);
uniform float halo = 1.8;               // how far the halo reaches, in radii past the rim
uniform float halo_strength = 0.55;
uniform float brightness = 1.6;         // the face × this (over 1 blows out toward white)
uniform float flare = 0.0;              // the big pulse (0 resting, ~1 at its height)
uniform float time = 0.0;
// Reserved for the globe's changing effect (plans/planet-core.md: still open). Unused for now.
uniform float look = 0.0;

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float d = length(p) / max(radius, 0.0001);
	float edge = fwidth(d) * 1.5;
	float disc = 1.0 - smoothstep(1.0 - edge, 1.0, d);
	// A slow shimmer in the heat of the face (flat: no shading).
	float shimmer = 0.04 * sin(time * 0.7 + d * 9.0);
	vec3 face = mix(core_color.rgb, rim_color.rgb, smoothstep(0.0, 1.0, d * d) + shimmer);
	face = face * brightness + core_color.rgb * flare * 0.5;
	float out_d = max(d - 1.0, 0.0) / max(halo, 0.001);
	float h = halo_strength * (1.0 + flare * 1.2) * pow(max(0.0, 1.0 - out_d), 2.2);
	vec3 col = mix(halo_color.rgb, face, disc);
	COLOR = vec4(col, max(disc, h * (1.0 - disc)));
}
