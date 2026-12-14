extends Node

const Rig = preload("res://rig.gd")
const Motion = preload("res://motions.gd")
const METHODS := ["original", "esqueleto", "hibrido"]

var source: RefCounted
var viewport := SubViewport.new()
var rig := Rig.new()
var active := false

func setup(data: RefCounted) -> void:
	source = data
	viewport.size = data.size
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	viewport.add_child(rig)
	rig.build(data)

func sequence(parent: String, clip: String, method: int, count: int, individual: bool,
		make_sheet: bool, mesh: bool, prop: Texture2D = null) -> Dictionary:
	if active or not Motion.CLIPS.has(clip) or method < 0 or method >= METHODS.size():
		return {"error": "Exportación no disponible."}
	if count < 1 or count > 64 or not (individual or make_sheet) or (method == 0 and not source.originals.has(clip)):
		return {"error": "Selecciona una variante disponible y entre 1 y 64 fotogramas."}
	if method != 0 and DisplayServer.get_name() == "headless":
		return {"error": "Inicia Godot con su ventana para renderizar el esqueleto."}
	active = true
	var result := await _write(parent, clip, method, count, individual, make_sheet, mesh, prop)
	active = false
	return result

func _write(parent: String, clip: String, method: int, count: int, individual: bool,
		make_sheet: bool, mesh: bool, prop: Texture2D) -> Dictionary:
	var prefix := "%s-%s-%s-%s" % [source.profile.character, source.profile.direction, clip, METHODS[method]]
	var folder := parent.path_join("%s-%s" % [prefix, Time.get_ticks_usec()])
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return {"error": "No se pudo crear la carpeta de exportación (%s)." % error_string(error)}
	var size: Vector2i = source.size
	var columns := mini(count, 4)
	var rows := ceili(float(count) / columns)
	var atlas: Image
	if make_sheet:
		atlas = Image.create_empty(columns * size.x, rows * size.y, false, Image.FORMAT_RGBA8)
	var manifest := {"version": 1, "character": source.profile.character, "direction": source.profile.direction,
		"animation": clip, "method": METHODS[method], "frameSize": [size.x, size.y],
		"pivotPx": [source.pivot.x, source.pivot.y], "referenceHeightPx": source.profile.referenceHeight,
		"loop": Motion.CLIPS[clip][3], "duration": Motion.CLIPS[clip][2], "frames": [],
		"provenance": source.sources.get(clip, {}), "bodySource": source.sources.walk,
		"clothMesh": method == 2 and mesh, "includesProp": method != 0 and prop != null and clip in Motion.PROP_CLIPS}
	rig.use_mesh = mesh
	rig.prop.texture = prop
	for i in count:
		var phase := Motion.phase_for(i, count, manifest.loop)
		var frame: Image
		var original := -1
		if method == 0:
			original = Motion.original_index(phase, source.originals[clip].size(), manifest.loop)
		elif method == 2:
			original = source.correction(clip, phase, manifest.loop)
		if original >= 0:
			frame = source.originals[clip][original]
		else:
			rig.show_pose(clip, phase, method)
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			# frame_post_draw follows the render that consumes UPDATE_ONCE.
			await RenderingServer.frame_post_draw
			frame = viewport.get_texture().get_image()
			if frame == null or frame.get_used_rect().size == Vector2i.ZERO:
				return {"error": "El fotograma %s salió vacío. Exportación incompleta en %s" % [i + 1, folder]}
			frame = _straight_alpha(frame)
		var name := "%s-%03d.png" % [prefix, i + 1]
		if individual:
			error = frame.save_png(folder.path_join(name))
			if error != OK:
				return {"error": "No se pudo escribir %s (%s). Exportación incompleta en %s" % [name, error_string(error), folder]}
		var record := {"index": i, "phase": phase, "originalFrame": original}
		if individual:
			record.file = name
		if make_sheet:
			var pixel := Vector2i((i % columns) * size.x, floori(float(i) / columns) * size.y)
			atlas.blit_rect(frame, Rect2i(Vector2i.ZERO, size), pixel)
			record.rect = [pixel.x, pixel.y, size.x, size.y]
		manifest.frames.append(record)
	if make_sheet:
		manifest.sheet = prefix + "-lamina.png"
		manifest.columns = columns
		manifest.rows = rows
		error = atlas.save_png(folder.path_join(manifest.sheet))
		if error != OK:
			return {"error": "No se pudo guardar la lámina (%s). Exportación incompleta en %s" % [error_string(error), folder]}
	var file := FileAccess.open(folder.path_join("manifest.json"), FileAccess.WRITE)
	if file == null:
		return {"error": "No se pudo guardar el manifiesto en " + folder}
	file.store_string(JSON.stringify(manifest, "\t") + "\n")
	return {"folder": folder, "count": count}

# The transparent CanvasItem render target stores accumulated, premultiplied RGB.
# PNG consumers expect straight alpha. Exact original frames bypass this conversion.
static func _straight_alpha(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var rgba := image.get_data()
	for offset in range(0, rgba.size(), 4):
		var alpha := rgba[offset + 3]
		if alpha > 0 and alpha < 255:
			for channel in 3:
				rgba[offset + channel] = mini(255, roundi(float(rgba[offset + channel]) * 255.0 / alpha))
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, rgba)
