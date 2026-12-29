extends CanvasLayer
## The HUD (autoload `Hud`), top-left, drawn like the JS (combat.js drawHud, abilities.js
## drawLoadoutHud, progress.js drawProgressHud): health diamonds; level, ink bar and scrap; the
## loadout (FAST, HEAVY with how far you can charge, BEAST); the super's meter; then lists of your Heavies with
## their levels and your relics. Shows whenever a room
## with a player is running and the room's `show_hud` is on. Also holds the level banner.

const X: float = 16.0
const Y: float = 16.0
const TEAL: Color = Color("#35e0c0")
const PAPER: Color = Color("#ece4d0")
const FAINT: Color = Color(0.925, 0.894, 0.816, 0.15)
const LABEL: Color = Color(0.925, 0.894, 0.816, 0.5)
const HEADING: Color = Color(0.925, 0.894, 0.816, 0.8)
const SCRAP: Color = Color("#c4582f")
const SURGE: Color = Color("#a66bff")
const INK: Color = Color("#0b0a12")
const PEACE: Color = Color("#9fe0a8")
const FONT_SIZE: int = 13
const BAR_W: float = 120.0
## The lists of Heavies and relics: text size, line height, and the most relics named.
const LIST_FONT: int = 17
const LIST_LINE: float = 23.0
const RELICS_SHOWN: int = 14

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
		_row(y, "FAST", _names(p.primary.list()))
		y += 18.0
	var special: SpecialSlot = p.special
	if special != null:
		var ws: Array[WeaponDef] = special.list()
		_text(Vector2(X, y + 10), "HEAVY", LABEL)
		var limit: int = special.charge_limit()
		var lit: int = roundi(special.charge * limit)
		var col: Color = ws[0].main_color() if not ws.is_empty() and ws[0] != null else PAPER
		for i: int in limit:  # as many as you can charge to
			var r: Rect2 = Rect2(X + 66.0 + i * 13.0, y + 1.0, 10.0, 11.0)
			_canvas.draw_rect(r, col if i < lit else FAINT)
			_canvas.draw_rect(r, INK, false, 1.0)
		y += 18.0
	if p.beast != null and p.beast.def() != null:
		_combo(_row(y, "BEAST", p.beast.def().name) + 10.0, y, p.beast)
		y += 18.0
	# The super's meter, with its name (SuperRecipe); "R" when it's ready. (A Surge drains it.)
	var super_name: String = SuperRecipe.held().title()
	_text(Vector2(X, y + 10), "SURGE" if Run.surging else "SUPER", LABEL)
	var full: bool = Run.surge >= 1.0 and not Run.surging
	var col: Color = SURGE if not full or int(Time.get_ticks_msec() / 150) % 2 == 0 else PAPER
	_bar(Vector2(X + 66, y + 3), BAR_W, 6.0, Run.surge, col)
	if full:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), "R  " + super_name, PAPER)
	elif Run.surging:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), "SURGE!", SURGE)
	else:
		_text(Vector2(X + 66 + BAR_W + 10, y + 10), super_name, LABEL)
	y += 18.0
	# A peaceful room: weapons are stowed (Beast attacks still work)
	if Area.peaceful(p):
		_text(Vector2(X, y + 10), "PEACEFUL", PEACE)
		y += 18.0
	_lists(y + 14.0, special)
	_boss_bars(p)


## Your Heavies, one a line with its level (how many copies), then your relics.
func _lists(y: float, special: SpecialSlot) -> void:
	if special != null and special.from_run and not Run.specials.is_empty():
		var level: int = Run.summon_level()
		var next: int = SpecialSlot.next_step(level, Tune.charge_steps)
		y = _line(y, "HEAVIES  %d" % level + ("   +1 charge at %d" % next if next > 0 else ""), HEADING)
		for w: WeaponDef in Run.specials:
			y = _line(y, "%s  LV %d" % [w.name, Run.copies(w)], w.main_color().lerp(PAPER, 0.35))
		y += 12.0
	var relics: PackedStringArray = relic_lines(Run.relics, RELICS_SHOWN)
	if relics.is_empty():
		return
	y = _line(y, "RELICS", HEADING)
	for line: String in relics:
		y = _line(y, line, PAPER)


## The relics carried, one line each ("Mug  ×2"), `most` at most: the rest are counted on a last line.
static func relic_lines(relics: Dictionary, most: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for id: StringName in relics:
		var r: RelicDef = RelicDef.find(id)
		if r != null and relics[id] > 0:
			out.append(r.name if relics[id] == 1 else "%s  ×%d" % [r.name, relics[id]])
	if out.size() > most:
		var more: int = out.size() - most + 1
		out.resize(most - 1)
		out.append("+%d more" % more)
	return out


## A line of a list. Returns where the next one goes.
func _line(y: float, s: String, color: Color) -> float:
	_text(Vector2(X, y + LIST_FONT), s, color, LIST_FONT)
	return y + LIST_LINE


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
func _row(y: float, label: String, names: String) -> float:
	_text(Vector2(X, y + 10), label, LABEL)
	return _text(Vector2(X + 66, y + 10), names, PAPER)


## The combo found so far, a box a strike in its colour: lit as far as you've got.
func _combo(x: float, y: float, slot: BeastSlot) -> void:
	var all: Array[BeastDef] = slot.moves()
	if all.size() <= slot.def().chain_after:  # nothing found yet
		return
	for i: int in all.size():
		var r: Rect2 = Rect2(x + i * 13.0, y + 1.0, 10.0, 11.0)
		_canvas.draw_rect(r, all[i].color if i < slot.step else Color(all[i].color, 0.25))
		_canvas.draw_rect(r, INK, false, 1.0)


func _names(ws: Array[WeaponDef]) -> String:
	var out: PackedStringArray = []
	for w: WeaponDef in ws:
		if w != null:
			var n: int = Run.copies(w)
			out.append(w.name if n <= 1 else "%s ×%d" % [w.name, n])
	return " + ".join(out) if not out.is_empty() else "-"


## Outlined text at `pos` (baseline). Returns its right edge.
func _text(pos: Vector2, s: String, color: Color, size: int = FONT_SIZE) -> float:
	_canvas.draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, INK)
	_canvas.draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return pos.x + _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _bar(pos: Vector2, w: float, h: float, k: float, color: Color) -> void:
	_canvas.draw_rect(Rect2(pos, Vector2(w, h)), FAINT)
	_canvas.draw_rect(Rect2(pos, Vector2(w * clampf(k, 0.0, 1.0), h)), color)
	_canvas.draw_rect(Rect2(pos, Vector2(w, h)), INK, false, 1.0)
