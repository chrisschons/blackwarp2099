class_name CloudArt
extends RefCounted
## Painted clouds' maths (plans/cloud-art.md): GDScript twins of fx/cloud_art.gdshader, kept in
## step with it so the rules are testable (tests/test_cloud_art.gd).

## How far creep moves the tone's soft edges (Cloud.reshape: the slow breathing).
const BREATHE: float = 0.08


## The tone after the bias: shifts the soft edge, keeps 0 and 1 where they are.
static func tone_value(g: float, bias: float) -> float:
	return clampf(g + bias * 4.0 * g * (1.0 - g), 0.0, 1.0)


## Halftone: is a pixel with tone `t` and cell distance `r` (dot_r45: 0 at a dot's centre, 1 at
## the corner) inside its dot? Dots shrink as t fades; never transparency.
static func tone_cover(t: float, r: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return 1.0 if r < t else 0.0


## The underside's share at height `h` inside the art (0 bottom, 1 top): 1 below `under_h`, 0
## above `under_h` + `edge`, halftone between.
static func under_k(h: float, under_h: float, edge: float, r: float) -> float:
	if edge <= 0.0:
		return 1.0 if h < under_h else 0.0
	return 1.0 - tone_cover(clampf((h - under_h) / edge, 0.0, 1.0), r)


## One pixel's colour: body, tone over it (× tone_opacity), the underside over that, all × tint;
## then ink over it all. `colours`: body, tone, under, ink, optionally tint and tone_opacity.
static func compose(ink: float, tone: float, under: float, colours: Dictionary) -> Color:
	var c: Color = (colours.body as Color).lerp(colours.tone as Color, tone * float(colours.get("tone_opacity", 1.0)))
	c = c.lerp(colours.under as Color, under)
	c *= colours.get("tint", Color.WHITE) as Color
	c = c.lerp(colours.ink as Color, ink)
	c.a = 1.0
	return c


## A colour by the look's state: day × (1 − sunset − night) + sunset × `ks` + night × `kn` (kn is
## capped so the weights never pass 1).
static func state_mix(day: Color, sunset: Color, night: Color, ks: float, kn: float) -> Color:
	ks = clampf(ks, 0.0, 1.0)
	kn = clampf(kn, 0.0, 1.0 - ks)
	var c: Color = day * (1.0 - ks - kn) + sunset * ks + night * kn
	c.a = 1.0
	return c


## How much an edge with outward `normal` is lit by a light toward `to_light` (both unit).
static func rim_facing(normal: Vector2, to_light: Vector2) -> float:
	return smoothstep(0.05, 0.55, normal.dot(to_light))


## Which of a def's `n` images a seed shows.
static func pick_art(seed: int, n: int) -> int:
	if n <= 0:
		return -1
	return posmod(hash(seed * 7919 + 17), n)


## Does the image flip so its tail trails downwind (`wind_side` 1: the wind blows right)?
static func flip_for(art_tail: CloudDef.ArtTail, wind_side: int) -> bool:
	match art_tail:
		CloudDef.ArtTail.RIGHT:
			return wind_side < 0
		CloudDef.ArtTail.LEFT:
			return wind_side > 0
	return false


## The cloud's width in local px for an image.
static func art_width(def: CloudDef, tex: Texture2D) -> float:
	return float(tex.get_width()) * def.art_scale if tex != null else 0.0
