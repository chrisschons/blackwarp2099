class_name SkyBody
extends RefCounted
## Where the sun and moons are and the light they give (plans/sky.md SK3), plus the star rules the
## sky pass shares (SK5). Plain and static so the tests can check them. Screen uv: 0..1 across and
## down (y 0 the top of the screen). They only ever go down: we look west.


## The times a body comes over the top and meets the horizon on `day`: (appear, set), 0–24.
static func times(def: SkyBodyDef, day: int) -> Vector2:
	var drift: float = def.drift_per_day * float(day)
	return Vector2(fposmod(def.appear_hour + drift, 24.0), fposmod(def.set_hour + drift, 24.0))


## Where `def` is at `hour` on `day`, its path running down from screen height `top` to the horizon
## at `horizon`: { visible, uv, t } (t: 0 at the top, 1 at the horizon; the share of its way down).
## Wraps past midnight. Outside its appear–set window it isn't up (t past 1). `fade` (0–1) eases it
## in over `fade_hours` after it appears and out over the same before it sets.
static func place(def: SkyBodyDef, hour: float, day: int, horizon: float = 0.78, top: float = 0.0) -> Dictionary:
	# Pass n starts at n × (24 + drift) + appear hours from day 0's midnight; check the latest two.
	var period: float = 24.0 + def.drift_per_day
	var span: float = fposmod(def.set_hour - def.appear_hour, 24.0)
	if span <= 0.0:
		span = 24.0
	var abs_h: float = float(day) * 24.0 + hour
	var n: int = floori((abs_h - def.appear_hour) / maxf(period, 0.001))
	for k: int in [n, n - 1]:
		var since: float = abs_h - (float(k) * period + def.appear_hour)
		if since >= 0.0 and since <= span:
			var t: float = since / span
			var fade: float = fade_at(since, span, def.fade_hours)
			var uv: Vector2 = Vector2(lerpf(def.path_x.x, def.path_x.y, t), lerpf(top, horizon, t))
			return { "visible": true, "uv": uv, "t": t, "fade": fade }
	return { "visible": false, "uv": Vector2(def.path_x.y, horizon), "t": 2.0, "fade": 0.0 }


## How far faded in it is `since` hours after appearing, on a pass `span` hours long, fading over
## `hours` at each end (0: always 1).
static func fade_at(since: float, span: float, hours: float) -> float:
	if hours <= 0.0:
		return 1.0
	var f: float = minf(hours, span * 0.5)
	return smoothstep(0.0, f, since) * smoothstep(0.0, f, span - since)


## Its phase (0 new, 0.5 full) on `day` at `hour`. No phases: full.
static func phase(def: SkyBodyDef, day: int, hour: float = 0.0) -> float:
	if def.phase_days <= 0.0:
		return 0.5
	return fposmod((float(day) + hour / 24.0) / def.phase_days + def.phase_offset, 1.0)


## How much of the disc is lit at a phase: 0 new, 1 full.
static func lit_share(ph: float) -> float:
	return 0.5 - 0.5 * cos(ph * TAU)


## How much light it gives now (0 when not up): its light × its lit share, fading in the last
## stretch before it sets.
static func strength(def: SkyBodyDef, at: Dictionary, ph: float) -> float:
	if not at.visible:
		return 0.0
	var low: float = 1.0 - smoothstep(0.92, 1.0, float(at.t))
	return def.light * lit_share(ph) * low * float(at.get("fade", 1.0))


## The direction its light travels on screen: from the body toward the middle of the screen
## (degrees, 0 right, 90 down), aspect-correct.
static func light_dir(uv: Vector2, aspect: float) -> float:
	var d: Vector2 = (Vector2(0.5, 0.5) - uv) * Vector2(aspect, 1.0)
	if d.length() < 0.0001:
		return 90.0
	return rad_to_deg(d.angle())


## The brightest body up: { def, at, phase, strength } (empty: none up).
static func brightest(bodies: Array[SkyBodyDef], hour: float, day: int, horizon: float, top: float = 0.0) -> Dictionary:
	var best: Dictionary = {}
	for b: SkyBodyDef in bodies:
		if b == null:
			continue
		var at: Dictionary = place(b, hour, day, horizon, top)
		var ph: float = phase(b, day, hour)
		var s: float = strength(b, at, ph)
		if s > 0.0 and (best.is_empty() or s > float(best.strength)):
			best = { "def": b, "at": at, "phase": ph, "strength": s }
	return best


## The brightest body above the horizon for a reflection on the sea: like `brightest`, but without
## the dimming as it sets (a glitter path is strongest at sunset), its colour warming toward its low
## colour near the horizon; it fades in and out with the body (`fade_hours`). { uv, strength,
## color, radius, span, t } (radius: the disc's, a share of the screen height; span: the lit part's
## middle and half width across the disc, in radii (reflect_span); t: its share of the way down), or
## {} when none is up.
static func glint(bodies: Array[SkyBodyDef], hour: float, day: int, horizon: float, top: float = 0.0) -> Dictionary:
	var best: Dictionary = {}
	for b: SkyBodyDef in bodies:
		if b == null:
			continue
		var at: Dictionary = place(b, hour, day, horizon, top)
		if not at.visible:
			continue
		var lit: float = lit_share(phase(b, day, hour))
		var s: float = b.light * lit * float(at.fade) * reflect_k(lit)
		if s > 0.0 and (best.is_empty() or s > float(best.strength)):
			var low: float = smoothstep(0.6, 1.0, float(at.t))
			best = { "uv": at.uv, "strength": s, "color": disc_color(b, float(at.t)),
				"radius": b.size / 540.0, "span": reflect_span(b, float(at.t), phase(b, day, hour)),
				"t": float(at.t) }
	return best


## Below this lit share a body has no reflection (a thin crescent's looks odd).
const REFLECT_MIN_LIT: float = 0.25


## How much of its reflection shows at lit share `lit`: none below REFLECT_MIN_LIT, eased in just
## above it (phases change over days, so it never pops).
static func reflect_k(lit: float) -> float:
	return smoothstep(REFLECT_MIN_LIT, REFLECT_MIN_LIT + 0.08, lit)


## The part of its disc a reflection mirrors, across it: (middle, half width) in radii. The sun: all
## of it, a little wider as it squashes setting (fx/sky.gdshader). A moon: its lit part at its widest
## row (phase < 0.5 lit on the right from cos(phase), after full on the left), so a half moon's
## reflection is half as wide and under its lit half.
static func reflect_span(def: SkyBodyDef, t: float, ph: float) -> Vector2:
	if def.kind == SkyBodyDef.Kind.SUN or def.phase_days <= 0.0:
		var sq: float = smoothstep(0.88, 1.0, t)
		return Vector2(0.0, 1.0 + 0.08 * sq if def.kind == SkyBodyDef.Kind.SUN else 1.0)
	var c: float = cos(ph * TAU)
	var lo: float = c if ph < 0.5 else -1.0
	var hi: float = 1.0 if ph < 0.5 else -c
	return Vector2((lo + hi) * 0.5, maxf(0.0, (hi - lo) * 0.5))


## The colour its disc shows `t` of its way down (fx/sky.gdshader's twin): the sun warms, then
## reddens into its low colour near the horizon; a moon tints toward its low colour.
static func disc_color(def: SkyBodyDef, t: float) -> Color:
	var c: Color = def.color
	var lo: Color = def.low_color
	if def.kind == SkyBodyDef.Kind.SUN:
		var warm: Color = c.lerp(lo, 0.55) * Color(1.05, 0.95, 0.85)
		c = c.lerp(warm, smoothstep(0.45, 0.8, t))
		c = c.lerp(lo, smoothstep(0.8, 1.0, t))
	else:
		var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		c = c.lerp(lo * (0.6 + 0.4 * lum), smoothstep(0.55, 1.0, t) * 0.75)
	return Color(c, 1.0)


## `look` with its rim aimed by the brightest body up (applied after the day cycle, so the keys
## still set the overall light): the sun direction from the body toward the screen's middle, the
## strength at least the body's, the colour the body's (warmer as it sets). No body up: `look`.
static func aim(look: AtmosphereDef, bodies: Array[SkyBodyDef], hour: float, day: int, horizon: float,
		aspect: float, top: float = 0.0) -> AtmosphereDef:
	var b: Dictionary = brightest(bodies, hour, day, horizon, top)
	if b.is_empty():
		return look
	var def: SkyBodyDef = b.def
	var out: AtmosphereDef = look.duplicate()
	out.sun_direction = light_dir(b.at.uv, aspect)
	out.sun_strength = maxf(look.sun_strength, float(b.strength))
	out.sun_color = def.light_color.lerp(def.low_color, smoothstep(0.6, 1.0, float(b.at.t)) * 0.6)
	return out


## The shader's uniforms for up to 3 bodies (fx/sky.gdshader body_*).
static func uniforms(bodies: Array[SkyBodyDef], hour: float, day: int, horizon: float, night: float,
		top: float = 0.0) -> Dictionary:
	var pos: Array[Vector4] = []
	var col: Array[Vector4] = []
	var low: Array[Vector4] = []
	var glw: Array[Vector4] = []
	var info: Array[Vector4] = []
	var extra: Array[Vector4] = []
	var path: Array[Vector4] = []
	for i: int in 3:
		var b: SkyBodyDef = bodies[i] if i < bodies.size() else null
		var at: Dictionary = place(b, hour, day, horizon, top) if b != null else { "visible": false }
		if b == null or not at.visible:
			for a: Array in [pos, col, low, glw, info, extra, path]:
				a.append(Vector4.ZERO)
			continue
		var uv: Vector2 = at.uv
		pos.append(Vector4(uv.x, uv.y, b.size, float(b.kind) + 1.0))
		col.append(_v4(b.color))
		low.append(_v4(b.low_color))
		glw.append(_v4(b.glow))
		var opacity: float = lerpf(b.day_opacity, 1.0, clampf(night, 0.0, 1.0)) * float(at.get("fade", 1.0))
		info.append(Vector4(b.glow_size, phase(b, day, hour), float(at.t), opacity))
		extra.append(Vector4(deg_to_rad(b.bite_angle), b.bite_size, float(b.fragments), b.outline))
		var dir: Vector2 = Vector2((b.path_x.y - b.path_x.x) * 16.0 / 9.0, horizon - top).normalized()
		path.append(Vector4(dir.x, dir.y, 0.0, 0.0))
	return { "body_pos": pos, "body_color": col, "body_low": low, "body_glow": glw, "body_info": info,
		"body_extra": extra, "body_path": path }


static func _v4(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, c.a)


# ---------------- the stars (fx/sky.gdshader twins) ----------------

## The stars' strength at screen height `y` (0 top) for a sky strength `s`: 0 below the fade line
## (fade × s), rising toward the top.
static func star_at(y: float, s: float, fade: float) -> float:
	var line: float = fade * s
	if y >= line or s <= 0.0:
		return 0.0
	return s * clampf((line - y) / maxf(0.35 * fade, 0.001), 0.0, 1.0)


## Screen height `y` on a sky one screen tall that ends at `horizon` (1, the screen's bottom, without
## one), as the colour gradient does: what star_at takes, so the stars' fade rides the horizon.
static func sky_y(y: float, horizon: float) -> float:
	return y - horizon + 1.0


## Where the stars stop at strength `s`: the fade line.
static func star_line(s: float, fade: float) -> float:
	return fade * clampf(s, 0.0, 1.0)


## Fewer stars near a lit moon (`d` in moon widths, `lit` its lit share × opacity).
static func moon_thin(d: float, lit: float) -> float:
	return 1.0 - lit * 0.85 * (1.0 - smoothstep(1.5, 5.0, d))


## The silver lining on a cloud's rim `dist` from the brightest body (screen heights), its radius
## `r` (screen heights) and strength `s`: strongest at the body, 0 past seven radii
## (fx/cloud.gdshader).
static func silver(dist: float, r: float, s: float) -> float:
	return (1.0 - smoothstep(r, r * 7.0, dist)) * s * 1.6


## The horizon glow's alpha at screen height `y` (fx/sky.gdshader): a band `glow.a` strong just
## above the horizon, gone `height` above it; nothing below the horizon or at alpha 0.
static func glow_at(y: float, horizon: float, glow: Color, height: float) -> float:
	if y > horizon or glow.a <= 0.0:
		return 0.0
	var g: float = 1.0 - smoothstep(0.0, maxf(height, 0.001), horizon - y)
	return g * g * glow.a
