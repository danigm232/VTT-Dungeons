class_name TravelTide
extends RefCounted
## Canon Stormwreck tide engine (Adventure p. 17: 6h cycle):
## 00:00 - 06:00 -> Baja (Low)
## 06:00 - 12:00 -> Alta (High)
## 12:00 - 18:00 -> Baja (Low)
## 18:00 - 24:00 -> Alta (High)
## Also manages rising warnings and 5 non-lethal tactical choices on flooded routes.

signal tide_changed(new_level: int, water_height_norm: float)
signal tide_warning_triggered(minutes_until_high: float, segment: TravelSegment)

var manual_override: int = -1 ## -1 = automatic from clock; else TravelTypes.TideLevel
var current_level: int = TravelTypes.TideLevel.LOW
var water_height_norm: float = 0.15 ## 0.1 = low tide, 1.0 = high tide
var warning_emitted_for_cycle: int = -1

func evaluate(clock: TravelClock, seg: TravelSegment = null) -> Dictionary:
	var h := clock.get_hour_float()
	var next_level: int
	var target_height: float
	var mins_to_high := 999.0

	if manual_override >= 0:
		next_level = manual_override
		match manual_override:
			TravelTypes.TideLevel.HIGH:
				target_height = 1.0
				mins_to_high = 0.0
			TravelTypes.TideLevel.RISING:
				target_height = 0.65
				mins_to_high = 20.0
			TravelTypes.TideLevel.FALLING:
				target_height = 0.45
			_:
				target_height = 0.12
	else:
		# Base 6-hour windows from official table p.17
		var in_high := (h >= 6.0 and h < 12.0) or (h >= 18.0 and h < 24.0)
		if in_high:
			var cycle_progress := fmod(h, 6.0) / 6.0
			if cycle_progress < 0.08:
				next_level = TravelTypes.TideLevel.HIGH
				target_height = 0.88
			elif cycle_progress > 0.92:
				next_level = TravelTypes.TideLevel.FALLING
				target_height = 0.68
			else:
				next_level = TravelTypes.TideLevel.HIGH
				target_height = 1.0
			mins_to_high = 0.0
		else:
			# Low tide windows (0..6 and 12..18); transition rises in final 45 min (5:15..6:00 or 17:15..18:00)
			var next_high_h := 6.0 if h < 6.0 else 18.0
			mins_to_high = maxf(0.0, (next_high_h - h) * 60.0)
			if mins_to_high <= TravelTypes.TIDE_WARNING_LEAD_MINUTES:
				next_level = TravelTypes.TideLevel.RISING
				target_height = lerpf(0.25, 0.82, 1.0 - (mins_to_high / TravelTypes.TIDE_WARNING_LEAD_MINUTES))
			elif h < 0.5 or (h >= 12.0 and h < 12.5):
				next_level = TravelTypes.TideLevel.FALLING
				var fall_t := (h if h < 0.5 else h - 12.0) / 0.5
				target_height = lerpf(0.70, 0.18, clampf(fall_t, 0.0, 1.0))
			else:
				next_level = TravelTypes.TideLevel.LOW
				target_height = 0.12

	var changed := next_level != current_level or absf(target_height - water_height_norm) > 0.01
	current_level = next_level
	water_height_norm = target_height
	if changed:
		tide_changed.emit(current_level, water_height_norm)

	var cycle_id := int(clock.day_count) * 10 + (1 if h < 12.0 else 2)
	if seg != null and seg.tidal_risk and current_level == TravelTypes.TideLevel.RISING and warning_emitted_for_cycle != cycle_id:
		warning_emitted_for_cycle = cycle_id
		tide_warning_triggered.emit(mins_to_high, seg)

	var is_blocked := seg != null and seg.high_tide_blocked and current_level == TravelTypes.TideLevel.HIGH
	var is_flooded := seg != null and seg.flooded_at_high_tide and current_level == TravelTypes.TideLevel.HIGH
	var is_difficult := seg != null and seg.difficult_terrain_at_rising_tide and (current_level == TravelTypes.TideLevel.RISING or current_level == TravelTypes.TideLevel.HIGH)

	return {
		"level": current_level,
		"label": get_tide_label(),
		"table_state": get_table_tide_string(),
		"water_height_norm": water_height_norm,
		"minutes_until_high": mins_to_high,
		"blocked": is_blocked,
		"flooded": is_flooded,
		"difficult_terrain": is_difficult,
		"tactical_options": get_tactical_options(seg) if (seg != null and seg.tidal_risk and (current_level == TravelTypes.TideLevel.RISING or current_level == TravelTypes.TideLevel.HIGH)) else [],
	}

func get_tide_label() -> String:
	match current_level:
		TravelTypes.TideLevel.RISING:
			return "Marea subiendo"
		TravelTypes.TideLevel.HIGH:
			return "Pleamar (Alta)"
		TravelTypes.TideLevel.FALLING:
			return "Marea bajando"
		_:
			return "Bajamar (Baja)"

func get_table_tide_string() -> String:
	match current_level:
		TravelTypes.TideLevel.HIGH:
			return "high"
		TravelTypes.TideLevel.RISING, TravelTypes.TideLevel.FALLING:
			return "rising"
		_:
			return "low"

func set_manual_override(tide_str: String) -> void:
	match tide_str.to_lower():
		"auto", "":
			manual_override = -1
		"low", "baja", "bajamar":
			manual_override = TravelTypes.TideLevel.LOW
		"rising", "subiendo":
			manual_override = TravelTypes.TideLevel.RISING
		"high", "alta", "pleamar":
			manual_override = TravelTypes.TideLevel.HIGH
		"falling", "bajando":
			manual_override = TravelTypes.TideLevel.FALLING

func get_tactical_options(seg: TravelSegment) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if seg != null and not seg.escape_to_route_id.is_empty():
		options.append({
			"id": "climb_to_p1",
			"label": "Trepar al acantilado superior (P1)",
			"detail": "Prueba grupal de Atletismo CD 11 o cuerda de escalada; enlaza con los acantilados altos sin perder el viaje.",
		})
	options.append({
		"id": "retreat_safe",
		"label": "Retroceder hacia zona seca anterior",
		"detail": "Invierte el sentido hacia la última cala o playa segura fuera de alcance de la crecida.",
	})
	options.append({
		"id": "shelter_ledge",
		"label": "Esperar en repisa alta / refugio costero",
		"detail": "Espera protegida hasta la bajamar (permite descanso corto mientras pasa la pleamar).",
	})
	options.append({
		"id": "swim_athletics",
		"label": "Avanzar nadando / vadeando el tramo",
		"detail": "Terreno difícil y pruebas de Atletismo CD 12; aplica agua fría/agotamiento en lugar de muerte instantánea.",
	})
	options.append({
		"id": "dm_override",
		"label": "Resolución narrativa del DM",
		"detail": "El Director de Juego decide tirada personalizada, uso de equipo o paso excepcional.",
	})
	return options

func to_dict() -> Dictionary:
	return {
		"manual_override": manual_override,
		"current_level": current_level,
		"water_height_norm": water_height_norm,
		"warning_emitted_for_cycle": warning_emitted_for_cycle,
	}

func apply_dict(data: Dictionary) -> void:
	manual_override = int(data.get("manual_override", -1))
	current_level = int(data.get("current_level", TravelTypes.TideLevel.LOW))
	water_height_norm = float(data.get("water_height_norm", 0.12))
	warning_emitted_for_cycle = int(data.get("warning_emitted_for_cycle", -1))
