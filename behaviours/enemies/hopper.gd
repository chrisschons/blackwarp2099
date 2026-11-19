@tool
class_name HopperBrain
extends EnemyBrain
## Sits on the ground; every so often hops toward you and fires at the top of the hop. Falls with
## its own gravity, lands on terrain, bonks off walls. (Port of enemies.js hopper.)

@export_range(0, 2000, 10, "suffix:px/s") var hop: float = 430.0
@export_range(0, 10, 0.05, "suffix:s") var every: float = 1.2
@export_range(0, 3000, 10, "suffix:px/s²") var gravity: float = 900.0
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 280.0
@export var shot: ProjectileDef


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var room: Room = combat.get_parent() as Room
	if room == null:
		return
	var solids: Solids = room.solids
	var r: float = e.def.radius
	var was: float = e.vel.y  # before gravity, to catch the top of the hop
	e.vel.y += gravity * delta
	e.position.x += e.vel.x * delta
	if solids.has_point_fast(e.position):  # bonk off walls
		e.position.x -= e.vel.x * delta
		e.vel.x *= -0.5
	e.position.y += e.vel.y * delta
	e.state.ground = false
	if e.vel.y >= 0.0 and solids.has_point_fast(e.position + Vector2(0, r + 2.0)):  # landed: settle on top
		for i: int in 30:
			if not solids.has_point_fast(e.position + Vector2(0, r)):
				break
			e.position.y -= 1.0
		e.state.ground = true
		e.vel.y = 0.0
	elif e.vel.y < 0.0 and solids.has_point_fast(e.position - Vector2(0, r)):  # bumped its head
		e.position.y -= e.vel.y * delta
		e.vel.y = 0.0
	var to: Vector2 = combat.player.position - e.position
	if e.state.ground:
		e.vel.x *= exp(-delta * 10.0)
		e.fire -= delta
		e.state.squash = maxf(0.0, e.state.get("squash", 0.0) - delta)
		if e.fire <= 0.0 and to.length() < sight and not e.confused():
			e.fire = every * (0.8 + randf() * 0.4)
			e.vel.y = -hop * (0.8 + randf() * 0.3)
			e.vel.x = signf(to.x) * minf(220.0, absf(to.x))
			e.state.shot_this_hop = false
			e.state.squash = 0.12
	if not e.state.ground and was < 0.0 and e.vel.y >= 0.0 and not e.state.get("shot_this_hop", true):
		e.state.shot_this_hop = true  # the top of the hop: fire at you
		if to.length() < sight:
			e.shoot(shot, to.normalized() * shot_speed)
	if e.position.y > room.size.y + 100.0:  # fell out: back home
		e.position = e.home
		e.vel = Vector2.ZERO
