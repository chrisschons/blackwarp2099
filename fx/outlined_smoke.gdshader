shader_type canvas_item;
render_mode unshaded;

uniform float phase = 0.0;
uniform float wind_bend = 0.0;
uniform float side_padding = 0.0;
uniform vec2 radius_range = vec2(0.026, 0.163);
uniform float width_response = 0.58;
uniform float lobe_strength = 0.0;
uniform float sway = 1.0;
uniform float sway_scale = 1.0;
uniform float fade_center : hint_range(0.0, 1.0) = 0.66;
uniform float fade_in : hint_range(0.0, 1.0) = 0.0;
uniform float fade_out : hint_range(0.0, 1.0) = 1.0;
uniform float curl_frequency = 9.0;
uniform float spread_height = 0.76;
uniform float pulse_frequency = 2.0;
uniform float width_variation : hint_range(0.0, 1.0) = 0.45;
uniform vec4 smoke_color : source_color = vec4(0.70, 0.75, 0.79, 1.0);
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Negative keeps the normalized stroke used by the standalone smoke study.
uniform float outline_width = -1.0;
varying vec2 world_position;

// Keep the array size in sync with SmokePlume.MAX_BREAKS.
uniform vec4 break_geometry[6];
uniform vec2 break_motion[6];
uniform int break_count = 0;

float smooth_min(float a, float b, float rounding) {
	float overlap = max(rounding - abs(a - b), 0.0) / rounding;
	return min(a, b) - overlap * overlap * rounding * 0.25;
}

float break_distance(vec2 p, float phase_now, float direction) {
	// Uneven lobes tuck into one another as the opening rises.
	p.x *= direction;
	p.y += p.x * 0.18;
	float main = length(p * vec2(0.94, 1.30)) - 0.87;
	vec2 leading = vec2(0.50, -0.37 + 0.14 * sin(phase_now * 1.8));
	vec2 trailing = vec2(-0.53, 0.27 + 0.12 * cos(phase_now * 1.5));
	float upper = length((p - leading) * vec2(0.94, 1.25)) - 0.53;
	float lower = length((p - trailing) * vec2(1.05, 1.12)) - 0.44;
	return smooth_min(smooth_min(main, upper, 0.46), lower, 0.42);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float rise = 1.0 - UV.y;
	float wave = rise * curl_frequency - phase;
	float bend = sway * sway_scale;
	float center = 0.43 + rise * 0.15 * bend + wind_bend * rise * rise;
	center += bend * rise * (0.092 * sin(wave) + 0.038 * sin(wave * 1.7 + 0.7));
	float swell = sin(wave * 1.7) * 0.7 + sin(wave * 2.8 + 0.8) * 0.3;
	float radius = mix(radius_range.x, radius_range.y, smoothstep(0.0, spread_height, rise));
	float lobes = pow(0.5 + 0.5 * sin(wave * pulse_frequency + 0.6), 1.5);
	radius += lobe_strength * smoothstep(0.03, 0.28, rise) * (lobes - 0.28);
	radius *= 1.0 + width_variation * width_response * swell;
	float x = UV.x * (1.0 + 2.0 * side_padding) - side_padding;
	float edge = radius - abs(x - center);
	float plume_edge = edge;
	for (int i = 0; i < break_count; i++) {
		vec4 cut = break_geometry[i];
		float scale = break_motion[i].x;
		if (scale > 0.0) {
			// The same silhouette produces the original outline and each cut's outline.
			vec2 cut_uv = (UV - cut.xy) / (cut.zw * max(scale, 0.001));
			float cut_edge = break_distance(cut_uv, phase, break_motion[i].y)
				* cut.z * (1.0 + 2.0 * side_padding) * scale;
			float rounded_edge = smooth_min(plume_edge, cut_edge, 0.036 * scale);
			edge = min(edge, mix(plume_edge, rounded_edge, smoothstep(0.0, 0.08, scale)));
		}
	}
	float aa = max(fwidth(edge), 0.0001) * 0.5;
	float stroke = 0.009;
	if (outline_width >= 0.0) {
		// Convert world pixels to the edge field's units along the local contour normal.
		vec2 world_dx = dFdx(world_position);
		vec2 world_dy = dFdy(world_position);
		float pixel_area = abs(world_dx.x * world_dy.y - world_dx.y * world_dy.x);
		vec2 gradient = dFdx(edge) * vec2(world_dy.y, -world_dy.x)
			+ dFdy(edge) * vec2(-world_dx.y, world_dx.x);
		stroke = outline_width * length(gradient) / max(pixel_area, 0.000001);
	}
	float silhouette = smoothstep(-aa, aa, edge);
	float fill = smoothstep(stroke - aa, stroke + aa, edge);
	float fade = 1.0;
	float fade_bottom = max(0.0, fade_center - fade_in);
	float fade_top = min(1.0, fade_center + fade_out);
	if (fade_bottom < fade_center) {
		fade *= smoothstep(fade_bottom, fade_center, rise);
	}
	if (fade_top > fade_center) {
		fade *= 1.0 - smoothstep(fade_center, fade_top, rise);
	}
	float fill_alpha = fill * smoke_color.a;
	float outline_alpha = max(silhouette - fill, 0.0) * outline_color.a;
	float alpha = fill_alpha + outline_alpha;
	vec3 rgb = (smoke_color.rgb * fill_alpha + outline_color.rgb * outline_alpha)
		/ max(alpha, 0.00001);

	COLOR = vec4(rgb, alpha * fade);
}
