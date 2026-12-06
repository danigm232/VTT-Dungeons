extends Node3D

const DATA := "res://characters/scopes/runara-transformation.json"
const MIN_POSES := 12
const DRAGON_ID := "sw-runara-dragon"

var dragon := false
var playing := false
var _toward_dragon := false
var _gentle := false
var _human_height := 0.0
var _clock := 0.0
var _end_of_frame := 0.0
var _duration := 0.0
var _frame_index := 0
var _sequence: Array = []
var _outward: Array = []
var _inward: Array = []
var _idle: Array = []
var _rings: Array[MeshInstance3D] = []
var _embers: MultiMeshInstance3D
var _glow: OmniLight3D

func load_art(registry: GDScript, human_height: float) -> bool:
	_human_height = human_height
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		return false
	var dragon_art: Dictionary = registry.character(DRAGON_ID)
	if dragon_art.is_empty():
		return false
	var textures: Dictionary = {}
	_outward = _load_sequence(data.get("outward", []), textures)
	_inward = _load_sequence(data.get("inward", []), textures)
	if _outward.size() < MIN_POSES or _inward.size() < MIN_POSES:
		return false
	var source: Dictionary = dragon_art.source
	var pixel_metres := float(dragon_art.heightMeters) / float(source.referenceHeightPixels)
	for path: String in source.frames:
		var tex := _texture(path, textures)
		if not tex:
			return false
		_idle.append({
			"tex": tex, "height": float(tex.get_height()) * pixel_metres,
			"anchor": Vector2(float(source.pivot[0]), float(source.pivot[1])),
			"seconds": 1.0 / float(source.fps),
		})
	return not _idle.is_empty()

func _load_sequence(rows: Array, textures: Dictionary) -> Array:
	var sequence: Array = []
	for row: Dictionary in rows:
		var tex := _texture(row.file, textures)
		if not tex:
			return []
		sequence.append({
			"tex": tex, "anchor": Vector2(float(row.anchor[0]), float(row.anchor[1])),
			"height": _human_height * float(row.heightRatio),
			"seconds": float(row.seconds),
		})
	return sequence

func _texture(path: String, textures: Dictionary) -> Texture2D:
	if textures.has(path):
		return textures[path]
	var art := Image.load_from_file(ProjectSettings.globalize_path(path))
	if art == null or art.is_empty():
		return null
	art.generate_mipmaps()
	var tex := ImageTexture.create_from_image(art)
	textures[path] = tex
	return tex

func start(reduced_effects: bool) -> void:
	_toward_dragon = not dragon
	_gentle = reduced_effects
	playing = true
	_sequence = _outward if _toward_dragon else _inward
	_duration = 0.0
	for frame: Dictionary in _sequence:
		_duration += frame.seconds
	_reset_clock()
	_create_effects()

func restore_dragon() -> void:
	dragon = true
	_sequence = _idle
	_reset_clock()

func _reset_clock() -> void:
	_clock = 0.0
	_frame_index = 0
	_end_of_frame = _sequence[0].seconds

func tick(delta: float) -> void:
	_clock += delta
	while _clock >= _end_of_frame and _frame_index + 1 < _sequence.size():
		_frame_index += 1
		_end_of_frame += _sequence[_frame_index].seconds
	if playing:
		_update_effects(clampf(_clock / _duration, 0.0, 1.0))
		if _clock >= _duration:
			playing = false
			dragon = _toward_dragon
			_clear_effects()
			if dragon:
				restore_dragon()
	elif _clock >= _end_of_frame:
		_reset_clock()

func apply_pose(actor) -> void:
	var frame: Dictionary = _sequence[_frame_index]
	var tex: Texture2D = frame.tex
	var anchor: Vector2 = frame.anchor
	actor.current_height_scale = frame.height / _human_height
	actor.current_floor_offset = anchor.y - 1.0
	actor.active_clip_drawn_motion = true
	actor.sprite.texture = tex
	actor.sprite.flip_h = false
	actor.sprite.pixel_size = float(frame.height) / float(tex.get_height())
	actor.sprite.offset.x = (0.5 - anchor.x) * float(tex.get_width())

func _effect_material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = tint
	return material

func _create_effects() -> void:
	for index in (1 if _gentle else 2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.965 if index == 0 else 0.985
		torus.outer_radius = 1.0
		torus.rings = 48
		torus.ring_segments = 8
		ring.mesh = torus
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.material_override = _effect_material(Color("#ffc678") if _toward_dragon else Color("#ffdeaa"))
		add_child(ring)
		_rings.append(ring)
	_embers = MultiMeshInstance3D.new()
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_embers.material_override = _effect_material(Color("#ffb85a") if _toward_dragon else Color("#ffdc99"))
	var fleck := SphereMesh.new()
	fleck.radius = 0.045
	fleck.height = 0.15
	fleck.radial_segments = 6
	fleck.rings = 3
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = fleck
	instances.instance_count = 16 if _gentle else 64
	instances.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 8, 10))
	_embers.multimesh = instances
	add_child(_embers)
	if not _gentle:
		_glow = OmniLight3D.new()
		_glow.light_color = Color("#ffac58") if _toward_dragon else Color("#ffd391")
		_glow.omni_range = 5.2
		_glow.shadow_enabled = false
		add_child(_glow)
	_update_effects(0.0)

func _update_effects(progress: float) -> void:
	var fade := smoothstep(0.0, 0.2, progress) * (1.0 - smoothstep(0.83, 1.0, progress))
	var growth := progress if _toward_dragon else 1.0 - progress
	for index in _rings.size():
		var ring := _rings[index]
		var radius := lerpf(0.48, 3.6 - float(index) * 0.7, smoothstep(0.0, 1.0, growth))
		ring.position.y = 0.045 + float(index) * 0.085
		ring.scale = Vector3(radius, 0.22, radius)
		(ring.material_override as StandardMaterial3D).albedo_color.a = fade * (0.42 if _gentle else 0.77) / (1.0 + index)
	var particles := _embers.multimesh
	for index in particles.instance_count:
		var seed := fposmod(float(index) * 0.61803398875, 1.0)
		var flight := fposmod(progress * 1.13 + seed, 1.0)
		var travel := flight if _toward_dragon else 1.0 - flight
		var spin := 1.0 - float(index % 2) * 2.0
		var angle := TAU * seed + spin * (travel * 2.3 + float(index % 3))
		var radius := lerpf(0.40, 2.8, travel) * (0.65 + float(index % 7) * 0.095)
		var altitude := lerpf(0.11, 3.9, travel) * (0.42 + seed * 0.62)
		var size := fade * sin(PI * flight) * (0.43 + seed * 0.83)
		if _gentle:
			radius *= 0.63
			altitude *= 0.58
		var at := Vector3(cos(angle) * radius, altitude, sin(angle) * radius)
		var lean := Basis.from_euler(Vector3(cos(angle) * 0.58, angle, sin(angle) * 0.58))
		particles.set_instance_transform(index, Transform3D(lean.scaled(Vector3.ONE * size), at))
	if is_instance_valid(_glow):
		_glow.position.y = 0.65 + growth
		_glow.light_energy = fade * (0.40 + exp(-pow((progress - 0.70) / 0.13, 2.0)) * 1.6)

func _clear_effects() -> void:
	for ring in _rings:
		ring.hide()
		ring.queue_free()
	_rings.clear()
	_embers.hide()
	_embers.queue_free()
	_embers = null
	if is_instance_valid(_glow):
		_glow.hide()
		_glow.queue_free()
		_glow = null
