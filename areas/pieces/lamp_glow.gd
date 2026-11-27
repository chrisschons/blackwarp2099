@tool
class_name LampGlow
extends Node2D
## A lamp's halo in halftone dots that grow with the time's glow (plans/complete/light.md L2): nothing by
## day, rising through dusk, full at night. In the `glow` group, so the light step skips it (in a
## depth layer it keeps the haze). Drop one on a lamp; it reads its area's glow_now().

@export var color: Color = Color("#ffd9a0"):
	set(v):
		color = v
		queue_redraw()
@export_range(8, 600, 1) var radius: float = 120.0:
	set(v):
		radius = v
		queue_redraw()
@export_range(3, 40, 0.5) var dot_size: float = 9.0:
	set(v):
		dot_size = v
		queue_redraw()

var _glow: float = -1.0


func _enter_tree() -> void:
	add_to_group(AtmosphereDef.GLOW, true)


func _process(_delta: float) -> void:
	var a: Area = Area.current(self)
	var g: float = a.glow_now() if a != null else 1.0
	if not is_equal_approx(g, _glow):
		_glow = g
		queue_redraw()


## A dot's radius at distance `d` from the centre with glow `g`: half a cell at the centre at full
## glow, shrinking to nothing at `radius`.
static func dot_radius(d: float, radius_: float, cell: float, g: float) -> float:
	return maxf(0.0, 1.0 - d / radius_) * clampf(g, 0.0, 1.0) * cell * 0.5


func _draw() -> void:
	if _glow <= 0.0:
		return
	var n: int = ceili(radius / dot_size)
	for y: int in range(-n, n + 1):
		for x: int in range(-n, n + 1):
			var p: Vector2 = Vector2(x, y) * dot_size + Vector2(dot_size * 0.5 * (y & 1), 0.0)
			var r: float = dot_radius(p.length(), radius, dot_size, _glow)
			if r > 0.4:
				draw_circle(p, r, color)
