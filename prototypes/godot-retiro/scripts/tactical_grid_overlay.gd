class_name TacticalGridOverlay
extends "res://player/walkable_grid.gd"
const TERRAIN_JSON_PATH:="res://assets/data/retreat-terrain-v2.json"

func _ready() -> void:
	var data=JSON.parse_string(FileAccess.get_file_as_string(TERRAIN_JSON_PATH))
	var source: Array=[]
	for surface in data.get("surfaces",[]):
		var sid: String=str(surface.id)
		for entry in surface.get("tiles",[]):
			if entry.get("medium","solid")!="solid": continue
			var col:=int(entry.cell.col); var row:=int(entry.cell.row)
			if sid in ["beach","pleamar","island-pleamar-low"] and col<=11 and row>=56: continue
			if sid=="island-pleamar-low" and col<=13 or sid=="island-pleamar-high" and col<=16 or sid=="island-observatory" and (row<=16 or col>=100): continue
			var c: Array=entry.corners
			var cell:=square(col,row,0,str(entry.get("materialId","")))
			for i in range(4): cell.corners[i].y=float(c[i])
			cell["movement_cost"]=entry.get("movementCost",1)
			source.append(cell)
	var layout := get_node_or_null("../RetreatLayoutBuilder")
	if layout:
		_append_authored_walkways(layout, source)
	configure(source)

func has_walk_support(foot: Vector3, actor: RID, max_drop: float) -> bool:
	var layout := get_node_or_null("../RetreatLayoutBuilder")
	# The boat, shallows and lagoon have their own movement rules. A low
	# world Y elsewhere on the island does not turn a fall into swimming.
	if layout and foot.y <= float(layout.get_sea_level_y()) + 0.4:
		var coastal := Rect2(-26, 88, 80, 62).has_point(Vector2(foot.x, foot.z))
		if (coastal or layout.is_in_interior_lagoon(foot.x, foot.z)) and layout.sample_aquatic_floor_height(foot.x, foot.z) < layout.get_sea_level_y():
			return true
	var query := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.38, foot - Vector3.UP * max_drop, 1)
	query.exclude = [actor]
	# Standing companions must not count as floor or hide the terrain.
	for i in range(4):
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return false
		if hit.collider is CharacterBody3D:
			query.exclude = query.exclude + [hit.rid]
		else:
			return hit.normal.y >= 0.48
	return false

func _supported(local: Vector3) -> bool:
	var key := (local * 1000).round()
	if _support_cache.has(key):
		return _support_cache[key]
	var hit := _floor_hit(local)
	if hit.is_empty():
		return false
	# A capsule placed as if the ground were level overlaps the uphill
	# side of the observatory ramp. Compensate for its spherical lower cap.
	var slope_lift := _clearance_shape.radius * (1.0 / float(hit.normal.y) - 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _clearance_shape
	query.exclude = _excluded
	query.transform.origin = hit.position + Vector3.UP * (0.87 + slope_lift)
	query.margin = 0.005
	var clear := get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	_support_cache[key] = clear
	return clear

func _append_authored_walkways(layout: Node, source: Array) -> void:
	# These boxes are the playable deck, landing, stair and trail supports.
	# Perimeter walls, props and distant landscape must not seed the board.
	var heights := {}
	for cell in source:
		var corner: Vector3 = cell.corners[0]
		var key := Vector2i(roundi(corner.x / TILE), roundi(corner.z / TILE))
		if not heights.has(key):
			heights[key] = []
		var center_y: float = (corner.y + cell.corners[1].y + cell.corners[2].y + cell.corners[3].y) * 0.25
		heights[key].append(center_y)
	for node in layout.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		if shape.disabled or not shape.shape is BoxShape3D:
			continue
		var carrier := str(shape.get_parent().name)
		var is_landing := carrier.begins_with("Safe_") and "Landing" in carrier
		if not (is_landing or carrier.begins_with("Safe_Ramp_") or carrier.begins_with("Safe_Pier_") or carrier.begins_with("TrailCollision_")):
			continue
		var extent: Vector3 = shape.shape.size * 0.5
		var normal := shape.global_basis.y.normalized()
		if normal.y < 0.65:
			continue
		var top := shape.to_global(Vector3(0, extent.y, 0))
		var polygon := PackedVector2Array()
		for offset in [Vector2(-extent.x,-extent.z), Vector2(extent.x,-extent.z), Vector2(extent.x,extent.z), Vector2(-extent.x,extent.z)]:
			var corner := shape.to_global(Vector3(offset.x, extent.y, offset.y))
			polygon.append(Vector2(corner.x, corner.z))
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			bounds = bounds.expand(point)
		for col in range(floori(bounds.position.x / TILE), ceili(bounds.end.x / TILE)):
			for row in range(floori(bounds.position.y / TILE), ceili(bounds.end.y / TILE)):
				var center := Vector2((col + 0.5) * TILE, (row + 0.5) * TILE)
				if not Geometry2D.is_point_in_polygon(center, polygon):
					continue
				var height := top.y - (normal.x * (center.x - top.x) + normal.z * (center.y - top.z)) / normal.y
				var key := Vector2i(col, row)
				if not heights.has(key):
					heights[key] = []
				if heights[key].any(func(other: float): return absf(other - height) < 0.28):
					continue
				heights[key].append(height)
				var cell := square(col, row, height)
				for i in range(4):
					var corner: Vector3 = cell.corners[i]
					corner.y = top.y - (normal.x * (corner.x - top.x) + normal.z * (corner.z - top.z)) / normal.y
					cell.corners[i] = to_local(corner)
				cell["movement_cost"] = 1
				source.append(cell)
