class_name TravelWeather
extends RefCounted
## Weather state machine synchronized with VttRoleUi and 2D atmosphere/ocean/foliage shaders.

signal weather_changed(kind: int, intensity: float)

var current_kind: int = TravelTypes.WeatherKind.CLEAR
var target_kind: int = TravelTypes.WeatherKind.CLEAR
var intensity: float = 0.0
var wind_strength: float = 0.25
var rain_amount: float = 0.0
var fog_density: float = 0.08
var thunder_timer: float = 0.0
var storm_flash: float = 0.0
var _sim_minutes_accum: float = 0.0

func set_weather(kind_or_str, instant: bool = false) -> void:
	var kind: int = kind_or_str if typeof(kind_or_str) == TYPE_INT else TravelTypes.weather_from_string(String(kind_or_str))
	target_kind = kind
	if instant:
		current_kind = kind
		_apply_targets(1.0)
	weather_changed.emit(current_kind, intensity)

func advance_minutes(game_minutes: float) -> void:
	if game_minutes <= 0.0:
		return
	_sim_minutes_accum += game_minutes
	update(clampf(game_minutes * 0.05, 0.02, 1.0))

func update(dt: float) -> Dictionary:
	if current_kind != target_kind:
		current_kind = target_kind
	_apply_targets(clampf(dt * 1.4, 0.05, 1.0))
	if current_kind == TravelTypes.WeatherKind.STORM:
		thunder_timer -= dt
		if thunder_timer <= 0.0:
			storm_flash = 1.0
			thunder_timer = 7.5
		else:
			storm_flash = maxf(0.0, storm_flash - dt * 2.8)
	else:
		storm_flash = maxf(0.0, storm_flash - dt * 3.0)
	return to_dict()

func _apply_targets(blend: float) -> void:
	var t_wind := 0.25
	var t_rain := 0.0
	var t_fog := 0.08
	var t_int := 0.0
	match target_kind:
		TravelTypes.WeatherKind.BREEZE:
			t_wind = 0.55
			t_fog = 0.10
			t_int = 0.25
		TravelTypes.WeatherKind.OVERCAST:
			t_wind = 0.42
			t_fog = 0.22
			t_int = 0.45
		TravelTypes.WeatherKind.MIST:
			t_wind = 0.22
			t_fog = 0.58
			t_int = 0.60
		TravelTypes.WeatherKind.RAIN:
			t_wind = 0.65
			t_rain = 0.72
			t_fog = 0.34
			t_int = 0.80
		TravelTypes.WeatherKind.STORM:
			t_wind = 1.0
			t_rain = 1.0
			t_fog = 0.48
			t_int = 1.0
		_:
			pass
	wind_strength = lerpf(wind_strength, t_wind, blend)
	rain_amount = lerpf(rain_amount, t_rain, blend)
	fog_density = lerpf(fog_density, t_fog, blend)
	intensity = lerpf(intensity, t_int, blend)

func get_table_weather_string() -> String:
	return TravelTypes.weather_to_string(current_kind)

func get_wave_choppiness() -> float:
	match current_kind:
		TravelTypes.WeatherKind.STORM:
			return 1.0
		TravelTypes.WeatherKind.RAIN:
			return 0.72
		TravelTypes.WeatherKind.BREEZE:
			return 0.42
		_:
			return 0.18

func to_dict() -> Dictionary:
	return {
		"current_kind": current_kind,
		"weather_str": TravelTypes.weather_to_string(current_kind),
		"intensity": intensity,
		"wind_strength": wind_strength,
		"rain_amount": rain_amount,
		"fog_density": fog_density,
		"storm_flash": storm_flash,
	}

func apply_dict(data: Dictionary) -> void:
	if data.has("weather_str"):
		set_weather(String(data["weather_str"]), true)
	elif data.has("current_kind"):
		set_weather(int(data["current_kind"]), true)
