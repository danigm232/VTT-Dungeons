extends Node2D
## Surface disturbances, dual-oar ripples, aerated turbulence vortices, and dripping blade droplets
## that keep their world position as the boat moves away.
## Preserves the exact `_marks` / `update_contact` contract verified by `test_travel_boat_visuals.gd`.

const FOAM_COLOR := Color(0.84, 0.94, 0.98)
const AQUA_COLOR := Color(0.24, 0.66, 0.72)
const MAX_MARKS := 16
const MAX_DRIPS := 10
const MAX_DRIP_RINGS := 10
const FOAM_INTERVAL := 0.065

var depth := 0.0
var _marks: Array[Dictionary] = []
var _time_to_foam := 0.0
var _light := 1.0

var _secondary_depth := 0.0
var _secondary_marks: Array[Dictionary] = []
var _secondary_time_to_foam := 0.0

var _drips: Array[Dictionary] = []
var _drip_rings: Array[Dictionary] = []
var _drip_cd := 0.0
var _drip_seed := 0

func reset() -> void:
	depth = 0.0
	_marks.clear()
	_time_to_foam = 0.0
	_secondary_depth = 0.0
	_secondary_marks.clear()
	_secondary_time_to_foam = 0.0
	_drips.clear()
	_drip_rings.clear()
	_drip_cd = 0.0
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
	_light = lerpf(1.0, 0.50, darkness)
	for index in range(_marks.size() - 1, -1, -1):
		var mark := _marks[index]
		mark.age += dt
		if mark.age >= mark.lifetime:
			_marks.remove_at(index)
	if rowing and dt > 0.0:
		if transition != 0:
			_add_mark_to(_marks, point, sign_dir, 1.0 if submerged else 0.58, 0.58, true)
		if submerged:
			_time_to_foam -= dt
			if _time_to_foam <= 0.0:
				_add_mark_to(_marks, point, sign_dir, clampf(depth / 17.0, 0.15, 1.0), 0.46, false)
				_time_to_foam = FOAM_INTERVAL
		else:
			_time_to_foam = 0.0
	if had_marks or not _marks.is_empty():
		queue_redraw()
	return transition if rowing and dt > 0.0 else 0

func update_secondary_contact(point: Vector2, new_depth: float, sign_dir: float, dt: float,
		darkness: float, reduced: bool, rowing: bool) -> int:
	## Independent ripple & foam vortex trail for the opposite oar in 22.5..90 deg views!
	var was_submerged := _secondary_depth > 1.0
	_secondary_depth = new_depth
	var submerged := _secondary_depth > 1.0
	var transition := int(submerged) - int(was_submerged)
	var had_marks := not _secondary_marks.is_empty()
	if reduced:
		_secondary_marks.clear()
		_secondary_time_to_foam = 0.0
		if had_marks:
			queue_redraw()
		return 0
	_light = lerpf(1.0, 0.50, darkness)
	for index in range(_secondary_marks.size() - 1, -1, -1):
		var mark := _secondary_marks[index]
		mark.age += dt
		if mark.age >= mark.lifetime:
			_secondary_marks.remove_at(index)
	if rowing and dt > 0.0:
		if transition != 0:
			_add_mark_to(_secondary_marks, point, sign_dir, 0.92 if submerged else 0.52, 0.56, true)
		if submerged:
			_secondary_time_to_foam -= dt
			if _secondary_time_to_foam <= 0.0:
				_add_mark_to(_secondary_marks, point, sign_dir, clampf(_secondary_depth / 17.0, 0.14, 0.92), 0.44, false)
				_secondary_time_to_foam = FOAM_INTERVAL * 1.1
		else:
			_secondary_time_to_foam = 0.0
	if had_marks or not _secondary_marks.is_empty():
		queue_redraw()
	return transition if rowing and dt > 0.0 else 0

func update_blade_drips(tip_world: Vector2, surface_world_y: float, wetness: float, dt: float,
		darkness: float, reduced: bool) -> void:
	## Spawns glistening water droplets dripping off freshly lifted wet oar blades, creating micro-rings on impact.
	var had_any := (not _drips.is_empty()) or (not _drip_rings.is_empty())
	if reduced:
		_drips.clear()
		_drip_rings.clear()
		_drip_cd = 0.0
		if had_any:
			queue_redraw()
		return
	_light = lerpf(1.0, 0.50, darkness)
	if dt > 0.0:
		for i in range(_drips.size() - 1, -1, -1):
			var d: Dictionary = _drips[i]
			d["vel"] = Vector2(d["vel"]) + Vector2(0.0, 310.0 * dt)
			d["pos"] = Vector2(d["pos"]) + Vector2(d["vel"]) * dt
			d["age"] = float(d["age"]) + dt
			var p := Vector2(d["pos"])
			if p.y >= float(d["target_y"]) or float(d["age"]) > 0.55:
				if p.y >= float(d["target_y"]):
					if _drip_rings.size() >= MAX_DRIP_RINGS:
						_drip_rings.pop_front()
					_drip_rings.append({"point": Vector2(p.x, float(d["target_y"])), "age": 0.0, "lifetime": 0.30})
				_drips.remove_at(i)
		for i in range(_drip_rings.size() - 1, -1, -1):
			var r: Dictionary = _drip_rings[i]
			r["age"] = float(r["age"]) + dt
			if float(r["age"]) >= float(r["lifetime"]):
				_drip_rings.remove_at(i)

		if wetness > 0.34 and tip_world.is_finite() and tip_world.y < surface_world_y - 5.5:
			_drip_cd -= dt
			if _drip_cd <= 0.0 and _drips.size() < 4:
				_drip_seed = (_drip_seed + 3) % 7
				var jitter_x := (float(_drip_seed) - 3.0) * 2.4
				_drips.append({
					"pos": tip_world + Vector2(jitter_x, 2.0),
					"vel": Vector2(jitter_x * 4.5, 22.0),
					"target_y": surface_world_y + float((_drip_seed % 3) - 1) * 1.6,
					"age": 0.0,
				})
				_drip_cd = lerpf(0.22, 0.13, clampf(wetness, 0.0, 1.0))
		else:
			_drip_cd = maxf(_drip_cd, 0.06)

	if had_any or not _drips.is_empty() or not _drip_rings.is_empty():
		queue_redraw()

func _add_mark_to(arr: Array[Dictionary], point: Vector2, sign_dir: float, strength: float, lifetime: float, ring: bool) -> void:
	if arr.size() >= MAX_MARKS:
		arr.pop_front()
	arr.append({"point": point, "side": sign_dir, "strength": strength,
		"lifetime": lifetime, "ring": ring, "age": 0.0})

func _draw() -> void:
	for mark in _secondary_marks:
		_draw_mark(mark, 0.84)
	for mark in _marks:
		_draw_mark(mark, 1.0)
	# Falling wet-blade droplets & tiny landing micro-ripples
	for r in _drip_rings:
		var prog := clampf(float(r["age"]) / maxf(0.01, float(r["lifetime"])), 0.0, 1.0)
		var pt := to_local(Vector2(r["point"]))
		var col := FOAM_COLOR
		col.a = _light * pow(1.0 - prog, 1.4) * 0.56
		draw_set_transform(pt, 0.0, Vector2(1.0, 0.32))
		draw_arc(Vector2.ZERO, lerpf(2.2, 10.5, prog), 0.0, TAU, 14, col, 1.1, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for d in _drips:
		var pt := to_local(Vector2(d["pos"]))
		var drop_c := Color(0.84, 0.95, 1.0, 0.56 * _light)
		draw_line(pt - Vector2(0.0, 2.2), pt + Vector2(0.0, 0.8), drop_c, 1.0, true)
		draw_circle(pt + Vector2(0.0, 0.8), 0.9, Color(0.95, 0.99, 1.0, 0.64 * _light))

func _draw_mark(mark: Dictionary, alpha_mul: float) -> void:
	var progress := clampf(float(mark.age) / maxf(0.01, float(mark.lifetime)), 0.0, 1.0)
	var fade := float(mark.strength) * _light * pow(1.0 - progress, 1.32) * alpha_mul
	var foam := Color(FOAM_COLOR.r, FOAM_COLOR.g, FOAM_COLOR.b, fade)
	var aqua := Color(AQUA_COLOR.r, AQUA_COLOR.g, AQUA_COLOR.b, fade * 0.44)
	var point := to_local(Vector2(mark.point))
	if mark.ring:
		draw_set_transform(point, 0.0, Vector2(1.0, 0.30))
		# Soft subsurface turquoise plunge swirl
		draw_circle(Vector2.ZERO, lerpf(6.5, 19.0, progress), Color(aqua.r, aqua.g, aqua.b, aqua.a * (1.0 - progress) * 0.58))
		# Outer expanding primary crest ring
		draw_arc(Vector2.ZERO, lerpf(7.0, 31.0, progress), 0.14, PI - 0.16, 22, foam * Color(1, 1, 1, 0.68), 1.85, true)
		draw_arc(Vector2.ZERO, lerpf(11.5, 37.0, progress), PI + 0.18, TAU - 0.28, 22, foam * Color(1, 1, 1, 0.34), 1.50, true)
		# Crisp bright inner splash crown during initial impact / lift
		if progress < 0.45:
			var crown_a := (1.0 - progress / 0.45) * 0.78
			draw_arc(Vector2.ZERO, lerpf(4.0, 15.0, progress * 2.2), 0.30, TAU - 0.35, 16, foam * Color(1, 1, 1, crown_a), 2.1, true)
	else:
		draw_set_transform(point, 0.0, Vector2(float(mark.side), 1.0))
		var drift := progress * 12.5
		# Aerated turquoise ribbon beneath pulling oar foam streak
		draw_polyline(PackedVector2Array([
			Vector2(-15.0 - drift, 4.2), Vector2(-8.0 - drift, 2.8),
			Vector2(0.0, 1.2), Vector2(5.5, 0.2)
		]), aqua * Color(1, 1, 1, 0.85), 3.6, true)
		# Primary swirling fine white foam crest & sparkling trailing bubble particles behind the pulling oar!
		draw_polyline(PackedVector2Array([
			Vector2(-16.5 - drift, 3.8), Vector2(-8.2 - drift, 2.2),
			Vector2(0.0, 0.8), Vector2(5.2, 0.0)
		]), foam * Color(1, 1, 1, 0.88), 1.35, true)
		# Delicate secondary trailing filament & crisp foam bubble droplets
		draw_line(Vector2(-12.5 - drift * 1.1, 6.2), Vector2(-1.8, 4.4), foam * Color(1, 1, 1, 0.50), 0.95, true)
		draw_circle(Vector2(-15.5 - drift * 1.25, 2.0), 1.25 * (1.0 - progress * 0.45), foam * Color(1, 1, 1, 0.72))
		draw_circle(Vector2(-9.5 - drift * 1.05, 5.4), 1.00 * (1.0 - progress * 0.45), foam * Color(1, 1, 1, 0.60))
		draw_circle(Vector2(-20.0 - drift * 1.45, 4.8), 0.85 * (1.0 - progress * 0.5), foam * Color(1, 1, 1, 0.52))
		draw_circle(Vector2(-4.5 - drift * 0.75, 2.8), 0.90 * (1.0 - progress * 0.4), foam * Color(1, 1, 1, 0.64))
