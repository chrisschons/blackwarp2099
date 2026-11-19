extends Label
## Top-left readout: FPS, bullets, enemies. F2: the bullet stress test (2,000 bullets at once).

const STRESS: int = 2000


func _process(_delta: float) -> void:
	var c: Combat = Combat.current
	if c == null:
		return
	var alive: int = c.enemies.filter(func(e: Enemy) -> bool: return e.alive()).size()
	text = "%d fps   bullets %d   enemies %d\nbullets: step %.1f ms, draw %.1f ms\nF2: fire %d bullets" % [
		Engine.get_frames_per_second(), c.bullets.count(), alive,
		c.bullets.step_usec / 1000.0, c.bullets.draw_usec / 1000.0, STRESS]


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F2:
		_stress()


## A burst in every direction, slow enough to stay on screen for a while.
func _stress() -> void:
	var c: Combat = Combat.current
	var def: ProjectileDef = load("res://content/projectiles/crystals.tres")
	for i: int in STRESS:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(40.0, 260.0)
		c.bullets.add(def, c.player.position, v)
