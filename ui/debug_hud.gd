extends Label
## Top-left readout: FPS, bullets, enemies. F2: the bullet stress test (2,000 bullets at once).
## F6: the spark stress test (500 sparks at once).
## F1: show or hide this readout (hidden at start). Hitches (frames over 25 ms): HitchLog. F7: fill the Surge meter. F3: halftone on/off. F4: reset progress
## (level 1, no ink or scrap). Environment (debug builds): 1 the clock back to 1×, 2 faster (it runs
## through the day, no jumps), 3 / 4 the rain by hand a step softer / harder, 5 / 6 the
## wind, 0 rain and wind back to the weather, 9 the next weather now, 8 skip a phase, 7 weather 10×.
## The keys work while it's hidden. F10 (in the planet core, CoreField): the tendril crossings' outlines.

const STRESS: int = 2000
const SPARK_STRESS: int = 500
## F9 pokes the water under the player this hard (shift+F9 pulls it up).
const WATER_POKE: float = 12.0
## The 3 / 4 keys' rain step and the 5 / 6 keys' wind step.
const RAIN_STEP: float = 0.1
const WIND_STEP: float = 0.1


## Start hidden (F1 shows it).
@export var start_visible: bool = false


func _ready() -> void:
	visible = start_visible
	add_child(HitchLog.new())  # frames over 25 ms, with what happened in them (debug builds)


func _process(_delta: float) -> void:
	if not visible:  # (it searches the area for wave spawners: not every frame while hidden)
		return
	var c: Combat = Combat.current
	if c == null:
		return
	var alive: int = c.enemies.filter(func(e: Enemy) -> bool: return e.alive()).size()
	text = "%d fps   bullets %d   enemies %d\nbullets: step %.1f ms, draw %.1f ms\nF1: hide   F2: fire %d bullets   F3: halftone   F6: %d sparks" % [
		Engine.get_frames_per_second(), c.bullets.count(), alive,
		c.bullets.step_usec / 1000.0, c.bullets.draw_usec / 1000.0, STRESS, SPARK_STRESS]
	text += "\nhp %d / %d%s   LV %d  ink %d / %d   scrap %d   (F4: reset progress)" % [
		c.player.hp, c.player.max_hp, "   (god)" if Tune.god else "", Progress.level, Progress.ink,
		Progress.ink_to_next(Progress.level), Progress.scrap]
	text += "\ntime %02d:%02d  day %d  ×%s%s   (1 2: slower / faster)" % [int(WorldTime.hour()),
		int(fmod(WorldTime.hour(), 1.0) * 60.0), WorldTime.day(), str(WorldTime.speed), "   (held)" if WorldTime.held() else ""]
	var rain: Rain = Rain.first(get_tree())
	var here: Area = Area.current(c)
	if here != null:
		text += "\n%s   here %.2f   wind %.2f%s   (3 4 rain, 5 6 wind, 0 weather, 9 next, 8 skip phase, 7 ×10)" % [
			WorldWeather.describe(), here.rain_now(), WorldWeather.wind_level(),
			" (by hand)" if WorldWeather.debug_wind >= 0.0 else ""]
	if rain != null and rain.intensity > 0.0 and not rain.look.is_empty():
		text += "\n" + RainLook.describe(rain.look)
	if HitchLog.count > 0:
		text += "\nhitches %d   last: %s" % [HitchLog.count, HitchLog.last.substr(0, 160)]
	var room: Area = Area.current(c)
	var waves: Array[Node] = room.find_children("*", "WaveSpawner", true, false) if room != null else []
	if not waves.is_empty():  # (a stand-in until the wave HUD, W2)
		var w: WaveSpawner = waves[0]
		var state: String = "waiting" if w.waiting else ("clear" if w.all_clear else ("done" if w.done else ("on" if w.running else "delay")))
		text += "\nwave %s  %d s   alive %d / %d   kills %d   recycled %d   skipped %d" % [
			state, roundi(w.time), w.alive_count(), w.target, w.kills, w.recycled, w.skipped]
	var slot: SpecialSlot = c.player.special
	if slot != null:
		var bars: int = roundi(slot.charge * 10.0)
		text += "\nspecial  [%s%s] %s" % ["#".repeat(bars), "-".repeat(10 - bars),
			"FULL" if slot.charge >= 1.0 else ("ready" if slot.ready_count() > 0 else "cooling")]


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F2:
		_stress()
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F6 and Combat.current != null:
		var c: Combat = Combat.current
		c.fx.play(EffectDef.find(&"sparks"), { "at": c.player.position, "dir": Vector2.UP,
			"color": Color("#ffcf6a"), "count": SPARK_STRESS, "power": 2.0 })
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F9 and Combat.current != null:
		var at: Vector2 = Combat.current.player.position  # poke the water under the player
		var w: Water = Water.at(get_tree(), at.x)
		if w != null:
			w.poke(w.to_local(at).x, WATER_POKE * (-1.0 if k.shift_pressed else 1.0))
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F7:  # fill the Surge meter
		Run.surge = 1.0
	if k != null and k.pressed and OS.is_debug_build():
		_weather_key(k)
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F1:
		visible = not visible
		Occlusion.show_debug = visible  # (the occluders' quads and the characters' rects too)
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F4:
		Progress.reset()
		Progress.save_file()
		c_player_refresh()
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F3:
		var layer: CanvasLayer = owner.get_node_or_null("Halftone")
		if layer != null:
			layer.visible = not layer.visible


## The weather's debug keys.
func _weather_key(k: InputEventKey) -> void:
	match k.physical_keycode:
		KEY_1:  # the clock back to its normal pace
			WorldTime.speed = 1.0
		KEY_2:  # the clock faster
			if not k.echo:
				WorldTime.speed = WorldTime.stepped_speed(WorldTime.speed, 1)
		KEY_3, KEY_4:  # the rain by hand
			var now: float = WorldWeather.rain()
			WorldWeather.debug_rain = clampf(snappedf(now + RAIN_STEP * (1.0 if k.physical_keycode == KEY_4 else -1.0), 0.01), 0.0, 1.0)
		KEY_5, KEY_6:  # the wind by hand
			var w: float = WorldWeather.wind_level()
			WorldWeather.debug_wind = clampf(snappedf(w + WIND_STEP * (1.0 if k.physical_keycode == KEY_6 else -1.0), 0.01), 0.0, 1.0)
		KEY_0:
			WorldWeather.debug_rain = -1.0
			WorldWeather.debug_wind = -1.0
		KEY_9:
			if not k.echo:
				WorldWeather.debug_rain = -1.0
				WorldWeather.next_now()
		KEY_8:
			if not k.echo:
				WorldWeather.skip_phase()
		KEY_7:
			if not k.echo:
				WorldWeather.speed = 1.0 if WorldWeather.speed > 1.0 else 10.0


func c_player_refresh() -> void:
	var c: Combat = Combat.current
	if c != null:
		c.player.max_hp = Progress.max_hp_for(Progress.level)
		c.player.hp = mini(c.player.hp, c.player.max_hp)


## A burst in every direction, slow enough to stay on screen for a while.
func _stress() -> void:
	var c: Combat = Combat.current
	var def: ProjectileDef = load("res://content/projectiles/crystals.tres")
	for i: int in STRESS:
		var v: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(40.0, 260.0)
		c.bullets.add(def, c.player.position, v)
