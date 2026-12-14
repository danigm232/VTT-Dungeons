class_name TravelWeather
extends RefCounted
## V3 Cinematic Weather State Machine:
## Smooth transitions across Clear/Breeze/Overcast/Mist/Rain/Storm, rolling wind gusts,
## realistic infrequent lightning + physically delayed thunder cue, post-rain rainbow window,
## and tabletop-friendly Reduced Effects mode.

signal weather_changed(kind: int, intensity: float)
signal lightning_flashed(strength: float)
signal thunder_triggered(strength: float)

var current_kind: int = TravelTypes.WeatherKind.CLEAR
var target_kind: int = TravelTypes.WeatherKind.CLEAR
var intensity: float = 0.0
var wind_strength: float = 0.25
var wind_direction: float = -1.0 ## Predominant coastal wind direction (-1 = east-to-west sea breeze, +1 = west-to-east)
var wind_override: float = -1.0 ## Optional explicit DM wind override (0.0 calm .. 1.25 strong gale)
var gust_strength: float = 0.0
var rain_amount: float = 0.0
var fog_density: float = 0.08
var storm_deck: float = 0.0
var thunder_timer: float = 4.5
var storm_flash: float = 0.0
var pending_thunder_delay: float = -1.0
var pending_thunder_strength: float = 0.0
var rainbow_strength: float = 0.0
var reduced_effects: bool = false
var _was_wet_recently: bool = false
var _gust_phase: float = 0.0
var _sim_minutes_accum: float = 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 20261202

func set_reduced_effects(enabled: bool) -> void:
	reduced_effects = enabled
	if reduced_effects:
		storm_flash = minf(storm_flash, 0.18)

func set_weather(kind_or_str, instant: bool = false) -> void:
	var kind: int = kind_or_str if typeof(kind_or_str) == TYPE_INT else TravelTypes.weather_from_string(String(kind_or_str))
	var prev_was_rain := current_kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM]
	target_kind = kind
	if prev_was_rain and kind in [TravelTypes.WeatherKind.CLEAR, TravelTypes.WeatherKind.BREEZE]:
		_was_wet_recently = true
		rainbow_strength = 0.95
	elif kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM, TravelTypes.WeatherKind.MIST]:
		_was_wet_recently = (kind in [TravelTypes.WeatherKind.RAIN, TravelTypes.WeatherKind.STORM])
		rainbow_strength = 0.0
	if instant:
		current_kind = kind
		_apply_targets(1.0)
	weather_changed.emit(current_kind, intensity)

func set_wind_override(level_or_val) -> void:
	if typeof(level_or_val) == TYPE_STRING:
		match String(level_or_val).strip_edges().to_lower():
			"auto":
				wind_override = -1.0
			"calm", "calma":
				wind_override = 0.02
				gust_strength = 0.0
			"breeze", "brisa":
				wind_override = 0.42
			"moderate", "moderado":
				wind_override = 0.65
			"strong", "fuerte":
				wind_override = 0.92
			"storm", "tormenta":
				wind_override = 1.15
	else:
		wind_override = clampf(float(level_or_val), -1.0, 1.35)
	if wind_override >= 0.0:
		wind_strength = wind_override

func trigger_wind_gust(boost: float = 0.85) -> void:
	gust_strength = maxf(gust_strength, clampf(boost, 0.15, 1.25))

func trigger_manual_lightning(strength: float = 0.88) -> void:
	var capped := minf(strength, 0.20) if reduced_effects else clampf(strength, 0.25, 1.0)
	storm_flash = capped
	pending_thunder_delay = _rng.randf_range(0.45, 1.35)
	pending_thunder_strength = clampf(strength, 0.35, 1.0)
	lightning_flashed.emit(capped)

func trigger_lightning_now(strength: float = 0.88) -> void:
	trigger_manual_lightning(strength)

func advance_minutes(game_minutes: float) -> void:
	if game_minutes <= 0.0:
		return
	_sim_minutes_accum += game_minutes
	update(clampf(game_minutes * 0.05, 0.02, 1.0))

func update(dt: float) -> Dictionary:
	if current_kind != target_kind:
		current_kind = target_kind
	_apply_targets(clampf(dt * 1.4, 0.05, 1.0))

	# Natural rolling coastal wind gusts (stronger in Breeze/Rain/Storm)
	_gust_phase += dt * (0.42 + wind_strength * 0.65)
	var base_gust := maxf(0.0, sin(_gust_phase) * sin(_gust_phase * 2.3 + 1.1)) * wind_strength * (0.45 if reduced_effects else 0.78)
	gust_strength = lerpf(gust_strength, base_gust, clampf(dt * 1.8, 0.04, 1.0))

	# Infrequent cinematic lightning + physically delayed thunder (never excessive!)
	if current_kind == TravelTypes.WeatherKind.STORM:
		thunder_timer -= dt
		if thunder_timer <= 0.0:
			var flash_peak := 0.18 if reduced_effects else _rng.randf_range(0.72, 0.96)
			storm_flash = flash_peak
			thunder_timer = _rng.randf_range(11.0, 19.0) if reduced_effects else _rng.randf_range(8.5, 15.5)
			pending_thunder_delay = _rng.randf_range(0.55, 1.45)
			pending_thunder_strength = _rng.randf_range(0.65, 1.0)
			lightning_flashed.emit(flash_peak)
		else:
			storm_flash = maxf(0.0, storm_flash - dt * (2.2 if reduced_effects else 3.2))
	else:
		storm_flash = maxf(0.0, storm_flash - dt * 3.5)

	if pending_thunder_delay >= 0.0:
		pending_thunder_delay -= dt
		if pending_thunder_delay <= 0.0:
			pending_thunder_delay = -1.0
			thunder_triggered.emit(pending_thunder_strength)

	# Gentle post-rain rainbow fade after storm clears into sunlight
	if rainbow_strength > 0.001:
		rainbow_strength = maxf(0.0, rainbow_strength - dt * 0.032)

	return to_dict()

func _apply_targets(blend: float) -> void:
	var t_wind := 0.22
	var t_rain := 0.0
	var t_fog := 0.07
	var t_int := 0.0
	var t_deck := 0.0
	match target_kind:
		TravelTypes.WeatherKind.BREEZE:
			t_wind = 0.58
			t_fog = 0.10
			t_int = 0.25
			t_deck = 0.08
		TravelTypes.WeatherKind.OVERCAST:
			t_wind = 0.44
			t_fog = 0.24
			t_int = 0.48
			t_deck = 0.55
		TravelTypes.WeatherKind.MIST:
			t_wind = 0.24
			t_fog = 0.64
			t_int = 0.62
			t_deck = 0.45
		TravelTypes.WeatherKind.RAIN:
			t_wind = 0.68
			t_rain = 0.76
			t_fog = 0.36
			t_int = 0.82
			t_deck = 0.80
		TravelTypes.WeatherKind.STORM:
			t_wind = 1.0
			t_rain = 1.0
			t_fog = 0.50
			t_int = 1.0
			t_deck = 1.0
		_:
			pass
	if wind_override >= 0.0:
		t_wind = wind_override
	wind_strength = lerpf(wind_strength, t_wind, blend)
	rain_amount = lerpf(rain_amount, t_rain, blend)
	fog_density = lerpf(fog_density, t_fog, blend)
	intensity = lerpf(intensity, t_int, blend)
	storm_deck = lerpf(storm_deck, t_deck, blend)

func get_table_weather_string() -> String:
	return TravelTypes.weather_to_string(current_kind)

func get_wave_choppiness() -> float:
	var g := gust_strength * 0.18
	match current_kind:
		TravelTypes.WeatherKind.STORM:
			return 1.0
		TravelTypes.WeatherKind.RAIN:
			return clampf(0.76 + g, 0.55, 0.98)
		TravelTypes.WeatherKind.BREEZE:
			return clampf(0.45 + g, 0.25, 0.72)
		TravelTypes.WeatherKind.OVERCAST:
			return 0.30
		_:
			return 0.14

func to_dict() -> Dictionary:
	return {
		"current_kind": current_kind,
		"weather_str": TravelTypes.weather_to_string(current_kind),
		"intensity": intensity,
		"wind_strength": wind_strength,
		"gust_strength": gust_strength,
		"rain_amount": rain_amount,
		"fog_density": fog_density,
		"storm_deck": storm_deck,
		"storm_flash": storm_flash,
		"rainbow_strength": rainbow_strength,
		"reduced_effects": reduced_effects,
	}

func apply_dict(data: Dictionary) -> void:
	if data.has("reduced_effects"):
		reduced_effects = bool(data["reduced_effects"])
	if data.has("weather_str"):
		set_weather(String(data["weather_str"]), true)
	elif data.has("current_kind"):
		set_weather(int(data["current_kind"]), true)
