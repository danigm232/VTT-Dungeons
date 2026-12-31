extends SceneTree

# Rutinas de los marineros ahogados de la playa: movimiento acotado, pausas y límites.

const NAMES := ["ZombieToken", "ZombieBeach2", "ZombieBeach3"]

var failures: Array[String] = []
var checks := 0
var scene: Node3D
var routines: Node
var capture_dir := ""

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures.append(label)
		printerr("FAIL ", label)

func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame

func _tokens() -> Array:
	var out: Array = []
	for n in NAMES:
		out.append(scene.get_node(n))
	return out

func _positions() -> Array:
	return _tokens().map(func(t): return t.global_position)

func _max_travel(from: Array) -> float:
	var best := 0.0
	var now := _positions()
	for i in range(now.size()):
		best = maxf(best, Vector2(now[i].x - from[i].x, now[i].z - from[i].z).length())
	return best

func _run() -> void:
	root.size = Vector2i(1280, 720)
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(20)
	routines = scene.get_node_or_null("RetreatZombieRoutines")
	check(routines != null, "RetreatZombieRoutines existe en la escena del Retiro")
	if routines == null:
		_finish()
		return
	scene.vtt_ui.clock_running = false
	var base_speed: float = scene.get_node("ZombieToken").speed

	# 1. Ocultos: no se mueven ni se tocan.
	var hidden_from := _positions()
	await _frames(90)
	check(_max_travel(hidden_from) < 0.01, "los marineros no revelados no se mueven")
	check(is_zero_approx(scene.get_node("ZombieToken").input_override.length()), "no fuerzan entrada sin revelar")

	# 2. Reveladas: caminan dentro de la correa.
	var homes: Array = []
	for t in _tokens():
		t.visible = true
		homes.append(t.global_position)
	await _frames(20)
	var moved := 0.0
	var max_leash := 0.0
	var seen_walk := false
	var seen_routines := {}
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	for _step in range(60):
		await _frames(60)
		var pos := _positions()
		for i in range(pos.size()):
			var d := Vector2(pos[i].x - homes[i].x, pos[i].z - homes[i].z).length()
			max_leash = maxf(max_leash, d)
			if str(_tokens()[i].current_anim) == "walk":
				seen_walk = true
		for n in NAMES:
			var r: String = routines.routine_of(n)
			if not r.is_empty():
				seen_routines[r] = true
	moved = _max_travel(homes)
	check(moved > 0.8 or max_leash > 0.8, "con el DM revelándolos, al menos uno se desplaza (%.2f m)" % maxf(moved, max_leash))
	check(max_leash <= routines.LEASH + 2.5, "ninguno sale de su correa (max %.2f m)" % max_leash)
	check(seen_walk, "se reproduce el ciclo de caminar")
	check(seen_routines.size() >= 3, "usan varias rutinas distintas: %s" % str(seen_routines.keys()))
	check(absf(scene.get_node("ZombieToken").speed - base_speed) < 0.001 or scene.get_node("ZombieToken").input_override != Vector2.ZERO, "la velocidad base solo se reduce mientras caminan")

	# 3. Combate: se detienen y devuelven el control.
	scene.vtt_ui.combat_active = true
	await _frames(30)
	var frozen := _positions()
	await _frames(90)
	check(_max_travel(frozen) < 0.05, "en combate las rutinas quedan en pausa")
	for t in _tokens():
		check(t.input_override == Vector2.ZERO, "%s devuelve la entrada al combate" % t.name)
		check(absf(t.speed - base_speed) < 0.001, "%s recupera su velocidad original" % t.name)
	scene.vtt_ui.combat_active = false

	# 4. Pausa de autonomía del DM.
	await _frames(40)
	scene.retreat_residents.set_autonomy_paused(true)
	await _frames(30)
	var paused := _positions()
	await _frames(90)
	check(_max_travel(paused) < 0.05, "la pausa de autonomía del DM detiene a los marineros")
	scene.retreat_residents.set_autonomy_paused(false)

	# 5. Un héroe cerca: no lo persiguen.
	var hero: Node3D = scene.party[0]
	var z0: CharacterBody3D = scene.get_node("ZombieToken")
	# Al oeste del primer marinero, lejos de los otros dos (que están a +3 m y +6 m en X).
	hero.global_position = z0.global_position + Vector3(-3.0, 0.0, 0.0)
	await _frames(10)
	var start_gap := INF
	for t in _tokens():
		start_gap = minf(start_gap, Vector2(t.global_position.x - hero.global_position.x, t.global_position.z - hero.global_position.z).length())
	var closest := INF
	for _s in range(40):
		await _frames(30)
		for t in _tokens():
			closest = minf(closest, Vector2(t.global_position.x - hero.global_position.x, t.global_position.z - hero.global_position.z).length())
	check(closest >= start_gap - 0.6, "no embisten al héroe (inicio %.2f m, mínimo %.2f m)" % [start_gap, closest])

	# 6. Caído: no se mueve.
	z0.is_defeated = true
	var downed := z0.global_position
	await _frames(120)
	check(Vector2(z0.global_position.x - downed.x, z0.global_position.z - downed.z).length() < 0.05, "un marinero derrotado no se levanta ni anda")
	z0.is_defeated = false

	# 7. Caza y devorado completo del cangrejo (3D -> 24 fotogramas 2D).
	hero.global_position = z0.global_position + Vector3(-12.0, 0.0, 0.0)
	await _frames(15)
	var started_crab: bool = routines.start_crab_hunt("ZombieToken")
	check(started_crab and routines.has_active_crab("ZombieToken"), "caza de cangrejo aparece cangrejo 3D en la playa")
	var cam: Camera3D = scene.camera
	if capture_dir != "":
		DirAccess.make_dir_recursive_absolute(capture_dir)
		cam.set_process(false)
		cam.set_physics_process(false)
		var center := z0.global_position
		cam.global_position = center + Vector3(0.0, 5.2, 6.8)
		cam.look_at(center + Vector3(0.5, 0.8, 0.0), Vector3.UP)
		await _frames(18)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capture_dir.path_join("crab_chase.png"))

	var entered_devour := false
	for _cstep in range(90):
		await _frames(15)
		if str(z0.current_anim) == "crab_hunt":
			entered_devour = true
			break
	check(entered_devour, "al alcanzarlo oculta el cangrejo 3D y lanza la secuencia crab_hunt")
	check(not routines.has_active_crab("ZombieToken"), "el cangrejo 3D se retira limpiamente al atraparlo")
	check(z0.active_clip_frames.size() == 24, "crab_hunt carga los 24 fotogramas progresivos completos")

	if capture_dir != "" and entered_devour:
		var center := z0.global_position
		cam.global_position = center + Vector3(0.0, 4.4, 5.6)
		cam.look_at(center + Vector3(0.0, 0.8, 0.0), Vector3.UP)
		for spec in [["crab_catch.png", 2], ["crab_devour.png", 10], ["crab_finish.png", 20]]:
			z0.anim_frame_idx = int(spec[1])
			z0.update_sprite_frame()
			await _frames(3)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(capture_dir.path_join(String(spec[0])))

	# Comprobar que al terminar la secuencia vuelve a estado normal.
	for _estep in range(80):
		await _frames(20)
		if str(z0.current_anim) != "crab_hunt":
			break
	check(str(z0.current_anim) != "crab_hunt", "al terminar de devorar el cangrejo vuelve a su rutina normal")
	_finish()

func _finish() -> void:
	Engine.time_scale = 1.0
	print("ZOMBIE ROUTINES: ", checks - failures.size(), " PASS / ", failures.size(), " FAIL")
	quit(1 if not failures.is_empty() else 0)
