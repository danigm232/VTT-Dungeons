extends SceneTree
## Sample the live billboards at fixed animation phases, including facing and ground offset.
var layer := CanvasLayer.new()
var actors
var lab

func _initialize() -> void:
	test.call_deferred()

func caption(title: String,x: int,y: int,large:=false) -> void:
	var label := Label.new()
	label.position = Vector2(x,y)
	label.text = title
	label.add_theme_font_size_override("font_size",25 if large else 18)
	label.modulate = Color("f6ce93" if large else "a1c9c4")
	layer.add_child(label)

func row(y: int,id: String,title: String,keys: Array) -> void:
	caption(title,44,y-67)
	var line := ColorRect.new()
	line.color = Color("40595d")
	line.position = Vector2(208,y)
	line.size = Vector2(1332,1)
	layer.add_child(line)
	var item: Dictionary = actors.cast[id]
	item.dir = "e"
	for i in 8:
		var key: String = keys[i%keys.size()]
		var a: Dictionary = lab.e.rules.actors[id]
		a.dead = key=="death"
		a.defeated = key in ["defeated","death"]
		actors.pose(id,key,0.0 if a.defeated else 1.0)
		item.elapsed = (floori(i/float(keys.size()))+.5)*keys.size()/8.0
		actors._process(0.0)
		var billboard: Sprite3D = item.sprite
		var art := TextureRect.new()
		art.texture = billboard.texture
		art.flip_h = billboard.flip_h
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.size = art.texture.get_size()*billboard.pixel_size*79
		art.position = Vector2(292+i*165,y-(billboard.position.y-item.feet.y)*79)-art.size*.5
		layer.add_child(art)

func verify() -> bool:
	for item in actors.cast.values():
		var profile: Dictionary = item.profile
		for dir in ["e","ne","n","nw","w","sw","s","se"]:
			for bank in [profile.dir_attack,profile.dir_walk]:
				if bank.get(dir,{}).get("frames",[]).size()!=8: return false
		for key in ["combat_idle","fall","hit","dodge","death","defeated","prone","stand"]:
			if profile.clips.get(key,{}).get("frames",[]).is_empty(): return false
		if profile.clips.dodge.frames.size()!=8 or profile.clips.dodge.loop: return false
		if item!=actors.cast.maria and profile.clips.fortitude.frames.size()!=12: return false
	var hero: Dictionary = actors.cast.maria
	if hero.profile.clips.death.frames[0].tex==hero.profile.clips.defeated.frames[0].tex: return false
	lab.issue("initiative",30)
	lab.issue("all")
	lab.issue("select","shortbow")
	lab.issue("aim",Vector2i(8,5))
	lab.issue("confirm")
	actors._process(0.0)
	if hero.sprite.texture!=hero.profile.clips.attack_arrow.frames[0].tex: return false
	lab.issue("roll",14)
	actors._process(1.0)
	if hero.sprite.texture!=hero.profile.clips.attack_arrow.frames[0].tex: return false
	lab.e.rules.actors.zombie.hp = 3
	lab.issue("roll",3)
	if lab.e.rules.pending.get("kind")!="fortitude": return false
	await create_timer(1.5).timeout
	actors._process(1.5)
	lab.issue("roll",20)
	if actors.cast.zombie.pose!="fortitude": return false
	print("PASS 5 profiles, 8 directions, poses, bow preparation, fortitude")
	return true

func test() -> void:
	var table = root.get_node("StormwreckTable")
	table.show_start_screen()
	table.start_screen.find_child("CombatLab",true,false).pressed.emit()
	lab = table.lab
	lab.count = 4
	lab.restart()
	lab.board.yaw = 0
	lab.board.orbit()
	actors = lab.actors
	actors.set_process(false)
	await process_frame
	layer.layer = 300
	root.add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color("17282e")
	bg.size = Vector2(1800,1100)
	layer.add_child(bg)
	caption("TRINITY    /    Ataques y apoyos                                      Ciclo de izquierda a derecha     ·     escala común",44,18,true)
	row(151,"maria","Cuerpo a cuerpo",["attack"])
	row(252,"maria","Arco corto",["attack_arrow"])
	row(353,"maria","Daga arrojada",["attack_throw"])
	row(454,"maria","Esquiva",["dodge"])
	row(555,"maria","Caída",["fall"])
	row(656,"maria","En el suelo ¹",["prone","defeated","death","stand"])
	row(827,"zombie","Esquiva zombi",["dodge"])
	caption("¹   Derribada    /    Inconsciente    /    Muerte    /    Recuperación      ·      Secuencia repetida con dos fases de recuperación",220,852)
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://motion.png")
		print("MOTION ",OS.get_user_data_dir())
	lab.restart()
	actors = lab.actors
	actors.set_process(false)
	var ok: bool = await verify()
	table.close_lab()
	layer.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)
