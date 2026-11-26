@tool
extends RefCounted
## The Workshop's own icons: 24-unit line drawings (Tabler style: round 2-unit strokes), drawn
## from SVG at the editor's scale and tinted. Only on our own buttons; Godot's stay Godot's.

const PATHS: Dictionary = {
	"weapons": "<circle cx='12' cy='12' r='7'/><path d='M12 3v4M12 17v4M3 12h4M17 12h4'/>",
	"projectiles": "<circle cx='16' cy='12' r='3'/><path d='M3 9h7M5 12h6M3 15h7'/>",
	"heavies": "<path d='M7 11V7a2 2 0 0 1 4 0v4M11 10V6a2 2 0 0 1 4 0v5M15 10a2 2 0 0 1 4 0v3a7 7 0 0 1-7 7h-1a6 6 0 0 1-6-6v-2a2 2 0 0 1 4 0'/>",
	"enemies": "<path d='M5 20V11a7 7 0 0 1 14 0v9l-3-2-2 2-2-2-2 2-2-2z'/><path d='M10 11h.01M14 11h.01'/>",
	"rigs": "<circle cx='6' cy='18' r='2'/><circle cx='12' cy='9' r='2'/><circle cx='18' cy='4' r='2'/><path d='M7.5 16.5l3-6M13.5 7.5l3-2.5M12 11v8'/>",
	"effects": "<path d='M12 3l2 6 6 2-6 2-2 6-2-6-6-2 6-2z'/><path d='M19 3v3M17.5 4.5h3'/>",
	"statuses": "<path d='M12 3c3 4 6 7 6 11a6 6 0 0 1-12 0c0-4 3-7 6-11z'/>",
	"relics": "<path d='M6 4h12l3 5-9 11L3 9z'/><path d='M3 9h18M10 4l-2 5 4 11 4-11-2-5'/>",
	"waves": "<path d='M3 8c3-3 6 3 9 0s6 3 9 0M3 13c3-3 6 3 9 0s6 3 9 0M3 18c3-3 6 3 9 0s6 3 9 0'/>",
	"things": "<path d='M12 3l8 4.5v9L12 21l-8-4.5v-9z'/><path d='M4 7.5l8 4.5 8-4.5M12 12v9'/>",
	"atmospheres": "<path d='M3 8h11a3 3 0 1 0-3-3M3 12h15a3 3 0 1 1-3 3M3 16h7'/>",
	"light": "<circle cx='12' cy='12' r='4'/><path d='M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4'/>",
	"weather": "<path d='M7 14a4 4 0 0 1 0-8 5 5 0 0 1 9.6-1.5A3.5 3.5 0 0 1 17 14z'/><path d='M8 17l-1 3M12 17l-1 3M16 17l-1 3'/>",
	"image": "<rect x='3' y='5' width='18' height='14' rx='1'/><path d='M3 16l5-5 4 4 3-3 6 6'/><circle cx='15' cy='9' r='1.5'/>",
	"demo": "<path d='M7 4v16l13-8z'/>",
	"sound": "<path d='M4 9h4l5-4v14l-5-4H4z'/><path d='M16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11'/>",
	"sounds": "<path d='M4 9h4l5-4v14l-5-4H4z'/><path d='M16 9a4 4 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11'/>",
	"muted": "<path d='M4 9h4l5-4v14l-5-4H4z'/><path d='M16 10l4 4M20 10l-4 4'/>",
	"stop": "<rect x='6' y='6' width='12' height='12' rx='1'/>",
	"ping": "<path d='M3 12h4l3-7 4 14 3-7h4'/>",
	"search": "<circle cx='10' cy='10' r='6'/><path d='M21 21l-6.5-6.5'/>",
	"open": "<path d='M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5'/>",
	"save": "<path d='M5 4h11l4 4v11a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z'/><path d='M8 4v5h7V4M8 20v-6h8v6'/>",
	"reload": "<path d='M20 11a8 8 0 1 0-2 6M20 4v7h-7'/>",
	"down": "<path d='M6 9l6 6 6-6'/>",
	"right": "<path d='M9 6l6 6-6 6'/>",
	"pin": "<path d='M9 4h6l-1 6 4 3H6l4-3zM12 13v8'/>",
	"pause": "<path d='M8 5v14M16 5v14'/>",
	"step": "<path d='M6 5v14l9-7zM18 5v14'/>",
	"fit": "<path d='M4 9V5a1 1 0 0 1 1-1h4M15 4h4a1 1 0 0 1 1 1v4M20 15v4a1 1 0 0 1-1 1h-4M9 20H5a1 1 0 0 1-1-1v-4'/>",
	"plus": "<path d='M12 5v14M5 12h14'/>",
}

static var _cache: Dictionary = {}


## The icon `name` in `color`, `size` units tall (16 by default), at the editor's scale.
static func get_icon(name: String, color: Color = Color("#d8d2e6"), size: int = 16) -> Texture2D:
	var key: String = "%s|%s|%d" % [name, color.to_html(), size]
	if _cache.has(key):
		return _cache[key]
	var scale: float = EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	var svg: String = ("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 24 24' " +
		"fill='none' stroke='#%s' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>%s</svg>") \
		% [size, size, color.to_html(false), PATHS.get(name, PATHS.things)]
	var img: Image = Image.new()
	if img.load_svg_from_string(svg, scale) != OK:
		return null
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
