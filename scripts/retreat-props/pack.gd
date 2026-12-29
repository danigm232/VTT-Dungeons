extends SceneTree
## Ejecutar en un proyecto de trabajo vacío. Solo genera los dos recursos en esa copia.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Se necesita el directorio de salida de model.py")
		quit(1)
		return
	var vertices = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("plank.json")))
	var post := Image.load_from_file(args[0].path_join("acrobatics-post.png"))
	if not vertices is Array or vertices.is_empty() or vertices.size() % 3 or post == null or post.is_empty():
		printerr("Malla o textura de Blender incompleta")
		quit(1)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in vertices:
		st.set_uv(Vector2(vertex[0] + 0.5, 0.5 - vertex[1]))
		st.add_vertex(Vector3(vertex[0], vertex[1], vertex[2]))
	st.generate_normals()
	st.index()
	post.generate_mipmaps()
	var plank_error := ResourceSaver.save(st.commit(), "res://brastos-plank.tres")
	var post_error := ResourceSaver.save(ImageTexture.create_from_image(post), "res://acrobatics-post.res", ResourceSaver.FLAG_COMPRESS)
	quit(int(plank_error != OK or post_error != OK))
