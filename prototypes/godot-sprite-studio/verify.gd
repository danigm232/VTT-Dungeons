extends SceneTree

const Assets = preload("res://assets.gd")
const Motion = preload("res://motions.gd")
const Rig = preload("res://rig.gd")
const Exporter = preload("res://exporter.gd")

var source := Assets.new()
var checks := 0
var errors: Array[String] = []

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var repo := Assets.option("--repo")
	if repo.is_empty():
		repo = ProjectSettings.globalize_path("res://../../").simplify_path()
	if not source.load_profile(repo):
		push_error(source.problem)
		quit(1)
		return
	_check(source.size == Vector2i(332, 474) and source.pivot == Vector2i(166, 474), "Lienzo, origen y escala vigentes")
	_check(source.originals.size() == 7, "Siete referencias originales de perfil")
	_check(source.parts.size() == 17 and source.parts.mano_cercana.size() == 2, "Biblioteca de recortes y variante")
	var rig := Rig.new()
	root.add_child(rig)
	rig.build(source)
	await process_frame
	_check(rig.skeleton.get_bone_count() == 16, "Jerarquía Skeleton2D")
	for id in Motion.CLIPS:
		var count: int = Motion.CLIPS[id][1]
		for i in count:
			var phase := Motion.phase_for(i, count, Motion.CLIPS[id][3])
			rig.show_pose(id, phase, 1)
			for joint in rig.bones:
				var bone: Bone2D = rig.bones[joint]
				var allowed: Vector2 = rig.limits[joint]
				_check(bone.scale.is_equal_approx(Vector2.ONE) and bone.rotation >= allowed.x - 0.00001
					and bone.rotation <= allowed.y + 0.00001, "%s/%s/%s conserva escala y límites" % [id, i, joint])
			for side in ["near", "far"]:
				for pair in [["thigh_", "shin_"], ["shin_", "ankle_"]]:
					var upper: Bone2D = rig.bones[pair[0] + side]
					var lower: Bone2D = rig.bones[pair[1] + side]
					_check(absf(upper.global_position.distance_to(lower.global_position) - upper.get_length()) < 0.001,
						"%s/%s conserva la longitud de %s" % [id, i, upper.name])
	var alpha := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	alpha.set_pixel(0, 0, Color8(60, 90, 110, 128))
	var straight := Exporter._straight_alpha(alpha).get_pixel(0, 0)
	_check(straight.r8 == 120 and straight.g8 == 179 and straight.b8 == 219 and straight.a8 == 128, "PNG con alfa recto")
	var demo := Assets.option("--demo-out")
	var metrics := _review_exports(demo) if not demo.is_empty() else {}
	var report := {"checks": checks, "errors": errors, "godot": Engine.get_version_info().string, "exports": metrics}
	print(JSON.stringify(report))
	var out := Assets.option("--report")
	if not out.is_empty():
		var file := FileAccess.open(out, FileAccess.WRITE)
		if file == null:
			errors.append("No se pudo escribir el informe: " + out)
		else:
			file.store_string(JSON.stringify(report, "\t") + "\n")
	quit(0 if errors.is_empty() else 1)

func _review_exports(path: String) -> Dictionary:
	var metrics := {"frames": 0, "individualPng": 0, "sheets": 0, "corrections": 0,
		"boundsAtEdge": {}, "standingWalkFloor": {}, "libraryPng": 0}
	var candidates := DirAccess.get_directories_at(path)
	var expected := Motion.CLIPS.size() + 2
	var sequences := 0
	for dirname in candidates:
		var folder := path.path_join(dirname)
		var manifest := Assets.read_json(folder.path_join("manifest.json"))
		if manifest.is_empty():
			continue
		sequences += 1
		var image := Image.load_from_file(folder.path_join(manifest.sheet))
		if image == null:
			_check(false, "Falta la lámina de " + dirname)
			continue
		metrics.sheets += 1
		metrics.frames += manifest.frames.size()
		_check(image.get_size() == source.size * Vector2i(manifest.columns, manifest.rows), "Lámina " + dirname)
		var unique: Dictionary
		var clipped: Array[Dictionary] = []
		var floor_pixels: Array[int] = []
		for entry: Dictionary in manifest.frames:
			var r: Array = entry.rect
			var frame := image.get_region(Rect2i(r[0], r[1], r[2], r[3]))
			var bounds := Assets.alpha_bounds(frame)
			_check(bounds.has_area() and bounds.get_area() < source.size.x * source.size.y, "Alfa real " + dirname)
			if bounds.position.x == 0 or bounds.position.y == 0 or bounds.end.x == source.size.x or bounds.end.y == source.size.y:
				clipped.append({"frame": int(entry.index) + 1, "rect": [bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y]})
				_check(entry.originalFrame >= 0, "El fotograma calculado toca el borde: %s/%s" % [dirname, entry.index])
			floor_pixels.append(bounds.end.y)
			unique[hash(frame.get_data())] = true
			if entry.has("file"):
				var png := Image.load_from_file(folder.path_join(entry.file))
				_check(png != null and frame.get_data() == png.get_data(), "PNG igual a su celda " + entry.file)
				metrics.individualPng += 1
			if entry.originalFrame >= 0:
				var originals: Array = source.originals[manifest.animation]
				_check(frame.get_data() == originals[entry.originalFrame].get_data(), "La pose insertada es RGBA idéntica")
				if manifest.method == "hibrido":
					metrics.corrections += 1
		if manifest.animation == "walk":
			metrics.standingWalkFloor[manifest.method] = floor_pixels
		if not clipped.is_empty():
			metrics.boundsAtEdge[manifest.animation + "-" + manifest.method] = clipped
		_check(unique.size() >= 6, "Seis o más poses distintas en " + dirname)
	_check(sequences == expected, "15 secuencias más dos comparaciones")
	var library := Assets.read_json(path.path_join("biblioteca-trinity-w/biblioteca.json"))
	if not library.is_empty():
		for record: Dictionary in library.pieces:
			var image := Image.load_from_file(path.path_join("biblioteca-trinity-w").path_join(record.file))
			_check(image != null and Assets.alpha_bounds(image).has_area(), "Recorte de biblioteca: " + record.file)
			metrics.libraryPng += 1
	_check(metrics.libraryPng == 18, "17 piezas y una variante de mano exportadas")
	_check(metrics.corrections == 4, "Cuatro poses correctivas en la marcha híbrida")
	return metrics

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		errors.append(label)
