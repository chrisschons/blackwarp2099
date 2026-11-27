@tool
class_name OilFilmDef
extends Resource
## An oil film's look (plans/oil-and-tears.md OS1): the rainbow film on oil, swirled and folded like
## marbled paper, drifting very slowly. fx/oil.gdshaderinc draws it (uniforms `film_*`, set by
## apply); this file also holds its GDScript twin (thickness, stepped, color_of) for tests.
## content/oil/slick.tres is the default look. Used by Water (`film`), OilSlick and FallDef (`film`).

## The colours the film fades to where it's thin, and its gold-brown band (fx/oil.gdshaderinc).
const INK: Color = Color(0.03, 0.025, 0.04)
const GOLD: Color = Color(0.55, 0.38, 0.13)

## Swirl size (world px per swirl).
@export_range(20, 2000, 1, "suffix:px") var scale: float = 220.0:
	set(v):
		scale = v
		emit_changed()
## How fast it drifts and folds (0.01–0.05; faster looks like boiling).
@export_range(0, 0.5, 0.001) var speed: float = 0.02:
	set(v):
		speed = v
		emit_changed()
## How much it folds (noise fed into the coordinates of noise).
@export_range(0, 6, 0.05) var warp: float = 1.6:
	set(v):
		warp = v
		emit_changed()
## Rainbow cycles across the film's thickness.
@export_range(0.2, 6, 0.05) var bands: float = 1.6:
	set(v):
		bands = v
		emit_changed()
## The palette's shift per channel: about (0, 0.15, 0.3) leans gold and magenta, (0, 0.33, 0.67)
## is the full rainbow.
@export var phase: Vector3 = Vector3(0.0, 0.15, 0.3):
	set(v):
		phase = v
		emit_changed()
## Film thinner than this (0..1) fades to near black.
@export_range(0, 1, 0.01) var dark: float = 0.3:
	set(v):
		dark = v
		emit_changed()
## How strong the gold-brown band just above the dark is.
@export_range(0, 1, 0.01) var gold: float = 0.6:
	set(v):
		gold = v
		emit_changed()
## Flat steps across the thickness (the house style; 0: smooth, for comparison).
@export_range(0, 12, 1) var tones: int = 5:
	set(v):
		tones = v
		emit_changed()
## > 1 makes it longer that way (streaky slicks).
@export var stretch: Vector2 = Vector2.ONE:
	set(v):
		stretch = v
		emit_changed()


## Its settings on any material that includes fx/oil.gdshaderinc.
func apply(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"film_scale", scale)
	m.set_shader_parameter(&"film_speed", speed)
	m.set_shader_parameter(&"film_warp", warp)
	m.set_shader_parameter(&"film_bands", bands)
	m.set_shader_parameter(&"film_phase", phase)
	m.set_shader_parameter(&"film_dark", dark)
	m.set_shader_parameter(&"film_gold", gold)
	m.set_shader_parameter(&"film_tones", tones)
	m.set_shader_parameter(&"film_stretch", stretch)


## The uniform names apply() sets (tests compare materials by these).
const UNIFORMS: PackedStringArray = ["film_scale", "film_speed", "film_warp", "film_bands", "film_phase",
	"film_dark", "film_gold", "film_tones", "film_stretch"]


# ---------------- the GDScript twin of fx/oil.gdshaderinc ----------------

static func _fract(x: float) -> float:
	return x - floorf(x)


static func hash12(p: Vector2) -> float:
	p = Vector2(_fract(p.x * 123.34), _fract(p.y * 456.21))
	var d: float = p.dot(p + Vector2(45.32, 45.32))
	p += Vector2(d, d)
	return _fract(p.x * p.y)


static func vnoise(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	return lerpf(lerpf(hash12(i), hash12(i + Vector2(1, 0)), f.x), lerpf(hash12(i + Vector2(0, 1)), hash12(i + Vector2(1, 1)), f.x), f.y)


static func fbm(p: Vector2) -> float:
	var v: float = 0.0
	var a: float = 0.5
	for i: int in 5:
		v += a * vnoise(p)
		p = p * 2.03 + Vector2(17.1, 17.1)
		a *= 0.5
	return v


## The film's thickness (0..1) at world point w, time t.
func thickness(w: Vector2, t: float) -> float:
	var st: Vector2 = Vector2(maxf(stretch.x, 0.01), maxf(stretch.y, 0.01))
	var p: Vector2 = w / (scale * st)
	var s: float = t * speed
	var q: Vector2 = Vector2(fbm(p + Vector2(0.0, s)), fbm(p + Vector2(5.2, 1.3) - Vector2(s, s) * 0.7))
	var r: Vector2 = Vector2(fbm(p + warp * q + Vector2(1.7, 9.2) + Vector2(s, s) * 1.3),
		fbm(p + warp * q + Vector2(8.3, 2.8) - Vector2(s, s) * 0.9))
	return clampf((fbm(p + warp * r) - 0.2) / 0.6, 0.0, 1.0)


## The thickness cut into `n` flat steps (the middle of each); n 0: as it is.
static func stepped(th: float, n: int) -> float:
	if n <= 0:
		return th
	return (minf(floorf(th * n), n - 1.0) + 0.5) / n


## The film's colour at thickness th.
func color_of(th: float) -> Color:
	th = stepped(th, tones)
	var c: Color = Color(
		(0.5 + 0.5 * cos(TAU * (th * bands + phase.x))) * 0.85,
		(0.5 + 0.5 * cos(TAU * (th * bands + phase.y))) * 0.85,
		(0.5 + 0.5 * cos(TAU * (th * bands + phase.z))) * 0.85)
	var g: float = gold * smoothstep(dark * 0.5, dark, th) * (1.0 - smoothstep(dark, dark + 0.2, th))
	c = c.lerp(GOLD, g)
	return INK.lerp(c, smoothstep(0.0, maxf(dark, 0.001), th))


## The film's colour at world point w, time t.
func film_at(w: Vector2, t: float) -> Color:
	return color_of(thickness(w, t))
