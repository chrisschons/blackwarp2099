@tool
class_name RestSpot
extends Node2D
## An inn bed or a camp (plans/complete/light.md L4): Use rests until morning (from dusk or night) or until
## night (by day). The clock jumps, then you wake up here: the area is entered again through the
## usual fade, so everything set by the time (ActiveWhen, TimeRules, the look) is fresh.

const MORNING: float = 8.0
const NIGHT: float = 21.5
const RANGE: float = 90.0

## The entrance you wake up at (empty: the area's first).
@export var at: StringName
## What it looks like (drawn): a bed or a fire.
@export_enum("bed", "camp") var look: String = "bed":
	set(v):
		look = v
		queue_redraw()


func _enter_tree() -> void:
	add_to_group(&"usable")


## The hour you wake at, resting at hour `t`: morning after dusk or night, night after day.
static func wake_at(t: float) -> float:
	return NIGHT if ActiveWhen.inside(t, ActiveWhen.window(ActiveWhen.When.DAY)) else MORNING


func use_range() -> float:
	return RANGE


func prompt() -> String:
	return "Rest until night" if wake_at(WorldTime.hour()) == NIGHT else "Rest until morning"


func use() -> void:
	var a: Area = Area.current(self)
	if a == null:
		return
	WorldTime.forward_to(wake_at(WorldTime.hour()))
	Areas.go(a.id, at)


func _draw() -> void:
	if look == "camp":
		draw_colored_polygon(PackedVector2Array([Vector2(-18, 0), Vector2(0, -34), Vector2(18, 0)]), Color("#ff9a3c"))
		draw_line(Vector2(-24, 2), Vector2(24, 2), Fx.INK, 6.0)
	else:
		draw_rect(Rect2(-40, -22, 80, 22), Color("#6b4a7a"))
		draw_rect(Rect2(-40, -30, 22, 12), Color("#ece4d0"))
		draw_rect(Rect2(-40, -30, 80, 30), Fx.INK, false, 2.0)
