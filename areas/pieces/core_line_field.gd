@tool
extends Node2D
## Three Line2Ds per tendril, with a shared pose. All tendrils sit behind combat.

const POINTS: int = 20
const OUTLINE: Color = Color(0.085, 0.036, 0.11, 0.58)
const BODY: Color = Color(0.81, 0.26, 0.52, 0.46)
const RIDGE: Color = Color(1.0, 0.67, 0.74, 0.38)

@export var seed: int = 2811
@export_range(1, 30) var count: int = 12

var _area: Area
var _globe: CoreGlobe
var _lines: Array[Line2D] = []
var _points: PackedVector2Array = PackedVector2Array()
var _ridge_points: PackedVector2Array = PackedVector2Array()
var _starts: PackedVector2Array = PackedVector2Array()
var _ends: PackedVector2Array = PackedVector2Array()
var _widths: PackedFloat32Array = PackedFloat32Array()
var _bends: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0


func _ready() -> void:
	_area = Area.current(self)
	_globe = get_node_or_null(^"../CoreGlobe") as CoreGlobe
	if _area == null or _globe == null:
		set_process(false)
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var taper: Curve = Curve.new()
	taper.add_point(Vector2(0.0, 0.42))
	taper.add_point(Vector2(0.62, 1.0))
	taper.add_point(Vector2(1.0, 0.04))
	var unlit: CanvasItemMaterial = CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_points.resize(POINTS)
	_ridge_points.resize(POINTS)
	for i: int in count:
		var angle: float = TAU * float(i) / count + rng.randf_range(-0.2, 0.2)
		var radial: Vector2 = Vector2.from_angle(angle)
		_starts.append(radial * rng.randf_range(0.16, 0.55))
		_ends.append(_area.size * 0.5 + radial * _area.size * rng.randf_range(0.39, 0.60))
		_widths.append(rng.randf_range(38.0, 117.0))
		_bends.append(rng.randf_range(-330.0, 330.0))
		for color: Color in [OUTLINE, BODY, RIDGE]:
			var fade: Gradient = Gradient.new()
			fade.offsets = PackedFloat32Array([0.0, 0.29, 0.90, 1.0])
			fade.colors = PackedColorArray([Color(color, 0.0), color, color, Color(color, 0.0)])
			var line: Line2D = Line2D.new()
			line.gradient = fade
			line.width_curve = taper
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.round_precision = 3
			line.antialiased = true
			line.material = unlit
			add_child(line, false, INTERNAL_MODE_BACK)
			_lines.append(line)


func _process(delta: float) -> void:
	_time += delta
	var view: Rect2 = _area.view_rect()
	if Engine.is_editor_hint():
		var entrance: Entrance = _area.entrance(&"")
		var center: Vector2 = entrance.global_position if entrance != null else _area.size * 0.5
		var preview: Vector2 = Vector2(16.0 / 9.0, 1.0) * _area.view
		view = Rect2(center - preview * 0.5, preview)
	var disc: Array = _globe.world_disc(view.get_center(), view.size)
	var globe_center: Vector2 = to_local(disc[0])
	var radius: float = disc[1]
	for i: int in _starts.size():
		var root: Vector2 = globe_center + _starts[i] * radius
		var tip: Vector2 = _ends[i]
		# Let the tips lag behind the globe as the camera travels.
		var end: Vector2 = root.lerp(tip, 0.64) + _starts[i] * radius
		var tangent: Vector2 = (end - root).normalized()
		var side: Vector2 = tangent.orthogonal()
		var beat: float = sin(_time * 1.7 - i * 0.76)
		var width: float = _widths[i] * (1.0 + 0.10 * beat)
		for sample: int in POINTS:
			var u: float = float(sample) / (POINTS - 1)
			var curve: float = sin(PI * u) * _bends[i]
			var pulse: float = sin(u * 8.0 - _time * 1.7 + i) * 34.0 * u
			_points[sample] = root.lerp(end, u) + side * (curve + pulse)
			_ridge_points[sample] = _points[sample] + side * width * 0.18 * sin(PI * u)
		var first: int = i * 3
		_lines[first].width = width
		_lines[first + 1].width = width * 0.89
		_lines[first + 2].width = width * 0.12
		_lines[first].points = _points
		_lines[first + 1].points = _points
		_lines[first + 2].points = _ridge_points
