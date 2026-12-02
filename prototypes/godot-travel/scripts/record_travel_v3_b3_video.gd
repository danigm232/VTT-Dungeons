extends SceneTree
## Travel System 2D V3 Bloque 3/4 — Real Execution Video Recorder (Fixed 30 FPS via Godot --write-movie).
## Usage:
##   Godot --path prototypes/godot-travel --resolution 1280x720 --write-movie <out.avi> --fixed-fps 30 --script res://scripts/record_travel_v3_b3_video.gd -- --clip=1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var clip_id := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clip="):
			clip_id = int(a.trim_prefix("--clip="))

	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl := packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	await process_frame
	await process_frame

	var pres: TravelPresentation = ctrl.get("presentation")
	var pers: TravelPersistence = ctrl.get("persistence")
	var ui: TravelUI = ctrl.get("ui_node")
	var dm: TravelDMController = ctrl.get("dm_panel")
	var prog: TravelProgress = ctrl.get("progress")
	var clock: TravelClock = ctrl.get("clock")
	var weather: TravelWeather = ctrl.get("weather")
	var rules: TravelRules5e = ctrl.get("rules")
	var env: TravelEnvironment = ctrl.get("environment")
	var cam: Camera2D = ctrl.get("main_camera")
	if dm:
		dm.visible = false
	if ui:
		ui.set_projector_clean_mode(true)

	var vid_dir := ProjectSettings.globalize_path("res://../../output/travel-2d-v3-b3/videos")
	DirAccess.make_dir_recursive_absolute(vid_dir)

	var fps := 30.0
	var dt := 1.0 / fps
	var total_frames := 180 # 6.0 seconds at fixed 30 FPS

	match clip_id:
		1:
			# CLIP 1: Active walk on curved basalt ridge -> 60m stairs descent + camera tracking + living world
			ctrl.call("setup_session", {
				"route_id": "P1", "direction": "outbound", "resume_km": 7.10,
				"clock_seconds": int(16.6 * 3600.0), "weather": "breeze", "tide_override": "auto",
			})
			if pres: pres.skip_active()
			prog.paused = false
			prog.playback_speed = 2.6
			rules.extinguish_torches()
			for f in range(total_frames):
				if f == 42 and env and env.living_world:
					env.living_world.trigger_micro_event("micro_bird_flock", cam.position, prog.current_segment, weather, false)
				elif f == 108 and env and env.living_world:
					env.living_world.trigger_micro_event("micro_wind_gust", cam.position, prog.current_segment, weather, false)
				if f == 95:
					root.get_texture().get_image().save_png(vid_dir.path_join("frame_clip_01_walk_slopes.png"))
				await process_frame

		2:
			# CLIP 2: Full Continuous 24h Artistic Lighting Cycle (Dawn 05:30 -> Noon -> Sunset -> Night 22:45 + Torch)
			total_frames = 195 # 6.5 seconds
			ctrl.call("setup_session", {
				"route_id": "P1", "direction": "outbound", "resume_km": 6.0,
				"clock_seconds": int(5.4 * 3600.0), "weather": "clear", "tide_override": "auto",
			})
			if pres: pres.skip_active()
			prog.paused = true
			rules.extinguish_torches()
			for _w in range(6):
				await process_frame
			for f in range(total_frames):
				var t := float(f) / float(total_frames - 1)
				var h := lerpf(5.4, 22.8, t)
				clock.set_clock(int(h * 3600.0), 1)
				if h >= 19.6 and rules.active_torches == 0:
					rules.light_torch(1, 60.0)
				if f == 135:
					root.get_texture().get_image().save_png(vid_dir.path_join("frame_clip_02_lighting_sunset.png"))
				elif f == 185:
					root.get_texture().get_image().save_png(vid_dir.path_join("frame_clip_02_lighting_night.png"))
				await process_frame

		3:
			# CLIP 3: Cinematic Weather Transition (Breeze -> Rain + Puddles/Splashes -> Storm + Lightning -> Rainbow)
			ctrl.call("setup_session", {
				"route_id": "P1", "direction": "outbound", "resume_km": 2.95,
				"clock_seconds": int(14.5 * 3600.0), "weather": "breeze", "tide_override": "auto",
			})
			if pres: pres.skip_active()
			prog.paused = false
			prog.playback_speed = 0.85
			rules.extinguish_torches()
			for f in range(total_frames):
				if f == 30:
					weather.set_weather("rain", false)
				elif f == 82:
					weather.set_weather("storm", false)
					weather.trigger_wind_gust(1.0)
				elif f == 104:
					weather.trigger_lightning_now(1.0)
				elif f == 136:
					weather.set_weather("clear", false)
					weather.rainbow_strength = 0.95
				if f == 106:
					root.get_texture().get_image().save_png(vid_dir.path_join("frame_clip_03_storm_flash.png"))
				await process_frame

		4:
			# CLIP 4: Maritime Rowboat in Motion (P3 Night/Dusk return with oars, splashes, wake, bow lantern & sea creature)
			pers.set_rowboat_location("pleamar_b1", "")
			ctrl.call("setup_session", {
				"route_id": "P3", "direction": "return", "resume_km": 1.35,
				"clock_seconds": int(21.4 * 3600.0), "weather": "breeze", "tide_override": "low",
				"world_state": pers.to_dict(),
			})
			if pres: pres.skip_active()
			prog.paused = false
			prog.playback_speed = 2.4
			for f in range(total_frames):
				if f == 55 and env and env.living_world:
					env.living_world.trigger_micro_event("micro_sea_creature", cam.position, prog.current_segment, weather, true)
				if f == 95:
					root.get_texture().get_image().save_png(vid_dir.path_join("frame_clip_04_boat_night.png"))
				await process_frame

	print("B3_VIDEO_CLIP_DONE clip=%d frames=%d dt=%.4f" % [clip_id, total_frames, dt])
	quit(0)
