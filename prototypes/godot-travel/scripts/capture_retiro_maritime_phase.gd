extends SceneTree
## Focused 1920x1080 Forward+ capture script for Retiro del Dragon Maritime view phases (FASE 1..7).
## Uses the EXACT same session parameters as Imagen A (a435980cad = b4_retiro_sea_day_nohud.png):
##   route_id="P3", direction="outbound", resume_km=0.32, clock_seconds=13*3600, weather="clear", nohud.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var tag := "fase1"
	var also_night := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a == "--night":
			also_night = true

	root.size = Vector2i(1920, 1080)
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(4):
		await process_frame

	var out_dir := ProjectSettings.globalize_path("res://../../output/retiro-maritime-fix/phases")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Exact Imagen A camera & time (13:00 clear, P3 outbound km=0.32, nohud)
	ctrl.call("setup_session", {
		"route_id": "P3",
		"direction": "outbound",
		"resume_km": 0.32,
		"clock_seconds": 13 * 3600,
		"weather": "clear",
		"default_auto_march": false,
	})
	var ui = ctrl.get("ui_node")
	if ui:
		ui.call("set_projector_clean_mode", true)
		ui.call("set_hud_visible", false)
	var dm = ctrl.get("dm_panel")
	if dm:
		dm.visible = false
	var prog = ctrl.get("progress")
	if prog:
		prog.paused = true
	var pres = ctrl.get("presentation")
	if pres:
		pres.skip_active()
	for _f in range(10):
		await process_frame
	RenderingServer.force_draw(false)
	await process_frame
	var img := root.get_texture().get_image()
	var day_path := out_dir.path_join("%s_day.png" % tag)
	img.save_png(day_path)
	print("CAPTURED_PHASE=", day_path)

	if also_night:
		ctrl.call("setup_session", {
			"route_id": "P3",
			"direction": "return",
			"resume_km": 0.32,
			"clock_seconds": 22 * 3600 + 1800,
			"weather": "clear",
			"default_auto_march": false,
		})
		if ui:
			ui.call("set_projector_clean_mode", true)
			ui.call("set_hud_visible", false)
		if prog:
			prog.paused = true
		if pres:
			pres.skip_active()
		for _f in range(10):
			await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		var nimg := root.get_texture().get_image()
		var night_path := out_dir.path_join("%s_night.png" % tag)
		nimg.save_png(night_path)
		print("CAPTURED_PHASE=", night_path)

	quit(0)
