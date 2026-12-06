extends Node3D

const GroundEffect := preload("res://scripts/takeoff_ground_effect.gd")
const Facing := preload("res://sprites/sprite_facing.gd")
const DATA := "res://characters/scopes/runara-takeoff.json"
const FLIGHT_DATA := "res://characters/scopes/runara-flight.json"
const RELEASE := 0.90
const DOWNSTROKE := 1.15
const DURATION := 2.0
const LIFT := 2.2
const WINGSPAN := 8.0
const FLIGHT_FPS := 7.0
const FLIGHT_FRAMES := 8
const FLIGHT_MIRRORS := {"ne": "nw", "sw": "se", "w": "e"}
const TAKEOFF_CORE := Vector2(0.65, 0.70)

var elapsed := 0.0
var _flight_phase := 0.0
var _flight_centre := 0.0
var _surface := ""
var _gentle := false
var _ground_sprite_shaded := false
var _frames: Array = []
var _flight: Dictionary = {}
var _effect: GroundEffect

func prepare(surface: String, gentle: bool) -> bool:
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not rows is Array or rows.size() < 12:
		return false
	_frames = _load_frames(rows)
	if _frames.is_empty():
		return false
	_flight = _load_flight()
	var last: Array = _frames.back()
	_flight_centre = LIFT + (last[1].y - TAKEOFF_CORE.y) * last[2]
	_surface = surface
	_gentle = gentle
	_effect = GroundEffect.new()
	add_child(_effect)
	return true

func _load_frames(rows: Array) -> Array:
	var frames := []
	for row: Dictionary in rows:
		var image := Image.load_from_file(ProjectSettings.globalize_path(row.file))
		if image == null or image.is_empty():
			return []
		image.generate_mipmaps()
		frames.append([ImageTexture.create_from_image(image), Vector2(row.anchor[0], row.anchor[1]), float(row.height)])
	return frames

func _load_flight() -> Dictionary:
	if not FileAccess.file_exists(FLIGHT_DATA):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FLIGHT_DATA))
	if not data is Dictionary:
		return {}
	var views := {}
	for view: String in ["n", "nw", "e", "se", "s"]:
		var frames := _load_frames(data.get(view, []))
		if frames.size() != FLIGHT_FRAMES:
			return {}
		views[view] = frames
	return views

func align_heading(actor: Node3D) -> void:
	_ground_sprite_shaded = actor.sprite.shaded
	var view := actor.get_viewport().get_camera_3d()
	if view != null:
		var right := Vector3(view.global_basis.x.x, 0.0, view.global_basis.x.z).normalized()
		var front := Vector3(view.global_basis.z.x, 0.0, view.global_basis.z.z).normalized()
		actor.face_world_direction(right + front)

func restore_ground_presentation(actor: Node3D) -> void:
	actor.sprite.shaded = _ground_sprite_shaded

func is_sustaining_flight() -> bool:
	return elapsed >= DURATION and not _flight.is_empty()

func tick(delta: float) -> void:
	var old := elapsed
	elapsed = minf(elapsed + delta, DURATION)
	if old < RELEASE and elapsed >= RELEASE:
		_effect.burst(_surface, WINGSPAN * 0.55, _gentle)
	if old < DOWNSTROKE and elapsed >= DOWNSTROKE:
		_effect.burst(_surface, WINGSPAN, _gentle)
	if is_sustaining_flight():
		var airborne_delta := maxf(0.0, old + delta - DURATION)
		_flight_phase = fposmod(_flight_phase + airborne_delta * FLIGHT_FPS, FLIGHT_FRAMES)

func pose(actor) -> void:
	var index := mini(int(elapsed * _frames.size() / DURATION), _frames.size() - 1)
	var frame: Array = _frames[index]
	var elevation := LIFT * smoothstep(RELEASE, DURATION, elapsed)
	var offset_y := elevation
	var mirrored := false
	if is_sustaining_flight():
		var direction := Facing.view_direction(actor, actor.facing_dir)
		mirrored = FLIGHT_MIRRORS.has(direction)
		var key: String = FLIGHT_MIRRORS.get(direction, direction)
		frame = _flight[key][int(_flight_phase)]
		var bob := 0.0 if _gentle else 0.075 * sin(_flight_phase * TAU / FLIGHT_FRAMES)
		offset_y = _flight_centre + bob
		# Billboard normals turn with the camera. Preserve the lighting painted into each view.
		actor.sprite.shaded = false
	var art: Texture2D = frame[0]
	var anchor: Vector2 = frame[1]
	if elapsed < DURATION and not _flight.is_empty():
		anchor.x = lerpf(anchor.x, TAKEOFF_CORE.x, smoothstep(RELEASE, DURATION, elapsed))
	var height: float = frame[2]
	actor.current_height_scale = height / actor.target_height
	actor.current_floor_offset = anchor.y - 1.0
	actor.active_clip_drawn_motion = true
	actor.sprite.texture = art
	actor.sprite.flip_h = mirrored
	actor.sprite.pixel_size = height / art.get_height()
	actor.sprite.offset.x = ((anchor.x - 0.5) if mirrored else (0.5 - anchor.x)) * art.get_width()
	actor._apply_procedural_motion(0.0, Vector2.ZERO, "runara_takeoff")
	actor.sprite.position.y += offset_y
	if actor.contact_shadow:
		var fade := lerpf(1.0, 0.32, elevation / LIFT)
		var material := actor.contact_shadow.material_override as StandardMaterial3D
		if material:
			material.albedo_color.a = fade
