// A cloud (plans/sky.md SK1, SK4; areas/pieces/cloud.gd). Its own shader with the depth shader's
// light step and haze (same uniform names, so AtmosphereDef.set_look feeds it like any layer),
// plus the cloud's bands, rim and silver lining. Cloud builds one triangle array whose UVs say
// what each triangle is:
//   body (UV.x >= 0): UV.x the share of the whole cloud's height, UV.y of its own slab's. Bands by
//     UV.y: the underside (× the look's cloud_under), the body, the lit top; halftone dots (in the
//     cloud's own space, so they drift with it) where they meet; all × cloud_tint.
//   rim (UV.x == -2): a strip inside each edge, UV.y the edge's outward normal angle / TAU + 0.5.
//     Lit where the edge faces the light: the brightest sky body when one is up (per pixel, from
//     the sky_light global), else the look's sun; stronger near the body (the silver lining).
//     Skips the light step (it is light).
//   ink (UV.x == -1): the outline, COLOR as drawn.
// Then the haze, as the depth shader does it.
shader_type canvas_item;
#include "res://fx/light.gdshaderinc"

// The look (AtmosphereDef.set_look).
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform bool use_haze_tex = false;
uniform sampler2D haze_tex : filter_linear, repeat_disable;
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
uniform float sun_strength = 0.0;
uniform vec2 sun_dir = vec2(-1.0, 0.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.69, 0.44, 1.0);
uniform float sun_rim = 4.0;
uniform float glow = 0.0;
// The look's cloud fields (AtmosphereDef cloud_under, cloud_tint, cloud_rim) and its sun whatever
// the layer (the depth shader's sun_strength is off on far layers).
uniform vec4 cloud_under : source_color = vec4(1.0);
uniform vec4 cloud_tint : source_color = vec4(1.0);
uniform float cloud_rim = 1.0;
uniform vec2 rim_dir = vec2(-1.0, 0.0); // toward the light
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float rim_strength = 0.0;
// The cloud (CloudDef).
uniform vec4 body_color : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 under_color : source_color = vec4(0.79, 0.8, 0.85, 1.0);
uniform float under_h = 0.2;
uniform float top_h = 0.72;
uniform float dot_px = 5.0;
uniform float dot_edge = 0.12;
uniform float scale = 1.0; // the cloud's scale (its dots stay this many screen-ish px)
uniform float silver = 1.0; // × the silver lining

// The brightest sky body (Backdrop): screen uv, radius (share of the screen height), strength.
global uniform vec4 sky_light;
global uniform vec4 sky_light_color;

varying vec2 local;

void vertex() {
	local = VERTEX * scale;
}

// Band `k` vs the one below where h crosses edge e: 1 above (with a halftone fringe), 0 below.
float band_step(float h, float e, float fringe, float r) {
	if (fringe <= 0.0) {
		return step(e, h);
	}
	float t = clamp((h - e) / fringe, 0.0, 1.0);
	return r < t ? 1.0 : 0.0;
}

void fragment() {
	float y = SCREEN_UV.y;
	vec3 c0 = COLOR.rgb;
	float a = COLOR.a;
	bool rim = UV.x < -1.5;
	bool ink = UV.x < -0.5 && !rim;
	if (!rim && !ink) {
		float r = dot_r45(local, max(dot_px, 1.0));
		float hl = UV.y;
		vec3 under = mix(under_color.rgb, under_color.rgb * cloud_under.rgb, cloud_under.a);
		float up = band_step(hl, under_h, dot_edge, r);
		float topk = band_step(hl, top_h, dot_edge, r);
		c0 = mix(under, mix(body_color.rgb, top_color.rgb, topk), up);
		c0 *= cloud_tint.rgb;
	}
	vec3 c = c0;
	if (rim) {
		float ang = (UV.y - 0.5) * 6.2831853;
		vec2 n = vec2(cos(ang), sin(ang));
		vec2 to = rim_dir;
		float s = rim_strength * cloud_rim;
		vec3 rc = rim_color.rgb;
		if (sky_light.w > 0.0) {
			float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
			vec2 d = (sky_light.xy - SCREEN_UV) * vec2(aspect, 1.0);
			float dist = length(d);
			to = dist > 0.0001 ? d / dist : rim_dir;
			float near = 1.0 - smoothstep(sky_light.z, sky_light.z * 7.0, dist);
			s += near * sky_light.w * silver * 1.6;
			rc = mix(rc, sky_light_color.rgb, near);
		}
		float facing = smoothstep(0.05, 0.55, dot(n, to));
		c = rc;
		a *= clamp(s * facing, 0.0, 1.0);
	} else if (lit && !ink) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(y, 0.5)).rgb;
		}
		float key = line_key(c0, line_lum, line_sat);
		c = mix(light_step(c0, t, brightness, saturation, shadow, shadow_color.rgb), c0, key);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(y, 0.5)).rgb : color.rgb;
	c = mix(c, hz, amount);
	COLOR = vec4(c, a);
}
