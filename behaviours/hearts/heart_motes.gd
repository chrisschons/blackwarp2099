class_name HeartMotes
extends Node2D
## Motes all over the view, streaming the way gravity pulls: longer and faster the harder it does, hanging still
## with none. Now and then one is an arrowhead. When gravity shifts they rush.

const COUNT: int = 260
## Every this many is an arrowhead.
const ARROWS: int = 13
## px/s for 1 g.
const SPEED: float = 330.0
const LIFE: float = 2.6

var area: HeartArea
var color: Color = Color("#ece4d0")
var _at: PackedVector2Array = []
var _vel: PackedVector2Array = []
var _far: PackedFloat32Array = []  ## how near it is: speed, size and strength, 0.4 to 1
var _age: PackedFloat32Array = []  ## each lives LIFE seconds, then turns up somewhere else (or they'd bunch up)
var _rush: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	z_index = -70  # (behind the terrain, before the backdrop)
	add_to_group(Area.GLOW)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	area.shifted.connect(func() -> void: _rush = 1.0)
	var view: Rect2 = area.view_rect()
	for i: int in COUNT:
		_at.append(view.position + Vector2(randf(), randf()) * view.size)
		_vel.append(Vector2.ZERO)
		_far.append(randf_range(0.4, 1.0))
		_age.append(randf() * LIFE)


func _process(delta: float) -> void:
	_t += delta
	_rush = maxf(0.0, _rush - delta * 0.8)
	var view: Rect2 = area.view_rect().grow(80.0)
	var k: float = 1.0 - exp(-3.0 * delta)
	for i: int in COUNT:
		var p: Vector2 = _at[i]
		_age[i] += delta
		if _age[i] >= LIFE:
			_age[i] = randf() * 0.3
			p = view.position + Vector2(randf(), randf()) * view.size
			_vel[i] = area.pull_here(p) * SPEED * 0.5
		var want: Vector2 = area.pull_here(p) * SPEED * (1.0 + _rush)
		want += Vector2(sin(_t * 0.9 + i), cos(_t * 0.7 + i * 1.7)) * 16.0
		_vel[i] = _vel[i].lerp(want, k)
		p += _vel[i] * _far[i] * delta
		var on: Vector2 = p - view.position
		_at[i] = view.position + Vector2(fposmod(on.x, view.size.x), fposmod(on.y, view.size.y))
	queue_redraw()


func _draw() -> void:
	var lines: PackedVector2Array = []
	var colors: PackedColorArray = []
	for i: int in COUNT:
		var v: Vector2 = _vel[i] * _far[i]
		var c: Color = Color(color, ((0.62 + 0.3 * _rush) * _far[i] + 0.12) * sin(PI * minf(1.0, _age[i] / LIFE)))
		if i % ARROWS == 0:
			var l: float = v.length()
			if l > 30.0:
				var d: Vector2 = v / l
				var s: float = (8.0 + minf(l * 0.035, 16.0)) * _far[i]
				draw_colored_polygon([_at[i] + d * s * 1.3, _at[i] - d * s + d.orthogonal() * s, _at[i] - d * s * 0.35,
					_at[i] - d * s - d.orthogonal() * s], c)
				continue
		lines.append(_at[i])
		lines.append(_at[i] - v * 0.085 - Vector2(0, 3.0))
		colors.append(c)
	draw_multiline_colors(lines, colors, 4.0)
