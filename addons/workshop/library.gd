@tool
class_name WorkshopLibrary
extends RefCounted
## The Workshop's model, kept apart from the UI so the tests can drive it: what's in the Library
## (one section per kind of content), the filter, and the preview-tab rule for open items.

## The Library's sections, in order. `dir` is scanned for files ending in `ext`.
const KINDS: Array[Dictionary] = [
	{ "id": &"weapons", "title": "Weapons", "dir": "res://content/weapons", "ext": "tres" },
	{ "id": &"projectiles", "title": "Projectiles", "dir": "res://content/projectiles", "ext": "tres" },
	{ "id": &"beasts", "title": "Beast attacks", "dir": "res://content/beasts", "ext": "tres" },
	{ "id": &"combos", "title": "Punch combos", "dir": "res://content/combos", "ext": "tres" },
	{ "id": &"enemies", "title": "Enemies", "dir": "res://content/enemies", "ext": "tres" },
	{ "id": &"hearts", "title": "Dungeon hearts", "dir": "res://content/hearts", "ext": "tres" },
	{ "id": &"rigs", "title": "Rigs", "dir": "res://rigs", "ext": "tscn" },
	{ "id": &"effects", "title": "Effects", "dir": "res://content/effects", "ext": "tres" },
	{ "id": &"statuses", "title": "Statuses", "dir": "res://content/statuses", "ext": "tres" },
	{ "id": &"relics", "title": "Relics", "dir": "res://content/relics", "ext": "tres" },
	{ "id": &"waves", "title": "Waves", "dir": "res://content/waves", "ext": "tres" },
	{ "id": &"things", "title": "Things", "dir": "res://content/things", "ext": "tres" },
	{ "id": &"sounds", "title": "Sounds", "dir": "res://content/sounds", "ext": "tres" },
	{ "id": &"music", "title": "Music", "dir": "res://content/music", "ext": "tres" },
	{ "id": &"atmospheres", "title": "Atmospheres", "dir": "res://content/atmospheres", "ext": "tres" },
	{ "id": &"light", "title": "Light", "dir": "res://content/light", "ext": "tres" },
	{ "id": &"water", "title": "Fluids", "dir": "res://content/water", "ext": "tres" },
	{ "id": &"weather", "title": "Weather", "dir": "res://content/weather", "ext": "tres" },
	{ "id": &"falls", "title": "Falls", "dir": "res://content/falls", "ext": "tres" },
	{ "id": &"oil", "title": "Oil", "dir": "res://content/oil", "ext": "tres" },
	{ "id": &"tears", "title": "Tears", "dir": "res://content/tears", "ext": "tres" },
	{ "id": &"clouds", "title": "Clouds", "dir": "res://content/clouds", "ext": "tres" },
	{ "id": &"sky", "title": "Sky", "dir": "res://content/sky", "ext": "tres" },
	{ "id": &"core", "title": "Planet core", "dir": "res://content/core", "ext": "tres" },
	{ "id": &"eyes", "title": "Eyes", "dir": "res://content/eyes", "ext": "tres" },
	{ "id": &"scenery", "title": "Scenery kits", "dir": "res://content/scenery", "ext": "tres" },
]


## Every section's files: kind id → sorted paths.
static func scan() -> Dictionary:
	var out: Dictionary = {}
	for k: Dictionary in KINDS:
		out[k.id] = files_in(k.dir, k.ext)
	return out


static func files_in(dir: String, ext: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f: String in DirAccess.get_files_at(dir):
		if f.get_extension() == ext:
			out.append(dir.path_join(f))
	out.sort()
	return out


## The Library's sections from scan()'s files: one per kind, except weapons, which split into
## Primary and Special by `slot_of(path)` (true for a special). Each: { id, kind, title, dir, paths }.
static func sections(files: Dictionary, slot_of: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Dictionary in KINDS:
		var paths: PackedStringArray = files.get(k.id, PackedStringArray())
		if k.id != &"weapons":
			out.append({ "id": String(k.id), "kind": k.id, "title": k.title, "dir": k.dir, "paths": paths })
			continue
		var prim: PackedStringArray = []
		var spec: PackedStringArray = []
		for p: String in paths:
			(spec if slot_of.call(p) else prim).append(p)
		out.append({ "id": "weapons_primary", "kind": k.id, "title": "Fast attacks", "dir": k.dir, "paths": prim })
		out.append({ "id": "weapons_special", "kind": k.id, "title": "Heavy attacks", "dir": k.dir, "paths": spec })
	return out


## A weapon file is a special (else a primary).
static func is_special(path: String) -> bool:
	var w: WeaponDef = load(path) as WeaponDef if ResourceLoader.exists(path) else null
	return w != null and w.slot == WeaponDef.Slot.SPECIAL


## The kind a path belongs to (&"" for none).
static func kind_of(path: String) -> StringName:
	for k: Dictionary in KINDS:
		if path.get_base_dir() == k.dir and path.get_extension() == k.ext:
			return k.id
	return &""


static func kind(id: StringName) -> Dictionary:
	for k: Dictionary in KINDS:
		if k.id == id:
			return k
	return {}


## What the Library shows for a file: its name without the extension.
static func label(path: String) -> String:
	return path.get_file().get_basename()


## The filter: every word must be in the name (case, "-" and "_" ignored). Empty matches all.
static func matches(path: String, text: String) -> bool:
	var name: String = _plain(label(path))
	for w: String in _plain(text).split(" ", false):
		if not name.contains(w):
			return false
	return true


static func _plain(s: String) -> String:
	return s.to_lower().replace("-", " ").replace("_", " ")


# ---------------- open items: the preview-tab rule ----------------
# `tabs` is [{ path, pinned }]. A single click opens an item in the one unpinned (preview) tab,
# replacing what was there; a double click or an edit pins it, and the next single click opens a
# new preview tab.

## Opens `path` (pinned if `pin`) and returns its tab's index.
static func open(tabs: Array[Dictionary], path: String, pin: bool) -> int:
	for i: int in tabs.size():
		if tabs[i].path == path:
			if pin:
				tabs[i].pinned = true
			return i
	for i: int in tabs.size():
		if not tabs[i].pinned:
			tabs[i] = { "path": path, "pinned": pin }
			return i
	tabs.append({ "path": path, "pinned": pin })
	return tabs.size() - 1


## Pins the tab showing `path` (an edit pins it). False when it isn't open.
static func pin(tabs: Array[Dictionary], path: String) -> bool:
	for t: Dictionary in tabs:
		if t.path == path:
			t.pinned = true
			return true
	return false


## Closes tab `i`; returns the tab to show next (-1 when none are left).
static func close(tabs: Array[Dictionary], i: int, active: int) -> int:
	if i < 0 or i >= tabs.size():
		return active
	tabs.remove_at(i)
	if tabs.is_empty():
		return -1
	if active > i or active >= tabs.size():
		return active - 1
	return active
