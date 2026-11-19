// Heat haze: wherever the effect's particles are drawn, what's behind them shows through bent.
// (A material on the particles themselves: it reads the screen behind.)
shader_type canvas_item;
#include "res://fx/fx_common.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount = 8.0;
uniform float scale = 40.0;
uniform float speed = 1.0;
void fragment() {
	vec2 w = world_at(SCREEN_UV) / scale;
	vec2 off = vec2(vnoise(w + time * speed), vnoise(w + 31.7 - time * speed)) - 0.5;
	vec4 behind = textureLod(screen_texture, SCREEN_UV + off * 2.0 * amount * zoom / view_size * COLOR.a, 0.0);
	COLOR = vec4(behind.rgb, step(0.004, COLOR.a));
}
