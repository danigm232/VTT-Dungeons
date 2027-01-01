extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var map=load("res://scenes/pleamar_coves.tscn").instantiate()
	root.add_child(map)
	map.process_mode=Node.PROCESS_MODE_DISABLED
	var b=map.npcs_builder
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	var dir=ProjectSettings.globalize_path("res://../../output/pleamar-fauna/")
	var e=b.spawned_npcs["NPC_B5_Sinensa"]
	var parent=e.node
	while parent!=map:
		parent.visible=true
		parent=parent.get_parent()
	var target=e.node.global_position+Vector3.UP*e.visual_height*0.48
	cam.size=e.visual_height*1.52
	var sheet=Image.create(1440,1280,false,Image.FORMAT_RGBA8)
	for i in 8:
		var angle=i*PI/4
		cam.global_position=target+Vector3(sin(angle)*1.45,0.53,cos(angle)*1.45)
		cam.look_at(target)
		e.facing_yaw=0.0
		b.set_sinensa_recovered(false)
		for j in 9:
			if j==1: b.set_sinensa_recovered(true)
			e.fauna.tick(0.01 if j<2 else 0.30)
			print(i," ",j," ",e.pose)
			await RenderingServer.frame_post_draw
			var img=root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var cut=img.get_region(Rect2i((img.get_width()-img.get_height())/2,0,img.get_height(),img.get_height()))
			cut.resize(160,160,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(cut,Rect2i(0,0,160,160),Vector2i(j*160,i*160))
	sheet.save_png(dir+("sinensa-before.png" if "--before" in OS.get_cmdline_user_args() else "sinensa-after.png"))
	quit()
