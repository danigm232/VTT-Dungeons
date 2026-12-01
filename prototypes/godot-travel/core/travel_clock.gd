class_name TravelClock
extends RefCounted
## Integrated Stormwreck travel clock synced with VttRoleUi clock_seconds.
## Supports 7 continuous visual phases mapped onto canon day/dusk/night states and multi-day tracking.

signal time_updated(clock_seconds: int, day_count: int, phase: int)

var day_count: int = 1
var clock_seconds: int = 8 * 3600 ## Default 08:00

func set_clock(p_seconds: int, p_day_count: int = 1) -> void:
	var total := maxi(0, p_seconds)
	day_count = maxi(1, p_day_count) + int(total / 86400)
	clock_seconds = total % 86400
	time_updated.emit(clock_seconds, day_count, get_day_phase())

func advance_game_minutes(minutes: float) -> void:
	if minutes <= 0.0:
		return
	var sec_delta := int(round(minutes * 60.0))
	var combined := clock_seconds + sec_delta
	while combined >= 86400:
		combined -= 86400
		day_count += 1
	clock_seconds = combined
	time_updated.emit(clock_seconds, day_count, get_day_phase())

func get_hour_float() -> float:
	return float(clock_seconds) / 3600.0

func total_elapsed_minutes() -> float:
	return float(maxi(0, day_count - 1)) * 1440.0 + float(clock_seconds) / 60.0

func get_time_hhmm() -> String:
	var hours := int(clock_seconds / 3600) % 24
	var mins := int((clock_seconds % 3600) / 60)
	return "%02d:%02d" % [hours, mins]

func get_day_phase() -> int:
	var h := get_hour_float()
	if h >= 5.0 and h < 7.0:
		return TravelTypes.DayPhase.DAWN
	if h >= 7.0 and h < 11.0:
		return TravelTypes.DayPhase.MORNING
	if h >= 11.0 and h < 15.0:
		return TravelTypes.DayPhase.NOON
	if h >= 15.0 and h < 18.0:
		return TravelTypes.DayPhase.AFTERNOON
	if h >= 18.0 and h < 20.0:
		return TravelTypes.DayPhase.SUNSET
	if h >= 20.0 and h < 21.5:
		return TravelTypes.DayPhase.DUSK
	return TravelTypes.DayPhase.NIGHT

func get_day_phase_label() -> String:
	match get_day_phase():
		TravelTypes.DayPhase.DAWN:
			return "Amanecer"
		TravelTypes.DayPhase.MORNING:
			return "Mañana"
		TravelTypes.DayPhase.NOON:
			return "Mediodía"
		TravelTypes.DayPhase.AFTERNOON:
			return "Tarde"
		TravelTypes.DayPhase.SUNSET:
			return "Atardecer"
		TravelTypes.DayPhase.DUSK:
			return "Crepúsculo"
		_:
			return "Noche"

func get_env_time() -> String:
	return TravelTypes.day_phase_to_env_time(get_day_phase())

func is_night_or_dusk() -> bool:
	var h := get_hour_float()
	return h >= 20.0 or h < 5.5

func get_ambient_darkness() -> float:
	## 0.0 = bright midday, 1.0 = deep night (still artistically readable in shader)
	var h := get_hour_float()
	if h >= 8.0 and h <= 16.5:
		return 0.0
	if h > 16.5 and h < 21.5:
		return clampf((h - 16.5) / 5.0, 0.0, 1.0)
	if h >= 4.5 and h < 8.0:
		return clampf(1.0 - (h - 4.5) / 3.5, 0.0, 1.0)
	return 1.0

func get_sun_angle_normalized() -> float:
	var h := get_hour_float()
	if h < 5.5 or h > 20.5:
		return -1.0
	return clampf((h - 5.5) / 15.0, 0.0, 1.0)

func to_dict() -> Dictionary:
	return {
		"day_count": day_count,
		"clock_seconds": clock_seconds,
	}

func apply_dict(data: Dictionary) -> void:
	set_clock(int(data.get("clock_seconds", clock_seconds)), int(data.get("day_count", day_count)))
