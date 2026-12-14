class_name SeaStateProfile
extends RefCounted

## Perfil físico-artístico compartido de estado del mar (marea × clima) para todos los mapas con océano:
## Retiro del Dragón, Pecio del Rosa de los Vientos, Campamentos costeros y Viajes 2D.
## Mareas soportadas: "low" (Baja), "rising" / "medium" (Media / Creciente), "high" (Alta).
## Climas soportados: "clear" (Despejado), "fog" (Niebla), "rain" (Lluvia), "storm" (Tormenta violenta).

static func normalize_tide(raw_tide: String) -> String:
	var t := raw_tide.strip_edges().to_lower()
	match t:
		"low", "baja":
			return "low"
		"rising", "medium", "media", "creciente":
			return "rising"
		"high", "alta":
			return "high"
		_:
			return "low"

static func normalize_weather(raw_weather: String) -> String:
	var w := raw_weather.strip_edges().to_lower()
	match w:
		"storm", "tormenta":
			return "storm"
		"rain", "lluvia":
			return "rain"
		"fog", "niebla":
			return "fog"
		"snow", "nieve":
			return "snow"
		_:
			return "clear"

static func get_tide_label_es(raw_tide: String) -> String:
	match normalize_tide(raw_tide):
		"low":
			return "Baja"
		"rising":
			return "Media"
		"high":
			return "Alta"
		_:
			return "Baja"

static func compute(raw_tide: String, raw_weather: String, reduced_effects: bool = false) -> Dictionary:
	var tide := normalize_tide(raw_tide)
	var weather := normalize_weather(raw_weather)

	var water_y_offset := -0.34
	var tide_energy := 0.0
	var tide_amp_mul := 0.78
	var tide_foam_mul := 0.80
	var tide_speed_mul := 0.86
	match tide:
		"low":
			water_y_offset = -0.34
			tide_energy = 0.0
			tide_amp_mul = 0.78
			tide_foam_mul = 0.80
			tide_speed_mul = 0.86
		"rising":
			water_y_offset = 0.10
			tide_energy = 0.50
			tide_amp_mul = 1.04
			tide_foam_mul = 1.08
			tide_speed_mul = 1.04
		"high":
			water_y_offset = 0.44
			tide_energy = 1.0
			tide_amp_mul = 1.28
			tide_foam_mul = 1.34
			tide_speed_mul = 1.20

	var storm_factor := 0.0
	var base_retiro_amp := 0.088
	var base_retiro_speed := 0.042
	var base_retiro_foam := 0.78
	var base_pecio_amp := 0.22
	var base_pecio_speed := 1.00
	var base_pecio_foam := 1.48
	var base_camp_amp := 0.070
	var base_camp_speed := 0.92
	var spray_scale := 0.38
	var boat_bob_scale := 0.85

	match weather:
		"fog":
			storm_factor = 0.14
			base_retiro_amp = 0.052
			base_retiro_speed = 0.026
			base_retiro_foam = 0.66
			base_pecio_amp = 0.16
			base_pecio_speed = 0.78
			base_pecio_foam = 1.28
			base_camp_amp = 0.044
			base_camp_speed = 0.68
			spray_scale = 0.22
			boat_bob_scale = 0.58
		"rain":
			storm_factor = 0.50
			base_retiro_amp = 0.185
			base_retiro_speed = 0.068
			base_retiro_foam = 1.06
			base_pecio_amp = 0.34
			base_pecio_speed = 1.36
			base_pecio_foam = 1.88
			base_camp_amp = 0.155
			base_camp_speed = 1.38
			spray_scale = 0.76
			boat_bob_scale = 1.55
		"storm":
			storm_factor = 1.0
			base_retiro_amp = 0.40
			base_retiro_speed = 0.112
			base_retiro_foam = 1.52
			base_pecio_amp = 0.49
			base_pecio_speed = 1.78
			base_pecio_foam = 2.45
			base_camp_amp = 0.30
			base_camp_speed = 1.92
			spray_scale = 1.35
			boat_bob_scale = 2.85
		"snow":
			storm_factor = 0.32
			base_retiro_amp = 0.12
			base_retiro_speed = 0.050
			base_retiro_foam = 0.88
			base_pecio_amp = 0.26
			base_pecio_speed = 1.12
			base_pecio_foam = 1.62
			base_camp_amp = 0.105
			base_camp_speed = 1.08
			spray_scale = 0.52
			boat_bob_scale = 1.10
		_:
			# clear
			storm_factor = 0.0
			base_retiro_amp = 0.088
			base_retiro_speed = 0.042
			base_retiro_foam = 0.78
			base_pecio_amp = 0.22
			base_pecio_speed = 1.00
			base_pecio_foam = 1.48
			base_camp_amp = 0.070
			base_camp_speed = 0.92
			spray_scale = 0.38
			boat_bob_scale = 0.85

	var gentle_mul := 0.52 if reduced_effects else 1.0
	var retiro_amp := clampf(base_retiro_amp * tide_amp_mul * gentle_mul, 0.025, 0.52)
	var retiro_speed := clampf(base_retiro_speed * tide_speed_mul, 0.018, 0.15)
	var retiro_foam := clampf(base_retiro_foam * tide_foam_mul, 0.48, 2.25)

	# En Pecio, test_ship_environment exige wave_amplitude <= 0.60 y sincronía CPU/GPU/bote
	var pecio_amp := clampf(base_pecio_amp * lerpf(0.84, 1.18, tide_energy) * (0.72 if reduced_effects else 1.0), 0.10, 0.58)
	var pecio_speed := clampf(base_pecio_speed * tide_speed_mul, 0.55, 2.15)
	var pecio_foam := clampf(base_pecio_foam * tide_foam_mul, 0.85, 3.25)

	var camp_amp := clampf(base_camp_amp * tide_amp_mul * gentle_mul, 0.025, 0.40)
	var camp_speed := clampf(base_camp_speed * tide_speed_mul, 0.45, 2.40)
	var camp_whitecaps := clampf((0.45 + storm_factor * 1.45) * lerpf(0.80, 1.35, tide_energy), 0.25, 2.40)

	var final_spray := clampf(spray_scale * lerpf(0.55, 1.45, tide_energy) * (0.45 if reduced_effects else 1.0), 0.0, 2.0)
	var final_bob := clampf(boat_bob_scale * lerpf(0.76, 1.30, tide_energy) * (0.55 if reduced_effects else 1.0), 0.35, 3.80)

	return {
		"tide": tide,
		"weather": weather,
		"water_y_offset": water_y_offset,
		"tide_energy": tide_energy,
		"storm_factor": storm_factor,
		"retiro_wave_amp": retiro_amp,
		"retiro_wave_speed": retiro_speed,
		"retiro_foam_range": retiro_foam,
		"pecio_wave_amp": pecio_amp,
		"pecio_wave_speed": pecio_speed,
		"pecio_foam_dist": pecio_foam,
		"camp_wave_amp": camp_amp,
		"camp_wave_speed": camp_speed,
		"camp_whitecaps": camp_whitecaps,
		"spray_scale": final_spray,
		"boat_bob_scale": final_bob,
	}
