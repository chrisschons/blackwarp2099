@tool
class_name DungeonSpot
extends Node2D
## A place in a dungeon room where the run can put something (DungeonRoom fills them). Move them,
## add more or take some away. FOE: an enemy (or a pack); one that walks on terrain goes to the
## nearest surface. OFFER: a vault's relic (two). HEAL: the rest room's spring. BOSS: the guardian,
## and later the way out. HAZARD: something in the terrain that goes off (DungeonHazard); put it on the
## surface and turn it so its line points out of it. A run uses a few of them.

enum Kind { FOE, OFFER, HEAL, BOSS, HAZARD }

const COLORS: Dictionary = { Kind.FOE: Color("#ff5a3d"), Kind.OFFER: Color("#ffd447"), Kind.HEAL: Color("#6cb4dc"),
	Kind.BOSS: Color("#a66bff"), Kind.HAZARD: Color("#ff9d2e") }

@export var kind: Kind = Kind.FOE:
	set(v):
		kind = v
		queue_redraw()


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_circle(Vector2.ZERO, 12.0, Color(COLORS[kind], 0.4))
		draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 20, COLORS[kind], 2.0)
		if kind == Kind.HAZARD:
			draw_line(Vector2.ZERO, Vector2(0, -90), COLORS[kind], 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(16, 5), (Kind.keys()[kind] as String).to_lower(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLORS[kind])
