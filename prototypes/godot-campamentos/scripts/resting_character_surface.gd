extends MeshInstance3D

const WoolShader = preload("res://shaders/rest_blanket.gdshader")
const BodyMesh = preload("res://scripts/resting_body_mesh.gd")
const COVER_START := 0.42
const BODY_END_UNDER_COVER := 0.46
const COVER_ROWS := 40
const COVER_COLUMNS := 28
const EMISSION := 0.13

static var _wool_tex_cache: Texture2D = null

var _material := StandardMaterial3D.new()
var _blanket: MeshInstance3D

static func _load_wool_tex() -> Texture2D:
	if _wool_tex_cache != null:
		return _wool_tex_cache
	var path := "res://assets/textures/wool-v4.webp"
	if FileAccess.file_exists(path):
		var img := Image.new()
		var bytes := FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty() and img.load_webp_from_buffer(bytes) == OK:
			img.generate_mipmaps()
			_wool_tex_cache = ImageTexture.create_from_image(img)
			return _wool_tex_cache
	if ResourceLoader.exists(path):
		_wool_tex_cache = load(path) as Texture2D
		return _wool_tex_cache
	var fallback := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	fallback.fill(Color(0.75, 0.72, 0.68, 1.0))
	_wool_tex_cache = ImageTexture.create_from_image(fallback)
	return _wool_tex_cache

# The blanket remains in bed space. Only the exposed bust follows the camera.
const VIEWS := "res://characters/rest-views/"
const VIEW_KEYS := ["side", "raised", "feet", "feet_diagonal", "head_diagonal", "head", "overhead"]
static var _sheets: Dictionary = {}
var _views: Array = []
var _view_id := ""
var _bed: Dictionary
var _length := 0.0
var _pivot := 0.0
var _last_ray := Vector3.ZERO
var _last_view := -1

func _identity() -> String:
	var actor := get_parent()
	var id := ""
	if "resident_id" in actor:
		id = actor.resident_id
	elif "char_profile" in actor:
		var clip: Dictionary = actor.char_profile.get("clips", {}).get("rest_on_prop", {})
		id = str(clip.get("modular_definition", "")).trim_prefix("sw-").trim_suffix("-rest-on-bed")
	if id.is_empty() and "token_name" in actor:
		id = {"Trinity":"maria","Mike":"mike","Mia":"mia","Mía":"mia"}.get(actor.token_name,"")
	if id == "kilnip" and actor.get_meta("awake_rest", false):
		return "kilnip_awake"
	return id

static func _load_views(id: String) -> Array:
	if _sheets.has(id):
		return _sheets[id]
	if id.is_empty() or not id.is_valid_identifier():
		return []
	var path := VIEWS + id + ".webp"
	var sheet := Image.new()
	if FileAccess.file_exists(path):
		if sheet.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
			return []
	elif ResourceLoader.exists(path):
		sheet = load(path).get_image()
	else:
		return []
	if sheet.get_size() != Vector2i(1024, 1024):
		return []
	var result := []
	for i in VIEW_KEYS.size():
		var tile := sheet.get_region(Rect2i((i % 2)*512, (i >> 1)*256, 512, 256))
		var rect := tile.get_used_rect()
		if not rect.has_area():
			return []
		var crop := tile.get_region(rect)
		crop.fix_alpha_edges()
		crop.generate_mipmaps()
		result.append(ImageTexture.create_from_image(crop))
	_sheets[id] = result
	return result

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _views.is_empty():
		return
	if _view_id.begins_with("kilnip") and _identity() != _view_id:
		_view_id = _identity()
		_views = _load_views(_view_id)
		_last_view = -1
	_refresh_view()

func _refresh_view() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or _views.is_empty():
		return
	var head: Vector3 = _bed.head
	var axis: Vector3 = _bed.forward
	var ray := cam.global_basis.z if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else (cam.global_position - head - axis * (0.32 * _length)).normalized()
	if _last_view >= 0 and ray.dot(_last_ray) > 0.99997:
		return
	_last_ray = ray
	var along := ray.dot(axis)
	var side := ray.dot(axis.cross(Vector3.UP))
	var pitch := rad_to_deg(asin(clampf(ray.y,-1.0,1.0)))
	var angle := rad_to_deg(atan2(along,absf(side)))
	var index := 0
	if pitch >= (57.0 if _last_view==6 else 61.0):
		index = 6
	elif absf(angle) >= (65.0 if _last_view in [2,5] else 69.0):
		index = 2 if angle > 0 else 5
	elif absf(angle) >= (21.0 if _last_view in [3,4] else 25.0):
		index = 3 if angle > 0 else 4
	elif pitch >= (20.0 if _last_view==1 else 24.0):
		index = 1
	var tex: Texture2D = _views[index]
	if _last_view != index:
		_material.albedo_texture = tex
		_material.emission_texture = tex
		_last_view = index
		set_meta("rest_view", VIEW_KEYS[index])
	var right := cam.global_basis.x
	var up := cam.global_basis.y
	var projected := Vector2(axis.dot(right),axis.dot(up))
	var mirror := side < 0 and index in [0,1,3,4]
	var tilt := 0.0
	var extent := _length * 0.49
	var ratio := float(tex.get_height()) / tex.get_width()
	var height := extent * ratio
	var center := head + axis * ((0.245 - _pivot) * _length)
	var support := float(_bed.bedding_y)
	var scale_hint := 0.85 if _view_id in ["mike","tarak","varnoth","runara"] else 1.0
	if index == 6:
		tilt = projected.angle()+PI/2.0
		height = _length * 0.46
		extent = height / ratio
		center.y = maxf(support + _length * 0.085, head.y + _length * 0.058)
	elif index in [0,1]:
		tilt = atan2(projected.y,absf(projected.x))
		height = minf(height, _length * (0.235 if index==0 else 0.32))
		center.y = maxf(head.y-0.01, support + 0.012) + height * (0.37 if index==0 else 0.29)
	else:
		var diagonal := index in [3,4]
		extent = _length * (0.46 if diagonal else 0.355) * scale_hint
		height = minf(extent * ratio, _length * 0.35)
		center = head + axis * (((0.255 if index == 5 else 0.225) - _pivot) * _length)
		center.y = maxf(head.y, support+0.02) + _length * 0.077
		if diagonal:
			tilt = atan2(projected.y,absf(projected.x)) + (0.67 if index==3 else -0.62)
	if index == 5:
		# Curve the shoulder line under the raised collar from the pillow end.
		center.y += _length * 0.012
	var dx := (right*cos(tilt)+up*sin(tilt)) * extent * 0.5
	var dy := (up*cos(tilt)-right*sin(tilt)) * height * 0.5
	var coords := PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)])
	if mirror:
		coords = PackedVector2Array([Vector2(1,0),Vector2(0,0),Vector2(1,1),Vector2(0,1)])
	var points := PackedVector3Array()
	for point in [center-dx+dy,center+dx+dy,center-dx-dy,center+dx-dy]:
		points.append(to_local(point))
	if index == 5:
		points.clear()
		coords.clear()
		for row in 5:
			var v := float(row) / 4.0
			for col in 13:
				var u := float(col) / 12.0
				var x := 2.0 * u - 1.0
				var turn := (1.0 - smoothstep(0.0, 0.5, v))
				var p := center + x * dx + dy * (1.0 - 2.0 * v - turn * 0.52 * x*x)
				points.append(to_local(p + axis * turn * _length * 0.07))
				coords.append(Vector2(u,v))
		mesh = _build_surface(points,coords,12,4)
	else:
		mesh = _build_surface(points,coords,1,1)


func _ready() -> void:
	material_override = _material
	_material.cull_mode = BaseMaterial3D.CULL_BACK
	_material.roughness = 0.88
	_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_material.emission_enabled = true
	_material.emission = Color.WHITE
	_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_material.emission_energy_multiplier = EMISSION
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_material.alpha_scissor_threshold = 0.47
	set_meta("overlay_normal", Vector3.UP)

func fit(sprite: Sprite3D, frame: Dictionary, bed: Dictionary) -> void:
	var size := sprite.get_item_rect().size * sprite.pixel_size
	var pivot: Vector2 = frame.visual_pivot
	var volume: Dictionary = frame.rest_volume
	var cover: Dictionary = frame.rest_blanket
	var head: Vector3 = bed.head
	var forward: Vector3 = bed.forward
	var right := Vector3.UP.cross(forward).normalized()
	layers = sprite.layers
	_bed = bed
	_pivot = pivot.y
	_length = size.y
	_view_id = _identity()
	_views = _load_views(_view_id) if not cover.is_empty() else []
	_last_view = -1
	_last_ray = Vector3.ZERO
	_material.cull_mode = BaseMaterial3D.CULL_BACK if _views.is_empty() else BaseMaterial3D.CULL_DISABLED
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if _views.is_empty() else BaseMaterial3D.SHADING_MODE_UNSHADED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _views.is_empty() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_pose_texture(sprite.texture)
	sync_color(sprite.modulate)

	var placement := global_transform.affine_inverse() * Transform3D(Basis(right, Vector3.UP, forward), head)
	var visible_length := 0.998 if cover.is_empty() else BODY_END_UNDER_COVER
	if _views.is_empty():
		mesh = BodyMesh.build(frame, size, bed, placement, visible_length)
	else:
		_refresh_view()
	if not cover.is_empty():
		var profile: Array[Vector2] = [
			Vector2(COVER_START, volume.chest), Vector2(0.52, volume.hips),
			Vector2(0.72, volume.calves), Vector2(0.80, volume.calves * 0.84),
			Vector2(0.93, volume.boots), Vector2(1.0, 0.017),
		]
		_fit_blanket(size, pivot, bed, cover, profile)
	elif is_instance_valid(_blanket):
		_blanket.hide()

func set_pose_texture(texture: Texture2D) -> void:
	if _views.is_empty() and texture and _material.albedo_texture != texture:
		_material.albedo_texture = texture
		_material.emission_texture = texture

func _fit_blanket(size: Vector2, pivot: Vector2, bed: Dictionary, style: Dictionary, profile: Array[Vector2]) -> void:
	if not _blanket:
		_blanket = MeshInstance3D.new()
		_blanket.name = "RestBlanket"
		add_child(_blanket)
		var wool := ShaderMaterial.new()
		wool.shader = WoolShader
		wool.set_shader_parameter("woven_wool", _load_wool_tex())
		_blanket.material_override = wool
	_blanket.layers = layers
	var wool := _blanket.material_override as ShaderMaterial
	wool.set_shader_parameter("breath_phase", float(absi(str(get_parent().name).hash()) % 360) * PI / 180.0)
	wool.set_shader_parameter("breath_height", minf(0.008, size.y * 0.005))
	var head: Vector3 = bed.head
	var forward: Vector3 = bed.forward
	var right := Vector3.UP.cross(forward).normalized()
	var half_width := minf(size.x * 0.79, float(bed.available_width) * 0.465)
	var start := (COVER_START - pivot.y) * size.y
	var end := minf((1.0 - pivot.y) * size.y + 0.10, float(bed.available_length) - 0.015)
	var base := Color.html(style.base).srgb_to_linear()
	var trim := Color.html(style.trim).srgb_to_linear()
	var bands := int(style.bands)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var depth := 0.056 if bed.has("pillow_end") else (0.117 if float(bed.available_width) < 1.0 else 0.052)
	# Turn the collar inwards to close the opening seen from the pillow.
	for row in range(-2, COVER_ROWS + 1):
		var v := float(maxi(row,0)) / COVER_ROWS
		var body_v := lerpf(COVER_START, 1.0, v)
		var ridge := (0.026 + _height_at(body_v, profile) * size.y) * (1.0 - smoothstep(0.77, 1.0, v) * 0.95)
		for col in range(COVER_COLUMNS + 1):
			var u := float(col) / COVER_COLUMNS
			var x := u * 2.0 - 1.0
			var hem_wave := sin(u * 14.0 + bands) * 0.009 - 0.036 * x*x * (1.0-smoothstep(0.0,0.22,v))
			var spread := half_width * (0.99 + 0.01 * sin(v * PI) - 0.05 * smoothstep(0.55, 1.0, v))
			var point := head + right * (x * spread) + forward * (lerpf(start, end, v) + hem_wave)
			var center_height := ridge * pow(maxf(0.0, 1.0 - x * x), 0.86)
			var folds := sin(x * 16.0 + v * 5.0) * 0.012 * absf(x)
			var between_legs := exp(-pow(x / 0.17, 2.0)) * sin(smoothstep(0.25, 1.0, v) * PI) * size.y * 0.029
			var cuff := maxf(0.0, 1.0 - absf(v - 0.05) * 22.0) * 0.017
			# Ease folds into the mattress at both sides and turn the hem under the feet.
			var selvedge := smoothstep(0.65, 1.0, absf(x))
			var toe := smoothstep(0.88, 1.0, v)
			var tuck := maxf(selvedge, toe)
			var edge_drop := tuck * depth
			center_height *= 1.0 - 0.45*tuck
			folds *= 1.0 - 0.86*tuck
			cuff *= 1.0 - tuck
			point.y = float(bed.bedding_y) + 0.014 + center_height + folds + cuff - between_legs - edge_drop
			if bed.has("pillow_end"):
				var longitudinal := (point - head).dot(forward)
				var pillow_blend := 1.0 - smoothstep(float(bed.pillow_end) - 0.012, float(bed.pillow_end) + 0.26, longitudinal)
				point.y += maxf(0.0, head.y - float(bed.bedding_y)) * pillow_blend * (1.0 - 0.77 * selvedge)
			if row < 0:
				point += forward * (0.042 if row == -2 else 0.011)
				point.y = lerpf(point.y, float(bed.bedding_y) - 0.018, 1.0 if row == -2 else 0.26)
			vertices.append(to_local(point))
			uvs.append(Vector2(u, v))
			var edge := col == 2 or col == COVER_COLUMNS - 2 or row == 0
			var band := row == 2 or row == COVER_ROWS - 2 or (bands == 2 and (row == 4 or row == COVER_ROWS - 4))
			colors.append(base.darkened(0.48) if row < 0 else (trim if edge or band else base).darkened(0.22*tuck))
	_blanket.mesh = _build_surface(vertices, uvs, COVER_COLUMNS, COVER_ROWS + 2, colors)
	_blanket.show()

func _build_surface(vertices: PackedVector3Array, uvs: PackedVector2Array, width: int, rows: int, colors := PackedColorArray()) -> ArrayMesh:
	var stride := width + 1
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in range(rows + 1):
		for col in range(stride):
			var vertex := row * stride + col
			var across := vertices[row * stride + mini(col + 1, width)] - vertices[row * stride + maxi(col - 1, 0)]
			var along := vertices[mini(row + 1, rows) * stride + col] - vertices[maxi(0, row - 1) * stride + col]
			normals.append(along.cross(across).normalized())
			if row < rows and col < width:
				indices.append_array(PackedInt32Array([
					vertex, vertex + 1, vertex + stride,
					vertex + 1, vertex + stride + 1, vertex + stride,
				]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface

func _height_at(v: float, profile: Array[Vector2]) -> float:
	for i in range(1, profile.size()):
		var next := profile[i]
		if v <= next.x:
			var previous := profile[i - 1]
			return lerpf(previous.y, next.y, smoothstep(previous.x, next.x, v))
	return 0.0

func sync_color(color: Color) -> void:
	_material.albedo_color = Color(color.r * 0.76, color.g * 0.76, color.b * 0.76, color.a)
	if not _views.is_empty():
		_material.albedo_color = color * Color(0.90,0.84,0.78,1.0)
	_material.emission_energy_multiplier = EMISSION * color.a
