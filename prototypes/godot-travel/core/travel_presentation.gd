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
		"zoom": 1.12,
		"look_y": -32.0,
		"caption": "Las campanas del claustro quedan atrás mientras la brisa marina anuncia el camino.",
	},
	"cin_cliffs_vista": {
		"title": "Mirador de los Acantilados",
		"duration": 6.0,
		"zoom": 0.90,
		"look_y": -55.0,
		"caption": "Desde la cresta de basalto, el mar rompe sesenta metros abajo y dibuja la costa norte.",
	},
	"cin_hot_springs_steam": {
		"title": "Ensenada de las Aguas Termales",
		"duration": 5.8,
		"zoom": 1.14,
		"look_y": -14.0,
		"caption": "El vapor mineral asciende entre pozas turquesa y hongos luminiscentes.",
	},
	"cin_tide_surge": {
		"title": "Crecida de la Marea",
		"duration": 5.5,
		"zoom": 1.08,
		"look_y": 10.0,
		"caption": "El océano reclama las calas inferiores; el tiempo para elegir ruta se agota.",
	},
	"cin_pleamar_cliff_descent": {
		"title": "Descenso a las Cuevas de Pleamar",
		"duration": 6.2,
		"zoom": 0.96,
		"look_y": 42.0,
		"caption": "Escaleras talladas en la roca descienden sesenta metros hacia el rugido de Pleamar.",
	},
	"cin_pleamar_b1_approach": {
		"title": "Aproximación a la Boca B1",
		"duration": 6.2,
		"zoom": 1.10,
		"look_y": -18.0,
		"caption": "Bajo el farallón oscuro, un reflejo iridiscente palpita en la entrada marina de las cuevas.",
	},
	"cin_dragon_bones": {
		"title": "Huesos del Dragón Dorado",
		"duration": 6.5,
		"zoom": 0.92,
		"look_y": -44.0,
		"caption": "Costillas colosales emergen del arrecife entre bruma helada y silencio marino.",
	},
	"cin_compass_rose_reveal": {
		"title": "El Pecio del Rosa de los Vientos",
		"duration": 7.0,
		"zoom": 0.88,
		"look_y": -40.0,
		"caption": "La silueta escorada del galeón maldito se recorta sobre las olas grises al norte de la isla.",
	},
	"cin_curse_mist": {
		"title": "Bruma de la Maldición Disipada",
		"duration": 6.5,
		"zoom": 0.94,
		"look_y": -24.0,
		"caption": "Un suspiro del viento envuelve al Rosa de los Vientos en niebla blanca mientras os alejáis.",
	},
	"cin_retiro_night_return": {
		"title": "Regreso Nocturno al Retiro",
		"duration": 5.5,
		"zoom": 1.10,
		"look_y": -28.0,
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
var smooth_base_y: float = -1.0
var letterbox_ratio: float = 0.0
var played_cinematics: Dictionary = {}

func trigger_cinematic(cinematic_id: String, force: bool = false) -> bool:
	if not CINEMATIC_CATALOG.has(cinematic_id):
		return false
	if not force and played_cinematics.has(cinematic_id):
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

func update_camera(cam: Camera2D, dt: float, world_x: float, base_y: float, facing_dir: int, is_moving: bool, boat_mode: bool, wave_chop: float) -> void:
	if cam == null:
		return
	var desired_zoom := 1.0
	var desired_ly := 0.0
	var desired_lx := (110.0 if facing_dir == TravelTypes.Direction.OUTBOUND else -110.0) if is_moving else (45.0 if facing_dir == TravelTypes.Direction.OUTBOUND else -45.0)
	if is_cinematic_active():
		var cfg: Dictionary = CINEMATIC_CATALOG.get(active_cinematic_id, {})
		desired_zoom = float(cfg.get("zoom", 1.0))
		desired_ly = float(cfg.get("look_y", -20.0))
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
	current_zoom = lerpf(current_zoom, target_zoom, clampf(dt * 2.5, 0.05, 1.0))
	look_ahead_x = lerpf(look_ahead_x, desired_lx, clampf(dt * 2.2, 0.05, 1.0))
	current_look_y = lerpf(current_look_y, desired_ly, clampf(dt * 2.4, 0.05, 1.0))
	if smooth_base_y < 0.0 or dt >= 0.8:
		smooth_base_y = base_y
	else:
		smooth_base_y = lerpf(smooth_base_y, base_y, clampf(dt * 3.5, 0.06, 1.0))

	var sea_sway := sin(Time.get_ticks_msec() * 0.0018) * (3.0 + wave_chop * 4.5) if boat_mode else 0.0
	cam.position = Vector2(world_x + look_ahead_x, smooth_base_y + current_look_y + sea_sway)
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
