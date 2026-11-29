// CoreField's veil in Screen mode: what's under it screened with the colour (1 − (1 − under) ×
// (1 − colour)), color.a of the way. Black turns the colour and white stays white, instead of
// everything going toward the colour (Mix) and greying.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 color : source_color = vec4(1.0, 0.82, 0.9, 0.35);
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec3 under = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec3 screened = 1.0 - (1.0 - under) * (1.0 - color.rgb);
	COLOR = vec4(mix(under, screened, color.a), 1.0);
}
