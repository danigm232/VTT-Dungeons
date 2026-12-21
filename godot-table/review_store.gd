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
