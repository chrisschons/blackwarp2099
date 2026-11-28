// A body of water (plans/water.md SW1, areas/pieces/water.gd). The mesh's UV.y is how far below
// the surface a pixel is (world px). The water darkens from the surface colour to the deep colour
// over `bands` tones: a depth gradient plus a slowly drifting noise field (tone_noise), halftoned
// from tone to tone (band_edge 1: no flat bands; less: bands with fringes; 0 with cel), shows what's behind it bent (more clearly
// near the surface), and has a lighter band just under the surface line. Its layer's look (same
// uniform names as fx/depth.gdshader, fed by Area.track_look) lights and hazes the water's own
// colour only: what shows through was already drawn lit.
shader_type canvas_item;
render_mode unshaded;
#include "res://fx/fx_common.gdshaderinc"
#include "res://fx/light.gdshaderinc"
#include "res://fx/oil.gdshaderinc"
#include "res://fx/space.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform vec4 surface_color : source_color = vec4(0.42, 0.66, 0.70, 1.0);
uniform vec4 deep_color : source_color = vec4(0.07, 0.13, 0.22, 1.0);
uniform float deep_at = 240.0;      // px below the surface where it's fully deep
uniform float bands = 3.0;
uniform float band_edge = 1.0;      // share of each band that's a halftone fringe (1: no flat bands; 0 with cel)
uniform float tone_noise = 0.25;    // how far the drifting noise shifts the depth gradient (0: none)
uniform float tone_noise_size = 220.0; // px of the noise's blobs (world space)
uniform float tone_noise_speed = 0.03; // how fast it drifts
uniform bool cel = false;           // flat: no halftone in the bands or the foam line
uniform float tone_center = 0.5;    // share of deep_at where the tone is halfway between surface and deep
uniform float halftone_angle = 0.0; // degrees the dot grid is turned
uniform float halftone_size = 6.0;  // px of the water's own space (stays put as the camera moves)
uniform float clear = 0.55;         // how much of what's behind shows at the surface
uniform float clear_deep = 0.08;    // and in the deep
uniform float refraction = 6.0;     // screen px
uniform float refraction_scale = 60.0;
uniform float refraction_speed = 0.6;
uniform vec4 foam_color : source_color = vec4(0.78, 0.92, 0.90, 1.0);
uniform float foam_width = 5.0;     // px
// An oil film on it (plans/oil-and-tears.md OS1; Water.film): it covers the bands film_amount of
// the way at the surface, fading out film_depth px down. TIME, so it lines up with OilSlicks.
uniform bool film_on = false;
uniform float film_amount = 0.85;
uniform float film_depth = 40.0;
uniform vec3 churn = vec3(0.0);  // where a fall lands: world x, radius, strength (Water.set_churn)
// Stars and halftone (Water.space_from, fx/space.gdshaderinc); the stars are seen through the water,
// bent by its refraction × star_refract.
uniform float star_refract = 2.5;

// The layer's look (as in fx/depth.gdshader).
uniform bool lit = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_light_tex = false;
uniform sampler2D light_tex : filter_linear, repeat_disable;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
uniform float shadow = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 line_lum = vec2(0.05, 0.25);
uniform vec2 line_sat = vec2(0.10, 0.30);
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

// Water.film_share: how much film covers the water d px below the surface.
float water_film_share(float d) {
	return clamp(film_amount, 0.0, 1.0) * (1.0 - smoothstep(0.0, max(film_depth, 1.0), d));
}

// Water.depth_tone: 1 at the surface, 0 at deep_at, 0.5 at tone_center of the way down.
float water_depth_tone(float t, float c) {
	c = clamp(c, 0.01, 0.99);
	t = clamp(t, 0.0, 1.0);
	return 1.0 - (t < c ? 0.5 * t / c : 0.5 + 0.5 * (t - c) / (1.0 - c));
}

// Water.tone: the depth gradient f (1 at the surface) shifted by noise n (0..1, 0.5: none).
float water_tone(float f, float n, float k) {
	return clamp(f + (n - 0.5) * 2.0 * k, 0.0, 1.0);
}

void fragment() {
	float d = max(UV.y, 0.0);
	float ha = radians(halftone_angle);
	vec2 hp = mat2(vec2(cos(ha), sin(ha)), vec2(-sin(ha), cos(ha))) * local;
	float r = cel ? 0.5 : dot_r(hp, halftone_size);
	float f = water_depth_tone(d / deep_at, tone_center);
	if (tone_noise > 0.0) {
		vec2 nq = world / max(tone_noise_size, 1.0);
		float n = fbm(nq + vec2(time * tone_noise_speed, -0.6 * time * tone_noise_speed));
		f = water_tone(f, n, tone_noise);
	}
	float b = banded(f, max(bands, 1.0), band_edge, r);
	vec3 water = mix(deep_color.rgb, surface_color.rgb, b);
	float foam = step(d, foam_width * (0.75 + 0.5 * r));
	water = mix(water, foam_color.rgb, foam);
	float film_k = 0.0;
	if (film_on) {
		film_k = water_film_share(d) * (1.0 - foam);
		water = mix(water, oily_top(water, world, churn), film_k);
	}
	vec2 rq = world / refraction_scale;
	vec2 bend = (vec2(vnoise(rq + time * refraction_speed), vnoise(rq + 31.7 - time * refraction_speed)) - 0.5)
		* 2.0 * refraction * SCREEN_PIXEL_SIZE * smoothstep(0.0, 16.0, d);
	vec2 suv = SCREEN_UV + bend * star_refract;
	vec3 spaced = space_dots(space_stars(water, vec2(suv.x * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, suv.y), SCREEN_PIXEL_SIZE.y / max(fwidth(world.x), 0.0001)), local, local);
	water = mix(spaced, water, foam);
	float y = clamp(SCREEN_UV.y, 0.0, 1.0);
	if (lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		water = light_step(water, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;
	water = mix(water, hz, amount);
	// What's behind, bent: still at the surface line, full strength a little way down.
	vec2 q = world / refraction_scale;
	vec2 off = vec2(vnoise(q + time * refraction_speed), vnoise(q + 31.7 - time * refraction_speed)) - 0.5;
	vec2 uv = SCREEN_UV + off * 2.0 * refraction * SCREEN_PIXEL_SIZE * smoothstep(0.0, 16.0, d);
	vec3 behind = textureLod(screen_texture, uv, 0.0).rgb;
	float see = mix(clear_deep, clear, b) * (1.0 - foam) * (1.0 - 0.8 * film_k);
	COLOR = vec4(mix(water, behind * mix(vec3(1.0), water * 1.4, 0.35), see), 1.0);
}
