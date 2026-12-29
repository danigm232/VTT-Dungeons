extends Control

var marks := []
var project := Callable()
var badge := 0
var saved_groups := []
var highlight_badge := 0

func _draw() -> void:
	for grp in saved_groups:
		var g_badge := int(grp.get("badge", 0))
		var g_marks: Array = grp.get("marks", [])
		var alpha := 0.95 if (highlight_badge > 0 and g_badge == highlight_badge) else 0.58
		_draw_group(g_marks, g_badge, alpha, g_badge == highlight_badge)
	if not marks.is_empty():
		_draw_group(marks, badge, 1.0, false)

func _badge_pos(mark_list: Array) -> Vector2:
	if mark_list.is_empty(): return Vector2(28, 28)
	var m: Dictionary = mark_list[0]
	var pts := _resolve_points(m)
	if pts.is_empty(): return Vector2(28, 28)
	var a := pts[0]
	var b := pts[-1]
	match m.get("kind", "Pin"):
		"Zona", "Luz":
			var rect := Rect2(a, b - a).abs()
			return (rect.position + Vector2(-18, -14)).clamp(Vector2(20, 20), (size - Vector2(20, 20)).max(Vector2(20, 20)))
		"Flecha", "Trazo":
			return (a + Vector2(-20, -18)).clamp(Vector2(20, 20), (size - Vector2(20, 20)).max(Vector2(20, 20)))
		_:
			return a.clamp(Vector2(20, 20), (size - Vector2(20, 20)).max(Vector2(20, 20)))

func _resolve_points(m: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	var shift := Vector2.ZERO
	if project.is_valid():
		var target = project.call(m)
		if target == null: return points
		var anchor = m.points[-1] if m.get("tip_anchor", false) else m.points[0]
		shift = target - Vector2(anchor[0], anchor[1]) * size
	for xy in m.points:
		points.append(Vector2(xy[0], xy[1]) * size + shift)
	return points

func _draw_badge(pos: Vector2, num: int, alpha: float = 1.0, emphasize: bool = false) -> void:
	if num <= 0: return
	var r := 17.0 if emphasize else 15.0
	var fill := Color("ffce58", alpha)
	var ring := Color("ff3b30", alpha)
	var txt_col := Color("18141c", alpha)
	var shadow := Color(0, 0, 0, 0.42 * alpha)
	draw_circle(pos + Vector2(0, 1.5), r + 2.5, shadow, true, -1, true)
	draw_circle(pos, r + 2.5, ring, true, -1, true)
	draw_circle(pos, r, fill, true, -1, true)
	var label := str(num)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-r, 6), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 16, txt_col)

func _draw_group(mark_list: Array, group_badge: int, alpha: float, emphasize: bool) -> void:
	var n := 0
	var badge_drawn := false
	for m in mark_list:
		n += 1
		var points := _resolve_points(m)
		if points.is_empty(): continue
		var a := points[0]
		var b := points[-1]
		var ink := Color(Color.from_string(m.get("ink", "ffce58"), Color.GOLD), alpha)
		var shadow := Color("161627", alpha)
		var width := clampf(float(m.get("width", 5)), 2, 14) + (2.0 if emphasize else 0.0)
		if a.distance_to(b) < 1 and points.size() <= 2 and m.kind not in ["Pin", "Objeto"]:
			draw_circle(a, width * .5 + 2, shadow, true, -1, true)
			draw_circle(a, width * .5, ink, true, -1, true)
			continue
		match m.kind:
			"Zona", "Luz":
				var rect := Rect2(a, b - a).abs()
				draw_rect(rect, Color(ink, (0.35 if m.kind == "Luz" else 0.08) * alpha))
				draw_rect(rect, shadow, false, width + 4, true)
				draw_rect(rect, ink, false, width, true)
			"Trazo":
				if points.size() > 1:
					draw_polyline(points, shadow, width + 4, true)
					draw_polyline(points, ink, width, true)
					for end in [a, b]: draw_circle(end, width / 2, ink, true, -1, true)
			"Flecha":
				var d := a.direction_to(b)
				var length := minf(18 + width * 2, a.distance_to(b) * .7)
				var base := b - d * length
				var side := d.orthogonal() * length * .48
				var head := PackedVector2Array([b, base + side, base - side])
				draw_line(a, base, shadow, width + 5, true)
				draw_polyline(PackedVector2Array([b, base + side, base - side, b]), shadow, 5, true)
				draw_line(a, base + d * 2, ink, width, true)
				draw_colored_polygon(head, ink)
			_:
				if group_badge > 0 and not badge_drawn:
					_draw_badge(a, group_badge, alpha, emphasize)
					badge_drawn = true
				else:
					draw_circle(a, 18, shadow, true, -1, true)
					draw_circle(a, 15, ink, true, -1, true)
					draw_string(ThemeDB.fallback_font, a + Vector2(-15, 6), str(n), HORIZONTAL_ALIGNMENT_CENTER, 30, 17, Color(Color.WHITE if ink.get_luminance() < .32 else Color("161627"), alpha))
	if group_badge > 0 and not badge_drawn:
		_draw_badge(_badge_pos(mark_list), group_badge, maxf(alpha, 0.82), emphasize)
