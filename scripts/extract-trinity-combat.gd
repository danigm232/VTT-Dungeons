extends SceneTree
# Import the lossless cells as authored. A column can overshoot its nominal boundary.
const DIR := "prototypes/godot-shared/characters/sources/trinity-combat/"
func _initialize() -> void:
	var base := ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")+"/"
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base+DIR+"sheets.json"))
	for id in manifest:
		var image := Image.load_from_file(base+DIR+id+".png")
		if image==null or image.get_size()!=Vector2i(1536,1024) or image.detect_alpha()==Image.ALPHA_NONE:
			printerr("Missing RGBA sheet ",id)
			quit(1)
			return
		var folder: String = DIR+id+"/"
		DirAccess.make_dir_recursive_absolute(base+folder)
		var frames := []
		var height := 0
		for i in 8:
			var row := i>>2
			var col := i%4
			var edges: Array = manifest[id].get(str(row),[0,384,768,1152,1536])
			var rect := Rect2i(edges[col],row*512,edges[col+1]-edges[col],512)
			var cell := image.get_region(rect)
			var mask := BitMap.new()
			mask.create_from_image_alpha(cell,.31)
			var bounds := Rect2i()
			for contour in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,cell.get_size()),.3):
				for point in contour:
					if bounds==Rect2i(): bounds = Rect2i(point,Vector2i.ONE)
					else: bounds = bounds.expand(point)
			if not Rect2i(1,1,cell.get_width()-2,510).encloses(bounds) or bounds.size.y<145:
				printerr("Check gutters ",id," ",i," ",bounds," ",rect)
				quit(1)
				return
			height = maxi(height,bounds.size.y)
			var path := folder+"%02d.png"%(i+1)
			if cell.save_png(base+path)!=OK or Image.load_from_file(base+path).get_data()!=cell.get_data():
				printerr("RGBA mismatch ",path)
				quit(1)
				return
			frames.append({"file":path,"pivot":[(col*384+192.0-rect.position.x)/rect.size.x,bounds.end.y/512.0]})
		var meta: Dictionary = manifest[id]
		var clip := {"id":"sw-maria-combat-"+id,"character":"maria","campaign":"stormwreck-isle","anatomy":"humanoid-small",
			"kind":"animation","version":1,"action":meta.action,"direction":"e","loop":false,"fps":meta.fps,"referenceHeight":height,
			"directionAliases":{"s":false,"se":false,"ne":false,"n":false,"w":true,"nw":true,"sw":true},"frames":frames,"pivot":[.5,.94],
			"production":{"method":"ImageGen reference, lossless Godot cell extraction","prompt":meta.prompt,
				"original":DIR+id+".png","originalSha256":FileAccess.get_sha256(base+DIR+id+".png"),
				"reference":"campaigns/stormwreck-isle/public/art/m3/trinity/maria_combate_idle_01.png"},
			"compatibility":{"preservesAppearance":true,"embeddedSlotsRetained":true,"overlay":"none"},
			"review":{"userAcceptance":"pending","visual":"see scoped native review"}}
		FileAccess.open(base+"prototypes/godot-shared/characters/definitions/animations/"+clip.id+".json",FileAccess.WRITE).store_string(JSON.stringify(clip,"  ")+"\n")
		print(id," 8 frames, reference ",height)
	quit()
