extends ColorRect
## The full-screen halftone (F3): feeds its shader where the world is on screen each frame, so the
## dots stay put in the world as the camera moves.


func _process(_delta: float) -> void:
	if is_visible_in_tree() and material is ShaderMaterial:
		Fx.feed_group(material as ShaderMaterial, get_viewport(), 0.0)
