class_name Breakable
extends Enemy
## Something in a dungeon room to break (BreakableDef; plans/dungeons.md, "Breakables"): an Enemy, so
## every weapon, blast and super works on it, but it never moves or hurts you, and nothing counts it as
## one: not the room's fight, its waves, homing shots (while there's an enemy to go for) or kill relics.
## Its up (−Y) points out of the terrain. DungeonRoom puts them in; DungeonRun remembers the broken ones.

signal broke

const CLAY: Color = Color("#6d6a74")
const SHADE: Color = Color("#45434c")
const FUSE: float = 0.12  ## a fire pot goes off this long after it breaks, so rows of them ripple

var _shown_hurt: bool = false


func is_foe() -> bool:
	return false


func _ready() -> void:
	home = position
	respawns = false
	drops = false
	z_index = -1  # (behind the terrain: its foot is set in it)
	_spawn()
	if Combat.current != null:
		Combat.current.enemies.append(self)


func kind_def() -> BreakableDef:
	return def as BreakableDef


func _physics_process(delta: float) -> void:
	if Combat.frozen() or not alive():
		return
	if not statuses.is_empty():
		_tick_statuses(delta, Combat.current)
		if not alive():
			return
	flash = maxf(0.0, flash - delta)
	wobble = wobble * exp(-delta * 14.0) if wobble > 0.05 else 0.0
	var hurt: bool = flash > 0.0 or wobble > 0.0 or not statuses.is_empty()
	if hurt or _shown_hurt:  # (once more after, to settle)
		Redraw.once(self)
	_shown_hurt = hurt


## Broken by a hit going `n`: its drops, a little of the super's meter (not from a super: those don't
## pay for the next one), and a blast if it has one.
func smash(n: Vector2, source: HitSource) -> void:
	var combat: Combat = Combat.current
	var d: BreakableDef = kind_def()
	statuses.clear()
	dead = INF
	broke.emit()
	combat.pickups.drop(position, d.ink, Combat.scrap_of(d.scrap, source) if Tune.scrap_drops else 0)
	if source == null or not source.from_super:
		combat.surge.fill(d.meter)
	var up: Vector2 = Vector2.UP.rotated(rotation)
	combat.fx.play(EffectDef.find(&"debris"), { "at": position, "dir": (up + n).normalized() if up + n != Vector2.ZERO else up, "power": 0.9, "count": 7 })
	combat.fx.ink(position, n, Fx.INK if d.kind == BreakableDef.Kind.SAC else d.color, 10, 1.2)
	combat.add_shake(1.5)
	Sfx.play(&"ice_shatter" if d.kind == BreakableDef.Kind.CRYSTALS else &"mace_hit", position, randf_range(0.9, 1.15), -4.0)
	if d.blast_radius > 0.0:
		var at: Vector2 = position
		combat.after(FUSE, func() -> void:
			combat.explode(at, d.blast_radius, d.blast_damage * Combat.damage_scale(), d.color, null, true))
	queue_free()


func die() -> void:  # (whatever ends it without a hit)
	statuses.clear()
	dead = INF
	broke.emit()
	queue_free()


# ---------------- drawing (up is −Y, the surface at +Y) ----------------

func _draw() -> void:
	if def == null:
		return
	var d: BreakableDef = kind_def()
	var t: float = Combat.current.t if Combat.current != null else 0.0
	draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
	var r: float = d.radius
	match d.kind:
		BreakableDef.Kind.URN:
			_draw_urn(r, d.color)
		BreakableDef.Kind.CRYSTALS:
			_draw_crystals(r, d.color)
		BreakableDef.Kind.SAC:
			_draw_sac(r, d.color)
		BreakableDef.Kind.POD:
			_draw_pod(r, d.color, d.hang)
		BreakableDef.Kind.FIRE_POT:
			_draw_fire_pot(r, d.color)
	if hp < max_hp:
		_draw_cracks(r)
	draw_set_transform(Vector2.ZERO)
	_draw_statuses(t)


func _paint(c: Color) -> Color:
	return Color.WHITE if flash > 0.0 else _tinted(c)


func _shape(pts: PackedVector2Array, c: Color, line: float = 3.0) -> void:
	draw_colored_polygon(pts, _paint(c))
	pts.append(pts[0])
	draw_polyline(pts, Fx.INK, line)


## A pot's outline: `side` lists (half width, height) from the bottom up, × r.
static func turned(side: PackedVector2Array, r: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	for p: Vector2 in side:
		pts.append(Vector2(p.x, p.y) * r)
	for i: int in range(side.size() - 1, -1, -1):
		pts.append(Vector2(-side[i].x, side[i].y) * r)
	return pts


func _draw_urn(r: float, c: Color) -> void:
	_shape(turned([Vector2(0.45, 1.0), Vector2(0.9, 0.35), Vector2(0.95, -0.1), Vector2(0.7, -0.55), Vector2(0.38, -0.75), Vector2(0.4, -0.95), Vector2(0.6, -1.1)], r), CLAY)
	draw_line(Vector2(-0.88, 0.1) * r, Vector2(0.88, 0.1) * r, _paint(c), r * 0.2)  # a painted band
	draw_line(Vector2(-0.58, -1.1) * r, Vector2(0.58, -1.1) * r, Fx.INK, 5.0)


func _draw_crystals(r: float, c: Color) -> void:
	for s: Array in [[-0.62, 0.8, 0.26], [0.66, 0.95, 0.27], [-0.18, 1.75, 0.34], [0.28, 1.35, 0.28]]:  # angle, length, width
		var up: Vector2 = Vector2.UP.rotated(s[0])
		var side: Vector2 = up.orthogonal() * float(s[2]) * r
		var foot: Vector2 = Vector2(float(s[0]) * 0.5, 0.95) * r
		var tip: Vector2 = foot + up * float(s[1]) * r
		var neck: Vector2 = foot + up * float(s[1]) * r * 0.7
		_shape([foot - side, neck - side, tip, neck + side, foot + side], c, 2.5)
		draw_colored_polygon([foot, neck, tip, neck + side * 0.9, foot + side * 0.9], Color(Fx.INK, 0.28))


func _draw_sac(r: float, c: Color) -> void:
	_shape(turned([Vector2(0.8, 1.0), Vector2(0.98, 0.45), Vector2(0.95, -0.1), Vector2(0.72, -0.6), Vector2(0.35, -0.92), Vector2(0.1, -1.0)], r), Color("#1b1924"))
	for s: float in [-1.0, 1.0]:  # veins, and a wet shine
		draw_polyline([Vector2(s * 0.62, 0.9) * r, Vector2(s * 0.68, 0.2) * r, Vector2(s * 0.4, -0.45) * r], _paint(c), 2.5)
	draw_arc(Vector2(-0.1, -0.15) * r, r * 0.55, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.75), 3.0)


func _draw_pod(r: float, c: Color, hang: float) -> void:
	draw_line(Vector2(0, r * 0.9), Vector2(0, r * 0.85 + hang + 8.0), Fx.INK, 4.0)
	_shape(turned([Vector2(0.15, 1.05), Vector2(0.62, 0.6), Vector2(0.9, 0.0), Vector2(0.7, -0.6), Vector2(0.12, -1.15)], r), SHADE)
	_shape(turned([Vector2(0.3, 0.45), Vector2(0.5, 0.0), Vector2(0.3, -0.5)], r), c, 2.0)  # what's in it shows


func _draw_fire_pot(r: float, c: Color) -> void:
	_shape(turned([Vector2(0.6, 1.0), Vector2(0.95, 0.6), Vector2(0.95, -0.35), Vector2(0.6, -0.75), Vector2(0.45, -0.95)], r), SHADE)
	for i: int in 3:  # stripes: this one blows
		var x: float = (i - 1) * 0.55
		draw_colored_polygon([Vector2(x - 0.25, 0.38) * r, Vector2(x - 0.02, 0.38) * r, Vector2(x + 0.25, -0.18) * r, Vector2(x + 0.02, -0.18) * r], _paint(c))
	_shape([Vector2(-0.28, -0.92) * r, Vector2(-0.12, -1.3) * r, Vector2(0.06, -1.65) * r, Vector2(0.24, -1.25) * r, Vector2(0.3, -0.92) * r], c, 2.0)


func _draw_cracks(r: float) -> void:
	var gone: float = 1.0 - hp / max_hp
	for i: int in 1 + floori(gone * 3.0):
		var a: float = -PI / 2.0 + (i - 1) * 1.9
		var out: Vector2 = Vector2.from_angle(a) * r
		draw_polyline([Vector2.ZERO, out * 0.4 + out.orthogonal() * 0.16, out * 0.8], Fx.INK, 3.0)
