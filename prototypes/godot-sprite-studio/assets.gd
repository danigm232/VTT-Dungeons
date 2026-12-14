extends RefCounted

const PROFILE := "res://data/trinity-w.json"
const SHARED := "prototypes/godot-shared/"

var root: String
var profile: Dictionary
var size: Vector2i
var pivot: Vector2i
var originals: Dictionary
var sources: Dictionary
var parts: Dictionary
var problem := ""

static func read_json(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			return data
	return {}

static func option(key: String) -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find(key)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else ""

func load_profile(repo: String) -> bool:
	root = repo
	profile = read_json(PROFILE)
	var image := source_image(profile.sheet)
	if image == null:
		problem = "No se encuentra la lámina de Trinity. Abre el proyecto dentro de Dungeons o usa -- --repo RUTA."
		return false
	var walk := _walk_frames(image)
	if walk.size() != 8:
		problem = "La lámina de referencia no contiene los ocho recortes registrados."
		return false
	originals = {"walk": walk}
	sources = {"walk": {"file": profile.sheet, "sha256": FileAccess.get_sha256(root.path_join(profile.sheet)), "fps": 16}}
	var manifest := read_json(root.path_join(SHARED + "sprites/frames.json"))
	for pair in [["run", "rogue-run"], ["dagger", "rogue-attack"]]:
		_load_atlas(pair[0], manifest.get("atlases", {}).get(pair[1], {}))
	_load_definition("idle", "sw-retreat-maria-idle-w")
	_load_definition("row", "sw-maria-row-w")
	_load_definition("door", "sw-maria-open-door-w")
	_load_definition("seated_idle", "sw-maria-seat-w")
	for spec: Dictionary in profile.pieces:
		var variants := {"base": extract_piece(walk[profile.rigFrame], spec.polygon)}
		for id in spec.get("variants", {}):
			var entry: Dictionary = spec.variants[id]
			variants[id] = extract_piece(walk[entry.frame], entry.polygon)
		parts[spec.id] = variants
	return true

func source_image(path: String) -> Image:
	var absolute := root.path_join(path)
	if not FileAccess.file_exists(absolute):
		return null
	var image := Image.load_from_file(absolute)
	if image != null and not image.is_empty():
		image.convert(Image.FORMAT_RGBA8)
		return image
	return null

func save_library(folder: String) -> Error:
	if DirAccess.dir_exists_absolute(folder):
		return ERR_ALREADY_EXISTS
	var result := DirAccess.make_dir_recursive_absolute(folder)
	if result != OK:
		return result
	var index := {"character": profile.character, "direction": profile.direction, "source": sources.walk,
		"pending": profile.pending, "rigPose": profile.rigFrame, "pieces": []}
	for spec: Dictionary in profile.pieces:
		var bone_origin: Vector2
		for joint: Array in profile.bones:
			if joint[0] == spec.bone:
				bone_origin = Vector2(joint[2][0], joint[2][1])
				break
		for variant in parts[spec.id]:
			var crop: Dictionary = parts[spec.id][variant]
			var settings: Dictionary = spec.get("variants", {}).get(variant, {})
			var anchor: Array = settings.get("anchor", [bone_origin.x, bone_origin.y])
			var name: String = "%s-%s.png" % [spec.id, variant]
			result = crop.image.save_png(folder.path_join(name))
			if result != OK:
				return result
			index.pieces.append({"id": spec.id, "variant": variant, "bone": spec.bone, "file": name,
				"sourceFrame": settings.get("frame", profile.rigFrame), "cropOrigin": [crop.position.x, crop.position.y],
				"polygon": settings.get("polygon", spec.polygon), "anchor": anchor, "z": spec.z,
				"angle": settings.get("angle", 0), "cloth": spec.get("cloth", false)})
	var manifest := FileAccess.open(folder.path_join("biblioteca.json"), FileAccess.WRITE)
	if manifest == null:
		return FileAccess.get_open_error()
	manifest.store_string(JSON.stringify(index, "\t") + "\n")
	return OK

static func alpha_bounds(image: Image, threshold: int = 24) -> Rect2i:
	var bytes := image.get_data()
	var minimum := image.get_size()
	var maximum := Vector2i(-1, -1)
	for y in image.get_height():
		var byte := (y * image.get_width()) * 4 + 3
		for x in image.get_width():
			if bytes[byte] >= threshold:
				minimum = minimum.min(Vector2i(x, y))
				maximum = maximum.max(Vector2i(x, y))
			byte += 4
	if maximum.x < 0:
		return Rect2i()
	return Rect2i(minimum, maximum - minimum + Vector2i.ONE)

# These are the crop/anchor conventions of TRINITY_WALK_V2 in the native catalogue.
func _walk_frames(sheet: Image) -> Array[Image]:
	var entries: Array[Dictionary] = []
	var height: int = profile.referenceHeight
	var half_width := 0
	for cell: Array in profile.walkCells:
		var rect := Rect2i(cell[0], cell[1], cell[2], cell[3])
		if not Rect2i(Vector2i.ZERO, sheet.get_size()).encloses(rect):
			return []
		var crop := sheet.get_region(rect)
		var bounds := alpha_bounds(crop)
		if not bounds.has_area():
			return []
		var x := float(cell[2]) * float(cell[4]) - bounds.position.x
		half_width = maxi(half_width, maxi(ceili(x), bounds.size.x - floori(x)))
		height = maxi(height, bounds.size.y)
		entries.append({"crop": crop.get_region(bounds), "x": x})
	half_width += 4
	size = Vector2i(half_width * 2, height)
	pivot = Vector2i(half_width, height)
	var result: Array[Image] = []
	for entry in entries:
		var crop: Image = entry.crop
		var frame := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		var x := clampi(roundi(half_width - entry.x), 0, size.x - crop.get_width())
		frame.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(x, size.y - crop.get_height()))
		result.append(frame)
	return result

func _load_atlas(id: String, spec: Dictionary) -> void:
	if spec.is_empty():
		return
	var path: String = SHARED + "sprites/" + spec.file
	var image := source_image(path)
	if image == null:
		return
	var frames: Array[Image] = []
	for entry: Dictionary in spec.frames.slice(48, 56):
		var cell := image.get_region(Rect2i(entry.x, entry.y, entry.width, entry.height))
		var anchor := Vector2(float(entry.width) * 0.5, float(entry.height) - 6.0)
		frames.append(_trim_for_preview(cell, spec.reference_height, anchor))
	originals[id] = frames
	sources[id] = {"file": path, "row": 6, "sha256": FileAccess.get_sha256(root.path_join(path)), "fps": 18 if id == "run" else 10}

func _load_definition(id: String, definition: String) -> void:
	var path := SHARED + "characters/definitions/animations/" + definition + ".json"
	var spec := read_json(root.path_join(path))
	if spec.is_empty():
		return
	var frames: Array[Image] = []
	var provenance: Array[Dictionary] = []
	for entry in spec.frames:
		var file: String = entry if entry is String else entry.file
		var image := source_image(file)
		if image == null:
			return
		var anchor: Array = spec.pivot
		if entry is Dictionary:
			anchor = entry.get("pivot", anchor)
		var screen_pivot := Vector2(pivot)
		if id in ["row", "seated_idle"]:
			var sole: Array = spec.soleContact
			var feet := (float(sole[1]) - float(anchor[1])) * image.get_height() * float(profile.referenceHeight) / float(spec.referenceHeight)
			screen_pivot.y -= feet
		frames.append(_trim_for_preview(image, spec.referenceHeight, Vector2(anchor[0], anchor[1]) * Vector2(image.get_size()), screen_pivot))
		provenance.append({"file": file, "sha256": FileAccess.get_sha256(root.path_join(file))})
	originals[id] = frames
	sources[id] = {"definition": path, "frames": provenance, "fps": spec.fps}

func _trim_for_preview(image: Image, reference: float, anchor: Vector2, target := Vector2(-1, -1)) -> Image:
	var factor := float(profile.referenceHeight) / reference
	var scaled := image.duplicate() as Image
	var resolution := Vector2i((Vector2(image.get_size()) * factor).round())
	scaled.resize(resolution.x, resolution.y, Image.INTERPOLATE_LANCZOS)
	var frame := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	if target.x < 0:
		target = Vector2(pivot)
	var at := Vector2i((target - anchor * factor).round())
	frame.blit_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), at)
	return frame

static func extract_piece(frame: Image, polygon: Array) -> Dictionary:
	var points := PackedVector2Array()
	var bounds := Rect2(Vector2(polygon[0][0], polygon[0][1]), Vector2.ZERO)
	for point: Array in polygon:
		var vertex := Vector2(point[0], point[1])
		points.append(vertex)
		bounds = bounds.expand(vertex)
	var rect := Rect2i(bounds).intersection(Rect2i(Vector2i.ZERO, frame.get_size()))
	var piece := Image.create_empty(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	for y in rect.size.y:
		for x in rect.size.x:
			var pixel := rect.position + Vector2i(x, y)
			if Geometry2D.is_point_in_polygon(Vector2(pixel) + Vector2(0.5, 0.5), points):
				piece.set_pixel(x, y, frame.get_pixelv(pixel))
	return {"image": piece, "position": Vector2(rect.position)}

func correction(id: String, phase: float, loop: bool) -> int:
	if not originals.has(id):
		return -1
	var nearest := 1.0
	var result := -1
	for marker: Dictionary in profile.get("corrections", {}).get(id, []):
		var distance := absf(phase - float(marker.phase))
		if loop:
			distance = minf(distance, 1.0 - distance)
		if distance <= float(marker.window) and distance < nearest and marker.frame >= 0 and marker.frame < originals[id].size():
			nearest = distance
			result = int(marker.frame)
	return result
