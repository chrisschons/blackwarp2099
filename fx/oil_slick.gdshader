// An oil slick on a floor, a ledge or a puddle (plans/oil-and-tears.md OS1, areas/pieces/oil_slick.gd):
// the oil film (fx/oil.gdshaderinc) at world positions and TIME, so it lines up with oily water,
// clipped to the piece's outline with a soft edge that wobbles inward (noise on the distance to the
// outline). Lit and hazed by its layer's look (Area.track_look; same uniform names as fx/depth.gdshader),
// so it darkens at night. Not glowing.
shader_type canvas_item;
render_mode unshaded;
#include "res://fx/light.gdshaderinc"
#include "res://fx/oil.gdshaderinc"

const int MAX_POINTS = 48;  // OilSlick.MAX_POINTS
uniform vec2 edge_pts[48];
uniform int edge_count = 0;
uniform float edge_soft = 6.0;     // px
uniform float edge_wobble = 8.0;   // px the edge eats in, at most
uniform float opacity = 0.92;

// The layer's look (as in fx/depth.gdshader).
uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_light_tex = false;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool use_haze_tex = false;
uniform sampler2D haze_tex : filter_linear, repeat_disable;

varying vec2 world;
varying vec2 local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	local = VERTEX;
}

// Distance from p to the outline (px).
float edge_distance(vec2 p) {
	float d = 1e6;
	for (int i = 0; i < MAX_POINTS; i++) {
		if (i >= edge_count) {
			break;
		}
		vec2 a = edge_pts[i];
		vec2 b = edge_pts[(i + 1) % edge_count];
		vec2 ab = b - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		d = min(d, length(p - a - ab * t));
	}
	return d;
}

void fragment() {
	float e = edge_distance(local);
	float cut = edge_wobble * vnoise(world / 22.0 + vec2(TIME * 0.12, TIME * 0.05));
	float a = opacity * smoothstep(cut, cut + max(edge_soft, 0.001), e);
	if (a <= 0.0) {
		discard;
	}
	vec3 c = film_color(film_thickness(world, TIME));
	float y = clamp(SCREEN_UV.y, 0.0, 1.0);
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;
	COLOR = vec4(mix(c, hz, amount), a);
}
