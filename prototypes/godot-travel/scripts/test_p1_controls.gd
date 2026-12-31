extends SceneTree
const Stage = preload("res://campaigns/stormwreck/p1/stage.gd")
var stage: Stage
var failures := 0
var count := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	count+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func key(code: Key,down := true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func press(code: Key) -> void:
	key(code)
	key(code,false)

func run() -> void:
	stage = load("res://scenes/p1_diorama.tscn").instantiate()
	root.add_child(stage)
	await process_frame
	stage.set_physics_process(false)
	for jump in [KEY_HOME,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10]:
		press(jump)
		for p in stage.points:
			check(stage.surface.valid(p),"punto inicial %s" % p)
	check(stage.points[0].distance_to(Vector2(420,0)) < .01,"F10 último peldaño de Pleamar")
	press(KEY_E)
	check("oleaje" in stage.detail.text,"observación de la gruta")
	stage.zoom_factor = .64
	stage.refresh(0,true)
	var shore: Sprite2D = stage.landscape.get_node("PleamarB1Headland")
	var half := stage.get_viewport_rect().size * .5 / stage.camera.zoom
	var limit := shore.to_global(shore.offset + shore.texture.get_size())
	print("CALA viewport=",stage.get_viewport_rect().size," zoom=",stage.camera.zoom," view=",stage.camera.position+half," limit=",limit)
	check(stage.camera.position.x + half.x <= limit.x, "borde derecho al alejar")
	check(stage.camera.position.y + half.y <= limit.y, "sin reflejo en el borde inferior")
	stage.zoom_factor = 1.0
	press(KEY_F6)
	check(stage.points[0].distance_to(stage.surface.origin)<.05,"F6 campamento")
	press(KEY_E)
	check(stage.detail.text.contains("Descanso"),"interacción")
	press(KEY_F3)
	check(stage.landscape.debug and stage.footer.text.contains("Verde"),"F3")
	press(KEY_F3)
	press(KEY_2)
	check(stage.focus==1 and not stage.group,"elegir personaje")
	stage.points.assign([Vector2(119,1),Vector2(121,-1),Vector2(124,0)])
	key(KEY_J)
	for i in 12: stage._physics_process(1./60)
	key(KEY_J,false)
	print("IJKL junto al asiento ",stage.points[0])
	check(stage.surface.valid(stage.points[0]) and stage.points[0].x>118.3,"bloqueo del asiento")
	stage.points[0]=Vector2(119,-1.8)
	var before := stage.points.duplicate()
	for k in [KEY_D,KEY_UP,KEY_J]: key(k)
	for i in 12: stage._physics_process(1./60)
	for k in [KEY_D,KEY_UP,KEY_J]: key(k,false)
	check(stage.points[1].x>before[1].x+.6,"WASD")
	check(stage.points[2].y<before[2].y-.6,"flechas")
	check(stage.points[0].x<before[0].x-.6,"IJKL")
	press(KEY_G)
	check(stage.group,"grupo")
	press(KEY_H)
	check(not stage.ui.visible,"sin interfaz")
	press(KEY_H)
	for walker in stage.walkers:
		for dir in TravelSpriteAdapter.DIRECTIONS:
			check(walker.sprite.sprite_frames.get_frame_count(dir)==8,"8 dibujos")
			for i in 8:
				var t := walker.sprite.sprite_frames.get_frame_texture(dir,i)
				var sole := t.get_image().get_used_rect().end.y
				check(absf(sole-t.get_height()*.5+walker.contacts[dir][i])<.001,"contacto")
	for p in [Vector2(262,.4),Vector2(53,-4),Vector2(260,3.55)]:
		stage.spawn(p)
		var ob := {}
		for item in stage.landscape.occluders:
			if is_equal_approx(item.pos.x,p.x) and item.pos.y>p.y and item.pos.y-p.y<2.1: ob=item
		check(not ob.is_empty() and ob.node.modulate.a<.5,"oclusor al fondo")
		if not ob.is_empty():
			var front: Vector2 = ob.pos+Vector2(0,1.6)
			stage.landscape.update_view(stage.camera.position,[front],0,1.)
			check(ob.node.modulate.a==1,"recuperación del oclusor")
	print("CONTROLES ",count," comprobaciones, ",failures," fallos")
	quit(1 if failures else 0)
