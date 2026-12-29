extends BaseButton
## Native Godot port of Codex's projected 20-face SkillD20 button for desktop player loading.

const PHI := (1.0 + sqrt(5.0)) / 2.0
const ROLL_DURATION_MS := 1115.0
const VERTICES := [
	Vector3(-1, PHI, 0), Vector3(1, PHI, 0), Vector3(-1, -PHI, 0), Vector3(1, -PHI, 0),
	Vector3(0, -1, PHI), Vector3(0, 1, PHI), Vector3(0, -1, -PHI), Vector3(0, 1, -PHI),
	Vector3(PHI, 0, -1), Vector3(PHI, 0, 1), Vector3(-PHI, 0, -1), Vector3(-PHI, 0, 1),
]
const FACES := [
	[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
	[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
	[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
	[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
]
# Opposite faces add up to 21. Keep the numbers on the same facets for the entire roll.
const NUMBERS := [20, 2, 13, 7, 10, 5, 12, 17, 3, 15, 14, 8, 19, 1, 11, 18, 6, 16, 9, 4]
const STYLES := {
	"mia": [Color("360e18"), Color("d94c24"), Color("ffbf76"), 8],
	"mike": [Color("091642"), Color("287ee9"), Color("ffda83"), 4],
	"maria": [Color("062b2e"), Color("18bb90"), Color("e6f8de"), 6],
	"": [Color("302019"), Color("ac702c"), Color("ffda88"), 6],
}
const CENTER := Vector2(110, 110)
var text := "⬡ 20"
var reduced_motion := false
var _character := ""
var _font: Font
var _natural_value := 20
var _has_roll := false
var _tumble_progress := -1.0

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Lanzar d20 de práctica"
	_font = load("res://assets/ui/fonts/Almendra-Bold.ttf") as Font
	if _font == null: _font = ThemeDB.fallback_font
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func set_character(id: String) -> void:
	var key := id if STYLES.has(id) else ""
	if key == _character: return
	_character = key
	queue_redraw()

func reset_die() -> void:
	_has_roll = false
	_tumble_progress = -1.0
	_natural_value = 20
	text = "⬡ 20"
	queue_redraw()

func set_roll_state(own_roll: Dictionary, is_reduced: bool, now_ms: int = -1) -> void:
	reduced_motion = is_reduced
	if own_roll.is_empty():
		if _has_roll: reset_die()
		return
	var current_ms := Time.get_ticks_msec() if now_ms < 0 else now_ms
	var value := clampi(int(own_roll.get("natural", 20)), 1, 20)
	var elapsed := maxf(0, current_ms - int(own_roll.get("at", current_ms)))
	var t := elapsed / ROLL_DURATION_MS if not is_reduced and elapsed < ROLL_DURATION_MS else -1.0
	if _has_roll and value == _natural_value and t == _tumble_progress: return
	_natural_value = value
	_has_roll = true
	_tumble_progress = t
	text = "Lanzando…" if is_tumbling() else "⬡ %d" % value
	queue_redraw()

func is_tumbling() -> bool:
	return _tumble_progress >= 0.0

static func _orientation(value: int) -> Vector3:
	var face: Array = FACES[NUMBERS.find(value)]
	var a: Vector3 = VERTICES[face[0]]
	var normal: Vector3 = (a + VERTICES[face[1]] + VERTICES[face[2]]).normalized()
	var y := -atan2(normal.x, normal.z)
	var x := asin(normal.y)
	var tip := a.rotated(Vector3.UP, y).rotated(Vector3.RIGHT, x)
	return Vector3(x, y, -PI * 0.5 - atan2(tip.y, tip.x))

static func _rotation(angles: Vector3) -> Basis:
	return Basis(Vector3.BACK, angles.z) * Basis(Vector3.RIGHT, angles.x) * Basis(Vector3.UP, angles.y)

static func _toss(t: float) -> Vector2:
	# Two diminishing rebounds. The centre returns to its starting point without a cut.
	var u := t / 0.58 if t < 0.58 else (t - 0.58) / 0.26 if t < 0.84 else (t - 0.84) / 0.16
	var lift := 33.0 if t < 0.58 else 10.0 if t < 0.84 else 2.8
	return Vector2(-18.0 * sin(t * TAU) * (1.0 - t), -4.0 * lift * u * (1 - u))

static func project_faces(progress: float, scale_factor: float = 1.0, center := CENTER, result: int = 20) -> Array[Dictionary]:
	var t := clampf(progress, 0, 1)
	var start := _orientation(20)
	var finish := _orientation(result)
	var travel := Vector3.ZERO
	for i in 3:
		travel[i] = wrapf(finish[i] - start[i], -PI, PI)
	travel += Vector3(2, 1, -1) * TAU
	var rotation := _rotation(start + travel * (1.0 - pow(1.0 - t, 2.15)))
	var projected := PackedVector2Array()
	var vertices := PackedVector3Array()
	for v: Vector3 in VERTICES:
		var p := rotation * v
		vertices.append(p)
		projected.append(center + Vector2(p.x, p.y) * (42.5 * scale_factor / (1.0 - p.z * 0.095)))
	var tiles: Array[Dictionary] = []
	for i in FACES.size():
		var f: Array = FACES[i]
		var a := projected[f[0]]
		var b := projected[f[1]]
		var c := projected[f[2]]
		var normal := (vertices[f[0]] + vertices[f[1]] + vertices[f[2]]).normalized()
		var mid := (a + b + c) / 3.0
		tiles.append({"number": NUMBERS[i], "poly": PackedVector2Array([a,b,c]), "center": mid,
			"area": (b - a).cross(c - a), "angle": (a - mid).angle() + PI * 0.5,
			"light": clampf(0.35 + normal.dot(Vector3(-0.45, -0.75, 0.25)) * 0.7, 0.05, 1.0),
			"front": normal.z})
	return tiles

func _draw_ring(edge: Color, jewel: Color, count: int, t: float) -> void:
	var flash := maxf(0.0, 1.0 - absf(t - 0.61) * 10.0) if is_tumbling() else 0.0
	var focus := not disabled and (is_hovered() or has_focus())
	draw_circle(CENTER, 99.0, Color(jewel, 0.12 + flash * 0.2))
	draw_arc(CENTER, 98, 0, TAU, 80, Color(edge, 0.85 if focus else 0.5), 2.2 if focus else 1.3, true)
	if flash > 0.0:
		draw_arc(CENTER, 102 + 7 * (1 - flash), 0, TAU, 80, Color(edge, flash), 2.0, true)
	for i in count:
		var v := Vector2.from_angle(i * TAU / count)
		var p := CENTER + v * 98
		var side := v.orthogonal()
		if _character == "mia":
			draw_circle(p, 5.3, edge, true, -1, true)
			draw_circle(p, 2.8, jewel, true, -1, true)
		else:
			var length := 12.0 if _character == "mike" else 8.0
			if _character == "maria": v = v.rotated(0.76)
			draw_colored_polygon(PackedVector2Array([p-v*length,p+side*4.5,p+v*length,p-side*4.5]), edge)
			if _character == "mike": draw_line(p-side*10,p+side*10,edge,2.0,true)

func _draw() -> void:
	var s := minf(size.x, size.y) / 220.0
	if s <= 0.0: return
	var xf := Transform2D(0.0, Vector2.ONE * s, 0.0, size * 0.5 - CENTER * s)
	draw_set_transform_matrix(xf)
	var style: Array = STYLES[_character]
	var dark: Color = style[0]
	var jewel: Color = style[1]
	var edge: Color = style[2]
	var t := _tumble_progress if is_tumbling() else 1.0
	_draw_ring(edge, jewel, style[3], t)
	var toss := _toss(t)
	var shadow := Transform2D(0.0, Vector2(1 + toss.y / 80.0, 0.13), 0.0, Vector2(110, 195))
	draw_set_transform_matrix(xf * shadow)
	draw_circle(Vector2.ZERO, 51.0, Color(0, 0, 0, 0.4 + toss.y * 0.007))
	draw_set_transform_matrix(xf)
	for tile in project_faces(t, 1.0, CENTER + toss, _natural_value):
		if tile.area < 0.5: continue
		var poly: PackedVector2Array = tile.poly
		var factor: float = tile.light
		var fill := dark.lerp(jewel, factor)
		draw_colored_polygon(poly, fill)
		draw_polyline(poly + PackedVector2Array([poly[0]]), edge, 2.1, true)
		if tile.area < 1250 or _font == null: continue
		var center: Vector2 = tile.center
		var front := smoothstep(0.84, 0.997, tile.front)
		var px := roundi(lerpf(16.0, 39.0, front))
		if front > 0.0:
			var inset := PackedVector2Array()
			for v in poly: inset.append(v.lerp(center, 0.12))
			draw_colored_polygon(inset, Color(dark, 0.69 * front))
			draw_polyline(inset + PackedVector2Array([inset[0]]), Color(edge, 0.62*front), 1.1, true)
		var label := str(tile.number)
		var ink := Color("fff7db")
		ink.a = smoothstep(1250, 2800, tile.area)
		draw_set_transform_matrix(xf * Transform2D(tile.angle, center))
		var pos := Vector2(-_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, (_font.get_ascent(px) - _font.get_descent(px)) * 0.5 + 2.0 * front)
		draw_string(_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		if tile.number in [6, 9]: draw_line(Vector2(-px*0.15,px*0.44),Vector2(px*0.15,px*0.44),ink,1.5,true)
		draw_set_transform_matrix(xf)
	draw_set_transform_matrix(Transform2D.IDENTITY)
