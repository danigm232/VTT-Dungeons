class_name TravelRoute
extends RefCounted
## Bidirectional configurable route definition connecting two campaign locations.
## Outbound iterates segments 0..N-1; Return iterates N-1..0 without flipping asymmetric world landmarks.

var id: String = ""
var delivery_tier: int = 1 ## 1 = implemented Delivery 1, 2 = configured stub Delivery 2
var implemented: bool = true
var display_name: String = ""
var origin_map_id: String = "retiro"
var origin_exit_id: String = ""
var origin_spawn_id: String = ""
var destination_map_id: String = "pleamar"
var destination_exit_id: String = ""
var destination_spawn_id: String = ""
var destination_alt_spawn_id: String = ""
var total_km: float = 0.0
var base_minutes: float = 0.0
var transport_mode: int = TravelTypes.TransportMode.FOOT
var outbound_screen_dir: int = 1 ## +1 = outbound advances right (+X), -1 = outbound advances left (-X, e.g. R1)
var bidirectional: bool = true
var requires_rowboat: bool = false
var tide_sensitive: bool = false
var default_weather: int = TravelTypes.WeatherKind.CLEAR
var subtitle: String = ""
var notes: String = ""
var segments: Array[TravelSegment] = []

static func from_dict(data: Dictionary) -> TravelRoute:
	var r := TravelRoute.new()
	r.id = String(data.get("id", ""))
	r.delivery_tier = int(data.get("delivery_tier", 1))
	r.implemented = bool(data.get("implemented", r.delivery_tier == 1))
	r.display_name = String(data.get("display_name", r.id))
	r.origin_map_id = String(data.get("origin_map_id", "retiro"))
	r.origin_exit_id = String(data.get("origin_exit_id", ""))
	r.origin_spawn_id = String(data.get("origin_spawn_id", ""))
	r.destination_map_id = String(data.get("destination_map_id", "pleamar"))
	r.destination_exit_id = String(data.get("destination_exit_id", ""))
	r.destination_spawn_id = String(data.get("destination_spawn_id", ""))
	r.destination_alt_spawn_id = String(data.get("destination_alt_spawn_id", ""))
	r.total_km = float(data.get("total_km", 0.0))
	r.base_minutes = float(data.get("base_minutes", 0.0))
	var mode_str := String(data.get("transport_mode", "foot")).to_lower()
	r.transport_mode = TravelTypes.TransportMode.BOAT if mode_str == "boat" else TravelTypes.TransportMode.FOOT
	r.outbound_screen_dir = -1 if int(data.get("outbound_screen_dir", 1)) < 0 else 1
	r.bidirectional = bool(data.get("bidirectional", true))
	r.requires_rowboat = bool(data.get("requires_rowboat", r.transport_mode == TravelTypes.TransportMode.BOAT))
	r.tide_sensitive = bool(data.get("tide_sensitive", false))
	r.default_weather = TravelTypes.weather_from_string(String(data.get("default_weather", "clear")))
	r.subtitle = String(data.get("subtitle", ""))
	r.notes = String(data.get("notes", ""))
	var raw_segs = data.get("segments", [])
	if typeof(raw_segs) == TYPE_ARRAY:
		var idx := 0
		for sdata in raw_segs:
			if typeof(sdata) == TYPE_DICTIONARY:
				var merged := (sdata as Dictionary).duplicate(true)
				if not merged.has("route_id"):
					merged["route_id"] = r.id
				merged["index_in_route"] = idx
				r.segments.append(TravelSegment.from_dict(merged))
				idx += 1
	if r.total_km <= 0.0 and not r.segments.is_empty():
		var sum_km := 0.0
		var sum_min := 0.0
		for seg in r.segments:
			sum_km += seg.km
			sum_min += seg.base_minutes
		r.total_km = sum_km
		r.base_minutes = sum_min
	return r

func get_ordered_segments(direction: int) -> Array[TravelSegment]:
	var out: Array[TravelSegment] = []
	if direction == TravelTypes.Direction.RETURN:
		for i in range(segments.size() - 1, -1, -1):
			out.append(segments[i])
	else:
		for seg in segments:
			out.append(seg)
	return out

func get_segment_by_id(seg_id: String) -> TravelSegment:
	for seg in segments:
		if seg.id == seg_id:
			return seg
	return null

func get_segment_at_outbound_km(outbound_km: float) -> TravelSegment:
	if segments.is_empty():
		return null
	var acc := 0.0
	for seg in segments:
		acc += seg.km
		if outbound_km <= acc + 0.0001:
			return seg
	return segments[segments.size() - 1]

func get_segment_outbound_range(seg_id: String) -> Vector2:
	var acc := 0.0
	for seg in segments:
		var start_km := acc
		var end_km := acc + seg.km
		if seg.id == seg_id:
			return Vector2(start_km, end_km)
		acc = end_km
	return Vector2(0.0, total_km)

func get_target_for_direction(direction: int, chosen_spawn: String = "") -> Dictionary:
	if direction == TravelTypes.Direction.RETURN:
		return {
			"map_id": origin_map_id,
			"spawn_id": chosen_spawn if not chosen_spawn.is_empty() else origin_spawn_id,
			"exit_id": origin_exit_id,
		}
	return {
		"map_id": destination_map_id,
		"spawn_id": chosen_spawn if not chosen_spawn.is_empty() else destination_spawn_id,
		"exit_id": destination_exit_id,
	}

func km_to_world_x(outbound_km: float, px_per_km: float) -> float:
	if outbound_screen_dir < 0:
		return (total_km - outbound_km) * px_per_km
	return outbound_km * px_per_km

func world_x_to_km(world_x: float, px_per_km: float) -> float:
	var ppk := maxf(1.0, px_per_km)
	if outbound_screen_dir < 0:
		return clampf(total_km - (world_x / ppk), 0.0, total_km)
	return clampf(world_x / ppk, 0.0, total_km)

func to_dict() -> Dictionary:
	var seg_dicts: Array[Dictionary] = []
	for seg in segments:
		seg_dicts.append(seg.to_dict())
	return {
		"id": id,
		"delivery_tier": delivery_tier,
		"implemented": implemented,
		"display_name": display_name,
		"origin_map_id": origin_map_id,
		"origin_exit_id": origin_exit_id,
		"origin_spawn_id": origin_spawn_id,
		"destination_map_id": destination_map_id,
		"destination_exit_id": destination_exit_id,
		"destination_spawn_id": destination_spawn_id,
		"destination_alt_spawn_id": destination_alt_spawn_id,
		"total_km": total_km,
		"base_minutes": base_minutes,
		"transport_mode": "boat" if transport_mode == TravelTypes.TransportMode.BOAT else "foot",
		"outbound_screen_dir": outbound_screen_dir,
		"bidirectional": bidirectional,
		"requires_rowboat": requires_rowboat,
		"tide_sensitive": tide_sensitive,
		"default_weather": TravelTypes.weather_to_string(default_weather),
		"subtitle": subtitle,
		"notes": notes,
		"segments": seg_dicts,
	}
