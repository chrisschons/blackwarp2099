// A waterfall's sheet (plans/waterfall.md WF1, areas/pieces/waterfall.gd): flat colour, cel shaded.
// Included by fx/fall.gdshader and fx/fall_refract.gdshader (that one defines REFRACT first).
// The mesh's UV is the fall's own space: UV.x px across from the centre line, UV.y px below the
// lip, so the pattern sticks to the piece and doesn't swim when the camera moves.
// GDScript twins: FallDef.speed_at, travel_time, streak_tone and tone_at (tests/test_waterfall.gd).
#include "res://fx/fx_common.gdshaderinc"
#include "res://fx/light.gdshaderinc"
#ifdef REFRACT
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
#endif

// The shape (from the piece).
uniform float width = 60.0;    // at the lip
uniform float spread = 20.0;   // wider by this at the bottom
uniform float fall_length = 300.0;  // px from the lip to where it ends

// The look (from the FallDef).
uniform vec4 base_color : source_color = vec4(0.25, 0.56, 0.65, 1.0);
uniform vec4 light_color : source_color = vec4(0.62, 0.88, 0.9, 1.0);
uniform vec4 dark_color : source_color = vec4(0.14, 0.34, 0.43, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 0.96, 1.0);
uniform float light_share = 0.35;
uniform float dark_share = 0.2;
uniform float speed = 160.0;
uniform float accel = 900.0;
uniform float streak_width = 5.0;
uniform float streak_length = 36.0;
uniform float streak_fill = 0.5;
uniform float edge_wobble = 4.0;
uniform float lip_band = 10.0;
uniform float lip_curl = 0.3;
uniform float foam_band = 14.0;
uniform float crust = 0.0;
uniform vec4 crust_color : source_color = vec4(0.16, 0.08, 0.06, 1.0);
uniform float crust_size = 40.0;
uniform float outline = 1.5;   // screen px
uniform vec4 ink_color : source_color = vec4(0.04, 0.06, 0.09, 1.0);
uniform bool self_lit = false;
uniform float refract = 0.0;   // screen px
uniform float clear = 0.0;

// The layer's look (as in fx/depth.gdshader, fed by Area.track_look).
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

// FallDef.travel_time: how long the flow takes to fall y px.
float travel(float y) {
	y = max(y, 0.0);
	if (accel <= 0.0001) {
		return y / max(speed, 0.0001);
	}
	return (sqrt(speed * speed + 2.0 * accel * y) - speed) / accel;
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float px = max(fwidth(x), 0.0001);  // own px per screen px
	// Where the flow is: anything drawn at (travel(y) - time) rides it down and stretches with it.
	float flow = (travel(y) - time) * max(speed, 1.0);
	float half_w = width * 0.5 + spread * 0.5 * clamp(y / max(fall_length, 1.0), 0.0, 1.0);
	// The sides waver (riding the flow; still at the lip).
	float wk = edge_wobble * smoothstep(0.0, 30.0, y) * 2.0;
	float wl = wk * (vnoise(vec2(3.1, flow / 55.0)) - 0.5);
	float wr = wk * (vnoise(vec2(17.9, flow / 55.0 + 4.0)) - 0.5);
	float edge = min(x + half_w + wl, half_w + wr - x);
	// The bottom breaks up.
	float end = fall_length + 6.0 * (vnoise(vec2(x / 14.0, time * 2.0)) - 0.5) * 2.0;
	float bottom = end - y;
	float alpha = clamp(edge / px + 0.5, 0.0, 1.0) * clamp(bottom / px + 0.5, 0.0, 1.0);
	if (alpha <= 0.0) {
		discard;
	}
	// Streak columns fan out with the spread.
	float xn = x / half_w * width * 0.5;
	float col = floor(xn / streak_width);
	float phase = flow / streak_length + hash(vec2(col, 7.1)) * 13.0;
	float r = hash(vec2(col, floor(phase)));
	// A streak takes most of its column, set off by a random amount, so the columns don't read as a grid.
	float hx = hash(vec2(col, 3.3));
	bool inside = fract(phase) < streak_fill && abs(fract(xn / streak_width) - 0.35 - 0.3 * hx) < 0.35;
	bool crusty = vnoise(vec2(xn / crust_size, flow / crust_size)) > 1.0 - crust;
	float lip = lip_band * (0.8 + 0.4 * vnoise(vec2(xn / 18.0, time * 0.7)));
	float foam_b = foam_band * (0.7 + 0.6 * vnoise(vec2(xn / 10.0, flow / 20.0)));

	// FallDef.tone_at.
	vec3 c;
	if (outline > 0.0 && edge < outline * px) {
		c = ink_color.rgb;
	} else if (bottom < foam_b) {
		c = foam_color.rgb;
	} else if (y < lip) {
		c = light_color.rgb;
	} else if (y < lip * (1.0 + lip_curl)) {
		c = dark_color.rgb;
	} else if (crust > 0.0 && crusty) {
		c = crust_color.rgb;
	} else if (!inside) {
		c = base_color.rgb;
	} else if (r >= 1.0 - light_share) {
		c = light_color.rgb;
	} else if (r < dark_share) {
		c = dark_color.rgb;
	} else {
		c = base_color.rgb;
	}

	float sy = clamp(SCREEN_UV.y, 0.0, 1.0);
	if (lit && !self_lit) {
		vec3 t = tint.rgb;
		if (use_light_tex) {
			t *= texture(light_tex, vec2(sy, 0.5)).rgb;
		}
		c = light_step(c, t, brightness, saturation, shadow, shadow_color.rgb);
	}
	vec3 hz = use_haze_tex ? texture(haze_tex, vec2(sy, 0.5)).rgb : color.rgb;
	c = mix(c, hz, amount);
#ifdef REFRACT
	if (refract > 0.0) {
		vec2 off = vec2(vnoise(vec2(xn / 30.0, flow / 40.0)), vnoise(vec2(xn / 30.0 + 9.0, flow / 40.0))) - 0.5;
		vec3 behind = textureLod(screen_texture, SCREEN_UV + off * 2.0 * refract * SCREEN_PIXEL_SIZE, 0.0).rgb;
		c = mix(c, behind, clear);
	}
#endif
	COLOR = vec4(c, alpha);
}
