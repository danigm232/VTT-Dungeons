extends SceneTree
const Idle = preload("res://table/idle_motion.gd")
const Inspector = preload("res://characters/inspector.gd")
const Actors = preload("res://table/tactical_performance.gd")
var checks := 0
var errors := []

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		if errors.size()<8: printerr(message)
		errors.append(message)

func _initialize():
	run.call_deferred()

func run():
	var table = root.get_node("StormwreckTable")
	if is_instance_valid(table.start_screen): table.start_screen.hide()
	var ui := Inspector.new()
	root.add_child(ui)
	ui.anchor_visible = false
	var sheet := CanvasLayer.new()
	sheet.layer = 300
	sheet.scale = Vector2.ONE*minf(root.size.x/1600.0,root.size.y/1080.0)
	root.add_child(sheet)
	var bg := ColorRect.new()
	bg.color = Color("17282e")
	bg.size = Vector2(1920,1280)
	sheet.add_child(bg)
	var row := 0
	var entries: Array = Idle.data().animations.values()
	check(entries.size()==14,"complete HD library")
	entries.sort_custom(func(a,b): return a.id<b.id)
	for entry in entries:
		if row==7:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://idle-hd.png")
			for child in sheet.get_children():
				if child!=bg: child.queue_free()
			row = 0
		var id: String = entry.character
		var skin: String = Idle.data().characters[id].source.key
		var profile := Actors.motion_profile(skin,{"prone":.50,"defeated":.38})
		Inspector.Registry._profiles[id] = profile
		ui.select_actor(id)
		ui.animation = entry.action
		var clip: Dictionary = profile.clips[entry.action]
		var count: int = clip.frames.size()
		var looped: bool = entry.action in ["idle","combat_idle"]
		var expected := 48 if looped else 12
		check(count==expected and clip.loop==looped and clip.fps>=12.5,entry.id)
		var unique := {}
		var floor_y := 0
		var min_top := 500
		var max_top := 0
		var label := Label.new()
		label.position = Vector2(22,76+row*152)
		label.text = {"maria-guard":"Trinity · daga","maria-rest":"Trinity · reposo","zombie":"Marinero 1","zombie-2":"Marinero 2","zombie-3":"Marinero 3","zombie-4":"Marinero 4"}.get(entry.id.trim_prefix("sw-hd-"),entry.id.trim_prefix("sw-hd-"))
		label.add_theme_font_size_override("font_size",19)
		label.modulate = Color("ffd597")
		sheet.add_child(label)
		for i in count:
			var f: Dictionary = clip.frames[i]
			var tex: Texture2D = f.tex
			var img := tex.get_image()
			var mask := BitMap.new()
			mask.create_from_image_alpha(img,.4)
			var bounds := Rect2i()
			for contour in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,img.get_size()),.45):
				for p in contour:
					if bounds==Rect2i(): bounds=Rect2i(p,Vector2i.ONE)
					else: bounds=bounds.expand(p)
			if i==0: floor_y=bounds.end.y
			min_top=mini(min_top,bounds.position.y)
			max_top=maxi(max_top,bounds.position.y)
			check(bounds.position.x>0 and bounds.end.x<img.get_width() and bounds.position.y>0 and bounds.end.y<img.get_height(),entry.id+" margin "+str(i))
			check(absf(bounds.end.y-(1.0+f.floor_offset)*img.get_height())<=2 and abs(floor_y-bounds.end.y)<=1,entry.id+" sole "+str(i)+" "+str(bounds))
			check(img.has_mipmaps() and img.get_height()==416,entry.id+" detail")
			unique[hash(img.get_data())] = true
			for dir in (["se","sw"] if entry.action=="idle" else ["e","w"]):
				ui.direction = dir
				ui.frame_index = i
				ui.pose()
				check(ui.body.active_clip_frames.size()==expected and ui.body.active_clip_frames[i].tex==tex,entry.id+" inspector "+dir+" "+str(i))
				check(ui.body.sprite.flip_h==(dir in ["w","sw"]),entry.id+" mirror "+dir+" "+str(i))
			if (looped and i%6==0) or (not looped and i in [0,2,3,5,6,7,9,11]):
				var art := TextureRect.new()
				art.texture = tex
				art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				art.size = tex.get_size()*.35
				art.position = Vector2(253+(floori(i/6.0) if looped else [0,2,3,5,6,7,9,11].find(i))*174,152+152*row)-Vector2(art.size.x*.5,f.visual_pivot.y*art.size.y)
				sheet.add_child(art)
		print(entry.id," ",unique.size()," top ",min_top,"..",max_top," bottom ",floor_y)
		check(unique.size()==expected and max_top-min_top>=3,entry.id+" distinct")
		row += 1
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://idle-hd-2.png")
	sheet.hide()
	ui.select_actor("mia")
	ui.direction = "e"
	ui.animation = "combat_idle"
	ui.frame_index = 12
	ui.pose()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://idle-workshop.png")
	var report := {"checks":checks,"errors":errors,"passed":errors.is_empty(),"scope":"idle-hd","revision":Idle.data().revision}
	FileAccess.open("user://idle-native.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  ")+"\n")
	print("IDLE ",checks," errors=",errors.size()," ",Idle.data().revision)
	sheet.queue_free()
	ui.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)
