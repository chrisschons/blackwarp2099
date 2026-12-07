// The bands are measured in screen heights so the lobes keep their shape on wide screens.
uniform bool cloud_bands = false;
uniform vec4 cloud_band_day : source_color = vec4(0.84, 0.88, 0.91, 1.0);
uniform vec4 cloud_band_night : source_color = vec4(0.17, 0.20, 0.28, 1.0);

float cloud_blend(float a, float b, float radius) {
	float join = max(radius - abs(a - b), 0.0) / radius;
	return min(a, b) - 0.25 * radius * join * join;
}

// Approximate signed distance to a stretched lobe. The gradient keeps the ink thin on the ends.
float cloud_lobe(vec2 p, vec2 center, vec2 radius) {
	vec2 q = (p - center) / radius;
	float length_q = length(q);
	return (length_q - 1.0) * length_q / max(length(q / radius), 0.001)
		- (1.0 - step(0.001, length_q)) * radius.y;
}

vec4 cloud_bank(vec2 p, float phase, float height, float pixel, vec3 fill) {
	// Keep a continuous shelf under the drifting lobes. The lower edge stays level.
	float bottom = p.y;
	float time = TIME;
	p.x -= 0.065 * sin(time * 0.021 + phase);
	// Give each lobe independent motion, including one that pulls free of its neighbour.
	float a = sin(time * 0.077 + phase);
	float b = sin(time * 0.121 + phase * 1.9);
	float c = sin(time * 0.162 + phase * 0.7);
	float d = cloud_lobe(p, vec2(-0.25 + a * 0.06, 0.002), vec2(0.32, height * (0.65 + 0.16 * b)));
	d = cloud_blend(d, cloud_lobe(p, vec2(-0.09 + b * 0.09, -height * 0.28),
		vec2(0.22, height * (0.89 + 0.22 * a))), 0.014);
	d = cloud_blend(d, cloud_lobe(p, vec2(0.19 + c * 0.10, -height * 0.05),
		vec2(0.27, height * (0.74 + 0.22 * b))), 0.012);
	d = cloud_blend(d, cloud_lobe(p, vec2(0.45 + a * 0.11, -height * (0.14 + c * 0.3)),
		vec2(0.13, height * 0.38)), 0.009);
	d = cloud_blend(d, -p.y - height * 0.27, 0.008);
	d = max(d, bottom);
	float shape = 1.0 - smoothstep(-pixel * 0.7, pixel * 0.7, d);
	float line = 1.0 - smoothstep(pixel * 0.35, pixel * 1.25, abs(d));
	float gaps = smoothstep(-0.69, -0.52, sin(p.x * 33.0 + phase + p.y * 29.0)
		+ 0.27 * sin(p.x * 67.0 - phase));
	line *= gaps;
	float alpha = line + shape * (1.0 - line);
	return vec4(mix(fill, vec3(0.0), line / max(alpha, 0.001)), alpha);
}

vec4 draw_cloud_bands(vec2 p, float screen_height, float night) {
	float pixel = 1.0 / screen_height;
	vec3 fill = mix(cloud_band_day.rgb, cloud_band_night.rgb, night);
	vec4 bank = cloud_bank(p - vec2(-0.30, 0.23), 0.4, 0.049, pixel, fill);
	vec4 distant = cloud_bank(p - vec2(0.24, 0.36), 3.4, 0.029, pixel, fill);
	return bank.a > 0.0 ? bank : distant;
}
