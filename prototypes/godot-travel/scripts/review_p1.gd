extends SceneTree
const Stage = preload("res://campaigns/stormwreck/p1/stage.gd")
var stage: Stage
var out: String

func _initialize() -> void:
	run.call_deferred()

func snap(id: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print(id," ",img.get_size()," ",stage.points)
	img.save_png(out.path_join(id+".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--16x9" in args:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	out = args[1].path_join("pruebas")
	DirAccess.make_dir_recursive_absolute(out)
	stage = load("res://scenes/p1_diorama.tscn").instantiate()
	stage.scripted = true
	root.add_child(stage)
	await process_frame
	match args[0]:
		"video","ensayo":
			frames_dir = args[1].path_join("fotogramas")
			save_video = args[0]=="video"
			if save_video: DirAccess.make_dir_recursive_absolute(frames_dir)
			await demonstrations()
		"medicion": await benchmark()
		"recorrido": roundtrip()
		_:
			for i in range(7):
				stage.spawn(stage.surface.point(stage.JUMPS[i]))
				await snap("sector"+str(i))
			for item in [["puente",stage.surface.from_local(stage.surface.bridge)],["roca",Vector2(53,-4)],["pino",Vector2(262,.4)],["tronco",Vector2(260,3.55)]]:
				stage.spawn(item[1])
				stage.set_debug(false)
				await snap(item[0])
				stage.set_debug(true)
				await snap(item[0]+"-limites")
			stage.set_debug(false)
			stage.group = false
			stage.spawn(Vector2(262,3.5))
			await snap("delante")
	print("FIN ",args[0]," errores=",failures)
	quit(1 if failures>0 else 0)

const ZERO := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
const FPS := 24
var failures := 0
var save_video := false
var frames_dir: String
var clip: String
var frame_count := 0
var max_gap := 0.0
var faded := {}
var wrong := 0
var in_view := 0

func validate() -> void:
	for i in stage.walkers.size():
		var w := stage.walkers[i]
		var p := stage.points[i]
		if not stage.surface.valid(p): wrong+=1
		var animation := String(w.sprite.animation)
		var frames := w.sprite.sprite_frames
		var expected: float
		if w.contacts.has(animation):
			expected = w.contacts[animation][w.sprite.frame]
		else:
			var ref: Dictionary = frames.get_meta(animation)
			expected = frames.get_frame_texture(animation, w.sprite.frame).get_height()*.5 - float(ref.sole)
		var sole := Vector2(0,w.sprite.offset.y-expected)*w.sprite.scale
		max_gap = maxf(max_gap,(w.position+sole).distance_to(stage.surface.project(p)))
		var center := (w.position-stage.camera.position)*stage.camera.zoom
		var margin := stage.get_viewport_rect().size * .5
		if absf(center.x)>margin.x-14 or center.y>margin.y-14 or center.y-w.height_px*stage.camera.zoom.y < -margin.y:
			in_view+=1
	for item in stage.landscape.occluders:
		if item.node.modulate.a < .5: faded[str(item.pos)]=true

func frame(axes: Array = ZERO, speed := 1.0) -> void:
	stage.tick(axes,1.0/FPS,speed)
	validate()
	if save_video:
		await RenderingServer.frame_post_draw
		var file := "%s/%s-%04d.jpg" % [frames_dir,clip,frame_count]
		if root.get_texture().get_image().save_jpg(file,.94)!=OK: failures+=1
		await process_frame
	frame_count+=1

func begin(id: String, p: Vector2, together: bool) -> void:
	clip = id
	frame_count = 0
	stage.group = together
	stage.spawn(p)
	if id=="equipo":
		stage.points.assign([Vector2(260,1),Vector2(263,4),Vector2(266,2)])
		stage.refresh(1,true)
	for i in 6: await frame()

func end_clip() -> void:
	for i in 9: await frame()
	print("CLIP ",clip," frames=",frame_count," posiciones=",stage.points)

func walk_to(p: Vector2, speed := 1.0) -> void:
	var w := stage.walkers[0]
	w.follow(stage.surface.route(stage.points[0],p))
	var count := 0
	while w.next < w.path.size() and count < 380:
		await frame(ZERO,speed)
		count+=1
	if stage.points[0].distance_to(p)>.35:
		print("FAIL meta ",p," desde ",stage.points[0])
		failures+=1

func demonstrations() -> void:
	await begin("fondo",Vector2(263,4),false)
	for motion in [Vector2.UP,Vector2.DOWN]:
		for i in 45: await frame([motion,Vector2.ZERO,Vector2.ZERO])
		print("PROFUNDIDAD ",stage.points[0])
	await end_clip()
	for n in 3:
		var path: Array = stage.plan.branches[n]
		await begin("desvio"+str(n+1),stage.surface.point(path[0]),true)
		for j in range(1,path.size()):
			var target := stage.surface.point(path[j])
			if n==1 and j==2: target += Vector2(-1,0)
			await walk_to(target,1.54)
		if n==1: await walk_to(stage.surface.origin,1.54)
		await end_clip()
	await begin("claro",Vector2(119,1),false)
	for p in [Vector2(117,-2),Vector2(120,-4),Vector2(124,-1),Vector2(126,4),Vector2(121,4),Vector2(119,1)]:
		await walk_to(p)
	await end_clip()
	await begin("equipo",Vector2(263,0),false)
	for j in 3:
		var axes: Array = [[Vector2.UP,Vector2.RIGHT,Vector2.LEFT],[Vector2.RIGHT,Vector2.UP,Vector2.DOWN],[Vector2.DOWN,Vector2.LEFT,Vector2.UP]][j]
		for i in 23: await frame(axes,.93)
	await end_clip()
	print("CONTROL fuera=",wrong," encuadre=",in_view," desfase=",max_gap," oclusores=",faded.size())
	if wrong>0 or max_gap>.1 or in_view>0: failures+=1

func roundtrip() -> void:
	print("VISTA ",stage.get_viewport_rect().size)
	stage.spawn(Vector2(0,0))
	stage.group = true
	for x in [420,0]:
		var goal := Vector2(x,0)
		var w := stage.walkers[0]
		w.follow(stage.surface.route(stage.points[0],goal))
		for i in 12000:
			stage.tick(ZERO,1./60)
			validate()
			if w.next>=w.path.size(): break
		for i in 240: stage.tick(ZERO,1./60)
		print("RECORRIDO ",x," ",stage.points," km=",stage.progress.outbound_km)
		if stage.points[0].distance_to(goal)>.06 or stage.points[2].distance_to(goal)>5: failures+=1
	print("CONTROL fuera=",wrong," encuadre=",in_view," desfase=",max_gap," oclusores=",faded.size())
	if wrong or max_gap>.1 or in_view: failures+=1

func benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1920,1080)
	for i in 12: await process_frame
	var data := {"gpu":RenderingServer.get_video_adapter_name(),"build_ms":stage.elapsed_load,"size":str(root.get_texture().get_image().get_size()),"runs":[]}
	print("RESOLUCION ",data.size)
	for jump in [0,2,4,5]:
		stage.spawn(stage.surface.point(stage.JUMPS[jump]))
		var goal: Vector2 = [Vector2(29,-12),Vector2(152,-3),Vector2(287,-4),Vector2(356,-6)][data.runs.size()]
		stage.walkers[0].follow(stage.surface.route(stage.points[0],goal))
		var timings: Array[float] = []
		var prev := Time.get_ticks_usec()
		var draws := 0.0
		for i in 270:
			stage.tick(ZERO,1./60)
			await process_frame
			var now := Time.get_ticks_usec()
			if i>=60:
				timings.append((now-prev)/1000.)
				draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prev = now
		var actual := root.get_texture().get_image().get_size()
		if actual!=Vector2i(1920,1080):
			print("Resolución inválida ",actual)
			failures+=1
			return
		timings.sort()
		var n := timings.size()
		var result := {"n":n,"fps":1000.*n/timings.reduce(func(a,b):return a+b),"p95_ms":timings[ceili(.95*n)-1],
			"over33":timings.filter(func(t):return t>33.333).size(),"draws":draws/n,
			"vram_mib":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,
			"static_mib":Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.,
			"nodes3d":root.find_children("*","Node3D",true,false).size()}
		print("MEDICION ",result)
		data.runs.append(result)
	FileAccess.open(out.path_join("rendimiento.json"),FileAccess.WRITE).store_string(JSON.stringify(data,"\t"))
