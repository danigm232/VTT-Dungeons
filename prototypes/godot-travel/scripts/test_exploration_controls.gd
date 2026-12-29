extends SceneTree
var failures:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func snap(ctrl, file: String) -> void:
	if not "--snap" in OS.get_cmdline_user_args(): return
	ctrl._process(.016)
	ctrl.ui_node.update_from_snapshot(ctrl.export_snapshot())
	if ctrl.route.id=="P3":
		ctrl.main_camera.position=Vector2(6880,448)
		ctrl.main_camera.zoom=Vector2(.96,.96)
	else:
		ctrl.main_camera.position=Vector2(2607.49,501.8)
		ctrl.main_camera.zoom=Vector2(1.0113,1.0113)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("res://../../"+file+".jpg",.96)

func run() -> void:
	var ctrl=load("res://scenes/travel_stage.tscn").instantiate()
	root.add_child(ctrl)
	current_scene=ctrl
	for i in 3: await process_frame
	ctrl.set_process(false)
	ctrl.setup_session({"route_id":"P1","role":"player","resume_km":2.72,"clock_seconds":46416,"weather":"clear"})
	ctrl.formation.prep_active=false
	ctrl.progress.paused=false
	ctrl._cancel_all_auto_march()
	var actor="cleric"
	var state: Dictionary=ctrl.actor_states[actor]
	var x: float=state.world_x
	ctrl.set_actor_manual_input(actor,Vector2.RIGHT)
	ctrl.step_individual_gameplay(.1)
	var walk: float=state.world_x-x
	ctrl._sync_actor_world_positions()
	var sprite: AnimatedSprite2D=ctrl.party_node.actor_nodes[actor].sprite
	check(sprite.animation=="walk_e","east stride")
	sprite.set_frame_and_progress(3,.25)
	ctrl.stop_actor(actor)
	ctrl.step_individual_gameplay(.01)
	ctrl._sync_actor_world_positions()
	ctrl.set_actor_manual_input(actor,Vector2.LEFT)
	ctrl.step_individual_gameplay(.1)
	ctrl._sync_actor_world_positions()
	check(sprite.animation=="walk_w" and sprite.frame==3 and is_equal_approx(sprite.frame_progress,.25),"foot contact after stop and reversal")
	var fixed_phase := sprite.frame + sprite.frame_progress
	ctrl._sync_actor_world_positions()
	check(is_equal_approx(sprite.frame + sprite.frame_progress, fixed_phase), "no sliding with stationary camera update")
	ctrl.step_individual_gameplay(.01)
	ctrl._sync_actor_world_positions()
	check(sprite.frame + sprite.frame_progress > fixed_phase, "advance by displacement")
	sprite.set_frame_and_progress(3,.25)
	ctrl.ui_node.update_from_snapshot(ctrl.export_snapshot())
	ctrl.ui_node.run_btn.pressed.emit()
	x=state.world_x
	ctrl.set_actor_manual_input(actor,Vector2.RIGHT)
	ctrl.step_individual_gameplay(.1)
	ctrl._sync_actor_world_positions()
	check(walk>0 and absf(state.world_x-x-walk*1.75)<.002,"fast pace")
	check(sprite.animation=="run_e" and sprite.frame==3,"run keeps phase")
	check(not ctrl.actor_states.wizard.get("running",false),"personal pace")
	check(ctrl.export_snapshot().actor_states[actor].running,"pace in snapshot")
	ctrl.main_camera.position=Vector2(2607.49,501.8)
	for id in ctrl.actor_states: ctrl.set_actor_manual_input(id,Vector2.RIGHT,true)
	await snap(ctrl,"after-run")
	var key:=InputEventKey.new()
	key.keycode=KEY_SHIFT
	key.pressed=true
	ctrl.ui_node._unhandled_key_input(key)
	check(not state.running,"return to walking")
	ctrl.setup_session({"route_id":"P3","role":"dm","resume_km":7.17,"clock_seconds":44694,"weather":"clear","expedition_manual":true})
	ctrl.formation.prep_active=false
	ctrl.progress.paused=false
	for km in [1.50, 3.75, 6.00]:
		var a: Dictionary = ctrl.environment._sample_continuous_biome_atmosphere((km - .001)*960, ctrl.route.get_segment_at_outbound_km(km - .001))
		var b: Dictionary = ctrl.environment._sample_continuous_biome_atmosphere((km + .001)*960, ctrl.route.get_segment_at_outbound_km(km + .001))
		for color_key in ["water_mid","water_shallow","horizon_day"]:
			var c: Color = a.grad[color_key]
			var d: Color = b.grad[color_key]
			check(maxf(absf(c.r-d.r),maxf(absf(c.g-d.g),absf(c.b-d.b))) < .004, "continuous %s at %s" % [color_key,km])
		check(absf(a.tidal-b.tidal)<.004 and absf(a.iridescence-b.iridescence)<.004,"continuous tide and reflections")
	var helm=ctrl.formation.get_boat_helm_actor_id()
	ctrl.main_camera.position=Vector2(6880,448)
	ctrl.main_camera.zoom=Vector2(.96,.96)
	var nav=ctrl.maritime_nav
	var events: Array=[]
	ctrl.travel_completed.connect(func(target,_snapshot): events.append(target))
	for i in 900:
		ctrl.set_actor_manual_input(helm,Vector2.RIGHT,true)
		ctrl.step_individual_gameplay(1.0/60)
		if nav.heading_deg>45: break
	check(nav.heading_deg>45 and not ctrl.progress.has_arrived,"turn before arrival")
	ctrl.set_actor_manual_input(helm,Vector2.ZERO,true)
	var heading: float=nav.heading_deg
	ctrl.step_individual_gameplay(.1)
	check(is_equal_approx(heading,nav.heading_deg),"stop during turn")
	await snap(ctrl,"after-turn")
	for i in 1500:
		ctrl.set_actor_manual_input(helm,Vector2.RIGHT,true)
		ctrl.step_individual_gameplay(1.0/60)
		if nav.get_depth_ratio()>.82: break
	print("CAVE ",nav.heading_deg," ",nav.get_depth_ratio()," ",events.size())
	check(nav.get_angle_bucket_deg()==90 and nav.get_depth_ratio()>.82 and events.is_empty(),"enter cave before mooring")
	await snap(ctrl,"after-cave")
	for i in 600:
		ctrl.set_actor_manual_input(helm,Vector2.RIGHT,true)
		ctrl.step_individual_gameplay(1.0/60)
		if ctrl.progress.has_arrived: break
	check(events.size()==1 and events[0].map_id=="pleamar","arrive once at Pleamar")
	print("EXPLORATION TRAVEL ",checks," checks, failures ",failures)
	quit(int(failures>0))
