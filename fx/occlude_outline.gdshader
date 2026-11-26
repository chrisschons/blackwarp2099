// A character's silhouette outline where front art covers it (plans/occlusion.md OC2). On the
// character's OcclusionOutline CanvasGroup, which holds live copies of its drawings: this traces
// where the group's alpha is filled. Only shown over the covering art: up to two occluder
// textures (screen → their UV), or their screen rects when they have no texture. Everything ×
// `amount` (the ease). The group's buffer is premultiplied; so are we.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

uniform float amount = 0.0;
uniform vec4 outline_color : source_color = vec4(0.925, 0.894, 0.816, 1.0);
uniform vec4 rim_color : source_color = vec4(0.043, 0.039, 0.071, 1.0);
// Widths in base-resolution screen pixels (× px_scale: framebuffer pixels per base pixel).
uniform float line_px = 2.0;
uniform float rim_px = 1.5;
uniform float px_scale = 1.0;
uniform vec4 fill_color : source_color = vec4(0.925, 0.894, 0.816, 1.0);
uniform float fill_alpha = 0.0;
// Brightens toward white (a hit, an enemy's tell).
uniform float boost = 0.0;
// The base-resolution screen size (SCREEN_UV × it = the screen point the occluders are mapped from).
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform int occ_count = 0;
uniform sampler2D occ_tex_0 : filter_linear, repeat_disable;
uniform sampler2D occ_tex_1 : filter_linear, repeat_disable;
// Screen → texture UV: uv = x * p.x + y * p.y + o.
uniform vec2 occ_x_0 = vec2(1.0, 0.0);
uniform vec2 occ_y_0 = vec2(0.0, 1.0);
uniform vec2 occ_o_0 = vec2(0.0);
uniform vec2 occ_x_1 = vec2(1.0, 0.0);
uniform vec2 occ_y_1 = vec2(0.0, 1.0);
uniform vec2 occ_o_1 = vec2(0.0);
// The part of each texture that's drawn (UV rect: x, y, w, h).
uniform vec4 occ_uv_0 = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 occ_uv_1 = vec4(0.0, 0.0, 1.0, 1.0);
// No texture: the occluder's screen rect (x, y, w, h) instead.
uniform bool occ_rect_only_0 = false;
uniform bool occ_rect_only_1 = false;
uniform vec4 occ_rect_0 = vec4(0.0);
uniform vec4 occ_rect_1 = vec4(0.0);

float occ_alpha(sampler2D tex, vec2 x, vec2 y, vec2 o, vec4 uvr, bool rect_only, vec4 rect, vec2 p) {
	if (rect_only) {
		return (p.x >= rect.x && p.y >= rect.y && p.x <= rect.x + rect.z && p.y <= rect.y + rect.w) ? 1.0 : 0.0;
	}
	vec2 uv = x * p.x + y * p.y + o;
	if (uv.x < uvr.x || uv.y < uvr.y || uv.x > uvr.x + uvr.z || uv.y > uvr.y + uvr.w) {
		return 0.0;
	}
	return textureLod(tex, uv, 0.0).a;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float a = textureLod(screen_texture, uv, 0.0).a;
	vec2 px = SCREEN_PIXEL_SIZE * px_scale;
	float near_min = 1.0;  // the emptiest neighbour line_px away (inside: an edge)
	float near_max = 0.0;  // the fullest neighbour rim_px away (outside: the rim)
	for (int i = 0; i < 16; i++) {
		float t = float(i) * 0.3927;
		vec2 d = vec2(cos(t), sin(t));
		near_min = min(near_min, textureLod(screen_texture, uv + d * px * line_px, 0.0).a);
		near_max = max(near_max, textureLod(screen_texture, uv + d * px * (line_px + rim_px), 0.0).a);
	}
	float inside = smoothstep(0.35, 0.65, a);
	float line = inside * (1.0 - smoothstep(0.35, 0.65, near_min));
	float rim = (1.0 - inside) * smoothstep(0.35, 0.65, near_max);
	vec2 p = uv * view_size;
	float mask = 0.0;
	if (occ_count > 0) {
		mask = occ_alpha(occ_tex_0, occ_x_0, occ_y_0, occ_o_0, occ_uv_0, occ_rect_only_0, occ_rect_0, p);
	}
	if (occ_count > 1) {
		mask = max(mask, occ_alpha(occ_tex_1, occ_x_1, occ_y_1, occ_o_1, occ_uv_1, occ_rect_only_1, occ_rect_1, p));
	}
	vec3 lc = mix(outline_color.rgb, vec3(1.0), boost);
	float la = line * outline_color.a;
	float ra = rim * rim_color.a * (1.0 - line);
	float fa = inside * fill_alpha * (1.0 - line);
	vec3 rgb = lc * la + rim_color.rgb * ra + fill_color.rgb * fa;
	float alpha = la + ra + fa;
	float k = clamp(mask, 0.0, 1.0) * clamp(amount, 0.0, 1.0);
	COLOR = vec4(rgb * k, clamp(alpha, 0.0, 1.0) * k);
}
