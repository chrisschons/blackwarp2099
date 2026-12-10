shader_type canvas_item;
render_mode unshaded;

uniform float phase = 0.0;
uniform vec2 radius_range = vec2(0.026, 0.163);
uniform float width_response = 0.58;
uniform float lobe_strength = 0.0;
uniform float sway = 1.0;
uniform float width_variation : hint_range(0.0, 1.0) = 0.45;
uniform vec4 smoke_color : source_color = vec4(0.70, 0.75, 0.79, 1.0);

void fragment() {
	float rise = 1.0 - UV.y;
	float wave = rise * 9.0 - phase;
	float center = 0.43 + rise * 0.15 * sway;
	center += sway * rise * (0.092 * sin(wave) + 0.038 * sin(wave * 1.7 + 0.7));
	float swell = sin(wave * 1.7) * 0.7 + sin(wave * 2.8 + 0.8) * 0.3;
	float radius = mix(radius_range.x, radius_range.y, smoothstep(0.0, 0.76, rise));
	float lobes = pow(0.5 + 0.5 * sin(wave * 2.0 + 0.6), 1.5);
	radius += lobe_strength * smoothstep(0.03, 0.28, rise) * (lobes - 0.28);
	radius *= 1.0 + width_variation * width_response * swell;
	float edge = radius - abs(UV.x - center);
	float aa = max(fwidth(edge), 0.0001) * 0.5;
	float silhouette = smoothstep(-aa, aa, edge);
	float fill = smoothstep(0.009 - aa, 0.009 + aa, edge);
	float fade = 1.0 - smoothstep(0.66, 1.0, rise);
	COLOR = vec4(smoke_color.rgb * fill, silhouette * fade);
}
