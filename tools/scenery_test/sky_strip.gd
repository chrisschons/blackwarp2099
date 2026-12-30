@tool
class_name SkyStrip
extends Node2D
## The skies of the scenery test, side by side: a top and a bottom colour per biome, `slice` wide each,
## running into the next over `blend` px. Behind everything.

@export var tops: PackedColorArray = []:
	set(v):
		tops = v
		queue_redraw()
@export var bottoms: PackedColorArray = []:
	set(v):
		bottoms = v
		queue_redraw()
@export var slice: Vector2 = Vector2(1280, 720)
@export var blend: float = 260.0


func _draw() -> void:
	var n: int = mini(tops.size(), bottoms.size())
	var x: PackedFloat32Array = []
	var of: PackedInt32Array = []
	for i: int in n:
		x.append_array([i * slice.x + (blend * 0.5 if i > 0 else -400.0), (i + 1) * slice.x - (blend * 0.5 if i < n - 1 else -400.0)])
		of.append_array([i, i])
	for i: int in x.size() - 1:
		draw_polygon([Vector2(x[i], -200), Vector2(x[i + 1], -200), Vector2(x[i + 1], slice.y + 200), Vector2(x[i], slice.y + 200)],
			[tops[of[i]], tops[of[i + 1]], bottoms[of[i + 1]], bottoms[of[i]]])
