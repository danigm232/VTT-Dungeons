extends Node2D
## Surface disturbances keep their world position as the boat moves away.

const FOAM_COLOR := Color(0.73, 0.89, 0.93)
const MAX_MARKS := 16
const FOAM_INTERVAL := 0.065

var depth := 0.0
var _marks: Array[Dictionary] = []
var _time_to_foam := 0.0
var _light := 1.0

func reset() -> void:
	depth = 0.0
	_marks.clear()
	_time_to_foam = 0.0
	queue_redraw()

func update_contact(point: Vector2, new_depth: float, sign_dir: float, dt: float,
		darkness: float, reduced: bool, rowing: bool) -> int:
	# Keep the visual waterline stable near the blade's anti-aliased edge.
	var was_submerged := depth > 1.0
	depth = new_depth
	var submerged := depth > 1.0
	var transition := int(submerged) - int(was_submerged)
	var had_marks := not _marks.is_empty()
	if reduced:
		_marks.clear()
		_time_to_foam = 0.0
		if had_marks:
			queue_redraw()
		return 0
	_light = lerpf(1.0, 0.53, darkness)
	for index in range(_marks.size() - 1, -1, -1):
		var mark := _marks[index]
		mark.age += dt
		if mark.age >= mark.lifetime:
			_marks.remove_at(index)
	if rowing and dt > 0.0:
		if transition != 0:
			_add_mark(point, sign_dir, 1.0 if submerged else 0.55, 0.55, true)
		if submerged:
			_time_to_foam -= dt
			if _time_to_foam <= 0.0:
				_add_mark(point, sign_dir, clampf(depth / 17.0, 0.15, 1.0), 0.42, false)
				_time_to_foam = FOAM_INTERVAL
		else:
			_time_to_foam = 0.0
	if had_marks or not _marks.is_empty():
		queue_redraw()
	return transition if rowing and dt > 0.0 else 0

func _add_mark(point: Vector2, sign_dir: float, strength: float, lifetime: float, ring: bool) -> void:
	if _marks.size() >= MAX_MARKS:
		_marks.pop_front()
	_marks.append({"point": point, "side": sign_dir, "strength": strength,
		"lifetime": lifetime, "ring": ring, "age": 0.0})

func _draw() -> void:
	for mark in _marks:
		var progress := float(mark.age) / float(mark.lifetime)
		var color := FOAM_COLOR
		color.a = float(mark.strength) * _light * pow(1.0 - progress, 1.35)
		var point := to_local(Vector2(mark.point))
		if mark.ring:
			draw_set_transform(point, 0.0, Vector2(1.0, 0.30))
			draw_arc(Vector2.ZERO, lerpf(7.0, 28.0, progress), 0.16, PI - 0.18, 19, color * Color(1, 1, 1, 0.58), 1.65, true)
			draw_arc(Vector2.ZERO, lerpf(11.0, 34.0, progress), PI + 0.15, TAU - 0.3, 19, color * Color(1, 1, 1, 0.26), 1.45, true)
		else:
			draw_set_transform(point, 0.0, Vector2(float(mark.side), 1.0))
			var drift := progress * 10.0
			draw_polyline(PackedVector2Array([Vector2(-13 - drift, 3.6), Vector2(-7 - drift, 2.4),
				Vector2(0, 0.8), Vector2(5, 0.0)]), color * Color(1, 1, 1, 0.72), 1.4, true)
			draw_line(Vector2(-9 - drift, 6), Vector2(-1, 4.4), color * Color(1, 1, 1, 0.32), 1.0, true)
