@tool
class_name DepthLayer
extends Node2D
## A depth layer of a room (port of engine/layers.js): its shapes and decor sit at depth `z`
## (positive = behind the play plane, negative = in front). While playing, the Area scales it
## about the camera each frame, as the JS drew it: things behind shrink and lag, things in front
## grow and lead (k = D / (D + z), D = view / 2.7, the old 3D camera's distance). Its depth tint
## comes from the room's atmosphere. In the editor it shows at its true size.
##
## The JS layers and their depths:
##   backdrop 20 · bg-far 12 · bg-terrain 4.5 · bg-objects 3.5 · play 0
##   fg-objects -3.5 · fg-terrain -4.5 · fg-near -12

const VIEW_PER_Z: float = 2.7

## Depth: positive behind the play plane, negative in front.
@export var z: float = 0.0
## Which JS layer it came from (bg-far, play, fg-near...): sets what's solid by default.
@export var layer: StringName = &"play"
## Solid layers keep their true depth (what you see lines up with what you bump into); decor
## layers' depth is multiplied by Tune.parallax.
@export var true_depth: bool = false


## The scale for depth z with the camera at distance D (layers.js depthScale).
static func depth_scale(depth: float, d: float) -> float:
	return d / maxf(d + depth, 1.0)


## This layer's scale now.
func scale_for(view: float) -> float:
	return depth_scale(z if true_depth else z * Tune.parallax, view / VIEW_PER_Z)


## Places the layer for a camera centred on `center` showing `view` world units high.
func place(center: Vector2, view: float) -> float:
	var k: float = scale_for(view)
	scale = Vector2(k, k)
	position = center * (1.0 - k)
	return k
