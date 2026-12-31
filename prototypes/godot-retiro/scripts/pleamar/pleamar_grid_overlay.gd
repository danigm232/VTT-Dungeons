class_name PleamarGridOverlay
extends "res://player/walkable_grid.gd"

## Cuadrícula táctica caminable (1 casilla = 1,5 m) de Las Cuevas de Pleamar,
## reactiva al Sistema de Mareas (Pleamar / Bajamar) y con soporte físico en escaleras de basalto.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

var is_high_tide: bool = false

func rebuild_for_tide(high_tide: bool) -> void:
	is_high_tide = high_tide
	PleamarStruct.ensure_grid()
	var source: Array = []
	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			if not PleamarStruct.is_walkable_cell_for_tide(c, r, is_high_tide):
				continue
			var g := PleamarStruct.cell_to_grid(c, r)
			var h := PleamarStruct.get_floor_height_at_cell(c, r)
			var kind := PleamarStruct.get_cell_kind(c, r)
			var mat_id := "tidal-basalt" if kind == PleamarStruct.CellKind.TIDAL_WALKWAY else "cave-basalt"
			var cell := square(g.x, g.y, h, mat_id)
			cell["movement_cost"] = 1
			cell["pleamar_col"] = c
			cell["pleamar_row"] = r
			source.append(cell)
	configure(source)

func _floor_hit(local: Vector3) -> Dictionary:
	var key: Vector3 = (local * 1000.0).round()
	if _hit_cache.has(key):
		return _hit_cache[key]
	var pos := to_global(local)
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.95, pos - Vector3.UP * 1.15)
	query.exclude = _excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or float(hit.normal.y) < 0.58:
		hit = {}
	_hit_cache[key] = hit
	return hit

func _supported(local: Vector3) -> bool:
	var key: Vector3 = (local * 1000.0).round()
	if _support_cache.has(key):
		return _support_cache[key]
	var hit := _floor_hit(local)
	if hit.is_empty():
		return false
	var slope_lift := _clearance_shape.radius * (1.0 / maxf(0.58, float(hit.normal.y)) - 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _clearance_shape
	query.exclude = _excluded
	query.transform.origin = hit.position + Vector3.UP * (0.87 + slope_lift)
	query.margin = 0.005
	var clear := get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	_support_cache[key] = clear
	return clear

func _build_navigation() -> void:
	var buckets: Dictionary = {}
	for i in range(_centers.size()):
		var c := _centers[i]
		var key := Vector2i(floori(c.x / TILE), floori(c.z / TILE))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(i)
		navigation[i] = []
	for i in range(_centers.size()):
		var c := _centers[i]
		var key := Vector2i(floori(c.x / TILE), floori(c.z / TILE))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for other in buckets.get(key + Vector2i(dx, dz), []):
					if other == i:
						continue
					var diff: Vector3 = _centers[other] - c
					if absf(diff.y) > 1.25 or Vector2(diff.x, diff.z).length() > 2.20:
						continue
					var mid_pt := c.lerp(_centers[other], 0.5)
					var mid := _floor_hit(mid_pt)
					if mid.is_empty() or not _supported(mid_pt):
						continue
					var start := _floor_hit(c)
					var end := _floor_hit(_centers[other])
					if start.is_empty() or end.is_empty():
						continue
					var min_ny := minf(float(start.normal.y), minf(float(end.normal.y), float(mid.normal.y)))
					var slope_lift := _clearance_shape.radius * (1.0 / maxf(0.58, min_ny) - 1.0)
					var chord_mid_y := (float(start.position.y) + float(end.position.y)) * 0.5
					var crest_bump := clampf(float(mid.position.y) - chord_mid_y, 0.0, 0.28)
					var query := PhysicsShapeQueryParameters3D.new()
					query.shape = _clearance_shape
					query.exclude = _excluded
					query.margin = 0.005
					query.transform.origin = start.position + Vector3.UP * (0.87 + slope_lift + crest_bump)
					query.motion = end.position - start.position
					var sweep := get_world_3d().direct_space_state.cast_motion(query)
					if sweep.size() > 0 and sweep[0] < 0.99:
						continue
					navigation[i].append(other)
