// Lamp shadow shapes (areas/lamps.gd) draw this into their lamp's CanvasGroup: where the shadow
// starts (red, from the vertex colours) and closeness to the lamp (green, from their alpha), opaque;
// blue marks the terrain itself (its blue vertex colour).
// fx/hatch.gdshader on the group turns it into dots.
shader_type canvas_item;
render_mode unshaded;

void fragment() {
	COLOR = vec4(clamp(COLOR.r, 0.0, 1.0), clamp(COLOR.a, 0.0, 1.0), COLOR.b, 1.0);
}
