class_name TravelPresentation
extends RefCounted
## Camera2D cinematography, look-ahead, zoom framing, and 9+ skippable/pausable cinematics
## with smooth letterbox framing and atmospheric subtitles.

signal cinematic_started(cinematic_id: String, title: String)
signal cinematic_step(cinematic_id: String, caption: String)
signal cinematic_finished(cinematic_id: String, skipped: bool)

const CINEMATIC_CATALOG := {
	"cin_retiro_departure": {
		"title": "Salida del Retiro del Dragón",
		"duration": 5.5,
		"zoom": 1.10,
		"look_y": -32.0,
		"look_x_bias": -35.0,
		"caption": "Las campanas del claustro quedan atrás mientras la brisa marina anuncia el camino.",
	},
	"cin_forest_entry": {
		"title": "Entrada al Pinar del Viento",
		"duration": 4.8,
		"zoom": 1.07,
		"look_y": -18.0,
		"look_x_bias": 65.0,
		"caption": "La luz se tamiza bajo los pinos costeros; el aroma a resina y salitre envuelve la senda.",
	},
	"cin_forest_clearing": {
		"title": "Claro del Campamento del Bosque",
		"duration": 4.8,
		"zoom": 1.05,
		"look_y": -14.0,
		"look_x_bias": 35.0,
		"caption": "Un claro resguardado del viento marino ofrece rescoldo, abrigo y un respiro en la marcha.",
	},
	"cin_cliffs_vista": {
		"title": "Mirador de los Acantilados",
		"duration": 6.0,
		"zoom": 0.90,
		"look_y": -55.0,
		"look_x_bias": 90.0,
		"caption": "Desde la cresta de basalto, el mar rompe sesenta metros abajo y dibuja la costa norte.",
	},
	"cin_hot_springs_steam": {
		"title": "Ensenada de las Aguas Termales",
		"duration": 5.8,
		"zoom": 1.14,
		"look_y": -14.0,
		"look_x_bias": 45.0,
		"caption": "El vapor mineral asciende entre pozas turquesa y hongos luminiscentes.",
	},
	"cin_tide_surge": {
		"title": "Crecida de la Marea",
		"duration": 5.5,
		"zoom": 1.08,
		"look_y": 10.0,
		"look_x_bias": 55.0,
		"caption": "El océano reclama las calas inferiores; el tiempo para elegir ruta se agota.",
	},
	"cin_pleamar_cliff_descent": {
		"title": "Descenso a las Cuevas de Pleamar",
		"duration": 6.2,
		"zoom": 0.95,
		"look_y": 38.0,
		"look_x_bias": 75.0,
		"caption": "Escaleras talladas en la roca descienden sesenta metros hacia el rugido de Pleamar.",
	},
	"cin_pleamar_b1_arrival": {
		"title": "Boca Marina de Pleamar (B1)",
		"duration": 5.8,
		"zoom": 1.08,
		"look_y": -16.0,
		"look_x_bias": 85.0,
		"caption": "Al pie de los escalones húmedos se abre la boca iridiscente de las Cuevas de Pleamar.",
	},
	"cin_pleamar_b1_approach": {
		"title": "Aproximación a la Boca B1",
		"duration": 6.2,
		"zoom": 1.10,
		"look_y": -18.0,
		"look_x_bias": 70.0,
		"caption": "Bajo el farallón oscuro, un reflejo iridiscente palpita en la entrada marina de las cuevas.",
	},
	"cin_dragon_bones": {
		"title": "Huesos del Dragón Dorado",
		"duration": 6.5,
		"zoom": 0.92,
		"look_y": -44.0,
		"look_x_bias": 80.0,
		"caption": "Costillas colosales emergen del arrecife entre bruma helada y silencio marino.",
	},
	"cin_compass_rose_reveal": {
		"title": "El Pecio del Rosa de los Vientos",
		"duration": 7.0,
		"zoom": 0.88,
		"look_y": -40.0,
		"look_x_bias": 95.0,
		"caption": "La silueta escorada del galeón maldito se recorta sobre las olas grises al norte de la isla.",
	},
	"cin_curse_mist": {
		"title": "Bruma de la Maldición Disipada",
		"duration": 6.5,
		"zoom": 0.94,
		"look_y": -24.0,
		"look_x_bias": -45.0,
		"caption": "Un suspiro del viento envuelve al Rosa de los Vientos en niebla blanca mientras os alejáis.",
	},
	"cin_retiro_homecoming": {
		"title": "Regreso al Retiro del Dragón",
		"duration": 5.2,
		"zoom": 1.07,
		"look_y": -26.0,
		"look_x_bias": -60.0,
		"caption": "El claustro reaparece sobre el promontorio; la brisa trae el descanso ganado del santuario.",
	},
	"cin_retiro_night_return": {
		"title": "Regreso Nocturno al Retiro",
		"duration": 5.5,
		"zoom": 1.10,
		"look_y": -28.0,
		"look_x_bias": -55.0,
		"caption": "Los faroles cálidos del embarcadero iluminan las aguas tranquilas: habéis vuelto a salvo.",
	},
}

var active_cinematic_id: String = ""
var active_timer: float = 0.0
var active_duration: float = 0.0
var paused: bool = false
var target_zoom: float = 1.0
var current_zoom: float = 1.0
var look_ahead_x: float = 0.0
var target_look_ahead_x: float = 0.0
var target_look_y: float = 0.0
var current_look_y: float = 0.0
var smooth_cam_x: float = -99999.0
var smooth_base_y: float = -1.0
var letterbox_ratio: float = 0.0
var played_cinematics: Dictionary = {}
var _poi_pulse_timer: float = 0.0
var _poi_pulse_zoom: float = 0.0
var _poi_pulse_ly: float = 0.0

func trigger_cinematic(cinematic_id: String, force: bool = false) -> bool:
	if not CINEMATIC_CATALOG.has(cinematic_id):
		return false
	if not force and played_cinematics.has(cinematic_id):
		# Non-repetitive routine travel: subtle brief camera breathing without blocking letterbox
		var prev_cfg: Dictionary = CINEMATIC_CATALOG[cinematic_id]
		trigger_subtle_poi_pulse((float(prev_cfg.get("zoom", 1.0)) - 1.0) * 0.45, float(prev_cfg.get("look_y", 0.0)) * 0.35, 2.4)
		return false
	var cfg: Dictionary = CINEMATIC_CATALOG[cinematic_id]
	active_cinematic_id = cinematic_id
	active_timer = 0.0
	active_duration = float(cfg.get("duration", 5.5))
	paused = false
	played_cinematics[cinematic_id] = true
	cinematic_started.emit(cinematic_id, String(cfg.get("title", cinematic_id)))
	cinematic_step.emit(cinematic_id, String(cfg.get("caption", "")))
	return true

func trigger_subtle_poi_pulse(zoom_delta: float, look_y_delta: float, duration: float = 2.6) -> void:
	_poi_pulse_zoom = clampf(zoom_delta, -0.08, 0.08)
	_poi_pulse_ly = clampf(look_y_delta, -32.0, 32.0)
	_poi_pulse_timer = maxf(0.5, duration)

func is_cinematic_active() -> bool:
	return not active_cinematic_id.is_empty()

func toggle_pause() -> void:
	if is_cinematic_active():
		paused = not paused

func skip_active() -> void:
	if is_cinematic_active():
		var cid := active_cinematic_id
		active_cinematic_id = ""
		active_timer = 0.0
		cinematic_finished.emit(cid, true)

func update_camera(cam: Camera2D, dt: float, world_x: float, base_y: float, facing_dir: int, is_moving: bool, boat_mode: bool, wave_chop: float, seg_id: String = "", world_length_px: float = 0.0, encounter_focus_x: float = -1.0, reduced_effects: bool = false) -> void:
	if cam == null:
		return
	var dir_sign := 1.0 if facing_dir == TravelTypes.Direction.OUTBOUND else -1.0
	var desired_zoom := 1.0
	var desired_ly := 0.0
	var desired_lx := dir_sign * (115.0 if is_moving else 42.0)

	# Natural non-rigid POI breathing according to segment composition
	if seg_id == "P1.3" or seg_id == "R1.4":
		desired_zoom = 0.95
		desired_ly = -16.0
	elif seg_id == "P1.2":
		desired_zoom = 1.03
		desired_ly = -4.0
	elif seg_id == "P1.4":
		desired_zoom = 0.98
		desired_ly = 22.0 if facing_dir == TravelTypes.Direction.OUTBOUND else -14.0
	elif boat_mode:
		desired_zoom = 0.97

	# Non-repetitive subtle pulse when passing previously visited landmarks
	if _poi_pulse_timer > 0.0:
		_poi_pulse_timer = maxf(0.0, _poi_pulse_timer - dt)
		var p_env := clampf(_poi_pulse_timer / 1.0, 0.0, 1.0)
		desired_zoom += _poi_pulse_zoom * p_env
		desired_ly += _poi_pulse_ly * p_env

	# Non-spoiler encounter framing: frame heroes + visible creatures together smoothly
	var anchor_target_x := world_x
	if encounter_focus_x >= 0.0 and not is_cinematic_active():
		anchor_target_x = lerpf(world_x, encounter_focus_x, 0.36)
		desired_lx = 0.0
		desired_zoom = maxf(desired_zoom, 1.05)

	if is_cinematic_active():
		var cfg: Dictionary = CINEMATIC_CATALOG.get(active_cinematic_id, {})
		desired_zoom = float(cfg.get("zoom", 1.0))
		desired_ly = float(cfg.get("look_y", -20.0))
		if cfg.has("look_x_bias"):
			desired_lx = float(cfg["look_x_bias"])
		letterbox_ratio = lerpf(letterbox_ratio, 1.0, clampf(dt * 4.0, 0.0, 1.0))
		if not paused:
			active_timer += dt
			if active_timer >= active_duration:
				var cid := active_cinematic_id
				active_cinematic_id = ""
				cinematic_finished.emit(cid, false)
	else:
		letterbox_ratio = lerpf(letterbox_ratio, 0.0, clampf(dt * 5.0, 0.0, 1.0))

	target_zoom = desired_zoom
	current_zoom = lerpf(current_zoom, target_zoom, clampf(dt * 2.4, 0.04, 1.0))
	look_ahead_x = lerpf(look_ahead_x, desired_lx, clampf(dt * 2.1, 0.04, 1.0))
	current_look_y = lerpf(current_look_y, desired_ly, clampf(dt * 2.4, 0.04, 1.0))

	var raw_cam_x := anchor_target_x + look_ahead_x
	if world_length_px > 1800.0:
		raw_cam_x = clampf(raw_cam_x, 340.0, world_length_px - 320.0)

	if smooth_cam_x < -90000.0 or dt >= 0.8 or absf(raw_cam_x - smooth_cam_x) > 420.0:
		smooth_cam_x = raw_cam_x
	else:
		smooth_cam_x = lerpf(smooth_cam_x, raw_cam_x, clampf(dt * 4.8, 0.06, 1.0))

	if smooth_base_y < 0.0 or dt >= 0.8 or absf(base_y - smooth_base_y) > 220.0:
		smooth_base_y = base_y
	else:
		smooth_base_y = lerpf(smooth_base_y, base_y, clampf(dt * 3.4, 0.05, 1.0))

	var sea_sway := 0.0
	if boat_mode and not reduced_effects:
		sea_sway = sin(Time.get_ticks_msec() * 0.0018) * (2.6 + wave_chop * 4.2)
	cam.position = Vector2(smooth_cam_x, smooth_base_y + current_look_y + sea_sway)
	cam.zoom = Vector2(current_zoom, current_zoom)

func get_current_caption_bundle() -> Dictionary:
	if not is_cinematic_active():
		return {}
	var cfg: Dictionary = CINEMATIC_CATALOG.get(active_cinematic_id, {})
	return {
		"id": active_cinematic_id,
		"title": String(cfg.get("title", "")),
		"caption": String(cfg.get("caption", "")),
		"progress": clampf(active_timer / maxf(0.1, active_duration), 0.0, 1.0),
		"paused": paused,
		"letterbox_ratio": letterbox_ratio,
	}

func to_dict() -> Dictionary:
	return {"played_cinematics": played_cinematics.keys()}

func apply_dict(data: Dictionary) -> void:
	played_cinematics.clear()
	var list = data.get("played_cinematics", [])
	if typeof(list) == TYPE_ARRAY:
		for cid in list:
			played_cinematics[String(cid)] = true
