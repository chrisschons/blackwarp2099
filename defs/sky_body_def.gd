@tool
class_name SkyBodyDef
extends Resource
## The sun or a moon (plans/sky.md SK3). We look west, so each only sets: it comes over the top of
## the screen at `appear_hour`, slants down `path_x`, and touches the horizon at `set_hour` (each
## moved on by `drift_per_day` per day). The Backdrop draws it (fx/sky.gdshader) and, while it's up,
## it aims the area's rim light (SkyBody.aim). Placed by SkyBody.place.

enum Kind { SUN, MOON, SMALL_MOON }

@export var kind: Kind = Kind.SUN:
	set(v):
		kind = v
		notify_property_list_changed()
		emit_changed()
## Radius in px at view 540.
@export_range(2, 200, 0.5, "suffix:px") var size: float = 34.0:
	set(v):
		size = v
		emit_changed()
@export var color: Color = Color("#fff4c8"):
	set(v):
		color = v
		emit_changed()
## Its colour low on the horizon (the sun: red; the Moon: amber).
@export var low_color: Color = Color("#ff4a2a"):
	set(v):
		low_color = v
		emit_changed()
## The halo's colour (alpha: how strong) and reach past the disc (px at view 540).
@export var glow: Color = Color(1.0, 0.85, 0.55, 0.8):
	set(v):
		glow = v
		emit_changed()
@export_range(0, 400, 1, "suffix:px") var glow_size: float = 110.0:
	set(v):
		glow_size = v
		emit_changed()

@export_group("Path")
@export_range(0, 24, 0.05, "suffix:h") var appear_hour: float = 13.0:
	set(v):
		appear_hour = v
		emit_changed()
@export_range(0, 24, 0.05, "suffix:h") var set_hour: float = 18.75:
	set(v):
		set_hour = v
		emit_changed()
## Screen x (share of the width) where it comes over the top, and where it meets the horizon.
@export var path_x: Vector2 = Vector2(0.3, 0.62):
	set(v):
		path_x = v
		emit_changed()
## Hours its times move on each day (the Moon: about +0.8).
@export_range(-6, 6, 0.05, "suffix:h") var drift_per_day: float = 0.0:
	set(v):
		drift_per_day = v
		emit_changed()
## Hours it takes to fade in after appearing and out before setting (0: it pops).
@export_range(0, 4, 0.05, "suffix:h") var fade_hours: float = 0.75:
	set(v):
		fade_hours = v
		emit_changed()

@export_group("Phases")
## Days for one cycle of phases (0: always full, like the sun).
@export_range(0, 60, 0.1, "suffix:days") var phase_days: float = 0.0:
	set(v):
		phase_days = v
		notify_property_list_changed()
		emit_changed()
## Where in its cycle it is on day 0 (0 new, 0.5 full).
@export_range(0, 1, 0.01) var phase_offset: float = 0.5:
	set(v):
		phase_offset = v
		emit_changed()

@export_group("Look")
## A thin ink outline (px at view 540; 0: none).
@export_range(0, 6, 0.25, "suffix:px") var outline: float = 0.0:
	set(v):
		outline = v
		emit_changed()
## The small moon's bite: the angle it's taken from (degrees, 0 right, 90 down) and its size (share
## of the radius; 0: none).
@export_range(-180, 180, 1, "suffix:°") var bite_angle: float = -35.0:
	set(v):
		bite_angle = v
		emit_changed()
@export_range(0, 1, 0.01) var bite_size: float = 0.0:
	set(v):
		bite_size = v
		emit_changed()
## Small fragments trailing it (0–5).
@export_range(0, 5) var fragments: int = 0:
	set(v):
		fragments = v
		emit_changed()
## How faint it is by day (opacity when the sky has no stars; the sun: 1).
@export_range(0, 1, 0.01) var day_opacity: float = 1.0:
	set(v):
		day_opacity = v
		emit_changed()

@export_group("Light")
## The rim light it gives while up (× its phase for moons), and its colour.
@export_range(0, 2, 0.01) var light: float = 0.6:
	set(v):
		light = v
		emit_changed()
@export var light_color: Color = Color("#ffc27a"):
	set(v):
		light_color = v
		emit_changed()


func _validate_property(property: Dictionary) -> void:
	# Already-authored phase cycles still affect rim light, including on a sun.
	if kind == Kind.SUN and phase_days <= 0.0 and property.name == &"Phases":
		property.usage = PROPERTY_USAGE_NONE
	elif (property.name == &"phase_days" and kind == Kind.SUN and phase_days <= 0.0) \
			or (property.name == &"phase_offset" and phase_days <= 0.0):
		property.usage &= ~PROPERTY_USAGE_EDITOR
