extends RefCounted

const STATES = ["Pendiente", "En desarrollo", "Para validar", "Aprobado", "Reabierto"]
const CATEGORIES = ["General", "Arte", "Sprites", "Animación", "Ambiente", "Construcción del mundo", "Interfaz", "Fallo visual", "Cámara", "Rendimiento", "Juego"]
const PRIORITIES = ["P0","P1","P2","P3"]
var root := ProjectSettings.globalize_path("res://../../.dungeons-review/").simplify_path()
var limit := 512 * 1048576
var error := ""

func _init() -> void:
	var mb := OS.get_environment("DUNGEONS_REVIEW_MB").to_int()
	if mb > 0: limit = mb * 1048576

func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func valid(id: String) -> bool:
	return id.length() == 32 and id.is_valid_hex_number(false) and not id.contains("-") and not id.contains("+")

func path(id: String) -> String:
	return root.path_join(id)

func read(id: String) -> Dictionary:
	if not valid(id): return {}
	var file := path(id).path_join("review.json")
	if not FileAccess.file_exists(file): return {}
	var item = JSON.parse_string(FileAccess.get_file_as_string(file))
	return item if item is Dictionary and item.get("id") == id else {}

func all() -> Array:
	var items := []
	if DirAccess.dir_exists_absolute(root):
		for id in DirAccess.get_directories_at(root):
			var item := read(id)
			if not item.is_empty(): items.append(item)
	items.sort_custom(func(a,b): return a.updated > b.updated)
	return items

func usage() -> int:
	var total := 0
	if DirAccess.dir_exists_absolute(root):
		for id in DirAccess.get_directories_at(root):
			if valid(id):
				for name in DirAccess.get_files_at(path(id)):
					total += FileAccess.get_size(path(id).path_join(name))
	return total

func atomic(file: String, data: PackedByteArray) -> bool:
	var tmp := file + ".part"
	var stream := FileAccess.open(tmp, FileAccess.WRITE)
	if not stream or not stream.store_buffer(data): return false
	stream.flush()
	if stream.get_error() != OK: return false
	stream.close()
	return DirAccess.rename_absolute(tmp,file) == OK

func save(item: Dictionary, media := {}, event := "") -> bool:
	error = "No se pudo escribir la revisión"
	var id := str(item.id)
	if not valid(id): return false
	var old := read(id)
	if old.get("revision",0) != item.get("revision",0):
		error = "La revisión cambió. Vuelve a abrirla."
		return false
	var next := item.duplicate(true)
	next.updated = Time.get_datetime_string_from_system(true) + "Z"
	next.revision = int(item.get("revision",0)) + 1
	if not event.is_empty():
		next.history.append({"at":next.updated,"state":next.state,"note":event,"comment":next.comment})
	var dir := path(id)
	if DirAccess.make_dir_recursive_absolute(dir) != OK: return false
	var bytes := JSON.stringify(next,"  ").to_utf8_buffer()
	var md := "# %s · %s · %s\n\n%s\n\n%s · %s\n" % [id,next.priority,next.state,next.comment,next.map,next.category]
	if bool(next.get("scene_general", false)):
		md += "\n(Nota general de la escena · lote %s)\n" % str(next.get("scene_batch", ""))
	elif not str(next.get("scene_note", "")).is_empty():
		md += "\nNota general de escena: %s\n" % str(next.scene_note)
	if next.has("loading"):
		md += "\n%s · %s · %d ms\n" % [next.loading.get("name",next.loading.skill),next.location,next.loading.elapsed_ms]
		for i in next.marks.size():
			var mark = next.marks[i]
			if mark.has("target"):
				md += "\nMarca %d · %s · %s · clip %d · fotograma %d\n" % [i+1,mark.target.label,mark.target.animation,mark.target.clip,mark.target.frame+1]
			elif mark.has("candidates"): md += "\nMarca %d · varios personajes superpuestos\n" % [i+1]
	for h in next.history: md += "\n- %s · %s · %s" % [h.at,h.state,h.note]
	var size := bytes.size() + md.to_utf8_buffer().size()
	for value in media.values(): size += value.size()
	if usage() + size > limit:
		error = "Límite local alcanzado. Archiva revisiones o aumenta DUNGEONS_REVIEW_MB."
		return false
	for name in media:
		if name != name.get_file() or not atomic(dir.path_join(name),media[name]): return false
	if not atomic(dir.path_join("review.md"),md.to_utf8_buffer()): return false
	if not atomic(dir.path_join("review.json"),bytes): return false
	# Keep the array shared with the drawing surface across autosaves.
	item.updated = next.updated
	item.revision = next.revision
	item.history = next.history
	error = ""
	return true

func decide(item: Dictionary, approve: bool, note: String) -> bool:
	if item.state != "Para validar" and (approve or item.state != "Aprobado"): return false
	var next := item.duplicate(true)
	next.state = "Aprobado" if approve else "Reabierto"
	if not save(next,{},("Aprobación" if approve else "Reapertura") + " · " + note.left(2000)): return false
	item.merge(next,true)
	return true

func delete_record(id: String) -> bool:
	error = ""
	if not valid(id):
		error = "ID inválido"
		return false
	var dir := path(id)
	if not DirAccess.dir_exists_absolute(dir): return true
	for name in DirAccess.get_files_at(dir):
		if DirAccess.remove_absolute(dir.path_join(name)) != OK:
			error = "No se pudo borrar " + name
			return false
	if DirAccess.remove_absolute(dir) != OK:
		error = "No se pudo borrar la carpeta de la revisión"
		return false
	return true

func archive_dir() -> String:
	return root.path_join("_archived")

func archived_all() -> Array:
	var items := []
	var adir := archive_dir()
	if not DirAccess.dir_exists_absolute(adir): return items
	for folder in DirAccess.get_directories_at(adir):
		var file := adir.path_join(folder).path_join("review.json")
		if not FileAccess.file_exists(file): continue
		var item = JSON.parse_string(FileAccess.get_file_as_string(file))
		if item is Dictionary and valid(str(item.get("id", ""))):
			item["_archive_folder"] = folder
			items.append(item)
	items.sort_custom(func(a, b): return str(a.get("updated", "")) > str(b.get("updated", "")))
	return items

func unarchive(folder_name: String) -> bool:
	error = ""
	var clean := folder_name.get_file()
	if clean.is_empty() or clean != folder_name:
		error = "Carpeta archivada inválida"
		return false
	var src := archive_dir().path_join(clean)
	if not DirAccess.dir_exists_absolute(src):
		error = "No se encontró la ficha archivada"
		return false
	var file := src.path_join("review.json")
	if not FileAccess.file_exists(file):
		error = "La carpeta archivada no contiene review.json"
		return false
	var item = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (item is Dictionary) or not valid(str(item.get("id", ""))):
		error = "Ficha archivada corrupta"
		return false
	var dst := path(str(item.id))
	if DirAccess.dir_exists_absolute(dst):
		error = "Ya existe una ficha activa con ese ID"
		return false
	if DirAccess.rename_absolute(src, dst) != OK:
		error = "No se pudo restaurar la ficha archivada"
		return false
	return true

func archive_approved() -> Dictionary:
	var moved := 0
	var failed := 0
	error = ""
	if not DirAccess.dir_exists_absolute(root):
		return {"moved": 0, "failed": 0}
	var dest_root := archive_dir()
	for id in DirAccess.get_directories_at(root):
		if not valid(id): continue
		var item := read(id)
		if item.is_empty() or item.get("draft", false) or str(item.get("state", "")) != "Aprobado":
			continue
		if DirAccess.make_dir_recursive_absolute(dest_root) != OK:
			failed += 1
			continue
		var dst := dest_root.path_join(id)
		if DirAccess.dir_exists_absolute(dst):
			dst = dest_root.path_join(id + "-" + str(Time.get_unix_time_from_system()).replace(".", ""))
		if DirAccess.rename_absolute(path(id), dst) == OK:
			moved += 1
		else:
			failed += 1
	if failed > 0:
		error = "No se pudieron archivar %d fichas aprobadas." % failed
	return {"moved": moved, "failed": failed}

static func map_label(map_id: String, maps: Dictionary = {}) -> String:
	if maps.has(map_id):
		var entry = maps[map_id]
		if entry is Array and entry.size() > 0: return str(entry[0])
	if map_id == "Carga": return "Pantallas de carga"
	return map_id

static func is_ready_to_validate(item: Dictionary, store_root: String = "") -> bool:
	if item.is_empty() or bool(item.get("draft", false)): return false
	if str(item.get("state", "")) != "Para validar": return false
	if not str(item.get("result", "")).strip_edges().is_empty(): return true
	var files = item.get("files", [])
	if files is Array and not files.is_empty(): return true
	var history = item.get("history", [])
	if history is Array:
		for h in history:
			if h is Dictionary and str(h.get("state", "")) == "En desarrollo":
				return true
	var id := str(item.get("id", ""))
	if not store_root.is_empty() and id.length() == 32 and id.is_valid_hex_number(false):
		if FileAccess.file_exists(store_root.path_join(id).path_join("after.jpg")):
			return true
	return false

static func _state_rank(state: String) -> int:
	match state:
		"Para validar": return 0
		"Reabierto": return 1
		"Pendiente": return 2
		"En desarrollo": return 3
		"Aprobado": return 4
	return 5

static func sort_by_map(items: Array, current_map: String = "", maps: Dictionary = {}) -> void:
	items.sort_custom(func(a, b):
		var ma := str(a.get("map", ""))
		var mb := str(b.get("map", ""))
		if ma != mb:
			if ma == current_map: return true
			if mb == current_map: return false
			if ma == "Carga": return false
			if mb == "Carga": return true
			var la := map_label(ma, maps).to_lower()
			var lb := map_label(mb, maps).to_lower()
			if la != lb: return la < lb
			return ma < mb
		var sa := _state_rank(str(a.get("state", "")))
		var sb := _state_rank(str(b.get("state", "")))
		if sa != sb: return sa < sb
		var pa := PRIORITIES.find(str(a.get("priority", "P2")))
		var pb := PRIORITIES.find(str(b.get("priority", "P2")))
		if pa != pb: return pa < pb
		return str(a.get("updated", "")) > str(b.get("updated", ""))
	)
