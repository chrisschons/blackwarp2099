class_name DungeonOffer
extends Node2D
## A weapon or summon floating where a dungeon's guardian died, or one you swapped out. Nothing is
## picked up by accident: come close to see what it does, Use to take it. With its slots full, the
## swap screen asks which one goes.

## It was taken. `dropped` is what was given up for it (null: nothing), `n` how many of it.
signal taken(offer: DungeonOffer, dropped: WeaponDef, n: int)

const RANGE: float = 85.0
const SIZE: float = 26.0
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#b9b2c9")

var weapon: WeaponDef
var copies: int = 1
## One of the boss's (they go together); off: one you put down.
var fresh: bool = true
var _t: float = 0.0
var _near: bool = false


func _ready() -> void:
	add_to_group(&"usable")
	add_to_group(Area.GLOW)
	z_index = 5
	_t = randf() * 6.0


func _process(delta: float) -> void:
	_t += delta
	var p: Player = Combat.current.player if Combat.current != null else null
	_near = p != null and p.global_position.distance_to(global_position) < RANGE
	queue_redraw()


func use_range() -> float:
	return RANGE


func prompt() -> String:
	match Run.would_take(weapon):
		Run.Took.STACKED:
			return "Stack"
		Run.Took.FULL:
			return "Swap"
	return "Take"


func use() -> void:
	if Run.take(weapon, copies) == Run.Took.FULL:
		SwapScreen.open(weapon, copies, func(old: WeaponDef) -> void:
			var n: int = Run.replace(old, weapon, copies)
			if n > 0:
				taken.emit(self, old, n))
	else:
		taken.emit(self, null, 0)


static func label(w: WeaponDef, n: int) -> String:
	return w.name if n <= 1 else "%s ×%d" % [w.name, n]


static func kind(w: WeaponDef) -> String:
	return "WEAPON" if w.slot == WeaponDef.Slot.PRIMARY else "SUMMON"


## What you'd have after taking it.
func _outcome() -> String:
	var had: int = Run.copies(weapon)
	match Run.would_take(weapon):
		Run.Took.STACKED:
			return "You have %d, you'd have %d" % [had, had + copies]
		Run.Took.FULL:
			return "Slots full: replaces one"
	return "Goes in a free slot"


func _draw() -> void:
	var color: Color = weapon.main_color()
	var at: Vector2 = Vector2(0.0, sin(_t * 2.0) * 5.0)
	draw_circle(at, SIZE * (1.7 + 0.1 * sin(_t * 3.0)), Color(color, 0.16))
	var pts: PackedVector2Array = []
	if weapon.slot == WeaponDef.Slot.PRIMARY:  # a weapon: a diamond; a summon: a round orb
		pts = [at + Vector2(0, -SIZE), at + Vector2(SIZE, 0), at + Vector2(0, SIZE), at + Vector2(-SIZE, 0)]
	else:
		for i: int in 28:
			pts.append(at + Vector2.from_angle(TAU * i / 28.0) * SIZE * 0.86)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, Fx.INK, 4.0, true)
	draw_circle(at + Vector2(-SIZE, -SIZE) * 0.28, SIZE * 0.17, Color(1, 1, 1, 0.75))
	_line(kind(weapon), 58.0, 11, DIM)
	_line(label(weapon, copies), 77.0, 17, CREAM)
	if _near:
		_line(_outcome(), 95.0, 12, DIM)


func _line(text: String, y: float, size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var x: float = -font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string_outline(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Fx.INK)
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
