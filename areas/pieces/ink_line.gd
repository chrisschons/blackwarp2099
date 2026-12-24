class_name InkLine
extends RefCounted
## The planet core's tendrils as lines (CoreField.drawing LINES, areas/planet_core_2.tscn): the same
## tendril (InkTendril.make, CoreInk.make) drawn as a Line2D per depth section instead of hundreds
## of stacked shapes. Plain ink, no outline. Built once, at the shapes' radii;
## fx/ink_line.gdshader moves it (the shapes' motion, point for point) and billows its width like
## the smoke column, from what the line's gradient carries (each point's normal and radius), so
## nothing is rebuilt as it moves. All static so it can be tested.

const SHADER: Shader = preload("res://fx/ink_line.gdshader")


## The line's points for shapes `from` to `to` (exclusive; -1: to the end) of tendril shape `s`:
## { points (from the start, every def.line_step px or so), widths (the shapes' radii there),
## u (each point's u), length (px) }. Missing (scattered) shapes are left out.
static func section(s: Dictionary, def: InkTendrilDef, from: int, to: int = -1) -> Dictionary:
	var pos: PackedVector2Array = s.pos
	var us: PackedFloat32Array = s.u
	var rs: PackedFloat32Array = s.r
	var skips: PackedByteArray = s.get("skip", PackedByteArray())
	var stop: int = us.size() if to < 0 else mini(to, us.size())
	var pts: PackedVector2Array = PackedVector2Array()
	var ws: PackedFloat32Array = PackedFloat32Array()
	var uu: PackedFloat32Array = PackedFloat32Array()
	var length: float = 0.0
	var last: int = -1
	for i: int in range(maxi(from, 0), stop):
		var end: bool = i == stop - 1
		if not end and skips.size() > i and skips[i] != 0:
			continue
		if last >= 0 and not end and pos[i].distance_to(pts[pts.size() - 1]) < def.line_step:
			continue
		if last >= 0:
			length += pos[i].distance_to(pts[pts.size() - 1])
		pts.append(pos[i])
		ws.append(rs[i])
		uu.append(us[i])
		last = i
	return { "points": pts, "widths": ws, "u": uu, "length": length }


## The width billowing (× the shapes' radii) at s px along the tendril, at time t, for a point at u
## with the tendril's own phase.
static func billow(s: float, u: float, t: float, phase: float, def: InkTendrilDef) -> float:
	var w: float = TAU * (s - t * def.line_speed) / maxf(def.line_wave, 1.0) + phase
	var sw: float = 0.6 * sin(w) + 0.28 * sin(w * 1.73 + 0.8) + 0.12 * sin(w * 3.1 + 2.3)
	var lb: float = pow(0.5 + 0.5 * sin(w * 2.0 + 0.6), 1.5)  # (the shader: lb × sqrt(lb))
	var hold: float = lerpf(1.0 - def.line_plane_hold, 1.0, smoothstep(def.sway_hold, def.sway_hold * 4.0, absf(u - def.plane)))
	return maxf(1.0 + (def.line_variation * sw + def.line_lobes * (lb - 0.3)) * hold, 0.15)


## The pulse's swell (radius ×) at s px along, at u (PulseDef's waves, capped round the plane as the
## shapes' are). since_big: seconds since the last big pulse (negative: none).
static func swell_at(s: float, u: float, t: float, since_big: float, def: InkTendrilDef, pulse: PulseDef) -> float:
	if pulse == null or pulse.swell <= 0.0:
		return 1.0
	var b: float = pulse.bump(s, t) + pulse.big_bump(s, since_big) * pulse.big_strength
	return minf(pulse.radius_scale(b), CoreInk.swell_cap(u, def, pulse))


## A Line2D for a section (section()): its width curve the shapes' radii, its gradient each point's
## normal (r, g) and radius over the widest (b) for the shader, its own material (u_range,
## half_most).
static func make_line(sec: Dictionary, def: InkTendrilDef, pulse: PulseDef) -> Line2D:
	var line: Line2D = Line2D.new()
	var pts: PackedVector2Array = sec.points
	var ws: PackedFloat32Array = sec.widths
	var uu: PackedFloat32Array = sec.u
	line.points = pts
	var most: float = 1.0
	for w: float in ws:
		most = maxf(most, w)
	line.width = most * 2.0 * def.line_size
	# (both are sampled by the share of the line's length: one point each per line point)
	var along: PackedFloat32Array = distances(pts)
	var length: float = along[along.size() - 1] if along.size() > 0 else 0.0
	var curve: Curve = Curve.new()
	curve.bake_resolution = clampi(pts.size() * 2, 32, 2048)
	var offsets: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	for i: int in pts.size():
		var x: float = along[i] / length if length > 0.0 else 0.0
		var h: float = ws[i] / most
		curve.add_point(Vector2(x, h), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
		var n: Vector2 = normal_at(pts, i)
		offsets.append(x)
		colors.append(Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, h, 1.0))
	line.width_curve = curve
	var g: Gradient = Gradient.new()
	g.offsets = offsets
	g.colors = colors
	line.gradient = g
	line.texture_mode = Line2D.LINE_TEXTURE_STRETCH  # (UV.x along, UV.y across: the shader needs both)
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.round_precision = 8
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_NONE
	line.antialiased = false
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	set_look(mat, def, pulse)
	if not uu.is_empty():
		mat.set_shader_parameter(&"u_range", Vector2(uu[0], uu[uu.size() - 1]))
	mat.set_shader_parameter(&"half_most", most * def.line_size)
	line.material = mat
	return line


## Distance along the points to each (0 at the first).
static func distances(pts: PackedVector2Array) -> PackedFloat32Array:
	var along: PackedFloat32Array = PackedFloat32Array()
	along.resize(pts.size())
	for i: int in range(1, pts.size()):
		along[i] = along[i - 1] + pts[i].distance_to(pts[i - 1])
	return along


## The side a Line2D puts its UV.y 0 edge on at point i: the direction's orthogonal (as Line2D
## builds it), averaged over the segments either side.
static func normal_at(pts: PackedVector2Array, i: int) -> Vector2:
	var n: int = pts.size()
	if n < 2:
		return Vector2.UP
	var a: Vector2 = (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector2.ZERO
	var b: Vector2 = (pts[i + 1] - pts[i]).normalized() if i < n - 1 else Vector2.ZERO
	var d: Vector2 = (a + b).normalized()
	if d == Vector2.ZERO:
		d = b if b != Vector2.ZERO else a
	return d.orthogonal()


static func set_look(mat: ShaderMaterial, def: InkTendrilDef, pulse: PulseDef) -> void:
	var back: Color = def.background
	mat.set_shader_parameter(&"ink", def.fill)
	mat.set_shader_parameter(&"faded_ink", def.fill.lerp(back, def.plane_fade))
	mat.set_shader_parameter(&"variation", def.line_variation)
	mat.set_shader_parameter(&"wave", def.line_wave)
	mat.set_shader_parameter(&"wave_speed", def.line_speed)
	mat.set_shader_parameter(&"lobes", def.line_lobes)
	mat.set_shader_parameter(&"plane_hold", def.line_plane_hold)
	mat.set_shader_parameter(&"swell_ease", def.swell_ease)
	mat.set_shader_parameter(&"plane", def.plane)
	mat.set_shader_parameter(&"front_parallax", def.front_parallax)
	mat.set_shader_parameter(&"root_fade", def.root_fade)
	mat.set_shader_parameter(&"fade_dot", def.fade_dot)
	mat.set_shader_parameter(&"fade_world", def.fade_world)
	mat.set_shader_parameter(&"break_speed", def.break_speed)
	mat.set_shader_parameter(&"break_time", def.break_time)
	mat.set_shader_parameter(&"sway_hold", def.sway_hold)
	mat.set_shader_parameter(&"heat_front", def.heat_front)
	mat.set_shader_parameter(&"heat_behind", def.heat_behind)
	InkTendril.set_pulse(mat, pulse)
