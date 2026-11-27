@tool
class_name TearDef
extends Resource
## A tear in reality's look (plans/oil-and-tears.md TR1; fx/tear.gdshader, areas/pieces/tear.gd):
## its shape (drifting balls, a ragged edge), the halftone print of its edge, the other side (fog,
## stars, sparkles) and its rim. content/tears/warp.tres is the Warp's. Also holds the shader's
## twins for tests.

@export_group("Shape")
## How many balls melt into it (1–8), how big each is and how far they drift (shares of the rect's
## half size), how fast.
@export_range(1, 8, 1) var blobs: int = 5
@export_range(0.05, 1, 0.01) var ball_radius: float = 0.3
## Each ball's shape: a regular polygon with this many sides (0: a circle), turned its own way and
## spinning slowly (radians a second; each ball its own direction).
@export_range(0, 12, 1) var sides: int = 7
## Sides per ball, in order (missing or 0: `sides`). [5, 5, 5, 7, 7]: three pentagons, two heptagons.
@export var ball_sides: PackedInt32Array = PackedInt32Array()
@export_range(0, 3, 0.01) var ball_spin: float = 0.15
## Now and then a few balls spin hard: every spin_burst_every s (± half), spin_burst_min..max of them
## spin up to spin_burst × one way, slow to a stop, spin up the other way and settle, over
## spin_burst_time s. spin_burst 1: never.
@export_range(1, 40, 0.5) var spin_burst: float = 10.0
@export_range(0.5, 30, 0.1, "suffix:s") var spin_burst_every: float = 4.0
@export_range(0.1, 10, 0.05, "suffix:s") var spin_burst_time: float = 4.0
@export_range(1, 8, 1) var spin_burst_min: int = 2
@export_range(1, 8, 1) var spin_burst_max: int = 4
## Each ball its own size: fixed differences (up to ± this share of ball_radius) and a slow swell and
## shrink (± this share, at this speed; each ball at its own rate and phase). 0: all the same.
@export_range(0, 1, 0.01) var size_spread: float = 0.45
@export_range(0, 1, 0.01) var size_pulse: float = 0.3
@export_range(0, 5, 0.05) var size_pulse_speed: float = 0.6
@export_range(0, 1, 0.01) var drift: float = 0.32
@export_range(0, 5, 0.05) var speed: float = 0.5
## The field level of its edge (higher: tighter) and how wide the dotted fringe is (× that level).
@export_range(0.1, 4, 0.05) var threshold: float = 1.0
@export_range(0.05, 4, 0.05) var edge_softness: float = 1.2
## The ragged edge: how much the field wobbles, how fine the wobble is, how fast it crawls.
@export_range(0, 1.5, 0.01) var wobble: float = 0.45
@export_range(0.2, 20, 0.1) var wobble_scale: float = 3.0
@export_range(0, 3, 0.01) var wobble_speed: float = 0.3

enum BreakStyle { STREAKS, LUMPS }

@export_group("Print")
## The dot grid (world px) and its angle.
@export_range(2, 40, 0.5, "suffix:px") var dot_size: float = 6.0
@export_range(0, 90, 1, "suffix:°") var angle: float = 45.0
## The fringe dots' colour.
@export var dot_color: Color = Color.BLACK
## Where the dots merge: a solid rim (its half width in field-level units: the field over the edge's
## level), then a solid inner ring this much further in, then the window.
@export_range(0, 1, 0.01) var rim_width: float = 0.1
@export var rim_color: Color = Color.BLACK
@export_range(0, 2, 0.01) var inner_width: float = 0.25
@export var inner_color: Color = Color.BLACK
## The inner ring moves more than the rest: its width pulses by this share at this speed, and
## crawls along the edge with its own faster noise (wobble: share of its width; scale: how fine).
@export_range(0, 2, 0.01) var inner_pulse: float = 0.6
@export_range(0, 10, 0.05) var inner_pulse_speed: float = 2.2
@export_range(0, 2, 0.01) var inner_wobble: float = 0.8
@export_range(0.2, 20, 0.1) var inner_wobble_scale: float = 4.0
## Bits of the inner ring break off into the window and drift inward, shrinking away within
## break_reach (field-level units; 0: none); how big they are (higher: smaller) and how fast.
@export_range(0, 4, 0.01) var break_reach: float = 0.9
## Streaks: brush strokes following the curve. Lumps: blobs drifting toward the middle.
@export var break_style: BreakStyle = BreakStyle.STREAKS
@export_range(0.5, 30, 0.1) var break_scale: float = 5.0
@export_range(0, 5, 0.05) var break_speed: float = 0.9

@export_group("The other side")
@export var fog_a: Color = Color(0.07, 0.04, 0.16)
@export var fog_b: Color = Color(0.36, 0.17, 0.46)
## Fog swirls per screen height, how fast they drift, flat tones (0: smooth).
@export_range(0.2, 20, 0.1) var fog_scale: float = 2.5
@export_range(0, 1, 0.005) var fog_speed: float = 0.03
@export_range(0, 8, 1) var fog_tones: int = 3
## Star layers (1–3; deeper ones smaller and slower) and how many per screen height.
@export_range(0, 3, 1) var star_layers: int = 3
@export_range(1, 60, 0.5) var star_density: float = 9.0
@export var star_cool: Color = Color(0.85, 0.92, 1.0)
@export var star_pink: Color = Color(1.0, 0.6, 0.85)
## How often the rare four-point sparkles flash.
@export_range(0, 5, 0.05) var sparkle_rate: float = 0.6
## The other side and the rim × this (past 1 for glow where the renderer keeps it).
@export_range(0, 4, 0.05) var brightness: float = 1.0

@export_group("Around it (TR2)")
## Bends what's behind it in a halo outside the edge (screen px; 0: off), out to halo_reach × the
## field level below its edge.
@export_range(0, 40, 0.5, "suffix:px") var halo: float = 0.0
@export_range(0.05, 1, 0.01) var halo_reach: float = 0.5
## The halo cuts falls and water away (it shows the screen from before they're drawn); a black border
## this thick (screen px) runs along its outer edge where it crosses them. 0: none.
@export_range(0, 40, 0.5, "suffix:px") var cut_border: float = 8.0
## Ink streaks inside the cut, radiating from the border and drawn in toward the tear: how much (0:
## none), how many around, how fast they're drawn in, how far in they reach (share of the halo).
@export_range(0, 1, 0.01) var cut_streaks: float = 0.7
@export_range(2, 60, 0.5) var cut_streak_count: float = 14.0
@export_range(0, 4, 0.05) var cut_streak_speed: float = 0.6
@export_range(0.05, 1, 0.01) var cut_streak_reach: float = 0.8
## Motes leaking out (an AmbientEffect it carries while open; empty: none).
@export var leak_effect: EffectDef
## A looping hum (a SoundDef id), heard within hum_range px, loudest at the tear.
@export var hum: StringName = &""
@export_range(0, 5000, 10, "suffix:px") var hum_range: float = 700.0
@export_range(0, 2, 0.01) var hum_volume: float = 0.8


## Its settings on a tear material (`quality`: Tear.quality, fewer star layers below 2).
func apply(m: ShaderMaterial, quality: int = 2) -> void:
	for n: String in ["blobs", "ball_radius", "sides", "size_spread", "size_pulse", "size_pulse_speed", "drift", "speed", "threshold", "edge_softness", "wobble", "wobble_scale",
			"wobble_speed", "dot_size", "angle", "dot_color", "rim_width", "rim_color", "inner_width", "inner_color", "inner_pulse", "inner_pulse_speed", "inner_wobble", "inner_wobble_scale", "break_reach", "break_scale", "break_speed", "break_style", "fog_a", "fog_b", "fog_scale",
			"fog_speed", "fog_tones", "star_layers", "star_density", "star_cool", "star_pink", "sparkle_rate",
			"brightness", "halo", "halo_reach", "cut_border", "cut_streaks", "cut_streak_count", "cut_streak_speed", "cut_streak_reach"]:
		m.set_shader_parameter(StringName(n), get(n))
	m.set_shader_parameter(&"star_layers", star_layers_for(star_layers, quality))


# ---------------- the shader's twins ----------------

## The field level the edge sits at for `open` (0..1): this tear's threshold at 1, higher below (only
## the balls' cores reach it), never reached at 0.
func threshold_for(open: float) -> float:
	return INF if open <= 0.0 else threshold / (open * open)


## 0 at the edge (field at thr), 1 well inside (field past thr × (1 + soft)).
static func inside_at(field: float, thr: float, soft: float) -> float:
	if is_inf(thr):
		return 0.0
	return smoothstep(thr, thr * (1.0 + soft), field)


## A fringe dot's radius (share of a cell) for `inside`: 0 outside, growing through the band, and past
## SOLID (the dots merge) well inside.
static func dot_radius(inside: float) -> float:
	return clampf(inside, 0.0, 1.0) * DOT_MAX

const DOT_MAX: float = 0.78
## Past this radius neighbouring dots touch diagonally (√2 / 2): the print is solid.
const SOLID: float = 0.7072


## What a pixel at field level q (field / the edge's level) shows: "dots" (fringe, outside the rim),
## "rim", "ring" (the inner one) or "window", for `soft` (edge_softness), `rim` and `inner` widths.
static func band_at(q: float, soft: float, rim: float, inner: float) -> String:
	var q_rim: float = 1.0 + soft * 0.92
	if q < q_rim - rim:
		return "dots"
	if q < q_rim + rim:
		return "rim"
	if q < q_rim + rim + inner:
		return "ring"
	return "window"


## The inner ring's width now: `base` × (1 + pulse × `s` + wobble × `n`), never below 0. `s` is the
## pulse's sine (−1..1), `n` the crawl noise (−1..1) at that point.
static func inner_width_now(base: float, pulse: float, wobble: float, s: float, n: float) -> float:
	return maxf(base * (1.0 + pulse * s + wobble * n), 0.0)


## The noise level a broken-off lump needs `u` field-level units inside the inner ring: lowest at
## the ring (lumps still joined to it), past 1 from `reach` on (none). Reach 0: none anywhere.
static func break_cut(u: float, reach: float) -> float:
	if reach <= 0.0:
		return INF
	return lerpf(0.42, 1.02, smoothstep(0.0, reach, u))


## A distance from a ball's centre whose level lines are regular n-gons turned by `rot` (the value is
## the circumradius of the polygon the point is on); n under 3: plain length (circles).
static func poly_len(d: Vector2, n: int, rot: float) -> float:
	var l: float = d.length()
	if n < 3:
		return l
	var seg: float = TAU / n
	var m: float = fposmod(atan2(d.y, d.x) + rot, seg) - seg * 0.5
	return l * cos(m) / cos(seg * 0.5)


## Ball k's sides.
func sides_of(k: int) -> int:
	return ball_sides[k] if k < ball_sides.size() and ball_sides[k] > 0 else sides


## A spin burst `u` (0..1) of the way through it: up one way (1 at about a quarter), slowing to 0 at
## the middle, up the other way (−1 at about three quarters), back to 0 at the end. Smooth.
static func burst_envelope(u: float) -> float:
	if u <= 0.0 or u >= 1.0:
		return 0.0
	return sin(TAU * u) * sin(PI * u) / BURST_PEAK

## The largest value of sin(2πu)·sin(πu) (so the burst's peaks are ±1).
const BURST_PEAK: float = 0.7698


## Ball k's spin now (radians a second): ball_spin in its own direction, pushed by a burst's
## envelope (−1..1) up to spin_burst × that way or the other.
func spin_of(k: int, envelope: float) -> float:
	var dir: float = -1.0 if OilFilmDef.hash12(Vector2(k, 5.2)) < 0.5 else 1.0
	return ball_spin * dir * (1.0 + (spin_burst - 1.0) * clampf(envelope, -1.0, 1.0))


## Ball k's starting turn.
static func start_rot(k: int) -> float:
	return OilFilmDef.hash12(Vector2(k, 11.9)) * TAU


## Which balls a burst spins up: `count` different ones out of `n`, picked with `rng`.
static func burst_pick(n: int, count: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var all: Array = range(n)
	for i: int in range(n - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: Variant = all[i]
		all[i] = all[j]
		all[j] = t
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in mini(count, n):
		out.append(all[i])
	return out


## Ball k's radius at time t (fx/tear.gdshaderinc field_at).
func ball_radius_at(k: int, t: float) -> float:
	var hk: float = OilFilmDef.hash12(Vector2(k, 7.1))
	var r: float = ball_radius * (1.0 + size_spread * (hk * 2.0 - 1.0)) \
		* (1.0 + size_pulse * sin(t * size_pulse_speed * (0.7 + 0.6 * OilFilmDef.hash12(Vector2(k, 3.3))) + k * 2.3))
	return maxf(r, 0.0)


## Where the other side is sampled for screen uv `uv` (0..1) on a screen `aspect` wide per high,
## with the parallax offset: screen heights, aspect-correct. The tear's own position plays no part.
static func other_side(uv: Vector2, aspect: float, parallax_offset: Vector2) -> Vector2:
	return Vector2(uv.x * aspect, uv.y) + parallax_offset


## How far what's behind is bent (screen px) at `field` outside an edge at `thr`: `halo` at the edge,
## falling to 0 at `reach` × thr. Off (halo 0): 0 everywhere.
static func halo_bend(field: float, thr: float, reach: float, halo_px: float) -> float:
	if halo_px <= 0.0 or is_inf(thr):
		return 0.0
	return halo_px * smoothstep(thr * reach, thr, field)


## A pixel `edge_px` screen px inside the halo's outer edge (negative: outside it) gets the black cut
## border when it's over a fall or water (`in_cut`) and within `border` px.
static func on_cut_border(edge_px: float, in_cut: bool, border: float) -> bool:
	return in_cut and edge_px >= 0.0 and edge_px < border


## The noise level an ink streak needs `u` of the way from the cut's border (0) to the tear's edge
## (1): lowest at the border (more ink for more `amount`), past 1 from `reach` on.
static func streak_cut(u: float, amount: float, reach: float) -> float:
	return lerpf(lerpf(0.85, 0.3, amount), 1.02, clampf(u / maxf(reach, 0.001), 0.0, 1.0))


## Star layers drawn at a quality (0 low, 1 medium, 2 high): high draws them all, each step down one
## fewer (at least one).
static func star_layers_for(layers: int, quality: int) -> int:
	if layers <= 0:
		return 0
	return clampi(layers - (2 - clampi(quality, 0, 2)), 1, layers)


## The hum's gain `dist` px from the tear, at `open` (0..1): 0 past the range, rising to volume × open
## at the tear.
func hum_gain(dist: float, open: float) -> float:
	if hum_range <= 0.0 or dist >= hum_range or open <= 0.0:
		return 0.0
	var u: float = 1.0 - maxf(dist, 0.0) / hum_range
	return u * u * hum_volume * clampf(open, 0.0, 1.0)
