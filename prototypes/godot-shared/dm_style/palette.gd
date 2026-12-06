extends RefCounted
const IDS := ["obsidian", "parchment", "astral"]
const PRESETS := {
	"obsidian": {
		"name": "Obsidiana y latón",
		"description": "Piedra volcánica, latón grabado y lectura nítida de mesa.",
		"base": "#121a1e",
		"surface": "#1c282c",
		"surface_alt": "#162125",
		"hover": "#2a3b3e",
		"edge": "#7f6a4a",
		"edge_soft": "#3a4a4d",
		"accent": "#e2bf79",
		"accent_hi": "#f6dea6",
		"ink": "#f0eadc",
		"muted": "#a7b4af",
		"danger": "#eb8478",
		"danger_bg": "#3c1a1c",
		"success": "#6ec291",
		"active": "#4a3c24",
		"header": "#0d1418",
		"is_light": false
	},
	"parchment": {
		"name": "Crónica de pergamino",
		"description": "Vellum iluminado, nogal tallado y tinta sepia de campaña.",
		"base": "#eadec2",
		"surface": "#dfd0ae",
		"surface_alt": "#e4d7b9",
		"hover": "#d2be94",
		"edge": "#8f6f42",
		"edge_soft": "#bba377",
		"accent": "#76491d",
		"accent_hi": "#a36b2c",
		"ink": "#2b2219",
		"muted": "#5f503c",
		"danger": "#9b2f2a",
		"danger_bg": "#dfc2bc",
		"success": "#2e754a",
		"active": "#cfb37a",
		"header": "#d7c39a",
		"is_light": true
	},
	"astral": {
		"name": "Atlas astral",
		"description": "Índigo de medianoche, plata estelar y cartas celestes.",
		"base": "#101d30",
		"surface": "#1a2d44",
		"surface_alt": "#15253a",
		"hover": "#27415c",
		"edge": "#5a7999",
		"edge_soft": "#2d4560",
		"accent": "#bad8f2",
		"accent_hi": "#e2f0ff",
		"ink": "#e9f1f9",
		"muted": "#9cb5cb",
		"danger": "#f29ca0",
		"danger_bg": "#3a1c28",
		"success": "#74cba6",
		"active": "#294866",
		"header": "#0b1524",
		"is_light": false
	}
}
static var _textures: Dictionary = {}

static func data(id: String) -> Dictionary:
	return PRESETS.get(id, PRESETS.obsidian)

static func color(id: String, key: String) -> Color:
	var d := data(id)
	if d.has(key) and d[key] is String:
		return Color(d[key])
	return Color(d.get("ink", "#ece6d9"))

static func is_light(id: String) -> bool:
	return bool(data(id).get("is_light", false))

static func frame(id: String) -> StyleBoxTexture:
	if not _textures.has(id):
		var svg := FileAccess.get_file_as_string("res://dm_style/art/" + id + "-frame.svg")
		var image := Image.new()
		image.load_svg_from_string(svg)
		_textures[id] = ImageTexture.create_from_image(image)
	var result := StyleBoxTexture.new()
	result.texture = _textures[id]
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		result.set_texture_margin(side, 18)
		result.set_content_margin(side, 16 if side in [SIDE_LEFT, SIDE_RIGHT] else 14)
	return result

static func trim(id: String) -> StyleBoxTexture:
	var key := id + "-trim"
	if not _textures.has(key):
		var image := Image.new()
		image.load_svg_from_string(FileAccess.get_file_as_string("res://dm_style/art/" + key + ".svg"))
		_textures[key] = ImageTexture.create_from_image(image)
	var result := StyleBoxTexture.new()
	result.texture = _textures[key]
	result.draw_center = false
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		result.set_texture_margin(side, 18)
	return result

static func flat(id: String, fill: String, border: String, x: float = 10, y: float = 6, radius: int = 6) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color(id, fill)
	result.border_color = color(id, border)
	result.set_border_width_all(1)
	result.set_corner_radius_all(radius)
	result.content_margin_left = x
	result.content_margin_right = x
	result.content_margin_top = y
	result.content_margin_bottom = y
	return result
