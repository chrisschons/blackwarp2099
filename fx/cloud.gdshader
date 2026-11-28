// A painted cloud (plans/cloud-art.md; areas/pieces/cloud.gd). One
// quad over a packed image whose channels are data, not colour (tools/pack_cloud.py):
//   R ink, G tone, B distance in from the silhouette's edge (1 at 48 source px), A coverage.
// Every colour comes from the def × the look, so one image works at every hour. The def's three
// states (day, sunset, night) blend by the look's cloud_sunset and cloud_night (CloudArt.state_mix):
//   tone as halftone by dot size (dots in the cloud's own space, so they drift with it), never by
//     transparency; white is the def's body, tone its under;
//   the underside by height inside the art (the def's under_h with a halftone fringe) × cloud_under;
//   all × cloud_tint, then the look's light step (same uniform names as the depth shader, so
//     AtmosphereDef.set_look feeds it like any layer);
//   the rim from B, lit where the edge (−gradient of B) faces the light: the brightest sky body when
//     one is up (the sky_light global, with the silver lining near it), else the look's sun; skips
//     the light step;
//   ink over it all, then the haze.
// GDScript twins of the maths: CloudArt (game/cloud_art.gd). Samples without source_color so the
// channels stay linear.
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
// the layer.
uniform vec4 cloud_under : source_color = vec4(1.0);
uniform vec4 cloud_tint : source_color = vec4(1.0);
uniform float cloud_rim = 1.0;
uniform vec2 rim_dir = vec2(-1.0, 0.0); // toward the light
uniform vec4 rim_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float rim_strength = 0.0;
// The cloud (CloudDef, Cloud).
uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform bool flip = false;
uniform vec4 body_day : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform vec4 under_day : source_color = vec4(0.79, 0.8, 0.85, 1.0);
uniform vec4 ink_day : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec4 body_sunset : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform vec4 under_sunset : source_color = vec4(0.79, 0.8, 0.85, 1.0);
uniform vec4 ink_sunset : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec4 body_night : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform vec4 under_night : source_color = vec4(0.79, 0.8, 0.85, 1.0);
uniform vec4 ink_night : source_color = vec4(0.04, 0.04, 0.07, 1.0);
// The look's state (AtmosphereDef cloud_sunset, cloud_night; both 0: day).
uniform float cloud_sunset = 0.0;
uniform float cloud_night = 0.0;
uniform float under_h = 0.2;
uniform float dot_px = 5.0;
uniform float dot_edge = 0.12;
uniform float rim_k = 0.25; // rim_px / 48: the rim's share of B
uniform float tone_bias = 0.0;
uniform float tone_opacity = 1.0; // how strongly the tone covers the white (the cloud stays opaque)
uniform float scale = 1.0; // the cloud's scale (its dots stay this many screen-ish px)
uniform float silver = 1.0; // × the silver lining
uniform int channel = 0; // 0 normal, 1 ink, 2 tone, 3 rim, 4 alpha (the Sky bench's channel view)

// The brightest sky body (Backdrop): screen uv, radius (share of the screen height), strength.
global uniform vec4 sky_light;
global uniform vec4 sky_light_color;

varying vec2 local;

// CloudArt.state_mix: day × (1 − sunset − night) + sunset × sunset + night × night.
vec3 state_mix(vec4 d, vec4 s, vec4 n) {
	float ks = clamp(cloud_sunset, 0.0, 1.0);
	float kn = clamp(cloud_night, 0.0, 1.0 - ks);
	return d.rgb * (1.0 - ks - kn) + s.rgb * ks + n.rgb * kn;
}

void vertex() {
	local = VERTEX * scale;
}

// CloudArt.tone_cover, anti-aliased over `aa` of r.
float tone_cover(float t, float r, float aa) {
	if (t <= 0.0) {
		return 0.0;
	}
	if (t >= 1.0) {
		return 1.0;
	}
	return 1.0 - smoothstep(t - aa, t + aa, r);
}

void fragment() {
	vec2 uv = flip ? vec2(1.0 - UV.x, UV.y) : UV;
	vec4 p = texture(art, uv);
	if (channel > 0) {
		float v = channel == 1 ? p.r : channel == 2 ? p.g : channel == 3 ? p.b : p.a;
		COLOR = vec4(vec3(v), 1.0);
	} else {
		float a = p.a;
		vec3 body_color = state_mix(body_day, body_sunset, body_night);
		vec3 under_color = state_mix(under_day, under_sunset, under_night);
		vec3 ink_color = state_mix(ink_day, ink_sunset, ink_night);
		float dp = max(dot_px, 1.0);
		float r = dot_r45(local, dp);
		// r changes about 1.41 per cell; its change per screen px is the AA width.
		float aa = 1.41421356 * max(fwidth(local.x), fwidth(local.y)) / dp * 0.75;
		float g = p.g;
		float t = clamp(g + tone_bias * 4.0 * g * (1.0 - g), 0.0, 1.0);
		float tone = tone_cover(t, r, aa);
		float h = 1.0 - UV.y;
		float under = 0.0;
		if (dot_edge > 0.0) {
			under = 1.0 - tone_cover(clamp((h - under_h) / dot_edge, 0.0, 1.0), r, aa);
		} else {
			under = step(h, under_h);
		}
		vec3 under_c = mix(under_color, under_color * cloud_under.rgb, cloud_under.a);
		vec3 c0 = mix(body_color, under_color, tone * tone_opacity);
		c0 = mix(c0, under_c, under) * cloud_tint.rgb;
		vec3 c = c0;
		if (lit) {
			vec3 tn = tint.rgb;
			if (use_light_tex) {
				tn *= texture(light_tex, vec2(SCREEN_UV.y, 0.5)).rgb;
			}
			float key = line_key(c0, line_lum, line_sat);
			c = mix(light_step(c0, tn, brightness, saturation, shadow, shadow_color.rgb), c0, key);
		}
		// The rim: inside rim_k of B, lit where the edge faces the light.
		if (rim_k > 0.0 && p.b < rim_k) {
			vec2 px = 2.0 / vec2(textureSize(art, 0));
			float bx = texture(art, uv + vec2(px.x, 0.0)).b - texture(art, uv - vec2(px.x, 0.0)).b;
			float by = texture(art, uv + vec2(0.0, px.y)).b - texture(art, uv - vec2(0.0, px.y)).b;
			vec2 n = -vec2(flip ? -bx : bx, by);
			float nl = length(n);
			if (nl > 0.0001) {
				n /= nl;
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
				float inside = 1.0 - smoothstep(rim_k * 0.6, rim_k, p.b);
				c = mix(c, rc, clamp(s * facing, 0.0, 1.0) * inside);
			}
		}
		c = mix(c, ink_color, p.r);
		vec3 hz = use_haze_tex ? texture(haze_tex, vec2(SCREEN_UV.y, 0.5)).rgb : color.rgb;
		c = mix(c, hz, amount);
		COLOR = vec4(c, a);
	}
}
