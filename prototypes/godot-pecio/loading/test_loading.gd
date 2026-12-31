extends SceneTree
const Session = preload("res://loading/loading_session.gd")
const Stage = preload("res://loading/loading_stage.gd")
const SkillDie = preload("res://loading/loading_d20_button.gd")
var passed: int = 0
var failures: Array = []
func _initialize() -> void: _run.call_deferred()
func check(value: bool, message: String) -> void:
	if value: passed += 1
	else:
		failures.append(message)
		printerr("FAIL: ", message)
func _run() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://loading/catalog.json"))
	check(Stage.bandit_escape_frame(0.1) == 14 and Stage.bandit_escape_frame(0.7) == 15, "Bandit escape keeps its own hooded source row")
	var neutral = Stage.sample([], 0)
	check(Stage.prop_position({"art":"rope","x":324,"y":169}, neutral).y == 169, "Rope and actor share the elevated support")
	check(Stage.prop_position({"art":"table","x":400,"y":180}, neutral).y == 220, "Table depth puts the farther legs inside the stone floor")
	check(Stage.prop_position({"art":"crystal","x":400,"y":118}, neutral).y == 118, "Magical levitation stays intentional")
	check(Stage.playback_frame(8, 4, 3, false) == 7, "One-shot frame playback holds its ending")
	check(Stage.playback_frame(8, 4, 3, true) == 4, "Ambient frame playback loops naturally")
	check(Stage.playback_frame(8, 4, 0, false, 1) == 7, "Explicit ending pose selects final authored frame")
	for clip in data.selections:
		if clip.frames.size() > 1:
			check(clip.fps >= 8.0, "Multi-frame playback floor")
	for clip in [1, 2, 3, 148, 149]:
		var frames: Array = data.selections[clip].frames
		var unique := {}
		for frame in frames: unique[frame] = true
		check(unique.size() == 8, "Eight distinct identity poses for clip " + str(clip))
	for hero in data.actors:
		var actor = data.actors[hero]
		for choice in [actor.guest.walk, actor.guest.run, actor.scenes.acrobatics.success[64], actor.scenes.stealth.ambient]:
			var clip = data.selections[int(choice.clip)]
			check(clip.frames.size() == 8 and clip.fps >= 8, "Eight locomotion frames " + hero)
		for skill in ["acrobatics", "athletics"]:
			var fall: Dictionary = actor.scenes[skill].failure[96]
			var sequence: Dictionary = data.selections[int(fall.clip)]
			check(fall.role == "slip" and not fall.has("pose") and not sequence.loop and sequence.frames.size() == 4 and sequence.fps >= 8.0, "One continuous fall before fading " + hero + "/" + skill)
		var contact := Stage.horse_pose(hero, "settledSuccess", 1, 0)
		check(contact == Stage.horse_pose(hero, "success", 0.9, 2), "Stable muzzle contact " + hero)
		check(Stage.horse_pose(hero, "failure", 0.55, 0) > contact and Stage.horse_pose(hero, "settledFailure", 1, 0) == 0, "One nudge and release")
	var model = Session.new(data)
	check(data.scenes.size() == 18, "18 skill definitions")
	check(data.frames.size() >= 500, "Original authored frames exported")
	var tones = preload("res://loading/performance_tones.gd")
	check(tones.make(true).get_length() > 0.5 and tones.make(false).get_length() > 0.35, "Original demonstration timbres are valid native audio")
	model.begin("history", "Prueba")
	check(model.entry.participants.is_empty(), "No invented player on empty projector")
	check(model.join("phone-a", "maria"), "Trinity joins")
	check(model.join("phone-b", "mike"), "Mike joins")
	check(not model.join("intruder", "maria"), "Cannot claim occupied character")
	for i in range(40):
		model.begin("perception", "Prueba")
		check(not model.entry.participants.has("mia") and model.entry.variant != "mia", "Absent Mia never appears")
	var selected = model.entry.participants[0]
	var owner = "phone-a" if selected == "maria" else "phone-b"
	var other = "phone-b" if owner == "phone-a" else "phone-a"
	check(not model.roll(other, model.entry.id), "Observer cannot roll")
	check(not model.roll(owner, "stale"), "Stale entry denied")
	check(model.roll(owner, model.entry.id, 12), "Owner can roll")
	check(not model.roll(owner, model.entry.id), "Only one resolved roll")
	check(model.success(selected, 12), "Equal DC succeeds")
	check(not model.continue_client(owner, model.entry.id), "Cannot continue before real load")
	model.projector_ready = true
	for c in model.clients.values(): c.ready = true
	check(model.continue_client(owner, model.entry.id), "Prepared participant continues")
	check(not model.complete(), "Wait for other connected player")
	model.leave(other)
	check(model.complete(), "Disconnected observer cannot deadlock exit")
	model = Session.new(data)
	model.join("phone-a", "maria")
	model.join("phone-b", "mike")
	model.begin("performance", "Duelo", true)
	for id in model.clients: check(model.roll(id, model.entry.id, 15), "Contest participant rolls")
	check(model.entry.resolved >= 0, "Contest resolves only after both rolls")
	check(model.success("maria", 12) and model.success("mike", 12), "Tie retains both demonstrations")
	var stage = Stage.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(stage)
	stage.configure(data, model)
	var jump_track := {"success": [[0.0, {}], [0.5, {"x": 200.0, "y": -76.0}], [1.0, {"x": 320.0}]]}
	stage.phase = "prepare"
	stage.progress = 0.5
	var prep := stage._motion(jump_track, "success")
	check(prep.x == 0 and prep.y == 0, "Preparation does not borrow the airborne frame's position")
	stage.phase = "success"
	var airborne := stage._motion(jump_track, "success")
	check(airborne.x == 200 and airborne.y == -76, "The jump still rises during the action")
	# Verify the actual pose selected on each rendered tick, not only clip metadata.
	var saved_mode = model.entry.mode
	model.entry.mode = "individual"
	for skill in data.scenes:
		if skill.id not in ["athletics","acrobatics"]: continue
		stage.scene = skill
		for hero in data.actors:
			for won in [true, false]:
				stage.success = won
				stage.phase = "success" if won else "failure"
				var duration := float((skill.successAnimation if won else skill.failureAnimation).get("durationMs",3800)) / 1000.0
				var previous_x := 0.0
				var last_pose := -1
				var held := 0
				var continuous := true
				var grounded := true
				var cadence := true
				for tick in ceili(duration * 60):
					stage.progress = tick / (duration * 60.0)
					if not won and stage.progress >= 0.80: break
					var point := stage._crossing_point(data.actors[hero].height)
					var choice := stage._selection(hero)
					continuous = continuous and point.x >= previous_x and (tick == 0 or point.x - previous_x < 11)
					previous_x = point.x
					if choice.role == "idle_breath": grounded = grounded and is_equal_approx(point.y, 202)
					if choice.role == "jump":
						var index := Stage.playback_frame(8,10,0,false,choice.pose)
						held = held + 1 if index == last_pose else 1
						cadence = cadence and held <= 8
						last_pose = index
					if choice.role == "walk_loop":
						for fid in data.selections[int(choice.clip)].frames:
							grounded = grounded and stage.rope_feet.has(str(int(fid)))
				var key: String = skill.id + "/" + hero + "/" + str(won)
				check(continuous, "Continuous crossing " + key)
				check(grounded, "Measured sole or planted rest " + key)
				check(cadence, "At least eight jump poses per second " + key)
	model.entry.mode = saved_mode
	stage.scene = {}
	stage.prepared_skill = ""
	var contacts_valid := true
	for key in stage.ground_contacts:
		var entry = stage.ground_contacts[key]
		var f = data.frames[int(key)]
		contacts_valid = contacts_valid and entry.region == [f.atlas, f.region[0], f.region[1], f.region[2], f.region[3]]
		contacts_valid = contacts_valid and entry.points.size() == 2 and entry.points.all(func(point): return absf(point[1]) <= 6 and point[2] > 0)
	check(contacts_valid and stage.ground_contacts.size() >= 100, "Paired and horse contact marks match the installed atlas")
	var insight_valid := true
	var verified_stances := {}
	for actor: Dictionary in data.actors.values():
		for phase in actor.scenes.insight.values():
			var choices: Array = phase if phase is Array else [phase]
			for choice: Dictionary in choices:
				if not str(choice.role).begins_with("idle_"):
					continue
				var clip: Dictionary = data.selections[int(choice.clip)]
				for fid in clip.frames:
					var key := str(int(fid))
					if verified_stances.has(key):
						continue
					verified_stances[key] = true
					var f: Dictionary = data.frames[int(fid)]
					var entry: Dictionary = stage.insight_stances.get(key, {})
					var points: Array = entry.get("points", [])
					insight_valid = insight_valid and entry.get("region", []) == [f.atlas, f.region[0], f.region[1], f.region[2], f.region[3]] and points.size() == 2
					for point: Array in points:
						var support_y := Stage.INSIGHT_FLOOR_Y + float(point[1]) * float(actor.height) / float(clip.referenceHeight)
						insight_valid = insight_valid and support_y > 200.0 and float(point[2]) > 0.0
	check(insight_valid and not verified_stances.is_empty(), "Both standing feet in Insight land inside the painted stone")
	if DisplayServer.get_name() != "headless":
		for atlas_index in range(int(data.atlasCount)):
			var original = Image.load_from_file("res://loading/art/cast-v9-%d.webp" % atlas_index)
			var imported = stage.atlases[atlas_index].get_image()
			var matches: int = 0
			var samples: int = 0
			for y in range(16, 2048, 32):
				for x in range(16, 2048, 32):
					var a = original.get_pixel(x, y)
					if a.a < 0.95: continue
					var b = imported.get_pixel(x, y)
					samples += 1
					if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.04: matches += 1
			check(samples > 0 and float(matches) / samples > 0.995, "Imported GPU atlas matches generated regions " + str(atlas_index))
	stage.set_process(false)
	var capture = "--loading-capture" in OS.get_cmdline_user_args()
	var output = ProjectSettings.globalize_path("res://../../output/godot-skill-loading-20261114")
	if capture: DirAccess.make_dir_recursive_absolute(output)
	for skill in data.scenes:
		for character in data.actors:
			for ok in [true, false]:
				model.begin(skill.id, "Destino · Prueba nativa")
				model.entry.participants = [character]
				model.entry.rolls[character] = {"natural": 20 if ok else 1, "total": 20 if ok else 1, "at": Time.get_ticks_msec()}
				stage.clock = 0.4
				stage.override_elapsed = 13000.0 / 1000.0
				stage.queue_redraw()
				await process_frame
				await process_frame
				check(stage._selection(character).has("clip"), "Native outcome " + skill.id + "/" + character + "/" + str(ok))
				if capture and character == "mia":
					RenderingServer.force_draw(false)
					root.get_texture().get_image().save_png(output.path_join(skill.id + ("-success.png" if ok else "-failure.png")))
				if capture and character == "mia" and ok:
					model.entry.rolls.clear()
					stage.override_elapsed = -1
					stage.role_clocks.clear()
					stage.clock = 0.0
					stage.queue_redraw()
					await process_frame
					stage.clock = 0.4
					stage.queue_redraw()
					await process_frame
					RenderingServer.force_draw(false)
					root.get_texture().get_image().save_png(output.path_join(skill.id + "-ambient.png"))
	for skill in ["acrobatics", "performance"]:
		model.begin(skill, "Duelo de demostración", true)
		check(model.entry.participants.size() == 2, "Two contest actors")
		model.roll("phone-a", model.entry.id, 20)
		check(model.entry.resolved == -1, "Wait for both dice")
		model.roll("phone-b", model.entry.id, 1)
		stage.override_elapsed = 13
		stage.clock = 0.4
		stage.queue_redraw()
		await process_frame
		if capture:
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_png(output.path_join("contest-" + skill + ".png"))
	var faces_a = SkillDie.project_faces(0.25)
	var faces_b = SkillDie.project_faces(0.65)
	check(faces_a.size() == 20 and faces_b.size() == 20 and faces_a[0].poly != faces_b[0].poly, "Native desktop d20 projects 20 tumbling faces")
	for natural in range(1,21):
		var face: Dictionary = SkillDie.project_faces(1.0,1.0,Vector2(110,110),natural)[SkillDie.NUMBERS.find(natural)]
		check(face.number == natural and face.area > 0 and face.front > 0.999 and face.center.distance_to(Vector2(110,110)) < 0.01 and absf(sin(face.angle)) < 0.001, "Upright natural d20 result " + str(natural))
	for hero in data.actors:
		check(SkillDie.STYLES.has(hero), "Dedicated d20 " + hero)
	var die_btn = SkillDie.new()
	die_btn.set_roll_state({"natural": 17, "at": 1000}, false, 1320)
	check(die_btn.is_tumbling(), "Native d20 tumbles during 1115ms roll")
	die_btn.set_roll_state({"natural": 17, "at": 1000}, false, 2200)
	check(not die_btn.is_tumbling() and die_btn.text == "⬡ 17", "Native d20 lands on natural roll")
	die_btn.set_roll_state({"natural": 14, "at": 3000}, true, 3150)
	check(not die_btn.is_tumbling() and die_btn.text == "⬡ 14", "Reduced motion skips tumble and shows natural roll")
	die_btn.free()
	stage.queue_free()
	await process_frame
	print("LOADING_TESTS ", passed, " passed; ", failures.size(), " failed")
	quit(0 if failures.is_empty() else 1)
