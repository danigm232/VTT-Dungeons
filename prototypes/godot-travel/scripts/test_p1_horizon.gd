extends SceneTree
# Se puede ejecutar también fuera del proyecto, sobre la mesa de revisión sin LAN.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	var prefix := "res://travel/" if FileAccess.file_exists("res://table/table.gd") else "res://"
	var ctrl = load(prefix + "scenes/travel_stage.tscn").instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	await process_frame
	var env = ctrl.environment
	var cliff: Texture2D
	for rid in ["P1","P2","P3","R1","P1"]:
		ctrl.setup_session({"route_id":rid, "resume_km":1.0, "direction":"outbound",
			"clock_seconds":39600,"weather":"clear","default_auto_march":false})
		await process_frame
		ctrl._process(.016)
		check((env.inland != null) == (rid == "P1"), rid+" relief")
		check(is_instance_valid(ctrl.forest_air) and ctrl.forest_air.visible==(rid=="P1"),rid+" canopy")
		if rid=="P1":
			check(ctrl.forest_air.light.get_shader_parameter("people").size()==3,"canopy masks")
			check(ctrl.forest_air.fire.x>ctrl.get_route_px_per_km()*3.,"hearth")
			check(ctrl.forest_air.lantern.x>ctrl.forest_air.fire.x,"lamp")
		check((env.pleamar != null) == (rid != "R1"),rid+" B1")
		if rid != "R1":
			var approach: Sprite2D = env.pleamar
			if cliff == null:
				cliff = approach.texture
			check(cliff != null and cliff.get_size()==Vector2(2688,1512),rid+" reference")
			check(approach.texture==cliff and not approach.flip_h,rid+" shared entrance")
			check(approach.material.get_shader_parameter("offshore")== (rid=="P3"),rid+" water")
			if rid == "P1":
				for pixel in env.pleamar.STAIR:
					var contact: Vector2 = approach.to_global(pixel+approach.offset)
					check(absf(env.sample_ground_y(contact.x)-contact.y)<0.1, "stair %s"%pixel)
		check(env.far_islands_container.visible == (rid != "P1"), rid+" skyline")
		if rid != "P1":
			check(env.ocean_rect.visible, rid+" sea restored")
			continue
		check(env.inland.planes.size() == 4, "planes")
		check(env.inland.water.is_inside_tree(), "gorge")
		check(ctrl.party_node.actor_nodes.size() == 3, "three travellers")
		for entry in ctrl.party_node.actor_nodes.values():
			var sf: SpriteFrames = entry.sprite.sprite_frames
			check(sf.get_frame_count("idle_e")==48, "HD idle")
			check(sf.get_frame_count("walk_e")==8 and sf.get_frame_texture("walk_e",0)!=sf.get_frame_texture("run_e",0), "walk")
			if entry.hero_key == "rogue":
				check(sf.get_frame_texture("walk_e",0)==sf.get_frame_texture("walk_w",4), "Trinity")
		var snapshots := {}
		for direction in [1, -1]:
			for j in 106:
				var step: int = j if direction == 1 else 105-j
				var km := step * 0.1
				var cam := Vector2(km*ctrl.get_route_px_per_km(), 480)
				var seg = ctrl.route.get_segment_at_outbound_km(km)
				env.update_visuals(0.016,cam,seg,ctrl.clock,ctrl.weather,ctrl.tide,ctrl.presentation)
				check(env.ocean_rect.visible == (km >= 4.5), "sea %s"%km)
				check(env.inland.stacks.visible == env.ocean_rect.visible, "offshore %s"%km)
				check(env.inland.planes[0].visible == (km<5.85), "inland %s"%km)
				if km>=5.85: continue
				var offsets := PackedVector2Array()
				var prev := 0.0
				for layer in env.inland.planes:
					var v: Vector2 = layer.position
					offsets.append(v)
					if step>0:
						check(-v.x > prev and -v.x < cam.x, "depth order")
					prev = -v.x
				if direction == 1:
					snapshots[step] = offsets
				else:
					check(snapshots[step]==offsets,"reversible relief")
	ctrl.queue_free()
	await process_frame
	var stage = load(prefix+"scenes/p1_diorama.tscn").instantiate()
	stage.scripted = true
	root.add_child(stage)
	current_scene = stage
	stage.spawn(Vector2(76,0))
	var air = stage.landscape.air
	var start: float = air.clock
	var fixed: Vector2 = stage.camera.position
	await process_frame
	await process_frame
	check(air.clock>start and stage.camera.position==fixed,"idle forest")
	check(air.habitat.size()>5,"wildlife")
	check(air.prints.is_empty(),"no dust after jump")
	for i in 12:
		stage.tick([Vector2.RIGHT,Vector2.ZERO,Vector2.ZERO],1./30.)
	check(not air.prints.is_empty() and air.prints.size()<=24,"step dust")
	for mark in stage.JUMPS:
		stage.spawn(stage.surface.point(mark))
		var land = stage.landscape
		check(land.ocean.visible == (stage.camera.position.x >= 4.5*land.inland.px_km), "diorama sea")
		check(stage.walkers.size()==3, "diorama party")
		check(air.visible == (mark[0]<195), "canopy transition")
		for actor in stage.walkers:
			check(actor.cast.texture==actor.sprite.sprite_frames.get_frame_texture(actor.sprite.animation,actor.sprite.frame), "shadow sync")
	check(air.prints.is_empty(),"no forest dust at sea")
	var wall: Sprite2D = stage.landscape.get_node("PleamarB1Headland")
	check(wall.texture == cliff,"diorama shared entrance")
	var surface = stage.surface
	for i in 9:
		var step: Vector2 = surface.point(stage.plan.main[-9+i])
		var target: Vector2 = wall.to_global(wall.STAIR[i]+wall.offset)
		check(surface.project(step).distance_to(target)<0.1, "contact B1 %s"%i)
		check(surface.valid(step) and surface.unproject(target).distance_to(step)<0.01,"click B1 %s"%i)
	for hero in stage.points:
		check(surface.valid(hero), "party on stone")
	check(not surface.valid(Vector2(surface.end + 1,0)), "no walking over water")
	check(surface.altitude(Vector2(surface.end,0)) < 1.0, "last step at sea level")
	print("P1_HORIZON ",prefix," ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
