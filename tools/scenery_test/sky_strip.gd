@tool
class_name SkyStrip
extends Node2D
## The skies of the scenery test, side by side: a top, a middle and a bottom colour per biome, `slice` wide each,
## running into the next over `blend` px. Behind everything.

@export var tops: PackedColorArray = []:
	set(v):
		tops = v
		queue_redraw()
@export var bottoms: PackedColorArray = []:
	set(v):
		bottoms = v
		queue_redraw()
## A colour halfway down each (empty: none, the top runs straight into the bottom).
@export var middles: PackedColorArray = []:
	set(v):
		middles = v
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
	var rows: Array[PackedColorArray] = [tops, bottoms]
	var at: PackedFloat32Array = [-200.0, slice.y + 200.0]
	if middles.size() >= n:
		rows = [tops, middles, bottoms]
		at = [-200.0, slice.y * 0.5, slice.y + 200.0]
	for i: int in x.size() - 1:
		for r: int in rows.size() - 1:
			draw_polygon([Vector2(x[i], at[r]), Vector2(x[i + 1], at[r]), Vector2(x[i + 1], at[r + 1]), Vector2(x[i], at[r + 1])],
				[rows[r][of[i]], rows[r][of[i + 1]], rows[r + 1][of[i + 1]], rows[r + 1][of[i]]])
