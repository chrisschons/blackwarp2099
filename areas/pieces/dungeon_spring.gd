class_name DungeonSpring
extends Node2D
## The rest room's spring: fly into it hurt and it heals you fully, once a run. At full health it
## waits.

const REACH: float = 60.0
const COLOR: Color = Color("#6cb4dc")

var _t: float = 0.0


func _enter_tree() -> void:
	add_to_group(AtmosphereDef.GLOW)


func _physics_process(delta: float) -> void:
	_t += delta
	Redraw.once(self)
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or p.dead or DungeonRun.is_down() or p.hp >= p.max_hp:
		return
	if p.global_position.distance_to(global_position) < REACH:
		p.hp = p.max_hp
		DungeonRun.set_down()
		Sfx.play(&"level_up")
		Combat.current.fx.ink(global_position, Vector2.UP, COLOR, 24, 1.4)


func _draw() -> void:
	var used: bool = DungeonRun.is_down()
	var c: Color = Color(0.45, 0.45, 0.47) if used else COLOR
	var r: float = 20.0
	if not used:
		for i: int in 3:
			var k: float = fposmod(_t * 0.4 + i / 3.0, 1.0)
			draw_arc(Vector2.ZERO, r + k * 34.0, 0.0, TAU, 40, Color(c, 0.5 * (1.0 - k)), 2.0, true)
	draw_circle(Vector2.ZERO, r + 2.5, Fx.INK)
	draw_circle(Vector2.ZERO, r, c)
	for box: Rect2 in [Rect2(-3.5, -11, 7, 22), Rect2(-11, -3.5, 22, 7)]:
		draw_rect(box, Color("#ece4d0") if not used else Color(0.6, 0.6, 0.62))
