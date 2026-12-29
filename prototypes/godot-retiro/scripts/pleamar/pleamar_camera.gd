class_name PleamarCamera
extends "res://scripts/tactical_camera.gd"

## Cámara adaptativa Exterior (2.5D Ortográfica) <-> Interior (Perspectiva 3D real)
## para Las Cuevas de Pleamar (Capítulo 2 · Stormwreck Isle).
## - En Exterior y Vista General: mantiene la proyección ortográfica táctica 2.5D estándar del VTT.
## - Al entrar en la cueva (B1..B6): transiciona suavemente a PROJECTION_PERSPECTIVE (fov 46°,
##   inclinación interior ~40°–48°, distancia cercana 16–23 m) para obtener profundidad real de caverna,
##   lectura nítida del tablero y cero oclusión del acantilado exterior.
## - Soporta modo manual DM ("auto" | "interior_perspective" | "ortho_25d").

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

signal camera_interior_mode_changed(in_cave: bool, zone_id: String, perspective_active: bool)

const INTERIOR_MIN_PITCH: float = 24.0
const INTERIOR_MAX_PITCH: float = 64.0
const INTERIOR_DEFAULT_PITCH: float = 45.0
const INTERIOR_FOV: float = 46.0
const EXTERIOR_FOV: float = 42.0

## "auto" (cambia automáticamente al entrar/salir de B1..B6), "interior_perspective", "ortho_25d"
var camera_mode_override: String = "auto"
var in_interior_cave: bool = false
var interior_perspective_active: bool = false

var _user_manual_interior_pitch: bool = false
var _last_reported_zone: String = ""
var _last_reported_persp: bool = false

func _init() -> void:
	super._init()
	min_distance = 6.0
	max_distance = 96.0
	default_distance = 28.0
	detail_key_enabled = false

func _ready() -> void:
	super._ready()
	_overview_points = [
		Vector3(-40.5, -1.0, -30.0),
		Vector3(42.0, -1.0, -30.0),
		Vector3(-40.5, 16.0, 31.5),
		Vector3(42.0, 16.0, 31.5),
	]

func set_camera_mode_override(mode: String) -> void:
	if mode not in ["auto", "interior_perspective", "ortho_25d"]:
		return
	camera_mode_override = mode
	_sync_projection_and_framing(true)
	update_camera_transform()

func detect_wreck_zone(point: Vector3) -> String:
	var z := PleamarStruct.get_zone_at(point)
	return str(z.get("id", "exterior"))

func is_interior_zone(zone: String) -> bool:
	return PleamarStruct.is_zone_inside_cave(zone)

func get_zone_zoom_limits(zone: String) -> Vector2:
	if is_interior_zone(zone):
		return Vector2(7.5, 34.0)
	return Vector2(6.0, 96.0)

func get_player_max_distance(zone_id: String = "") -> float:
	var z := zone_id if zone_id != "" else current_zone_id
	if is_interior_zone(z):
		return 28.0
	return 32.0

func _apply_zone_boundary_transition(inside: bool, room_mode: String, _custom_interior_pitch: float = CAMERA_INTERIOR_TILT) -> void:
	current_zone_id = room_mode
	var desired_front := _front_offset_for_pleamar_zone(room_mode)
	if not is_overview and not is_combat_group_mode and absf(desired_front - room_front_offset) > 0.01:
		room_front_offset = desired_front
		_recompute_target_yaw()

	var boundary := _interior_initialized and (inside != _last_inside_zone)
	var first := not _interior_initialized
	_interior_initialized = true
	_last_inside_zone = inside
	in_interior_cave = inside

	if (boundary or first) and not is_overview:
		_user_manual_interior_pitch = false
		if inside:
			target_pitch = _default_pitch_for_zone(room_mode)
			target_distance = clampf(
				_default_distance_for_zone(room_mode),
				min_distance,
				get_player_max_distance(room_mode) if camera_role == "player" else max_distance
			)
		else:
			target_pitch = 21.0
			target_distance = 30.0

	_sync_projection_and_framing(false)

func _front_offset_for_pleamar_zone(zone_id: String) -> float:
	match zone_id:
		"b1":
			return -22.0 # Alinea suavemente la vista interior con la diagonal del canal navegable de B1
		"b6":
			return 8.0
		_:
			return 0.0

func _default_pitch_for_zone(zone_id: String) -> float:
	match zone_id:
		"b1":
			return 42.0
		"b2_lower", "b2_upper":
			return 44.0
		"b3", "b4", "b5", "b6":
			return 46.0
		_:
			return 21.0

func _default_distance_for_zone(zone_id: String) -> float:
	match zone_id:
		"b1":
			return 20.5
		"b2_lower", "b2_upper":
			return 22.5
		"b5":
			return 16.5
		"b3", "b4", "b6":
			return 19.0
		_:
			return 30.0

func _should_use_interior_perspective() -> bool:
	if is_overview:
		return false
	match camera_mode_override:
		"interior_perspective":
			return true
		"ortho_25d":
			return false
		_:
			return in_interior_cave

func _sync_projection_and_framing(force_emit: bool) -> void:
	var want_persp := _should_use_interior_perspective()
	var changed := (want_persp != interior_perspective_active) or (current_zone_id != _last_reported_zone)
	interior_perspective_active = want_persp

	if want_persp:
		if projection != PROJECTION_PERSPECTIVE:
			projection = PROJECTION_PERSPECTIVE
		fov = INTERIOR_FOV
		if not _user_manual_interior_pitch and target_pitch < INTERIOR_MIN_PITCH:
			target_pitch = _default_pitch_for_zone(current_zone_id)
	else:
		if projection != PROJECTION_ORTHOGONAL:
			projection = PROJECTION_ORTHOGONAL
		fov = EXTERIOR_FOV
		target_pitch = clampf(target_pitch, CAMERA_MIN_TILT, CAMERA_MAX_TILT)

	if changed or force_emit:
		_last_reported_zone = current_zone_id
		_last_reported_persp = interior_perspective_active
		camera_interior_mode_changed.emit(in_interior_cave, current_zone_id, interior_perspective_active)

func apply_pleamar_preset(preset_id: String, instant: bool = false) -> void:
	var presets := PleamarStruct.get_camera_presets()
	if not presets.has(preset_id):
		return
	var p: Dictionary = presets[preset_id]
	var is_ov := (preset_id == "overview")
	var want_in := bool(p.get("interior_perspective", false))
	is_overview = is_ov
	is_following = false
	in_interior_cave = want_in
	current_zone_id = "exterior" if (preset_id in ["overview", "exterior"]) else ("b2_lower" if preset_id == "b2" else preset_id)
	_last_inside_zone = want_in
	_interior_initialized = true
	_user_manual_interior_pitch = false
	room_front_offset = 0.0
	orbit_step = 0.0
	target_focus = p["target"]
	target_distance = float(p["distance"])
	target_pitch = float(p["pitch"])
	target_yaw = float(p["yaw"])
	_sync_projection_and_framing(true)
	if instant:
		focus_point = target_focus
		current_distance = target_distance
		current_pitch = target_pitch
		current_yaw = target_yaw
		_vel_focus = Vector3.ZERO
		_vel_distance = 0.0
		_vel_pitch = 0.0
		_vel_yaw = 0.0
		update_camera_transform()

func step_tilt(direction: int) -> void:
	if interior_perspective_active:
		_user_manual_interior_pitch = true
		target_pitch = clampf(target_pitch + float(direction) * 6.0, INTERIOR_MIN_PITCH, INTERIOR_MAX_PITCH)
	else:
		super.step_tilt(direction)

func _advance_tilt_hold(delta_ms: float) -> void:
	if not interior_perspective_active:
		super._advance_tilt_hold(delta_ms)
		return
	if _tilt_hold_dir == 0:
		return
	var before := _tilt_hold_elapsed_ms
	_tilt_hold_elapsed_ms += delta_ms
	var remaining: float = maxf(0.0, _tilt_hold_elapsed_ms - 180.0) - maxf(0.0, before - 180.0)
	if remaining <= 0.0:
		return
	_tilt_hold_moved_continuously = true
	_user_manual_interior_pitch = true
	target_pitch = clampf(target_pitch + float(_tilt_hold_dir) * 0.024 * remaining, INTERIOR_MIN_PITCH, INTERIOR_MAX_PITCH)

func _process(delta: float) -> void:
	# En modo seguimiento detecta la posición real del personaje; en exploración libre, la del foco
	var probe_pt := target.global_position if (is_following and is_instance_valid(target) and target != _navigation_anchor) else focus_point
	var detected := detect_wreck_zone(probe_pt)
	var detected_inside := is_interior_zone(detected)
	if not is_overview and (detected != current_zone_id or detected_inside != in_interior_cave):
		_apply_zone_boundary_transition(detected_inside, detected)
	else:
		_sync_projection_and_framing(false)

	# Conservar el estado exacto de pitch interior antes de super._process() para evitar su clamp [5°..25°]
	var prev_pitch := current_pitch
	var prev_vel_pitch := _vel_pitch
	var saved_interior_pitch := target_pitch

	super._process(delta)

	if interior_perspective_active:
		target_pitch = clampf(saved_interior_pitch, INTERIOR_MIN_PITCH, INTERIOR_MAX_PITCH)
		var dt := minf(0.1, delta)
		var sp := _damp_scalar(prev_pitch, target_pitch, prev_vel_pitch, dt, 0.16)
		current_pitch = clampf(sp.x, INTERIOR_MIN_PITCH, INTERIOR_MAX_PITCH)
		_vel_pitch = sp.y
		update_camera_transform()

func update_camera_transform() -> void:
	var yaw_rad := deg_to_rad(current_yaw)
	var pitch_rad := deg_to_rad(current_pitch)
	var dir_vec := Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		sin(pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	)
	if interior_perspective_active:
		projection = PROJECTION_PERSPECTIVE
		fov = INTERIOR_FOV
		near = _channel_near_plane()
		far = 420.0
		# Mantener size sincronizado para helpers compartidos de VTTCameraBase
		size = maxf(2.0, current_distance * 2.0 * tan(deg_to_rad(fov * 0.5)))
		global_position = focus_point + dir_vec * clampf(current_distance, 7.0, 48.0)
		look_at(focus_point, Vector3.UP)
	else:
		projection = PROJECTION_ORTHOGONAL
		fov = EXTERIOR_FOV
		near = 0.05
		far = maxf(1200.0, current_distance * 4.0)
		size = maxf(2.0, current_distance * 2.0 * tan(deg_to_rad(fov * 0.5)))
		global_position = focus_point + dir_vec * maxf(240.0, current_distance * 2.0)
		look_at(focus_point, Vector3.UP)

func _channel_near_plane() -> float:
	# Solo en primeros planos del guardián. Al cruzar la pared noroeste,
	# cortar la roca de primer término sin mover la cámara ni abrir otra sala.
	if current_zone_id != "b1" or is_overview or is_following:
		return 0.25
	var center := PleamarStruct.cell_to_world(37.4, 32.1, focus_point.y)
	var proximity := 1.0 - smoothstep(0.35, 1.45, focus_point.distance_to(center))
	var sector := absf(wrapf(current_yaw + 156.0, -180.0, 180.0))
	var weight := proximity * (1.0 - smoothstep(30.0, 50.0, sector))
	return lerpf(0.25, clampf(current_distance, 7.0, 48.0) - 3.25, weight)

func pan_pixels(delta: Vector2) -> void:
	if not interior_perspective_active:
		super.pan_pixels(delta)
		return
	var vp := get_viewport()
	var vp_h := maxf(1.0, vp.get_visible_rect().size.y) if vp else 900.0
	var world_h := 2.0 * current_distance * tan(deg_to_rad(fov * 0.5))
	var units := world_h / vp_h
	var right := Vector3(global_basis.x.x, 0.0, global_basis.x.z).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var forward := Vector3(-sin(deg_to_rad(current_yaw)), 0.0, -cos(deg_to_rad(current_yaw))).normalized()
	var pitch_sin := maxf(0.32, sin(deg_to_rad(clampf(current_pitch, 20.0, 75.0))))
	var move_world := -right * delta.x * units + forward * (delta.y * units / pitch_sin)
	if camera_role == "dm":
		var base_pt := target.global_position if target == _navigation_anchor and is_instance_valid(target) else (target_focus - Vector3.UP * 0.9)
		var next_pt := clamp_navigation_point(base_pt + move_world)
		explore_point(next_pt)
		focus_point = focus_point.lerp(target_focus, 0.65)
		_vel_focus = Vector3.ZERO
	else:
		is_following = false
		is_overview = false
		is_combat_group_mode = false
		target_focus = clamp_navigation_point(target_focus + move_world)

func toggle_projection_mode() -> void:
	if camera_mode_override == "auto":
		set_camera_mode_override("ortho_25d" if interior_perspective_active else "interior_perspective")
	elif camera_mode_override == "interior_perspective":
		set_camera_mode_override("ortho_25d")
	else:
		set_camera_mode_override("auto")

func get_hud_status_text() -> String:
	var mode_tag := "Vista General" if is_overview else ("Interior 3D" if interior_perspective_active else "Exterior 2.5D")
	var zone_name := str(PleamarStruct.ZONES.get(current_zone_id, {}).get("name", current_zone_id))
	return "Cámara: %s · %s · %.0f° [Q/E · F/R · P Proyección]" % [mode_tag, zone_name, current_pitch]
