class_name WarpAnomaly
extends Node2D
## A hole in the world that ink left closed on itself tears open (the Scribe's line). It opens, drags you
## toward its middle for a few seconds, and its middle hurts; then it shuts.
##   WarpAnomaly.open(enemy, loop)

const OPENS: float = 0.6
const SHUTS: float = 0.4
const INK_EDGE: Color = Color("#efe6ff")
const DEEP: Color = Color("#1a0b2e")
const GLOW: Color = Color("#8a4dff")

## From opening to shut.
var life: float = 4.6
## Drags you this fast at its middle, half that at `reach`.
var pull: float = 235.0
var reach: float = 420.0
## Hurts you within this.
var core: float = 40.0
var _loop: PackedVector2Array = []  ## round its middle
var _t: float = 0.0


## Opens one inside `loop` (world points). It joins at the end of the frame.
static func open(from: Enemy, loop: PackedVector2Array) -> WarpAnomaly:
	var a: WarpAnomaly = WarpAnomaly.new()
	a.position = middle(loop)
	var out: float = 0.0
	for p: Vector2 in loop:
		a._loop.append(p - a.position)
		out += p.distance_to(a.position) / loop.size()
	a.core = clampf(out * 0.42, 26.0, 70.0)
	a.reach = out + 330.0
	a.z_index = -1
	from.get_parent().add_child.call_deferred(a)
	return a


static func middle(loop: PackedVector2Array) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in loop:
		sum += p
	return sum / maxf(1.0, loop.size())


## Twice the area inside a loop, whichever way round it goes, halved.
static func area(loop: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in loop.size():
		sum += loop[i].cross(loop[(i + 1) % loop.size()])
	return absf(sum) * 0.5


## How open it is, 0 to 1.
func opened() -> float:
	return smoothstep(0.0, OPENS, _t) * (1.0 - smoothstep(life - SHUTS, life, _t))


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	if _t == 0.0:
		Sfx.play(&"tear", position)
		combat.add_shake(5.0)
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()
	var k: float = opened()
	FoeKit.suck(combat, position, pull, reach, k, delta)
	if k > 0.7 and combat.player.position.distance_to(position) < core * k + combat.player.radius() * 0.5:
		var away: Vector2 = combat.player.position - position
		combat.hurt_player(away.normalized() if away.length() > 0.5 else Vector2.UP)


func _draw() -> void:
	var k: float = opened()
	if k <= 0.01:
		return
	for i: int in 26:  # what's being dragged in
		var u: float = fposmod(i * 0.618 + _t * 0.75, 1.0)
		var a: float = i * 2.4 + u * 2.2
		var from: float = lerpf(reach * 0.85, core, u)
		var fade: float = sin(u * PI) * k
		draw_line(Vector2.from_angle(a) * from, Vector2.from_angle(a - 0.1) * (from + 22.0 + 26.0 * u), Color(FoeKit.INK, fade * 0.85), 5.0)
		draw_line(Vector2.from_angle(a) * from, Vector2.from_angle(a - 0.1) * (from + 22.0 + 26.0 * u), Color(GLOW, fade), 2.0)
	var pts: PackedVector2Array = []  # the loop you were lured into drawing, swallowed into a round hole
	var n: int = 40
	var round_: float = core * 2.1
	for i: int in n + 1:
		var a: float = TAU * i / n
		pts.append(Vector2.from_angle(a) * round_ * k * (1.0 + 0.08 * sin(a * 5.0 + _t * 9.0) + 0.05 * sin(a * 8.0 - _t * 13.0)))
	if _t < OPENS * 1.4:
		var gone: float = smoothstep(0.0, OPENS * 1.4, _t)
		var line: PackedVector2Array = []
		for p: Vector2 in _loop:
			line.append(p.lerp(p.normalized() * round_, gone))
		line.append(line[0])
		draw_polyline(line, INK_EDGE, 14.0)
		draw_polyline(line, FoeKit.INK, 10.0)
	draw_colored_polygon(pts.slice(0, n), DEEP)
	draw_polyline(pts, FoeKit.INK, 12.0)
	draw_polyline(pts, GLOW, 5.0)
	for arm: int in 3:  # it turns
		var swirl: PackedVector2Array = []
		for i: int in 12:
			var u: float = i / 11.0
			swirl.append(Vector2.from_angle(TAU * arm / 3.0 - _t * 5.0 + u * 2.6) * round_ * k * lerpf(0.92, 0.3, u))
		draw_polyline(swirl, GLOW.lerp(FoeKit.INK, 0.35), 5.0)
	draw_circle(Vector2.ZERO, core * k + 3.0, INK_EDGE)
	draw_circle(Vector2.ZERO, core * k, Color.BLACK)
