extends SceneTree
const Motion = preload("res://table/combat_motion.gd")
const Inspector = preload("res://characters/inspector.gd")
const Actors = preload("res://table/tactical_performance.gd")
var checks := 0
var errors := []
var sheet := CanvasLayer.new()

func check(ok: bool,reason: String) -> void:
	checks += 1
	if not ok:
		printerr(reason)
		errors.append(reason)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var profile := Actors.motion_profile("rogue",{"prone":.50,"defeated":.38})
	var ui := Inspector.new()
	root.add_child(ui)
	Inspector.Registry._profiles["maria"] = profile
	ui.select_actor("maria")
	ui.anchor_visible = false
	await process_frame
	sheet.layer = 300
	root.add_child(sheet)
	var bg := ColorRect.new()
	bg.color = Color("15272e")
	bg.size = Vector2(1800,1200)
	sheet.add_child(bg)
	var names := {"attack_offhand":"Segunda daga","attack_throw":"Lanzamiento","attack_unarmed":"Sin armas","disengage":"Destrabarse","dodge":"Esquiva","grapple":"Agarre","shove":"Empuje","drink_potion":"Poción","stabilize":"Estabilizar","thieves_tools":"Herramientas"}
	caption("TRINITY     /     Combate y maniobras                                       10 ciclos     ·     80 fotogramas",38,16,25)
	for k in Motion.BASIC.values():
		check(not profile.clips.get(k,{}).get("frames",[]).is_empty(),"Missing "+k)
	var row := 0
	for k in names:
		var clip: Dictionary = profile.clips[k]
		check(clip.frames.size()==8,k)
		var unique := {}
		var baseline := 136+row*94
		caption(names[k],38,baseline-57,19)
		var line := ColorRect.new()
		line.color = Color("41585c")
		line.position = Vector2(214,baseline)
		line.size = Vector2(1340,1)
		sheet.add_child(line)
		ui.animation = k
		for i in clip.frames.size():
			var f: Dictionary = clip.frames[i]
			var tex: Texture2D = f.tex
			var img := tex.get_image()
			var mask := BitMap.new()
			mask.create_from_image_alpha(img,.3)
			var bounds := Rect2i()
			for contour in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO,img.get_size()),.3):
				for p in contour:
					if bounds==Rect2i(): bounds=Rect2i(p,Vector2i.ONE)
					else: bounds=bounds.expand(p)
			check(bounds.position.x>0 and bounds.end.x<img.get_width() and bounds.position.y>0 and bounds.end.y<img.get_height(),k+" margin "+str(i))
			check(absf(bounds.end.y-(1.0+f.floor_offset)*img.get_height())<=2,k+" sole "+str(i))
			unique[hash(img.get_data())] = true
			for dir in ["e","w"]:
				ui.direction = dir
				ui.frame_index = i
				ui.pose()
				check(ui.body.active_clip_frames.size()==8 and ui.body.active_clip_frames[i].tex==tex,k+" inspector "+dir+" "+str(i))
				check(ui.body.sprite.flip_h==(dir=="w"),k+" mirror "+dir+" "+str(i))
			var art := TextureRect.new()
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.texture = tex
			art.size = tex.get_size()*82.0*f.height_scale/tex.get_height()
			art.position = Vector2(295+165*i,baseline-art.size.y*(.5+f.floor_offset))-art.size*.5
			sheet.add_child(art)
		check(unique.size()==8,k+" distinct")
		row += 1
	var render := DisplayServer.get_name()!="headless"
	if render:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://trinity.png")
		sheet.hide()
		for k in ["attack_offhand","attack_throw","stabilize","thieves_tools"]:
			ui.direction = "e"
			ui.animation = k
			ui.frame_index = 4
			ui.pose()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://trinity-"+k+".png")
	var report := {"checks":checks,"errors":errors,"passed":errors.is_empty(),"scope":"trinity-combat","revision":Motion.data().revision}
	FileAccess.open("user://trinity-native.json",FileAccess.WRITE).store_string(JSON.stringify(report,"  ")+"\n")
	print("TRINITY ",checks," errors=",errors.size()," ",Motion.data().revision)
	sheet.queue_free()
	ui.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)

func caption(s: String,x: int,y: int,pt: int) -> void:
	var l := Label.new()
	l.position = Vector2(x,y)
	l.text = s
	l.add_theme_font_size_override("font_size",pt)
	l.modulate = Color("ffd8a1" if pt>20 else "a9d8d0")
	sheet.add_child(l)
