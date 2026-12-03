@tool
class_name Water
extends Node2D
## A body of water (plans/complete/water.md). Its surface runs from `left` to `right` at `surface_y` (in
## its own space) and the body fills down `depth` px below it. The surface is a row of springs
## (SpringRow): pushes make waves that travel, bounce off both ends and die out. Drawn with
## fx/water.gdshader (bands and halftone with depth, what's behind seen bent, a light band under
## an ink surface line) and lit with its layer's look (Area.track_look). In the editor it draws at
## rest. Only the columns around the view step, and none while they're calm.

const SHADER: Shader = preload("res://fx/water.gdshader")
const GROUP: StringName = &"water"
## The springs step at this rate whatever the physics rate, so the tuning doesn't depend on it.
const STEP: float = 1.0 / 60.0
## Columns this far past the view's edges step too (waves leaving the view aren't cut off).
const MARGIN: float = 640.0
## Near rest: a column within this of rest (and slower than it) counts as calm.
const CALM: float = 0.05

@export_group("Surface")
@export var left: float = 0.0:
	set(v):
		left = v
		_rebuild()
@export var right: float = 1000.0:
	set(v):
		right = v
		_rebuild()
@export var surface_y: float = 0.0:
	set(v):
		surface_y = v
		_redraw()
## How far below the surface the body is drawn (take it past the bottom of the area).
@export_range(10, 4000, 1, "suffix:px") var depth: float = 300.0:
	set(v):
		depth = v
		_redraw()
## Off: scenery only (a far sea in a back layer): never in the water group or the area's waters,
## so swimming, splashes, shots, rain, particles and waterfall pools ignore it.
@export var interactive: bool = true:
	set(v):
		interactive = v
		notify_property_list_changed()

@export_group("Springs")
## Room between columns (smaller: smoother waves, more work).
@export_range(2, 64, 1, "suffix:px") var spacing: float = 8.0:
	set(v):
		spacing = v
		_rebuild()
## How it moves and how much things move it (springs, pushes, limits, chop): content/water/
## calm.tres (subtle water; also what it does with none) or goo.tres (the jelly).
@export var feel: WaterFeelDef:
	set(v):
		feel = v
		_tune()
## A small travelling wobble on top, so still water isn't dead flat (px; 0: flat).
@export_range(0, 20, 0.1, "suffix:px") var idle_wave: float = 1.5
@export_range(20, 2000, 1, "suffix:px") var idle_length: float = 260.0
@export_range(0, 10, 0.01) var idle_speed: float = 0.9

@export_group("Look")
@export var surface_color: Color = Color("#6ba8b3"):
	set(v):
		surface_color = v
		_look()
@export var deep_color: Color = Color("#122138"):
	set(v):
		deep_color = v
		_look()
## Fully deep this far below the surface.
@export_range(10, 2000, 1, "suffix:px") var deep_at: float = 240.0:
	set(v):
		deep_at = v
		_look()
## Tones from the surface colour to the deep colour, halftoned from one to the next.
@export_range(1, 6, 1) var bands: int = 3:
	set(v):
		bands = v
		_look()
## Flat bands with halftone fringes between them (the old look). Off: the tones blend smoothly,
## all halftone. Cel is always banded.
@export var banded: bool = false:
	set(v):
		banded = v
		_look()
## How far down (share of deep_at) the tone is halfway between surface and deep colour.
@export_range(0.01, 0.99, 0.01) var tone_center: float = 0.5:
	set(v):
		tone_center = v
		_look()
## Degrees the halftone dot grid is turned.
@export_range(0, 90, 1, "suffix:°") var halftone_angle: float = 0.0:
	set(v):
		halftone_angle = v
		_look()
## How far a slowly drifting noise field shifts the depth gradient (0: a plain gradient).
@export_range(0, 1, 0.01) var tone_noise: float = 0.25:
	set(v):
		tone_noise = v
		notify_property_list_changed()
		_look()
## Size of the noise's blobs (world px).
@export_range(20, 2000, 1, "suffix:px") var tone_noise_size: float = 220.0:
	set(v):
		tone_noise_size = v
		_look()
## How fast the noise drifts.
@export_range(0, 1, 0.005) var tone_noise_speed: float = 0.03:
	set(v):
		tone_noise_speed = v
		_look()
## Flat colour, cel shaded: hard-edged bands and foam line, no halftone fringe (under a flat
## waterfall, plans/waterfall.md WF2).
@export var cel: bool = false:
	set(v):
		cel = v
		notify_property_list_changed()
		_look()
@export_range(1, 30, 0.5, "suffix:px") var halftone_size: float = 6.0:
	set(v):
		halftone_size = v
		_look()
## How far what's behind the water is bent (screen px).
@export_range(0, 40, 0.5, "suffix:px") var refraction: float = 6.0:
	set(v):
		refraction = v
		_look()
## How much of what's behind shows through near the surface.
@export_range(0, 1, 0.01) var clear: float = 0.55:
	set(v):
		clear = v
		_look()
## and in the deep (keep some, so what's under water stays readable).
@export_range(0, 1, 0.01) var clear_deep: float = 0.35:
	set(v):
		clear_deep = v
		_look()
@export var foam_color: Color = Color("#c8ebe6"):
	set(v):
		foam_color = v
		_look()
@export_range(0, 40, 0.5, "suffix:px") var foam_width: float = 5.0:
	set(v):
		foam_width = v
		_look()
@export var ink_color: Color = Color.BLACK:
	set(v):
		ink_color = v
		_redraw()
## An oil film on top (plans/oil-and-tears.md OS1; content/oil/slick.tres): it covers the bands
## `film_amount` of the way at the surface, fading out `film_depth` px down. On the piece (not the
## feel) because the rest of the look lives here too. Empty: none.
@export var film: OilFilmDef:
	set(v):
		if film != null and film.changed.is_connected(_look):
			film.changed.disconnect(_look)
		film = v
		if film != null and not film.changed.is_connected(_look):
			film.changed.connect(_look)
		_look()
@export_range(0, 1, 0.01) var film_amount: float = 0.85:
	set(v):
		film_amount = v
		_look()
@export_range(1, 400, 1, "suffix:px") var film_depth: float = 40.0:
	set(v):
		film_depth = v
		_look()
## Stars and halftone like a fall's (its Stars and Halftone groups; content/falls/oil.tres for the oil
## pool), so the pool matches the fall pouring into it. Empty: none.
@export var space_from: FallDef:
	set(v):
		if space_from != null and space_from.changed.is_connected(_look):
			space_from.changed.disconnect(_look)
		space_from = v
		if space_from != null and not space_from.changed.is_connected(_look):
			space_from.changed.connect(_look)
		_look()
## How much the water's refraction bends the stars (0: straight; 1: as much as what's behind).
@export_range(0, 6, 0.05) var star_refract: float = 2.5:
	set(v):
		star_refract = v
		_look()

## Things under the surface are tinted toward this (the player, enemies; at full depth).
@export var under_tint: Color = Color("#a3cdd6")

@export_group("Splashes")
## Flying this close above the surface (px, under the body's bottom) leaves a spray trail.
@export_range(0, 300, 1, "suffix:px") var skim_height: float = 50.0
## and this fast along it.
@export_range(0, 2000, 10, "suffix:px/s") var skim_speed: float = 200.0
## Shots under water slow by this much a second (and are spent below 50 px/s); falling ones
## (bombs) sink toward sink_speed instead of falling.
@export_range(0, 10, 0.1) var shot_drag: float = 1.4
@export_range(0, 600, 5, "suffix:px/s") var sink_speed: float = 110.0

@export_group("Life")
## Lit lamps above the surface shimmer on it (a broken, rippling streak under each).
@export var reflections: bool = true

## Chop: the wind is sampled every this many columns.
const CHOP_SAMPLE: int = 8
## Lamp reflections: within this many of a lamp's radius above the surface; rows of dashes.
const REFLECT_REACH: float = 1.2
const REFLECT_ROWS: int = 8

## The most any one push gives a column (px per step).
const MAX_PUSH: float = 20.0
## The wake: only within this many px under the surface past a body's radius, only this fast.
const WAKE_BAND: float = 16.0
const WAKE_SPEED: float = 60.0
## Spray while skimming, this often.
const SPRAY_GAP: float = 0.035
## A body counts as in (or out) only this far past the surface, so waves lapping at something
## resting on it don't splash again and again.
const CROSS_BAND: float = 4.0
## The feel with none picked: calm.
static var _calm: WaterFeelDef
## A body that moved further than this in a step jumped (a spawn, a door): no splash.
const JUMP: float = 240.0
## How many water effects may play: splashes (droplets, ring and sound), bubbles (trails, bursts,
## pops) and drops (particles and drips meeting the surface), each up to `_BURST` at once and
## refilled at `_RATE` a second. Past that they're skipped; the waves still get every push.
const SPLASH_RATE: float = 8.0
const SPLASH_BURST: float = 4.0
const BUBBLE_RATE: float = 14.0
const BUBBLE_BURST: float = 6.0
const DROP_RATE: float = 8.0
const DROP_BURST: float = 3.0

var springs: SpringRow = SpringRow.new()
var _mat: ShaderMaterial
var _body: Node2D
var _ink: Node2D
var _area: Area
var _t: float = 0.0
var _acc: float = 0.0
## Scratch arrays for the body's mesh (kept between frames).
var _pts: PackedVector2Array = PackedVector2Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _cols: PackedColorArray = PackedColorArray()
var _idx: PackedInt32Array = PackedInt32Array()
var _top: PackedVector2Array = PackedVector2Array()
## Bodies near it: instance id → { prev, under, wake, spray } (crossings, wakes and skims).
var _bodies: Dictionary = {}
var splash_fx: FxBudget = FxBudget.new(SPLASH_RATE, SPLASH_BURST)
var bubble_fx: FxBudget = FxBudget.new(BUBBLE_RATE, BUBBLE_BURST)
var drop_fx: FxBudget = FxBudget.new(DROP_RATE, DROP_BURST)
var _skim: float = 0.0  ## the player's skim this step (0..1), for the skim loop
## Floaters riding it (each adds itself); blasts kick them.
var floaters: Array[Floater] = []
var _glints: Node2D  ## lamp reflections (drawn added, over the body)
var _lamps: Array = []  ## lamps that can reflect in it: [LampLight, ...]
var _lamps_t: float = 0.0
## The chop's height (px) every CHOP_SAMPLE columns, refreshed around the view each frame.
var _chop_amp: PackedFloat32Array = PackedFloat32Array()
var _chop_dir: float = 1.0
## (Tests.) Splashes from bodies crossing the surface.
var splashes: int = 0
## Drawn-only ripples (a waterfall landing): id → { x (own space), width, amp }. They never push
## the springs.
var _stirs: Dictionary = {}
var _stir_id: int = 0
var _churn: Vector3 = Vector3.ZERO  ## set_churn
## A stir's ripples: this long, travelling out this fast.
const STIR_LENGTH: float = 28.0
const STIR_SPEED: float = 7.0
## How much of each band is a halftone fringe (the shader's band_edge; 0 with cel).
const BAND_EDGE: float = 0.4


func _ready() -> void:
	fold_scale()
	if Engine.is_editor_hint():
		set_notify_transform(true)
	if interactive:
		add_to_group(GROUP)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# The body and the ink line are internal children: never saved, and the area's light
	# (Area.light_tree) leaves them alone, so the body keeps its own shader.
	# The body reads the screen (what's behind, bent). Effect groups (CanvasGroups: foam, splashes) use
	# the same back buffer, so a copy made right before the body keeps it the scene.
	var copy: BackBufferCopy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy, false, INTERNAL_MODE_FRONT)
	_body = Node2D.new()
	_body.material = _mat
	_body.draw.connect(_draw_body)
	add_child(_body, false, INTERNAL_MODE_FRONT)
	_glints = Node2D.new()
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glints.material = add
	_glints.draw.connect(_draw_glints)
	add_child(_glints, false, INTERNAL_MODE_FRONT)
	_ink = Node2D.new()
	_ink.draw.connect(_draw_ink)
	add_child(_ink, false, INTERNAL_MODE_FRONT)
	_rebuild()
	_look()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_process(false)
		return
	_area = Area.current(self)
	if _area != null:
		_area.track_look(_mat, self)
		if interactive and not _area.waters.has(self):
			_area.waters.append(self)


func _exit_tree() -> void:
	if _area != null and _mat != null:
		_area.untrack_look(_mat)
		_area.waters.erase(self)
	if not Engine.is_editor_hint() and _skim > 0.0:
		Sfx.hold(str(get_instance_id()), &"water_skim", false)


## Its box in its own space (the select box uses it: the node itself draws nothing to click).
func edit_rect() -> Rect2:
	return Rect2(left, surface_y, right - left, depth)


## Resizing (the select box): the box r in its own space becomes the surface and body. Scale is
## never used (it would stretch the look and not the water), see fold_scale.
func resize_to(r: Rect2) -> void:
	r = r.abs()
	left = r.position.x
	right = r.position.x + maxf(r.size.x, spacing * 2.0)
	surface_y = r.position.y
	depth = maxf(r.size.y, 10.0)


## The fields resize_to changes (the select box keeps them for undo).
func resize_fields() -> Array[StringName]:
	return [&"left", &"right", &"surface_y", &"depth"]


## A scale (an old scene, Godot's scale tool, the inspector) goes into the fields and back to 1, so
## what's drawn and what the water does stay the same box, and its look stays in real px.
func fold_scale() -> void:
	var k: Vector2 = scale.abs()  # a flip (-1) stays: only the size goes into the fields
	if k.is_equal_approx(Vector2.ONE) or is_zero_approx(k.x) or is_zero_approx(k.y):
		return
	var flip: Vector2 = scale.sign()
	var l: float = left * k.x
	var r: float = right * k.x
	var t: float = surface_y * k.y
	var b: float = (surface_y + depth) * k.y
	scale = flip
	left = minf(l, r)
	right = maxf(l, r)
	surface_y = minf(t, b)
	depth = maxf(absf(b - t), 10.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		fold_scale.call_deferred()


func columns() -> int:
	return springs.size()


## The room between columns as laid out (the given spacing, stretched so the last is at `right`).
func column_step() -> float:
	return (right - left) / maxf(columns() - 1, 1)


static func columns_for(width: float, step: float) -> int:
	return maxi(ceili(maxf(width, 0.0) / maxf(step, 1.0)) + 1, 2)


## The small idle wobble at x and time t (px, y down). 0 when amplitude is 0.
static func idle_at(x: float, t: float, amplitude: float, length: float, speed: float) -> float:
	if amplitude <= 0.0:
		return 0.0
	var k: float = TAU / maxf(length, 1.0)
	return amplitude * (0.6 * sin(x * k - t * speed) + 0.4 * sin(x * k * 2.3 + t * speed * 1.7))


## The feel in use (calm when none is picked).
func f() -> WaterFeelDef:
	if feel != null:
		return feel
	if _calm == null:
		_calm = WaterFeelDef.new()
	return _calm


## The surface's offset from rest at x (own space, y down): the springs, blended between the two
## nearest columns, plus the drawn-only idle wobble and wind chop.
func height_at(x: float) -> float:
	return springs.height_at_column((x - left) / column_step()) + _look_at(x)


## The drawn-only part of the surface at x: the idle wobble, the wind chop and any stirs.
func _look_at(x: float) -> float:
	var y: float = idle_at(x, _t, idle_wave, idle_length, idle_speed)
	for st: Dictionary in _stirs.values():
		y += stir_wave(x, _t, st.x, st.width, st.amp)
	if not _chop_amp.is_empty():
		var c: float = (x - left) / column_step() / CHOP_SAMPLE
		var i: int = clampi(floori(c), 0, _chop_amp.size() - 1)
		var amp: float = lerpf(_chop_amp[i], _chop_amp[mini(i + 1, _chop_amp.size() - 1)], c - i)
		if amp > 0.0:
			y += chop_wave(x, _t, amp, f().chop_length, _chop_dir)
	return y


## Adds drawn-only ripples centred on global x, `width` px wide, about `amp` px high (a waterfall
## landing). Returns an id for unstir(). The springs are never pushed.
func stir(gx: float, width: float, amp: float) -> int:
	_stir_id += 1
	_stirs[_stir_id] = { "x": local_x(gx), "width": width, "amp": amp }
	return _stir_id


func unstir(id: int) -> void:
	_stirs.erase(id)


## A stir's height at x, time t (px): ripples running out from cx, fading to 0 at width / 2.
static func stir_wave(x: float, t: float, cx: float, width: float, amp: float) -> float:
	var u: float = absf(x - cx) / maxf(width * 0.5, 1.0)
	if u >= 1.0 or amp == 0.0:
		return 0.0
	var bump: float = (1.0 - u * u) * (1.0 - u * u)
	return amp * bump * sin(absf(x - cx) * TAU / STIR_LENGTH - t * STIR_SPEED)


## The band value (0..1) the shader gives for f (1 at the surface, 0 deep) with `n` bands at
## halftone cell value r: with cel, only k / n (no fringe), whatever r is.
static func band_value(f: float, n: int, cel_on: bool, r: float, banded_on: bool = true) -> float:
	return LampLight.banded(f, float(n), band_edge(cel_on, banded_on), r)


## The shader's band_edge: 0 with cel (flat), BAND_EDGE banded, 1 smooth (all halftone, no flat bands).
static func band_edge(cel_on: bool, banded_on: bool) -> float:
	if cel_on:
		return 0.0
	return BAND_EDGE if banded_on else 1.0


## The depth gradient (the shader's water_depth_tone): 1 at the surface, 0 at t = 1 (deep_at),
## 0.5 at t = c, straight lines either side.
static func depth_tone(t: float, c: float) -> float:
	c = clampf(c, 0.01, 0.99)
	t = clampf(t, 0.0, 1.0)
	return 1.0 - (0.5 * t / c if t < c else 0.5 + 0.5 * (t - c) / (1.0 - c))


## The tone the shader halftones: the depth gradient f (1 at the surface) shifted by noise n
## (0..1, 0.5 shifts nothing) by up to ±k (the shader's water_tone).
static func tone(f: float, n: float, k: float) -> float:
	return clampf(f + (n - 0.5) * 2.0 * k, 0.0, 1.0)


## A churn on the film where a fall lands (global x, radius px, strength 0..1; strength 0: none).
## Drawn only.
func set_churn(gx: float, radius: float, strength: float) -> void:
	_churn = Vector3(gx, radius, strength)
	if _mat != null:
		_mat.set_shader_parameter(&"churn", _churn)


func churn() -> Vector3:
	return _churn


## How churned the film is `dist` px from where a fall lands (fx/oil.gdshaderinc oil_churn): full out
## to half the radius, 0 from the radius on.
static func churn_at(dist: float, radius: float, strength: float) -> float:
	if strength <= 0.0:
		return 0.0
	return strength * (1.0 - smoothstep(radius * 0.5, maxf(radius, 1.0), absf(dist)))


## How much film covers water `d` px below the surface (fx/water.gdshader water_film_share).
static func film_share(d: float, amount: float, depth_px: float) -> float:
	return clampf(amount, 0.0, 1.0) * (1.0 - smoothstep(0.0, maxf(depth_px, 1.0), d))


## The material the body draws with (tests).
func body_material() -> ShaderMaterial:
	return _mat


## The chop's drawn wave at x, time t: about `amp` px high, travelling the way dirx says (±1).
static func chop_wave(x: float, t: float, amp: float, length: float, dirx: float) -> float:
	var k: float = TAU / maxf(length, 1.0)
	return amp * (sin(x * k - t * 2.2 * dirx) + 0.5 * sin(x * k * 2.3 - t * 3.1 * dirx + 1.7)) / 1.5


## The surface's y at x (own space).
func surface_at(x: float) -> float:
	return surface_y + height_at(x)


## True when x (own space) is over this water.
func covers(x: float) -> bool:
	return x >= left and x <= right


## Pushes the surface down at x (own space; negative strength pulls it up): a debug poke.
func poke(x: float, strength: float) -> void:
	disturb(x, 24.0, strength)


## Pushes the columns under x (own space) by `strength` (px per step; positive: down), most at x
## and fading out over a soft bump `width` px wide. Everything that makes waves calls this.
func disturb(x: float, width: float, strength: float) -> void:
	var s: float = column_step()
	var k: float = f().interaction
	if k <= 0.0:
		return
	springs.push_bump((x - left) / s, maxf(width * 0.5 / s, 1.0), clampf(strength, -MAX_PUSH, MAX_PUSH) * k)


## How hard crossing the surface at vertical speed vy (px/s, down positive) pushes it: with the
## speed's sign (going in pushes down, coming out pulls up), bigger bodies harder, capped.
static func crossing_push(vy: float, radius: float, k: float = 0.02) -> float:
	return clampf(vy * k * clampf(radius / 16.0, 0.5, 2.0), -MAX_PUSH, MAX_PUSH)


## How big a crossing's splash is (an effect's power; 0: none), by vertical speed and size.
static func splash_power(speed: float, radius: float) -> float:
	if speed < 60.0:
		return 0.0
	return clampf(speed / 500.0 * clampf(radius / 16.0, 0.6, 1.6), 0.2, 2.0)


## Whether a body at y is in the water, given whether it was (surface s): it has to get
## CROSS_BAND past the surface to change.
static func crossed(was_under: bool, y: float, s: float) -> bool:
	return y > s - CROSS_BAND if was_under else y > s + CROSS_BAND


## True when a body (radius r) at y is just under the surface s: close enough to leave a wake.
static func wakes(y: float, s: float, r: float) -> bool:
	return y > s and y - s < r + WAKE_BAND


## True when y is above the surface `surface`, no more than `height` above it (y down).
static func skims(y: float, surface: float, height: float) -> bool:
	return y <= surface and y >= surface - height


## How far into the water y is, 0..1: 0 above the blend zone, 1 below it, straight through it
## (the zone is `blend` px tall, centred on the surface `s`; y down).
static func submerged(y: float, s: float, blend: float) -> float:
	if blend <= 0.0:
		return 1.0 if y > s else 0.0
	return clampf((y - s) / blend + 0.5, 0.0, 1.0)


## submerged() for global p in `area`'s water (0 with no water there).
static func submerged_in(area: Area, p: Vector2, blend: float) -> float:
	if area == null or area.waters.is_empty():
		return 0.0
	var w: Water = area.water_at(p.x)
	return submerged(p.y, w.surface_global(p.x), blend) if w != null else 0.0


## A mover's wanted velocity `target` at submersion k: slowed to `drag` of it and pushed up by
## `lift` px/s, both scaled by k (out of the water: target as is).
static func water_target(target: Vector2, k: float, drag: float, lift: float) -> Vector2:
	return target * lerpf(1.0, drag, k) + Vector2(0.0, -lift * k)


## Boost's speed factor at submersion k: water keeps `share` of its extra.
static func water_boost(boost: float, share: float, k: float) -> float:
	return lerpf(boost, 1.0 + (boost - 1.0) * share, k)


## Own-space x of global x.
func local_x(gx: float) -> float:
	var xf: Transform2D = global_transform if is_inside_tree() else transform
	return (xf.affine_inverse() * Vector2(gx, 0.0)).x


## True when the surface spans global x.
func spans(gx: float) -> bool:
	return covers(local_x(gx))


## The surface's global y at global x (NAN off the water).
func surface_global(gx: float) -> float:
	var x: float = local_x(gx)
	if not covers(x):
		return NAN
	var xf: Transform2D = global_transform if is_inside_tree() else transform
	return (xf * Vector2(x, surface_at(x))).y


## The surface's global y at rest (no waves) at global x (NAN off the water).
func rest_global(gx: float) -> float:
	var x: float = local_x(gx)
	if not covers(x):
		return NAN
	var xf: Transform2D = global_transform if is_inside_tree() else transform
	return (xf * Vector2(x, surface_y)).y


## True when global p is under the surface.
func is_below(p: Vector2) -> bool:
	var s: float = surface_global(p.x)
	return not is_nan(s) and p.y > s


## A splash at global `at` on the surface: droplets, a ring, a sound. Power 1: a body diving in.
func splash(at: Vector2, power: float, sound: bool = true) -> void:
	var c: Combat = Combat.current
	if c == null or power <= 0.0 or not splash_fx.take():
		return
	c.fx.play(EffectDef.find(&"splash"), { "at": at, "dir": Vector2.UP, "power": power,
		"count": roundi(6.0 + 12.0 * minf(power, 2.0)) })
	c.fx.play(EffectDef.find(&"splash-ring"), { "at": at, "power": power, "radius": 10.0 + 22.0 * power })
	if sound:
		Sfx.play(&"water_splash_big" if power >= 1.2 else &"water_splash", at, clampf(1.3 - power * 0.25, 0.7, 1.3))


## A shot crossing the surface (either way) at global p with velocity v: a splash and a push
## (`big`: a bomb or other falling shot, a bigger one).
func shot_cross(p: Vector2, v: Vector2, big: bool) -> void:
	var s: float = surface_global(p.x)
	if is_nan(s):
		return
	if big:
		disturb(local_x(p.x), 40.0, clampf(v.y * 0.01, -4.0, 8.0))
		splash(Vector2(p.x, s), 0.9)
	else:
		disturb(local_x(p.x), 16.0, clampf(v.y * 0.004, -2.0, 3.0))
		splash(Vector2(p.x, s), 0.3)


## A blast at global p (radius r): deep under water, a burst of bubbles; reaching the surface, a
## big push and a big splash.
func blast(p: Vector2, r: float) -> void:
	var s: float = surface_global(p.x)
	if is_nan(s) or p.y < s - r:
		return
	var c: Combat = Combat.current
	if p.y > s and c != null and bubble_fx.take(3.0):
		c.fx.play(EffectDef.find(&"bubble-burst"), { "at": p, "power": clampf(r / 80.0, 0.6, 2.0) })
	for f: Floater in floaters:  # floaters nearby get thrown
		var d: Vector2 = f.global_position - p
		if d.length() < r * 1.5:
			f.kick((d.normalized() if d != Vector2.ZERO else Vector2.UP) * 320.0 * (1.0 - d.length() / (r * 1.5)))
	if p.y > s + r:
		return
	var k: float = 1.0 - absf(p.y - s) / r
	disturb(local_x(p.x), r * 2.0, f().blast_push * k * clampf(r / 60.0, 0.5, 2.5))
	splash(Vector2(p.x, s), clampf(r / 45.0, 0.8, 3.0) * (0.4 + 0.6 * k))


## A particle (spark, shard, drip) reaching the surface at global `at` with velocity v: a tiny push,
## and a tiny splash for the first few each step.
func particle_hit(at: Vector2, v: Vector2) -> void:
	if f().small_push > 0.0:
		disturb(local_x(at.x), 10.0, clampf(v.y * 0.002, 0.1, 1.0) * f().small_push)
	if drop_fx.take():
		var c: Combat = Combat.current
		if c != null:
			c.fx.play(EffectDef.find(&"splash"), { "at": at, "dir": Vector2.UP, "power": 0.12, "count": 3 })
			c.fx.play(EffectDef.find(&"splash-ring"), { "at": at, "radius": 7.0, "power": 0.2 })


## A puff of `count` bubbles at global `at` (a shot or bomb under water), within the budget.
func bubbles(at: Vector2, count: int = 1) -> void:
	var c: Combat = Combat.current
	if c != null and bubble_fx.take():
		c.fx.play(EffectDef.find(&"bubble-trail"), { "at": at, "count": count })


## A bubble reaching the surface at global `at`: a tiny ring, within the budget (else it just goes).
func pop(at: Vector2) -> void:
	var c: Combat = Combat.current
	if c != null and bubble_fx.take(0.5):
		c.fx.play(EffectDef.find(&"splash-ring"), { "at": at, "radius": Fx.POP_RING, "power": 0.2 })


## The water whose surface covers global x, or null.
static func at(tree: SceneTree, global_x: float) -> Water:
	for n: Node in tree.get_nodes_in_group(GROUP):
		var w: Water = n as Water
		if w != null and w.covers(w.to_local(Vector2(global_x, 0.0)).x):
			return w
	return null


## The columns from..to (to exclusive) within the view, plus `pad` px each side.
func _view_columns(pad: float) -> Vector2i:
	var n: int = columns()
	if Engine.is_editor_hint() or not is_inside_tree():
		return Vector2i(0, n)
	var inv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var a: float = to_local(inv * Vector2.ZERO).x - pad
	var b: float = to_local(inv * vp).x + pad
	var s: float = column_step()
	return Vector2i(clampi(floori((a - left) / s), 0, n), clampi(ceili((b - left) / s) + 1, 0, n))


func _physics_process(delta: float) -> void:
	splash_fx.refill(delta)
	bubble_fx.refill(delta)
	drop_fx.refill(delta)
	_watch(delta)
	_acc = minf(_acc + delta, STEP * 4.0)
	if _acc < STEP:
		return
	_tune()  # (the feel can be changed while playing)
	var w: Vector2i = _view_columns(MARGIN)
	if springs.is_calm(CALM, w.x, w.y):
		springs.settle(w.x, w.y)
		_acc = 0.0
		return
	while _acc >= STEP:
		_acc -= STEP
		springs.step(w.x, w.y)


## The chop's wave height (px) for a wind of `wind_speed` px/s (0 with no wind; stronger gusts,
## more).
static func chop_amount(wind_speed: float, chop_px: float) -> float:
	return chop_px * maxf(wind_speed, 0.0) / 100.0


## The chop's height around the view (w: columns), from the wind where each sample is. Drawn
## only: it never touches the springs.
func _update_chop(w: Vector2i) -> void:
	var wind: Dictionary = _area.wind() if _area != null and f().chop > 0.0 else {}
	if wind.is_empty():
		_chop_amp = PackedFloat32Array()
		return
	var n: int = columns() / CHOP_SAMPLE + 2
	if _chop_amp.size() != n:
		_chop_amp.resize(n)
		_chop_amp.fill(0.0)
	_chop_dir = signf(cos(deg_to_rad(float(wind.direction))))
	var s: float = column_step() * CHOP_SAMPLE
	var t: float = Area.wind_clock()
	var xf: Transform2D = global_transform
	for j: int in range(maxi(w.x / CHOP_SAMPLE, 0), mini(w.y / CHOP_SAMPLE + 2, n)):
		var x: float = left + j * s
		_chop_amp[j] = chop_amount(Area.wind_from(wind, xf * Vector2(x, surface_y), t).length(), f().chop)


## The player and the enemies: crossing the surface (a push by their vertical speed and a
## splash), a wake while just under it, and a spray trail while skimming just above it.
func _watch(delta: float) -> void:
	var c: Combat = Combat.current
	if c == null or not interactive:
		return
	var seen: Dictionary = {}
	var skim: float = 0.0
	var skim_at: Vector2 = Vector2.ZERO
	if c.player != null and not c.player.dead:
		skim = _watch_one(c.player, c.player.radius(), delta, seen)
		skim_at = c.player.global_position
	for e: Enemy in c.enemies:
		if e.alive():
			_watch_one(e, e.def.radius, delta, seen)
	_bodies = seen
	if skim > 0.0 or _skim > 0.0:
		var key: String = str(get_instance_id())
		Sfx.hold(key, &"water_skim", skim > 0.0, skim_at)
		Sfx.hold_gain(key, 0.3 + 0.7 * skim)
	_skim = skim


## One body (radius r): returns how much it's skimming (0..1).
func _watch_one(n: Node2D, r: float, delta: float, seen: Dictionary) -> float:
	var p: Vector2 = n.global_position
	var s: float = surface_global(p.x)
	if is_nan(s):
		return 0.0
	var id: int = n.get_instance_id()
	var b: Dictionary = _bodies.get(id, { "prev": p, "under": p.y > s, "wake": 0.0, "spray": 0.0 })
	seen[id] = b
	var moved: Vector2 = p - (b.prev as Vector2)
	b.prev = p
	var under: bool = crossed(b.under, p.y, s)
	if moved.length() > JUMP:  # it jumped there: no splash
		b.under = under
		return 0.0
	var v: Vector2 = moved / maxf(delta, 0.0001)
	var x: float = local_x(p.x)
	var side: float = signf(v.x) if v.x != 0.0 else 1.0
	var c: Combat = Combat.current
	if under != b.under:
		b.under = under
		disturb(x, r * 2.5, crossing_push(v.y, r, f().cross_push))
		splashes += 1
		splash(Vector2(p.x, s), splash_power(absf(v.y), r))
		return 0.0
	if under:  # a wake, only just under the surface, now and then
		b.wake -= delta
		if wakes(p.y, s, r) and absf(v.x) > WAKE_SPEED and b.wake <= 0.0:
			b.wake = f().wake_gap
			var k: float = (1.0 - (p.y - s) / (r + WAKE_BAND)) * minf(absf(v.x) / 600.0, 1.0)
			disturb(x - side * r, r * 2.0, f().wake_push * k)
			if c != null:
				c.fx.play(EffectDef.find(&"wake"),
					{ "at": Vector2(p.x - side * r, s - 2.0), "dir": Vector2(-side * 0.3, -1.0), "power": k })
		return 0.0
	var reach: float = skim_height + r
	if not skims(p.y, s, reach) or absf(v.x) < skim_speed:
		return 0.0
	var skim: float = (1.0 - (s - p.y) / reach) * minf(absf(v.x) / (skim_speed * 3.0), 1.0)
	disturb(x, 48.0, f().skim_push * skim * delta * 60.0)
	b.spray -= delta
	if b.spray <= 0.0 and c != null:
		b.spray = SPRAY_GAP
		c.fx.play(EffectDef.find(&"spray"),
			{ "at": Vector2(p.x - side * r * 0.5, s - 2.0), "dir": Vector2(-side * 0.6, -1.0), "power": 0.4 + skim })
	return skim


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter(&"time", _t)
	_update_chop(_view_columns(spacing * CHOP_SAMPLE * 2.0))
	_redraw()
	if reflections and _area != null:
		_lamps_t -= delta
		if _lamps_t <= 0.0:  # (lamps can come and go; look again now and then)
			_lamps_t = 2.0
			_lamps = Lamps.of(_area)._lamps.duplicate()
		_glints.queue_redraw()


## Lamp reflections: under each lit lamp above the surface, rows of broken dashes that ripple,
## brightest and widest at the top, in the lamp's colour.
func _draw_glints() -> void:
	if not reflections or _area == null or _lamps.is_empty():
		return
	var glow: float = _area.glow_now()
	for l: LampLight in _lamps:
		if not is_instance_valid(l):
			continue
		var b: float = Lamps.brightness(l, glow)
		if b < 0.05:
			continue
		var lp: Vector2 = to_local(l.global_position)
		if not covers(lp.x):
			continue
		var above: float = surface_at(lp.x) - lp.y
		var reach: float = l.radius * REFLECT_REACH
		if above < 0.0 or above > reach:
			continue
		var near: float = 1.0 - 0.6 * above / reach
		var half: float = 18.0 + l.radius * 0.18 * near
		for r: int in REFLECT_ROWS:
			var u: float = float(r) / REFLECT_ROWS
			var y0: float = 4.0 + r * 5.0
			var hw: float = half * (1.0 - 0.55 * u)
			var wob: float = sin(_t * 2.1 + r * 1.3) * 3.0
			var c: Color = Color(l.color, minf(1.0, b) * 0.95 * near * (1.0 - 0.8 * u))
			var x: float = lp.x - hw
			var seg: int = 0
			while x < lp.x + hw:
				var on: float = sin(seg * 1.7 + _t * 3.0 + r * 2.1) + sin(seg * 0.63 - _t * 1.4 + r)
				if on > 0.2:
					var y: float = surface_at(x) + y0
					_glints.draw_line(Vector2(x + wob, y), Vector2(x + wob + 5.0, y), c, 3.0)
				x += 6.0
				seg += 1


func _rebuild() -> void:
	if not is_node_ready():
		return
	springs.resize(columns_for(right - left, spacing))
	_tune()
	_redraw()


func _tune() -> void:
	var fe: WaterFeelDef = f()
	springs.stiffness = fe.stiffness
	springs.damping = fe.damping
	springs.spread = fe.spread
	springs.passes = fe.passes
	springs.max_h = fe.max_height
	springs.max_v = fe.max_speed


func _look() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter(&"surface_color", surface_color)
	_mat.set_shader_parameter(&"deep_color", deep_color)
	_mat.set_shader_parameter(&"deep_at", deep_at)
	_mat.set_shader_parameter(&"bands", float(bands))
	_mat.set_shader_parameter(&"band_edge", band_edge(cel, banded))
	_mat.set_shader_parameter(&"tone_center", tone_center)
	_mat.set_shader_parameter(&"halftone_angle", halftone_angle)
	_mat.set_shader_parameter(&"tone_noise", tone_noise)
	_mat.set_shader_parameter(&"tone_noise_size", tone_noise_size)
	_mat.set_shader_parameter(&"tone_noise_speed", tone_noise_speed)
	_mat.set_shader_parameter(&"cel", cel)
	_mat.set_shader_parameter(&"halftone_size", halftone_size)
	_mat.set_shader_parameter(&"refraction", refraction)
	_mat.set_shader_parameter(&"clear", clear)
	_mat.set_shader_parameter(&"clear_deep", clear_deep)
	_mat.set_shader_parameter(&"foam_color", foam_color)
	_mat.set_shader_parameter(&"foam_width", foam_width)
	_mat.set_shader_parameter(&"film_on", film != null and film_amount > 0.0)
	if film != null:
		film.apply(_mat)
	_mat.set_shader_parameter(&"film_amount", film_amount)
	_mat.set_shader_parameter(&"film_depth", film_depth)
	_mat.set_shader_parameter(&"churn", _churn)
	_mat.set_shader_parameter(&"star_refract", star_refract)
	if space_from != null:
		space_from.apply_space(_mat)
	else:
		_mat.set_shader_parameter(&"stars", false)
		_mat.set_shader_parameter(&"dots", 0.0)
	_redraw()


func _redraw() -> void:
	if _body != null:
		_body.queue_redraw()
		_ink.queue_redraw()


## The surface points of columns w.x..w.y-1 into _top.
func _surface_points(w: Vector2i) -> void:
	var s: float = column_step()
	var m: int = w.y - w.x
	_top.resize(maxi(m, 0))
	for k: int in m:
		var i: int = w.x + k
		var x: float = left + i * s
		_top[k] = Vector2(x, surface_y + springs.h[i] + _look_at(x))


func _draw_body() -> void:
	var w: Vector2i = _view_columns(spacing * 2.0)
	if w.y - w.x < 2:
		return
	_surface_points(w)
	var m: int = _top.size()
	var bottom: float = surface_y + depth
	_pts.resize(m * 2)
	_uvs.resize(m * 2)
	if _cols.size() != m * 2:
		_cols.resize(m * 2)
		_cols.fill(Color.WHITE)
	for k: int in m:
		var p: Vector2 = _top[k]
		_pts[k * 2] = p
		_pts[k * 2 + 1] = Vector2(p.x, bottom)
		_uvs[k * 2] = Vector2(p.x, 0.0)
		_uvs[k * 2 + 1] = Vector2(p.x, bottom - p.y)
	if _idx.size() != (m - 1) * 6:
		_idx.resize((m - 1) * 6)
		for k: int in m - 1:
			var a: int = k * 2
			_idx[k * 6] = a
			_idx[k * 6 + 1] = a + 2
			_idx[k * 6 + 2] = a + 1
			_idx[k * 6 + 3] = a + 1
			_idx[k * 6 + 4] = a + 2
			_idx[k * 6 + 5] = a + 3
	RenderingServer.canvas_item_add_triangle_array(_body.get_canvas_item(), _idx, _pts, _cols, _uvs)


func _draw_ink() -> void:
	var w: Vector2i = _view_columns(spacing * 2.0)
	if w.y - w.x < 2:
		return
	_surface_points(w)
	var px: float = 1.0
	if not Engine.is_editor_hint():
		px = 1.0 / maxf(get_viewport().get_canvas_transform().get_scale().y * global_scale.y, 0.0001)
	_ink.draw_polyline(_top, ink_color, Area.OUTLINE_PX * px, true)


func _validate_property(property: Dictionary) -> void:
	var show: bool = true
	match property.name:
		&"banded", &"halftone_angle", &"halftone_size":
			show = not cel
		&"tone_noise_size", &"tone_noise_speed":
			show = tone_noise > 0.0
		&"skim_speed", &"shot_drag", &"sink_speed":
			show = interactive
	if not show:
		property.usage &= ~PROPERTY_USAGE_EDITOR
