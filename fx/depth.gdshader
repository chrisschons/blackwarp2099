// Depth tint: a layer off the play layer mixes toward its atmosphere colour by `amount`
// (AtmosphereDef.look). Alpha stays. Children draw with their parent's material.
shader_type canvas_item;
uniform vec4 color : source_color = vec4(0.76, 0.8, 0.85, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, color.rgb, amount);
}
