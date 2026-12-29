extends SceneTree
## Ensayo aislado del CharacterBody3D real en cada unión y en los dos sentidos.
## Ejecutar con --headless --script res://scripts/test_retreat_crossings.gd -- --table-test --table-local-only

var failed := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 12: await physics_frame
	var actor = scene.get_node("PlayerToken")
	actor.set_physics_process(false)
	var paths=[
		[Vector3(52.05, 33.6, 50), Vector3(52.05, 34.74, 46), Vector3(51.40, 34.74, 42.65), Vector3(48.85, 36.85, 38.85), Vector3(46, 36.85, 36)],
		[Vector3(154.5, 13.8, 76), Vector3(154.5, 15, 67.5), Vector3(142, 18, 67.5)],
		[Vector3(140.25, 18, 66), Vector3(140.25, 18, 52.3), Vector3(140.25, 23, 44.1), Vector3(145.5, 23, 44.1), Vector3(145.5, 37, 20.2), Vector3(141, 37, 20.2)],
		[Vector3(145.5, 29.3, 33.8), Vector3(160.5, 29.98, 33.8), Vector3(160.5, 32.6, 27.2)],
		[Vector3(52, 34.74, 44.2), Vector3(46, 33.4, 44.2)],
		[Vector3(4.28, 20.95, 40.66), Vector3(0.40, 19.85, 36.60), Vector3(-2.2, 19.10, 34.0), Vector3(-4.6, 18.52, 32.12)]
	]
	for path in paths:
		for direction in 2:
			for i in path.size()-1:
				var p = path[i]
				var q = path[i+1]
				actor.global_position = p+Vector3.UP*0.3
				for f in 14:
					actor.velocity = Vector3.DOWN*3
					actor._move_character_body(1.0 / 60.0)
				var step = Vector3(q.x-p.x, 0, q.z-p.z).normalized()
				for f in range(int(p.distance_to(q)*35)+40):
					var delta = q-actor.global_position
					if delta.dot(step)<0.09: break
					actor.velocity = step*4.5+Vector3.DOWN*(0.1 if actor.is_on_floor() else 3.0)
					actor._move_character_body(1.0 / 60.0)
				checks += 1
				var ok = actor.global_position.distance_to(q)<0.42
				print("PASS " if ok else "FAIL ", p, " -> ", q, " got ", actor.global_position)
				if not ok:
					failed+=1
					for j in actor.get_slide_collision_count():
						var hit = actor.get_slide_collision(j)
						print(hit.get_collider().get_path(), " ", hit.get_normal())
			path.reverse()
	# La jardinera impide cruzar hacia el oeste. La calzada queda libre.
	actor.global_position = Vector3(140.25, 18.15, 58.55)
	for i in 80:
		actor.velocity = Vector3.LEFT * 4.5 + Vector3.DOWN * 0.1
		actor._move_character_body(1.0 / 60.0)
	checks += 1
	if actor.global_position.x < 138.44 or actor.global_position.x > 139.45:
		printerr("FAIL jardinera ", actor.global_position)
		failed += 1
	var layout = scene.get_node("RetreatLayoutBuilder")
	var fish: Node3D = layout.get_node("A1_AmbientFauna/RiverCarp0")
	var butterfly: Node3D = layout.get_node("A1_AmbientFauna/A1GardenButterfly_12")
	layout._fauna_time = 1.0
	layout._animate_a1_fauna_and_sound(0.0)
	var start_z: float = fish.position.z
	layout._animate_a1_fauna_and_sound(1.4)
	checks += 1
	if not fish.visible or fish.position.z >= start_z or butterfly.visible:
		printerr("FAIL subida de las carpas")
		failed += 1
	layout._animate_a1_fauna_and_sound(12.0)
	checks += 1
	if fish.visible or not butterfly.visible:
		printerr("FAIL intervalo de fauna")
		failed += 1
	print("RETREAT CROSSINGS ", checks, " checks, failures ", failed)
	quit(int(failed > 0))
