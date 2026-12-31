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
		"caption": "Entre las ramas se cuelan rayos de luz. Huele a resina y tierra húmeda.",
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
		"caption": "Desde la cresta se ve la costa de Pleamar. Las olas rompen sesenta metros más abajo.",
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
		"zoom": 0.96,
		"look_y": 0.0,
		"look_x_bias": 65.0,
		"caption": "Costillas colosales emergen del arrecife entre bruma helada y silencio marino.",
	},
	"cin_compass_rose_reveal": {
		"title": "El Pecio del Rosa de los Vientos",
		"duration": 7.0,
		"zoom": 0.96,
		"look_y": 0.0,
		"look_x_bias": 75.0,
		"caption": "La silueta escorada del galeón maldito se recorta sobre las olas grises al norte de la isla.",
	},
	"cin_curse_mist": {
		"title": "Bruma de la Maldición Disipada",
		"duration": 6.5,
		"zoom": 0.96,
		"look_y": 0.0,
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
var dm_focus_actor_id: String = "" ## "" = automatic group framing, or specific actor_id chosen by DM
var offscreen_indicators: Array[Dictionary] = [] ## [{actor_id, name, side: "left"|"right", distance_m}]
var framing_state: String = "compact" ## compact | moderate_spread | wide_split | dm_focus
var _deadzone_anchor_x: float = -99999.0
var maritime_depth_mods: Dictionary = {} ## Optional 2.5D depth zoom/look/focus modifiers from MaritimePerspective25D
var _maritime_cam_locked: bool = false
var _maritime_locked_x: float = -99999.0
var _maritime_locked_y: float = 450.0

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

	# CORRECCIÓN 01: Strict maritime lateral stability & two-phase approach camera!
	# - Lateral sailing: constant stable zoom (0.96) across ALL maritime segments (ZERO segment zoom jumps).
	# - Phase 1 (fixed_approach): camera LOCKS strictly at entry anchor (ZERO zoom/pan while boat sails into depth!).
	# - Phase 2 (coherent_follow): smooth whole-scene Camera2D dolly from locked anchor toward mooring corridor.
	var lock_maritime := boat_mode and bool(maritime_depth_mods.get("lock_camera", false))
	var dolly_t := float(maritime_depth_mods.get("dolly_t", 0.0)) if lock_maritime else 0.0
	if boat_mode:
		desired_zoom = 0.96
		desired_ly = 0.0
	else:
		if seg_id == "P1.3":
			desired_zoom = 0.95
			desired_ly = -16.0
		elif seg_id == "P1.2":
			desired_zoom = 1.03
			desired_ly = -4.0
		elif seg_id == "P1.4":
			desired_zoom = 0.98
			desired_ly = 22.0 if facing_dir == TravelTypes.Direction.OUTBOUND else -14.0

	if lock_maritime:
		if not _maritime_cam_locked or absf(world_x - _maritime_locked_x) > 520.0:
			_maritime_cam_locked = true
			var init_x := smooth_cam_x if (smooth_cam_x > -90000.0 and absf(world_x - smooth_cam_x) <= 520.0) else (world_x + look_ahead_x)
			if world_length_px > 1800.0:
				init_x = clampf(init_x, 340.0, world_length_px - 320.0)
			_maritime_locked_x = init_x
			_maritime_locked_y = smooth_base_y if smooth_base_y > 0.0 else base_y
		var dz := float(maritime_depth_mods.get("zoom_delta", 0.0))
		var dly := float(maritime_depth_mods.get("look_y_delta", 0.0))
		var fwx := float(maritime_depth_mods.get("focus_world_x", _maritime_locked_x))
		var fw := float(maritime_depth_mods.get("focus_weight", 0.0))
		var target_cam_x := lerpf(_maritime_locked_x, fwx, fw) if (fwx > -90000.0 and fw > 0.001) else _maritime_locked_x
		if world_length_px > 1800.0:
			target_cam_x = clampf(target_cam_x, 340.0, world_length_px - 320.0)
		var target_cam_y := _maritime_locked_y + dly
		target_zoom = desired_zoom + dz
		if dolly_t <= 0.001:
			# Phase 1: strictly fixed tripod camera! Zero zoom creep, zero lateral drift!
			current_zoom = desired_zoom
			smooth_cam_x = _maritime_locked_x
			smooth_base_y = _maritime_locked_y
			current_look_y = 0.0
		else:
			# Phase 2: smooth coherent whole-scene Camera2D dolly toward the mooring point
			var rate := clampf(dt * 4.5, 0.08, 1.0)
			current_zoom = lerpf(current_zoom, target_zoom, rate)
			smooth_cam_x = lerpf(smooth_cam_x, target_cam_x, rate)
			smooth_base_y = lerpf(smooth_base_y, _maritime_locked_y, rate)
			current_look_y = lerpf(current_look_y, dly, rate)
		letterbox_ratio = lerpf(letterbox_ratio, 0.0, clampf(dt * 5.0, 0.0, 1.0))
		cam.position = Vector2(smooth_cam_x, smooth_base_y + current_look_y)
		cam.zoom = Vector2(current_zoom, current_zoom)
		return
	else:
		_maritime_cam_locked = false

	# Non-repetitive subtle pulse when passing previously visited landmarks (terrestrial only; maritime stays scale-stable!)
	if _poi_pulse_timer > 0.0:
		_poi_pulse_timer = maxf(0.0, _poi_pulse_timer - dt)
		if not boat_mode:
			var p_env := clampf(_poi_pulse_timer / 1.0, 0.0, 1.0)
			desired_zoom += _poi_pulse_zoom * p_env
			desired_ly += _poi_pulse_ly * p_env

	# Non-spoiler encounter framing: frame heroes + visible creatures together smoothly
	var anchor_target_x := world_x
	if encounter_focus_x >= 0.0 and not is_cinematic_active():
		anchor_target_x = lerpf(world_x, encounter_focus_x, 0.36)
		desired_lx = 0.0
		if not boat_mode:
			desired_zoom = maxf(desired_zoom, 1.05)

	if is_cinematic_active():
		var cfg: Dictionary = CINEMATIC_CATALOG.get(active_cinematic_id, {})
		if not boat_mode:
			desired_zoom = float(cfg.get("zoom", 1.0))
			desired_ly = float(cfg.get("look_y", -20.0))
		if cfg.has("look_x_bias") and not boat_mode:
			desired_lx = float(cfg["look_x_bias"])
		letterbox_ratio = lerpf(letterbox_ratio, 0.0 if boat_mode else 1.0, clampf(dt * 4.0, 0.0, 1.0))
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
		if seg_id in ["P1.4", "P2.4"] and encounter_focus_x < 0.0:
			# Al bajar, encuadrar a la izquierda el peldaño y a la derecha la gruta.
			var arrival := smoothstep(world_length_px-945.0, world_length_px-135.0, anchor_target_x)
			raw_cam_x = lerpf(raw_cam_x, world_length_px+124.0, arrival)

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

func update_camera_for_group(cam: Camera2D, dt: float, actor_states: Dictionary, env: Node, facing_dir: int, is_moving: bool, boat_mode: bool, wave_chop: float, seg_id: String = "", world_length_px: float = 0.0, encounter_focus_x: float = -1.0, reduced_effects: bool = false, tactical_px_per_m: float = 16.0) -> void:
	offscreen_indicators.clear()
	if cam == null:
		return
	if boat_mode or actor_states.is_empty():
		framing_state = "compact"
		var fallback_x := 400.0
		if not actor_states.is_empty():
			var first_st: Dictionary = actor_states.values()[0]
			fallback_x = float(first_st.get("world_x", 400.0))
		var base_y := float(env.call("get_recommended_camera_y", fallback_x)) if (env != null and env.has_method("get_recommended_camera_y")) else 450.0
		update_camera(cam, dt, fallback_x, base_y, facing_dir, is_moving, boat_mode, wave_chop, seg_id, world_length_px, encounter_focus_x, reduced_effects)
		return

	var min_x := INF
	var max_x := -INF
	var sum_x := 0.0
	var cnt := 0
	var focus_x := -99999.0
	var moving_sum_x := 0.0
	var moving_cnt := 0
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		if not bool(st.get("active_in_travel", true)):
			continue
		var wx := float(st.get("world_x", 0.0))
		min_x = minf(min_x, wx)
		max_x = maxf(max_x, wx)
		sum_x += wx
		cnt += 1
		if bool(st.get("is_moving", false)):
			moving_sum_x += wx
			moving_cnt += 1
		if not dm_focus_actor_id.is_empty() and String(mid) == dm_focus_actor_id:
			focus_x = wx
	if cnt <= 0:
		return
	var span_px := maxf(0.0, max_x - min_x)
	var centroid_x := sum_x / float(cnt)
	var raw_target_x := centroid_x
	var group_zoom_cap := 1.0
	if focus_x > -90000.0:
		framing_state = "dm_focus"
		raw_target_x = focus_x
		group_zoom_cap = 1.0
	elif span_px <= 260.0:
		framing_state = "compact"
		raw_target_x = centroid_x
		group_zoom_cap = 1.0
	elif span_px <= 740.0:
		framing_state = "moderate_spread"
		raw_target_x = lerpf(min_x, max_x, 0.5)
		# Moderate zoom-out keeping characters large and legible (never microscopic!)
		var t_spread := clampf((span_px - 260.0) / 480.0, 0.0, 1.0)
		group_zoom_cap = lerpf(0.98, 0.80, t_spread)
	else:
		framing_state = "wide_split"
		# Avoid extreme zoom-out: focus smoothly on moving sub-group or centroid and emit offscreen indicators!
		raw_target_x = (moving_sum_x / float(moving_cnt)) if moving_cnt > 0 else centroid_x
		group_zoom_cap = 0.78

	# Deadzone hysteresis so small stops/micro-nudges never jerk the projector camera
	if _deadzone_anchor_x < -90000.0 or dt >= 0.8 or absf(raw_target_x - _deadzone_anchor_x) > 360.0:
		_deadzone_anchor_x = raw_target_x
	elif absf(raw_target_x - _deadzone_anchor_x) > (18.0 if is_moving else 34.0):
		_deadzone_anchor_x = lerpf(_deadzone_anchor_x, raw_target_x, clampf(dt * 4.0, 0.05, 1.0))

	var base_y := float(env.call("get_recommended_camera_y", _deadzone_anchor_x)) if (env != null and env.has_method("get_recommended_camera_y")) else 480.0
	# Reduce directional look-ahead when group is spread out so both sides remain in frame
	var look_scale := 1.0 if framing_state == "compact" else (0.35 if framing_state == "moderate_spread" else 0.15)
	update_camera(cam, dt, _deadzone_anchor_x, base_y, facing_dir, is_moving and look_scale > 0.5, boat_mode, wave_chop, seg_id, world_length_px, encounter_focus_x, reduced_effects)
	if not is_cinematic_active() and group_zoom_cap < current_zoom:
		current_zoom = lerpf(current_zoom, group_zoom_cap, clampf(dt * 2.6, 0.06, 1.0))
		cam.zoom = Vector2(current_zoom, current_zoom)

	# Compute discrete off-screen indicators for characters outside visible viewport bounds
	var half_vis_w := (1280.0 * 0.5) / maxf(0.5, cam.zoom.x)
	var left_edge := cam.position.x - half_vis_w + 48.0
	var right_edge := cam.position.x + half_vis_w - 48.0
	for mid in actor_states:
		var st: Dictionary = actor_states[mid]
		if not bool(st.get("active_in_travel", true)):
			continue
		var wx := float(st.get("world_x", 0.0))
		if wx < left_edge:
			offscreen_indicators.append({
				"actor_id": String(mid),
				"name": String(st.get("name", String(mid).capitalize())),
				"side": "left",
				"distance_m": snappedf(absf(cam.position.x - wx) / maxf(1.0, tactical_px_per_m), 0.5),
			})
		elif wx > right_edge:
			offscreen_indicators.append({
				"actor_id": String(mid),
				"name": String(st.get("name", String(mid).capitalize())),
				"side": "right",
				"distance_m": snappedf(absf(wx - cam.position.x) / maxf(1.0, tactical_px_per_m), 0.5),
			})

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
