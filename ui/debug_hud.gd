extends Label
## Top-left readout: FPS, bullets, enemies. F2: the bullet stress test (2,000 bullets at once).
## F3: halftone on/off.

const STRESS: int = 2000


func _process(_delta: float) -> void:
	var c: Combat = Combat.current
	if c == null:
		return
	var alive: int = c.enemies.filter(func(e: Enemy) -> bool: return e.alive()).size()
	text = "%d fps   bullets %d   enemies %d\nbullets: step %.1f ms, draw %.1f ms\nF2: fire %d bullets   F3: halftone" % [
		Engine.get_frames_per_second(), c.bullets.count(), alive,
		c.bullets.step_usec / 1000.0, c.bullets.draw_usec / 1000.0, STRESS]
	text += "\nhp %d / %d%s" % [c.player.hp, c.player.max_hp, "   (god)" if Tune.god else ""]
	var slot: SpecialSlot = c.player.special
	if slot != null:
		var bars: int = roundi(slot.charge * 10.0)
		text += "\nspecial  [%s%s] %s" % ["#".repeat(bars), "-".repeat(10 - bars),
			"FULL" if slot.charge >= 1.0 else ("ready" if slot.ready_count() > 0 else "cooling")]


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F2:
		_stress()
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F3:
		var layer: CanvasLayer = owner.get_node_or_null("Halftone")
		if layer != null:
			layer.visible = not layer.visible


## A burst in every direction, slow enough to stay on screen for a while.
func _stress() -> void:
	var c: Combat = Combat.current
	var def: ProjectileDef = load("res://content/projectiles/crystals.tres")
	for i: int in STRESS:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(40.0, 260.0)
		c.bullets.add(def, c.player.position, v)
