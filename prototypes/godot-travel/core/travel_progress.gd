class_name TravelProgress
extends RefCounted
## Tracks continuous km, time elapsed, direction, segment boundaries, and branch switches.
## World position is always expressed in outbound_km (0 = origin, total_km = destination)
## so return journeys walk backwards along the exact world geometry without horizontal mirroring.

signal progressed(outbound_km: float, segment: TravelSegment, ratio: float)
signal segment_changed(old_segment: TravelSegment, new_segment: TravelSegment)
signal direction_changed(new_direction: int)
signal arrived(target_info: Dictionary)

var route: TravelRoute = null
var direction: int = TravelTypes.Direction.OUTBOUND
var outbound_km: float = 0.0
var elapsed_game_minutes: float = 0.0
var segment_elapsed_minutes: float = 0.0
var playback_speed: float = 1.0
var paused: bool = false
var manual_mode: bool = false
var has_arrived: bool = false
var current_segment: TravelSegment = null
var active_camp_return_km: float = -1.0

func start_route(p_route: TravelRoute, p_direction: int = TravelTypes.Direction.OUTBOUND, initial_km: float = -1.0) -> void:
	route = p_route
	direction = p_direction
	has_arrived = false
	paused = false
	elapsed_game_minutes = 0.0
	segment_elapsed_minutes = 0.0
	if initial_km >= 0.0:
		outbound_km = clampf(initial_km, 0.0, route.total_km)
	else:
		outbound_km = route.total_km if direction == TravelTypes.Direction.RETURN else 0.0
	current_segment = route.get_segment_at_outbound_km(outbound_km)

func get_traveled_km() -> float:
	if route == null:
		return 0.0
	return (route.total_km - outbound_km) if direction == TravelTypes.Direction.RETURN else outbound_km

func get_remaining_km() -> float:
	if route == null:
		return 0.0
	return maxf(0.0, route.total_km - get_traveled_km())

func get_progress_ratio() -> float:
	if route == null or route.total_km <= 0.001:
		return 0.0
	return clampf(get_traveled_km() / route.total_km, 0.0, 1.0)

func get_segment_world_ratio() -> float:
	if route == null or current_segment == null:
		return 0.0
	var rng := route.get_segment_outbound_range(current_segment.id)
	var span := maxf(0.001, rng.y - rng.x)
	return clampf((outbound_km - rng.x) / span, 0.0, 1.0)

func get_segment_travel_ratio() -> float:
	var r := get_segment_world_ratio()
	return (1.0 - r) if direction == TravelTypes.Direction.RETURN else r

func advance_real_delta(dt_real: float, rate_multiplier: float = 1.0, forced_manual_step: bool = false) -> Dictionary:
	var result := {
		"game_minutes_delta": 0.0,
		"km_delta": 0.0,
		"segment_changed": false,
		"arrived": false,
		"old_segment": current_segment,
		"new_segment": current_segment,
	}
	if route == null or has_arrived:
		return result
	if (paused or manual_mode) and not forced_manual_step:
		return result
	var game_min_delta := dt_real * playback_speed * (60.0 / TravelTypes.TIME_COMPRESSION_RATIO) * 0.5
	# Wait: Verify scaling!
	# At TIME_COMPRESSION_RATIO = 30.0: 1 real second = 0.5 game minutes = 30 game seconds.
	# Let's compute directly: game_seconds = dt_real * playback_speed * TIME_COMPRESSION_RATIO
	game_min_delta = (dt_real * playback_speed * TravelTypes.TIME_COMPRESSION_RATIO) / 60.0
	return advance_game_minutes(game_min_delta, rate_multiplier)

func advance_game_minutes(game_min_delta: float, rate_multiplier: float = 1.0) -> Dictionary:
	var result := {
		"game_minutes_delta": 0.0,
		"km_delta": 0.0,
		"segment_changed": false,
		"arrived": false,
		"old_segment": current_segment,
		"new_segment": current_segment,
	}
	if route == null or has_arrived or game_min_delta <= 0.0:
		return result

	var remaining_budget := game_min_delta
	var first_old := current_segment
	var total_actual_min := 0.0
	var total_actual_km := 0.0
	var any_seg_changed := false
	var guard := 0

	# Split simulation faithfully at segment boundaries so speed/minutes/events never blur or drop across boundaries.
	while remaining_budget > 0.0001 and not has_arrived and guard < 16:
		guard += 1
		var seg := route.get_segment_at_outbound_km(outbound_km)
		if seg == null:
			break
		var seg_rng := route.get_segment_outbound_range(seg.id)
		var boundary_km := seg_rng.x if direction == TravelTypes.Direction.RETURN else seg_rng.y
		var base_km_per_min := seg.km / maxf(0.1, seg.base_minutes)
		var eff_rate := maxf(0.05, base_km_per_min * rate_multiplier)
		var sign_dir := -1.0 if direction == TravelTypes.Direction.RETURN else 1.0

		var desired_km := remaining_budget * eff_rate
		var dist_to_boundary := absf(boundary_km - outbound_km)
		var step_km := desired_km
		var crossed_boundary := false
		if dist_to_boundary > 0.0001 and desired_km >= dist_to_boundary:
			step_km = dist_to_boundary + (0.0005 if (boundary_km > 0.0 and boundary_km < route.total_km) else 0.0)
			crossed_boundary = true

		var next_km := clampf(outbound_km + sign_dir * step_km, 0.0, route.total_km)
		var actual_km := absf(next_km - outbound_km)
		var actual_min := actual_km / eff_rate
		if actual_km <= 0.00001:
			break

		outbound_km = next_km
		elapsed_game_minutes += actual_min
		segment_elapsed_minutes += actual_min
		total_actual_min += actual_min
		total_actual_km += actual_km
		remaining_budget = maxf(0.0, remaining_budget - actual_min)

		var new_seg := route.get_segment_at_outbound_km(outbound_km)
		if new_seg != current_segment:
			var prev_seg := current_segment
			current_segment = new_seg
			segment_elapsed_minutes = 0.0
			any_seg_changed = true
			segment_changed.emit(prev_seg, new_seg)
			if crossed_boundary:
				break

		var reached_end := (direction == TravelTypes.Direction.OUTBOUND and outbound_km >= route.total_km - 0.0001) \
			or (direction == TravelTypes.Direction.RETURN and outbound_km <= 0.0001)
		if reached_end:
			has_arrived = true
			result["arrived"] = true
			arrived.emit(route.get_target_for_direction(direction))
			break

	result["game_minutes_delta"] = total_actual_min
	result["km_delta"] = total_actual_km
	result["segment_changed"] = any_seg_changed
	result["old_segment"] = first_old
	result["new_segment"] = current_segment
	progressed.emit(outbound_km, current_segment, get_progress_ratio())
	return result

func jump_to_outbound_km(target_km: float) -> void:
	if route == null:
		return
	var old := current_segment
	outbound_km = clampf(target_km, 0.0, route.total_km)
	has_arrived = false
	current_segment = route.get_segment_at_outbound_km(outbound_km)
	if old != current_segment:
		segment_elapsed_minutes = 0.0
		segment_changed.emit(old, current_segment)
	progressed.emit(outbound_km, current_segment, get_progress_ratio())

func summarize_current_segment(rate_multiplier: float = 1.0) -> Dictionary:
	if route == null or current_segment == null or has_arrived:
		return {"game_minutes_delta": 0.0, "km_delta": 0.0}
	var rng := route.get_segment_outbound_range(current_segment.id)
	var target_km := rng.x if direction == TravelTypes.Direction.RETURN else rng.y
	var km_left := absf(target_km - outbound_km)
	if km_left < 0.001:
		km_left = 0.05
	var base_km_per_min := current_segment.km / maxf(0.1, current_segment.base_minutes)
	var eff_rate := maxf(0.05, base_km_per_min * rate_multiplier)
	var mins_needed := (km_left + 0.01) / eff_rate
	return advance_game_minutes(mins_needed, rate_multiplier)

func reverse_direction() -> void:
	direction = TravelTypes.Direction.OUTBOUND if direction == TravelTypes.Direction.RETURN else TravelTypes.Direction.RETURN
	has_arrived = false
	current_segment = route.get_segment_at_outbound_km(outbound_km) if route else null
	direction_changed.emit(direction)
	progressed.emit(outbound_km, current_segment, get_progress_ratio())

func switch_branch(new_route: TravelRoute, target_segment_id: String, local_world_ratio: float = 0.5) -> void:
	var old := current_segment
	route = new_route
	has_arrived = false
	var rng := new_route.get_segment_outbound_range(target_segment_id)
	outbound_km = lerpf(rng.x, rng.y, clampf(local_world_ratio, 0.0, 1.0))
	current_segment = new_route.get_segment_at_outbound_km(outbound_km)
	segment_elapsed_minutes = 0.0
	if old != current_segment:
		segment_changed.emit(old, current_segment)
	progressed.emit(outbound_km, current_segment, get_progress_ratio())

func switch_branch_to_km(new_route: TravelRoute, target_outbound_km: float) -> void:
	var old := current_segment
	route = new_route
	has_arrived = false
	outbound_km = clampf(target_outbound_km, 0.0, new_route.total_km)
	current_segment = new_route.get_segment_at_outbound_km(outbound_km)
	segment_elapsed_minutes = 0.0
	if old != current_segment:
		segment_changed.emit(old, current_segment)
	progressed.emit(outbound_km, current_segment, get_progress_ratio())

func to_dict() -> Dictionary:
	return {
		"route_id": route.id if route else "",
		"direction": TravelTypes.direction_to_string(direction),
		"outbound_km": outbound_km,
		"elapsed_game_minutes": elapsed_game_minutes,
		"segment_elapsed_minutes": segment_elapsed_minutes,
		"playback_speed": playback_speed,
		"paused": paused,
		"manual_mode": manual_mode,
		"has_arrived": has_arrived,
		"current_segment_id": current_segment.id if current_segment else "",
		"active_camp_return_km": active_camp_return_km,
	}

func apply_dict(data: Dictionary) -> void:
	if data.has("direction"):
		direction = TravelTypes.direction_from_string(String(data["direction"]))
	if data.has("outbound_km") and route != null:
		outbound_km = clampf(float(data["outbound_km"]), 0.0, route.total_km)
		current_segment = route.get_segment_at_outbound_km(outbound_km)
	elapsed_game_minutes = float(data.get("elapsed_game_minutes", elapsed_game_minutes))
	segment_elapsed_minutes = float(data.get("segment_elapsed_minutes", segment_elapsed_minutes))
	playback_speed = float(data.get("playback_speed", playback_speed))
	paused = bool(data.get("paused", paused))
	manual_mode = bool(data.get("manual_mode", manual_mode))
	has_arrived = bool(data.get("has_arrived", has_arrived))
	active_camp_return_km = float(data.get("active_camp_return_km", active_camp_return_km))
