extends CanvasLayer
## The HUD (autoload `Hud`), top-left, drawn like the JS (combat.js drawHud, abilities.js
## drawLoadoutHud, progress.js drawProgressHud): health diamonds; level, ink bar and scrap; the
## loadout (PRIMARY, SPECIAL with its charge pips, HEAVY); the Surge meter. Shows whenever a room
## with a player is running and the room's `show_hud` is on. Also holds the level banner.

const X: float = 16.0
const Y: float = 16.0
const TEAL: Color = Color("#35e0c0")
const PAPER: Color = Color("#ece4d0")
const FAINT: Color = Color(0.925, 0.894, 0.816, 0.15)
const LABEL: Color = Color(0.925, 0.894, 0.816, 0.5)
const SCRAP: Color = Color("#c4582f")
const SURGE: Color = Color("#a66bff")
const INK: Color = Color("#0b0a12")
const PEACE: Color = Color("#9fe0a8")
const FONT_SIZE: int = 13
const BAR_W: float = 120.0

## The boss bar: its width (share of the screen, at most BOSS_W_MAX), height, gap from the bottom.
const BOSS_W: float = 0.5
const BOSS_W_MAX: float = 720.0
const BOSS_H: float = 16.0
const BOSS_BOTTOM: float = 44.0
const BOSS_FONT: int = 18

var _canvas: Control
var _font: Font
var _boss_lag: Dictionary[int, float] = {}  ## Enemy instance ID → the bar's trailing fraction.


func _ready() -> void:
	layer = 4
	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)
	add_child(load("res://ui/banner.gd").new())


func _process(_delta: float) -> void:
	var c: Combat = Combat.current
	var room: Area = c.get_parent() as Area if c != null else null
	visible = c != null and c.player != null and (room == null or room.show_hud)
	if visible:
		_canvas.queue_redraw()
	for id: int in _boss_lag.keys():  # the white bit catches up
		var e: Enemy = instance_from_id(id) as Enemy
		if e == null:
			_boss_lag.erase(id)
		else:
			var k: float = maxf(e.hp, 0.0) / e.max_hp
			var trailing: float = _boss_lag[id]
			_boss_lag[id] = k if k > trailing else move_toward(trailing, k, _delta * 0.6)


func _draw_hud() -> void:
	if Combat.current == null or Combat.current.player == null:
		return
	var p: Player = Combat.current.player
	var y: float = Y
	# Health
	for i: int in p.max_hp:
		var x: float = X + i * 20.0
		var pts: PackedVector2Array = [Vector2(x + 8, y), Vector2(x + 16, y + 8), Vector2(x + 8, y + 16), Vector2(x, y + 8)]
		_canvas.draw_colored_polygon(pts, TEAL if i < p.hp else FAINT)
		pts.append(pts[0])
		_canvas.draw_polyline(pts, INK, 2.0)
	y += 26.0
	# Level, ink toward the next, scrap
	var need: int = Progress.ink_to_next(Progress.level)
	_text(Vector2(X, y + 10), "LV %d" % Progress.level, PAPER)
	_bar(Vector2(X + 44, y + 2), BAR_W, 8.0, float(Progress.ink) / need, TEAL)
	_text(Vector2(X + 44 + BAR_W + 12, y + 10), "SCRAP %d" % Progress.scrap, SCRAP)
	y += 22.0
	# Loadout
	if p.primary != null:
		_row(y, "PRIMARY", _names(p.primary.list()))
		y += 18.0
	var special: SpecialSlot = p.special
	if special != null:
		var ws: Array[WeaponDef] = special.list()
		var end_x: float = _row(y, "SPECIAL", _names(ws), special.ready_count() == 0 and special.charge == 0.0)
		var lit: int = roundi(special.charge * special.charge_limit())
		var col: Color = ws[0].main_color() if not ws.is_empty() and ws[0] != null else PAPER
		for i: int in special.charge_limit():  # as many as you can charge to
			var r: Rect2 = Rect2(end_x + 8.0 + i * 9.0, y + 3.0, 7.0, 9.0)
			_canvas.draw_rect(r, col if i < lit else FAINT)
			_canvas.draw_rect(r, INK, false, 1.0)
		y += 18.0
	if p.heavy != null and p.heavy.def() != null:
		_row(y, "HEAVY", p.heavy.def().name)
		y += 18.0
	# Relics carried
	var names: PackedStringArray = []
	for id: StringName in Run.relics:
		var r: RelicDef = RelicDef.find(id)
		if r != null and Run.relics[id] > 0:
			names.append(r.name if Run.relics[id] == 1 else "%s ×%d" % [r.name, Run.relics[id]])
	if not names.is_empty():
		_row(y, "RELICS", "  ".join(names))
		y += 18.0
	# Surge: the meter; "R" when it's ready; draining while it runs
	# (or the super's, with its name: SuperRecipe)
	var recipe: SuperRecipe = SuperRecipe.held() if not Run.surging else null
	_text(Vector2(X, y + 10), "SURGE" if recipe == null else "SUPER", LABEL)
	var full: bool = Run.surge >= 1.0 and not Run.surging
	var col: Color = SURGE if not full or int(Time.get_ticks_msec() / 150) % 2 == 0 else PAPER
	_bar(Vector2(X + 66, y + 3), BAR_W, 6.0, Run.surge, col)
	if full:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), "R" if recipe == null else "R  " + recipe.title(), PAPER)
	elif Run.surging:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), "SURGE!", SURGE)
	elif recipe != null:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), recipe.title(), LABEL)
	# A peaceful room: weapons are stowed (heavies still work)
	if Area.peaceful(p):
		y += 18.0
		_text(Vector2(X, y + 10), "PEACEFUL", PEACE)
	_boss_bars(p)


## Bosses (EnemyDef.boss_bar) within reach: a big bar each, fixed near the bottom of the screen,
## stacked upward, with the name over it, a white trail of what was just lost, and notches (a boss
## eye's retina thresholds).
func _boss_bars(p: Player) -> void:
	var size: Vector2 = _canvas.size
	var w: float = minf(size.x * BOSS_W, BOSS_W_MAX)
	var y: float = size.y - BOSS_BOTTOM - BOSS_H
	for e: Enemy in Combat.current.enemies:
		if not is_instance_valid(e) or not e.shows_boss_bar(p.global_position):
			continue
		var k: float = clampf(e.hp / e.max_hp, 0.0, 1.0)
		var id: int = e.get_instance_id()
		var trailing: float = _boss_lag.get_or_add(id, k)
		var x: float = (size.x - w) / 2.0
		var r: Rect2 = Rect2(x, y, w, BOSS_H)
		_canvas.draw_rect(r.grow(3.0), INK)
		_canvas.draw_rect(r, FAINT)
		_canvas.draw_rect(Rect2(x, y, w * trailing, BOSS_H), PAPER)
		_canvas.draw_rect(Rect2(x, y, w * k, BOSS_H), e.def.color)
		_canvas.draw_rect(Rect2(x, y, w * k, 3.0), Color(1, 1, 1, 0.25))
		for f: float in e.boss_notches():
			_canvas.draw_rect(Rect2(x + w * f - 1.5, y - 2.0, 3.0, BOSS_H + 4.0), INK)
		var title: String = e.def.name.to_upper()
		var tw: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, BOSS_FONT).x
		var at: Vector2 = Vector2((size.x - tw) / 2.0, y - 10.0)
		_canvas.draw_string_outline(_font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, BOSS_FONT, 5, INK)
		_canvas.draw_string(_font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, BOSS_FONT, PAPER)
		y -= BOSS_H + BOSS_FONT + 26.0


## A loadout row: grey label, then the names. Returns where the text ends.
func _row(y: float, label: String, names: String, dim: bool = false) -> float:
	_text(Vector2(X, y + 10), label, LABEL)
	var col: Color = PAPER
	if dim:
		col.a = 0.45
	return _text(Vector2(X + 66, y + 10), names, col)


func _names(ws: Array[WeaponDef]) -> String:
	var out: PackedStringArray = []
	for w: WeaponDef in ws:
		if w != null:
			var n: int = Run.copies(w)
			out.append(w.name if n <= 1 else "%s ×%d" % [w.name, n])
	return " + ".join(out) if not out.is_empty() else "-"


## Outlined text at `pos` (baseline). Returns its right edge.
func _text(pos: Vector2, s: String, color: Color) -> float:
	_canvas.draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, INK)
	_canvas.draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	return pos.x + _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _bar(pos: Vector2, w: float, h: float, k: float, color: Color) -> void:
	_canvas.draw_rect(Rect2(pos, Vector2(w, h)), FAINT)
	_canvas.draw_rect(Rect2(pos, Vector2(w * clampf(k, 0.0, 1.0), h)), color)
	_canvas.draw_rect(Rect2(pos, Vector2(w, h)), INK, false, 1.0)
