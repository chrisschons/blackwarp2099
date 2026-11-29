@tool
class_name PulseDef
extends Resource
## How the planet core's tendrils move (plans/planet-core.md PC4, PC9): a slow sway, waves travelling out
## from the core along each tendril (colour and/or swelling, each with its own strength: try them
## alone and together), and every so often a big pulse that rolls out stronger and kicks the
## tendrils aside for a few seconds. Read by CoreField.

@export_group("Sway")
## How far the tendrils wander (world px: a root most at its middle, the globe end and the crossing
## held; the front from the crossing out) and how long one slow swing takes (seconds).
@export_range(0, 1000, 1, "suffix:px") var sway: float = 110.0
@export_range(1, 120, 0.5, "suffix:s") var sway_period: float = 16.0

@export_group("Pulse")
## How fast the waves travel out from the core (world px a second along the tendril) and how far
## apart they are (px).
@export_range(0, 5000, 10, "suffix:px/s") var pulse_speed: float = 700.0
@export_range(100, 10000, 10, "suffix:px") var pulse_spacing: float = 1500.0
## How narrow a wave is (higher: a thinner bump).
@export_range(1, 40, 0.5) var sharpness: float = 8.0
## Colour: how far a wave brightens the body toward `hot` (0: off).
@export_range(0, 1, 0.01) var color: float = 0.55
@export var hot: Color = Color("#fff1a8")
## Size: how much a wave swells the tube (share of its radius; 0: off).
@export_range(0, 2, 0.01) var swell: float = 0.22
## Where a tube passes the play layer its swelling is capped to this (share of its radius), so a
## pulse can't trap the player.
@export_range(0, 1, 0.01) var max_crossing_swell: float = 0.12

@export_group("Big pulse")
## Every `big_every` seconds (± big_random of it) a big wave rolls out: big_speed px a second,
## big_width px wide, big_strength × the usual colour and swell.
@export_range(1, 300, 0.5, "suffix:s") var big_every: float = 24.0
@export_range(0, 1, 0.01) var big_random: float = 0.35
@export_range(0, 8000, 10, "suffix:px/s") var big_speed: float = 1700.0
@export_range(50, 5000, 10, "suffix:px") var big_width: float = 600.0
@export_range(0, 6, 0.05) var big_strength: float = 2.2
## The kick: the roots swing this far aside as the wave passes (world px at their middle; the
## front half as far at its tip) and ease back over big_ease seconds.
@export_range(0, 3000, 10, "suffix:px") var big_shift: float = 320.0
@export_range(0.1, 20, 0.1, "suffix:s") var big_ease: float = 4.0


## The wave's phase at distance `s` along a tendril (from the root) at time `t`: it grows outward,
## so a wave seen at s now is further out later.
func phase(s: float, t: float) -> float:
	return (s - t * pulse_speed) / pulse_spacing


## The regular waves' bump (0–1) at distance `s` at time `t`.
func bump(s: float, t: float) -> float:
	return pow(0.5 + 0.5 * cos(TAU * phase(s, t)), sharpness)


## The radius × this for a wave of strength `b` (bump + big bump × big_strength).
func radius_scale(b: float) -> float:
	return 1.0 + swell * b


## The big wave's bump (0–1) at distance `s`, `since` seconds after it started (negative: none).
func big_bump(s: float, since: float) -> float:
	if since < 0.0:
		return 0.0
	var d: float = (s - since * big_speed) / big_width
	return exp(-d * d)


## How far the kick has the tendrils aside (0–1) `since` seconds after the wave reached that point:
## a quick swing out, then an ease back.
func kick(since: float) -> float:
	if since <= 0.0:
		return 0.0
	if since < 0.6:
		return smoothstep(0.0, 0.6, since)
	return 1.0 - smoothstep(0.6, 0.6 + big_ease, since)


## Seconds to the next big pulse: big_every ± big_random of it.
func next_big(rng: RandomNumberGenerator) -> float:
	return big_every * (1.0 + rng.randf_range(-big_random, big_random))


## A sway offset (world px): `w` its weight (0 still, 1 full), `t` the time, `ph` its own phases.
func sway_at(w: float, t: float, ph: Vector2) -> Vector2:
	if w <= 0.0 or sway <= 0.0:
		return Vector2.ZERO
	var a: float = TAU * t / sway_period
	return Vector2(sin(a + ph.x) + 0.4 * sin(a * 2.3 + ph.y), cos(a * 0.83 + ph.y) + 0.4 * sin(a * 1.7 + ph.x)) * sway * w / 1.4
