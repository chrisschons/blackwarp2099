class_name FoeBlast
extends Node2D
## A flat blast from an enemy that goes off: a disc with a dark edge that opens into a ring. It hurts
## once, as it starts: the player, other enemies, or both.

const LIFE: float = 0.32
## Full size by this share of its life; the ring thins out over the rest.
const GROWN: float = 0.3

var radius: float = 120.0
var color: Color = Color("#ff8a2a")
var hurts_player: bool = true
## To enemies within it (0: none).
var foe_damage: float = 0.0
var _t: float = 0.0


## Sets one off at `at` (in `from`'s parent). It joins at the end of the frame.
static func burst(from: Enemy, at: Vector2, radius_: float, color_: Color, player: bool, foe_damage_: float) -> FoeBlast:
	var b: FoeBlast = FoeBlast.new()
	b.position = at
	b.radius = radius_
	b.color = color_
	b.hurts_player = player
	b.foe_damage = foe_damage_
	b.z_index = 1
	from.get_parent().add_child.call_deferred(b)
	return b


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	if _t == 0.0:
		_go(combat)
	_t += delta
	if _t >= LIFE:
		queue_free()
	queue_redraw()


func _go(combat: Combat) -> void:
	combat.add_shake(5.0)
	Sfx.play(&"heavy_shockwave", position)
	var to: Vector2 = combat.player.position - position
	if hurts_player and to.length() < radius + combat.player.radius() * 0.6:
		combat.hurt_player(to.normalized() if to.length() > 0.5 else Vector2.UP)
	if foe_damage <= 0.0:
		return
	for e: Enemy in combat.enemies.duplicate():
		if is_instance_valid(e) and e.is_foe() and e.alive() and e.touches(position, radius):
			combat.damage_enemy(e, foe_damage, (e.position - position).normalized(), 200.0)


func _draw() -> void:
	var k: float = _t / LIFE
	var r: float = radius * ease(clampf(k / GROWN, 0.05, 1.0), 0.4)
	if k < GROWN:
		draw_circle(Vector2.ZERO, r + 3.0, FoeKit.INK)
		draw_circle(Vector2.ZERO, r - 2.0, color)
		draw_circle(Vector2.ZERO, r * 0.6, Color.WHITE)
		return
	var w: float = radius * 0.4 * (1.0 - (k - GROWN) / (1.0 - GROWN))
	draw_arc(Vector2.ZERO, r - w * 0.5, 0.0, TAU, 40, FoeKit.INK, w + 6.0)
	draw_arc(Vector2.ZERO, r - w * 0.5, 0.0, TAU, 40, color, w)
