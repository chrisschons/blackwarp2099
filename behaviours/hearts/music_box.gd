@tool
class_name HeartMusicBoxBrain
extends HeartBrain
## The Music Box: bells round it ring a tune. Punch them in the same order. A wrong one, and it
## screeches and plays it again. Every right note turns the chamber upside down.

@export_range(3, 9, 1) var bells: int = 5
@export_range(100, 1500, 10, "suffix:px") var far: float = 610.0
## Notes in the first tune; one more each round.
@export_range(1, 12, 1) var notes: int = 3
@export_range(0.1, 3, 0.05, "suffix:s") var note_time: float = 0.62
## It plays the tune again when you've done nothing for this long.
@export_range(1, 60, 0.5, "suffix:s") var again_after: float = 7.0

const PITCH: Array[float] = [0.75, 0.84, 1.0, 1.12, 1.26, 1.5, 1.68, 2.0, 2.24]
const HUES: Array[Color] = [Color("#ff5a6e"), Color("#ffb43c"), Color("#7ee06a"), Color("#4fc3ff"), Color("#c38bff"),
	Color("#ff8ad8"), Color("#ffe36a"), Color("#5affc8"), Color("#ece4d0")]


## A tune: `count` of `of` bells, never the same twice running.
static func tune(count: int, of: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	while out.size() < count:
		var i: int = randi() % of
		if out.is_empty() or out[-1] != i:
			out.append(i)
	return out


func raise(h: Heart, _combat: Combat) -> void:
	h.need = notes + h.round_
	h.state.tune = tune(h.need, bells)
	h.state.lit = []
	h.state.hold = []
	for i: int in bells:
		h.state.lit.append(0.0)
		h.state.hold.append(0.0)
		h.piece(spot(h, i), 56.0, INF, _hit.bind(h, i))
	h.state.up = false
	h.area.shift(Vector2(0, 0.9))
	_play(h, 1.0)


func spot(h: Heart, i: int) -> Vector2:
	return h.around(-PI / 2.0 + TAU * i / bells, far)


## The tune, from the top, after `wait`.
func _play(h: Heart, wait: float) -> void:
	h.state.playing = -wait
	h.state.played = 0
	h.state.idle = 0.0


func playing(h: Heart) -> bool:
	return int(h.state.get("played", 0)) < h.need


func _ring(h: Heart, i: int, at: float = 0.0) -> void:
	h.state.lit[i] = 1.0
	Combat.current.fx.ring(spot(h, i), 95.0, HUES[i])
	Sfx.play(&"mw_tap", Vector2.INF, PITCH[i] + at, 6.0)


func shield(h: Heart, _combat: Combat, delta: float) -> void:
	for i: int in bells:
		h.state.lit[i] = maxf(0.0, float(h.state.lit[i]) - delta * 2.0)
		h.state.hold[i] = maxf(0.0, float(h.state.hold[i]) - delta)
	if playing(h):
		h.state.playing += delta
		if h.state.playing >= int(h.state.played) * note_time:
			_ring(h, (h.state.tune as PackedInt32Array)[h.state.played])
			h.state.played += 1
		return
	h.state.idle += delta
	if h.state.idle > again_after:
		_play(h, 0.0)


func _hit(part: EnemyPart, _dmg: float, _n: Vector2, source: HitSource, _status: bool, h: Heart, i: int) -> float:
	if source == null or not source.breaks_shields or h.phase != Heart.Phase.SHIELD or h.state.hold[i] > 0.0:
		return 0.0
	h.state.hold[i] = 0.45  # (one punch, one note)
	var combat: Combat = Combat.current
	if playing(h):  # you know it already: cut it short
		h.state.played = h.need
	h.state.idle = 0.0
	if (h.state.tune as PackedInt32Array)[h.done] == i:
		h.state.up = not h.state.up
		h.area.shift(Vector2(0, -1.15 if h.state.up else 1.15))
		_ring(h, i)
		h.bump(part.position, HUES[i])
	else:
		h.done = 0
		combat.fx.sparks(part.position, FoeKit.INK, 14, 1.4)
		combat.add_shake(7.0)
		h.wave(480.0, 3, 0.9)
		Sfx.play(&"enrage", part.position, 1.6)
		_play(h, 1.3)
	return 0.0


## Nothing points at the right bell: that's the puzzle.
func targets(_h: Heart) -> PackedVector2Array:
	return PackedVector2Array()


func draw_way(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD or not h.state.has("lit"):
		return
	for i: int in bells:
		var p: Vector2 = spot(h, i) - h.position
		var lit: float = h.state.lit[i]
		var c: Color = HUES[i]
		h.draw_line(p.normalized() * h.def.radius, p, FoeKit.INK, 12.0)
		h.draw_line(p.normalized() * h.def.radius, p, plate_color.lightened(0.2).lerp(c, lit), 5.0)
		var swing: float = 0.5 * lit * sin(t * 26.0) + 0.05 * sin(t * 1.5 + i)
		var r: float = 56.0 * (1.0 + 0.25 * lit)
		if lit > 0.0:
			h.draw_circle(p, r * 2.0, Color(c, 0.3 * lit))
		h.draw_set_transform(p, swing)
		FoeKit.disc(h, Vector2(0, r * 0.72), r * 0.24, FoeKit.CREAM, 5.0)
		FoeKit.poly(h, [Vector2(-0.28, -0.85) * r, Vector2(0.28, -0.85) * r, Vector2(0.62, -0.35) * r, Vector2(0.7, 0.3) * r, Vector2(1.0, 0.66) * r,
			Vector2(-1.0, 0.66) * r, Vector2(-0.7, 0.3) * r, Vector2(-0.62, -0.35) * r], c.darkened(0.42).lerp(c.lightened(0.45), lit), 6.0)
		h.draw_line(Vector2(-0.72, 0.36) * r, Vector2(0.72, 0.36) * r, c, 8.0)
		FoeKit.disc(h, Vector2(0, -r * 0.95), r * 0.17, c, 5.0)
		h.draw_set_transform(Vector2.ZERO)


func draw_mark(h: Heart, r: float, _t: float) -> void:
	var note: PackedVector2Array = HeartChunk.outline_of(HeartJunk.Kind.NOTE, r * 0.42)
	FoeKit.poly(h, note, FoeKit.CREAM, 6.0)
