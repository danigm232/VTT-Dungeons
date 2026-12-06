class_name TravelSegment
extends RefCounted
## Immutable/configurable segment descriptor within a TravelRoute.
## Represents one continuous environmental band along the journey without tiled cloning.

var id: String = ""
var route_id: String = ""
var index_in_route: int = 0
var display_name: String = ""
var subtitle: String = ""
var km: float = 1.0
var base_minutes: float = 20.0
var biome_id: String = "coastal_cliffs"
var palette_key: String = "retiro_cliffs"
var shared_location_id: String = ""
var layer_preset: String = "coastal_cliffs"
var landmarks: Array[Dictionary] = []
var ambient_audio_id: String = "cliff_wind"
var secondary_audio_id: String = "ocean_surf"
var footstep_surface: String = "gravel"
var tidal_risk: bool = false
var high_tide_blocked: bool = false
var flooded_at_high_tide: bool = false
var escape_to_route_id: String = ""
var escape_to_segment_id: String = ""
var cinematic_trigger: String = ""
var encounter_weight: float = 1.0
var encounter_pool: Array[String] = []
var allow_camp_id: String = ""
var lighting_profile: String = "daylight_open"
var water_mode: String = "distant" ## none | distant | pools | springs | open_sea | cave_mouth
var wind_strength: float = 0.35
var mist_density: float = 0.08
var difficult_terrain_at_rising_tide: bool = false
var arrival_spawn_outbound: String = ""
var arrival_spawn_return: String = ""
var scene_width_px: float = 2400.0

static func from_dict(data: Dictionary) -> TravelSegment:
	var seg := TravelSegment.new()
	seg.id = String(data.get("id", ""))
	seg.route_id = String(data.get("route_id", ""))
	seg.index_in_route = int(data.get("index_in_route", 0))
	seg.display_name = String(data.get("display_name", seg.id))
	seg.subtitle = String(data.get("subtitle", ""))
	seg.km = float(data.get("km", 1.0))
	seg.base_minutes = float(data.get("base_minutes", 20.0))
	seg.biome_id = String(data.get("biome_id", "coastal_cliffs"))
	seg.palette_key = String(data.get("palette_key", "retiro_cliffs"))
	seg.shared_location_id = String(data.get("shared_location_id", ""))
	seg.layer_preset = String(data.get("layer_preset", seg.biome_id))
	var raw_landmarks = data.get("landmarks", [])
	if typeof(raw_landmarks) == TYPE_ARRAY:
		for item in raw_landmarks:
			if typeof(item) == TYPE_DICTIONARY:
				seg.landmarks.append(item.duplicate(true))
	seg.ambient_audio_id = String(data.get("ambient_audio_id", "cliff_wind"))
	seg.secondary_audio_id = String(data.get("secondary_audio_id", "ocean_surf"))
	seg.footstep_surface = String(data.get("footstep_surface", "gravel"))
	seg.tidal_risk = bool(data.get("tidal_risk", false))
	seg.high_tide_blocked = bool(data.get("high_tide_blocked", false))
	seg.flooded_at_high_tide = bool(data.get("flooded_at_high_tide", false))
	seg.escape_to_route_id = String(data.get("escape_to_route_id", ""))
	seg.escape_to_segment_id = String(data.get("escape_to_segment_id", ""))
	seg.cinematic_trigger = String(data.get("cinematic_trigger", ""))
	seg.encounter_weight = float(data.get("encounter_weight", 1.0))
	var raw_pool = data.get("encounter_pool", [])
	if typeof(raw_pool) == TYPE_ARRAY:
		for eid in raw_pool:
			seg.encounter_pool.append(String(eid))
	seg.allow_camp_id = String(data.get("allow_camp_id", ""))
	seg.lighting_profile = String(data.get("lighting_profile", "daylight_open"))
	seg.water_mode = String(data.get("water_mode", "distant"))
	seg.wind_strength = float(data.get("wind_strength", 0.35))
	seg.mist_density = float(data.get("mist_density", 0.08))
	seg.difficult_terrain_at_rising_tide = bool(data.get("difficult_terrain_at_rising_tide", false))
	seg.arrival_spawn_outbound = String(data.get("arrival_spawn_outbound", ""))
	seg.arrival_spawn_return = String(data.get("arrival_spawn_return", ""))
	seg.scene_width_px = float(data.get("scene_width_px", 2400.0))
	return seg

func to_dict() -> Dictionary:
	return {
		"id": id,
		"route_id": route_id,
		"index_in_route": index_in_route,
		"display_name": display_name,
		"subtitle": subtitle,
		"km": km,
		"base_minutes": base_minutes,
		"biome_id": biome_id,
		"palette_key": palette_key,
		"shared_location_id": shared_location_id,
		"layer_preset": layer_preset,
		"landmarks": landmarks.duplicate(true),
		"ambient_audio_id": ambient_audio_id,
		"secondary_audio_id": secondary_audio_id,
		"footstep_surface": footstep_surface,
		"tidal_risk": tidal_risk,
		"high_tide_blocked": high_tide_blocked,
		"flooded_at_high_tide": flooded_at_high_tide,
		"escape_to_route_id": escape_to_route_id,
		"escape_to_segment_id": escape_to_segment_id,
		"cinematic_trigger": cinematic_trigger,
		"encounter_weight": encounter_weight,
		"encounter_pool": encounter_pool.duplicate(),
		"allow_camp_id": allow_camp_id,
		"lighting_profile": lighting_profile,
		"water_mode": water_mode,
		"wind_strength": wind_strength,
		"mist_density": mist_density,
		"difficult_terrain_at_rising_tide": difficult_terrain_at_rising_tide,
		"arrival_spawn_outbound": arrival_spawn_outbound,
		"arrival_spawn_return": arrival_spawn_return,
		"scene_width_px": scene_width_px,
	}
