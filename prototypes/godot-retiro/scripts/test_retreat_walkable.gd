extends SceneTree

var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		printerr("FAIL ", label)

func run() -> void:
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	var grid: Node = scene.get_node("TacticalGridOverlay")
	for i in range(120):
		await physics_frame
		if not grid.build_stats.is_empty():
			break
	check(not grid.build_stats.is_empty(), "grid built from live physics")
	for sample in [
		["western beach", Vector3(14.25, 0.52, 101.25), 1.4],
		["pier", Vector3(22.0, 0.53, 112.6), 3.0],
		["Z2 stairs", Vector3(40.0, 2.4, 106.5), 3.0],
		["A1", Vector3(104, 9.0, 91.0), 5.0],
		["A2", Vector3(160, 15.0, 67.0), 5.0],
		["A3/A4 terrace", Vector3(111, 18.0, 68.5), 4.0],
		["A5 bridge", Vector3(62, 23.0, 66.0), 4.0],
		["A5 temple", Vector3(40, 27.0, 72.0), 5.0],
		["observatory ascent", Vector3(145.5, 28.0, 35.0), 4.0],
		["Pleamar trail", Vector3(8.6, 21.1, 41.6), 4.0],
	]:
		check(grid.verified_cells.any(func(cell: Dictionary): return cell.corners[0].distance_to(sample[1]) < sample[2]), "grid covers " + sample[0])

	var actor: CharacterBody3D = scene.get_node("PlayerToken")
	actor.set_physics_process(false)
	check(grid.has_walk_support(Vector3(40, 2.4, 106.5), actor.get_rid(), 0.65), "stair centre has support")
	check(grid.has_walk_support(Vector3(145.5, 28.4, 35.0), actor.get_rid(), 0.65), "steep observatory stair remains walkable")
	check(not grid.has_walk_support(Vector3(40, 2.4, 102.0), actor.get_rid(), 0.65), "stair flank has no support")
	check(not grid.has_walk_support(Vector3(56, 23.0, 72), actor.get_rid(), 0.65), "bridge flank has no support")
	var sea: float = scene.get_node("RetreatLayoutBuilder").get_sea_level_y()
	check(grid.has_walk_support(Vector3(21, sea, 130), actor.get_rid(), 0.65), "coastal swimming remains possible")
	var ui: Node = scene.vtt_ui
	ui.current_role = "dm"
	ui.camera.focus_point = Vector3(145.5, 28.0, 35.0)
	ui._board_rules_accum = 0.25
	ui._process(0.0)
	check(grid.focus_position.is_equal_approx(ui.camera.focus_point), "DM grid follows inspected area")
	ui.camera.is_overview = true
	ui._sync_grid_and_rings()
	check(grid.radius_meters > 100.0, "DM overview includes the full map")

	for sample in [
		["A4WestWallFootprint", Vector3(81.0, 18.8, 57.6), Vector3(86.0, 18.8, 57.6)],
		["A3EastWallFootprint", Vector3(138.0, 18.8, 57.1), Vector3(133.0, 18.8, 57.1)],
	]:
		var ray := PhysicsRayQueryParameters3D.create(sample[1], sample[2], 1)
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and str(hit.collider.name) == sample[0], "physical footprint " + sample[0])
	var rocks := scene.find_children("TrailBasalt_*", "StaticBody3D", true, false)
	check(not rocks.is_empty(), "trail basalt has colliders")

	# Start near a flank, settle, then hold a lateral movement into the drop.
	actor.global_position = Vector3(41.0, 3.0, 105.5)
	for frame in range(60):
		await physics_frame
		actor.velocity = Vector3(0, -3, -4 if frame >= 15 else 0)
		actor._move_character_body(1.0 / 60.0)
	check(actor.global_position.z > 104.0 and actor.global_position.y > 1.8, "held movement cannot fall from Z2 flank")
	print("RETREAT WALK ", passed, " PASS / ", failed, " FAIL")
	quit(int(failed > 0))
