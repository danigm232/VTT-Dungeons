extends SceneTree

## Suite automatizada de validación técnica y geométrica para la FASE 1.2 de Las Cuevas de Pleamar:
## Verifica grid 55x41 (1,5 m), alturas canónicas (12 m B1, 15 m B2, 6 m B3-B6, 4,5 m túneles),
## canal diagonal amplio de B1 (~5,8 m para bote y Pulpo gigante), pasarelas de 1,5 m enrasadas,
## escalinata semicircular B1->B2, arquitectura de corte limpio en 3 capas (sin deformación de vértices),
## transición automática Exterior 2.5D <-> Interior Perspectiva 3D en PleamarCamera,
## Sistema de Mareas (Pleamar +3 m / Bajamar 0 m), B2 en 2 niveles (+3 m) + cascada + estanques,
## colisiones físicas, WalkableGrid reactivo y privacidad de la barra DM.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")

var passed: int = 0
var failed: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", msg)

func _step_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== TEST PLEAMAR PHASE 1.2 (GEOMETRÍA, CANAL AMPLIO B1, CORTE LIMPIO Y CÁMARA INTERIOR) ===")

	# 1. Invariantes del Grid 55x41 y cotas canónicas
	check(is_equal_approx(PleamarStruct.TILE_METERS, 1.5), "Escala canónica: 1 casilla = 1,5 m")
	check(PleamarStruct.GRID_COLS == 55 and PleamarStruct.GRID_ROWS == 41, "Dimensiones exactas del mapa top-down: 55x41 casillas (82,5 x 61,5 m)")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_B1, 12.0), "Boca y túnel B1 de 12 m de altura")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_B2, 15.0), "Caverna B2 de 15 m de altura")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_CHAMBER, 6.0), "Cámaras B3-B6 con techos de 6 m")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_TUNNEL, 4.5), "Túneles conectores de 4,5 m de altura")
	check(is_equal_approx(PleamarStruct.ELEV_B2_UPPER - PleamarStruct.ELEV_CAVE_MAIN, 3.0), "Desnivel exacto de +3,0 m en la terraza norte de B2")
	check(is_equal_approx(PleamarStruct.ELEV_TIDE_HIGH - PleamarStruct.ELEV_TIDE_LOW, 3.0), "Variación mareal exacta de 3,0 m entre Pleamar y Bajamar")

	# 1b. Verificación de manga libre navegable en el canal diagonal B1 (para bote 4,6x1,7 m + Pulpo gigante 3x3 m)
	PleamarStruct.clear_grid_cache()
	PleamarStruct.ensure_grid()
	var b1_water_cells := 0
	for r in range(28, 39):
		for c in range(26, 44):
			if PleamarStruct.get_cell_kind(c, r) == PleamarStruct.CellKind.B1_CHANNEL:
				b1_water_cells += 1
	check(b1_water_cells >= 55, "Canal marino amplio de B1 con gran superficie libre para bote y Pulpo gigante (actual: %d casillas)" % b1_water_cells)

	# Medir ancho transversal real de agua libre perpendicular al eje en el centro de B1 (34.0, 34.3)
	var perp_water_span := 0
	for k in range(-4, 5):
		var sc := roundi(34.0 + float(k) * 0.515)
		var sr := roundi(34.3 + float(k) * 0.857)
		if PleamarStruct.get_cell_kind(sc, sr) == PleamarStruct.CellKind.B1_CHANNEL:
			perp_water_span += 1
	check(perp_water_span >= 3, "Manga libre de agua en B1 >= 4,5 m (actual: %d casillas ≈ %.1f m)" % [perp_water_span, float(perp_water_span) * 1.5])

	# 2. Instanciación real de res://scenes/pleamar_coves.tscn
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de PackedScene res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(8)

	check(scene.name == "PleamarCoves", "Nodo raíz canónico PleamarCoves")
	var builder := scene.get_node_or_null("PleamarCaveBuilder")
	var tide_ctrl := scene.get_node_or_null("PleamarTideController")
	var cutaway_ctrl := scene.get_node_or_null("PleamarCutawayController")
	var grid := scene.get_node_or_null("TacticalGrid")
	var vtt_ui := scene.get_node_or_null("VttRoleUi")
	var cam := scene.get_node_or_null("TacticalCamera") as Camera3D
	check(builder != null and tide_ctrl != null and cutaway_ctrl != null and grid != null and vtt_ui != null and cam != null, "Nodos modulares principales presentes en PleamarCoves")

	# 3. Verificación de columnas hexagonales de basalto, corte por capas limpio y escaleras naturales
	var wall_body := scene.find_child("ClimbableBasaltWallsBody", true, false) as StaticBody3D
	check(wall_body != null and bool(wall_body.get_meta("climbable_basalt", false)), "Paredes de columnas de basalto marcadas como escalables (climbable_basalt)")
	check(wall_body != null and wall_body.get_child_count() > 200, "Colisionadores físicos de pared generados alrededor de todas las cámaras")

	for node_name in [
		"ExteriorCliffAndMouthVault",
		"MM_ExteriorBasaltCliff",
		"MM_B1MouthOverhangArch",
		"InteriorUpperWallsShell",
		"RoomShell_b2",
		"RoomShell_b3",
		"RoomShell_b4",
		"RoomShell_b5",
		"RoomShell_b6",
		"ScenicCoastalContinuations",
		"MM_ScenicCoastalContinuations",
		"MM_CavernHexBasaltWalls",
		"MM_ForegroundCutawayBasaltRim",
		"MM_TidalWalkwayHexColumns",
		"ExteriorWestCliffStaircase",
		"ExteriorEastCliffStaircase",
		"B1ToB2LandingStaircase",
		"B2EasternBasaltStaircase",
		"B2UpperPondWater",
		"B2LowerPondWater",
		"B2AnimatedWaterfall",
		"WaterfallCoreMesh",
		"WaterfallOuterVeilMesh",
		"WaterfallPlungeFoamDome",
		"MM_InteriorRockClusters",
		"MM_ExteriorSeaStacks",
		"PleamarApproachRowboat",
	]:
		check(scene.find_child(node_name, true, false) != null, "Elemento arquitectónico 3D presente: " + node_name)

	# Verificar que ningún shader de basalto conserva deformación destructiva de vértices
	var mat_sec := builder.get("mat_basalt_section_cut") as ShaderMaterial
	check(mat_sec != null and mat_sec.shader != null and not mat_sec.shader.code.contains("cutaway_focus"),
		"Shader de basalto sin deformación de vértices (cero agujeros negros / triángulos estirados)")

	var hex_mmi := scene.find_child("MM_CavernHexBasaltWalls", true, false) as MultiMeshInstance3D
	check(hex_mmi != null and hex_mmi.multimesh != null and hex_mmi.multimesh.instance_count > 400, "MultiMesh de columnas hexagonales activo (>400 prismas en 1 draw call)")

	# 4. Verificación física por raycast en las 6 cámaras (B1-B6), terraza norte B2 (+3 m) y los 5 túneles de 4,5 m
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var floor_probes := {
		"Exterior_Stair_West": {"c": 5.8, "r": 25.0, "min_y": 4.2, "max_y": 8.8},
		"Exterior_Stair_East": {"c": 41.8, "r": 38.6, "min_y": 3.5, "max_y": 7.8},
		"B1_Walkway_North": {"c": 32.5, "r": 32.3, "min_y": 0.45, "max_y": 0.65},
		"B1_Walkway_South": {"c": 39.0, "r": 34.1, "min_y": 0.45, "max_y": 0.65},
		"B1_Center_Seabed": {"c": 35.0, "r": 33.8, "min_y": -4.65, "max_y": -4.35},
		"B1_To_B2_Landing_Mid": {"c": 42.0, "r": 28.0, "min_y": 1.20, "max_y": 3.35},
		"B2_Lower_Farm": {"c": 41.0, "r": 24.0, "min_y": 3.15, "max_y": 3.35},
		"B2_Lower_Pond_Bed": {"c": 45.2, "r": 23.4, "min_y": 1.65, "max_y": 1.85},
		"B2_East_Stair_Mid": {"c": 50.5, "r": 21.5, "min_y": 4.10, "max_y": 5.50},
		"B2_Upper_Terrace_3m": {"c": 42.5, "r": 14.5, "min_y": 6.15, "max_y": 6.35},
		"B2_Upper_Pond_Bed": {"c": 45.4, "r": 16.4, "min_y": 4.75, "max_y": 4.95},
		"Tunnel_B2_B3": {"c": 36.2, "r": 25.3, "min_y": 3.15, "max_y": 3.35},
		"B3_Despensa": {"c": 28.2, "r": 24.2, "min_y": 3.15, "max_y": 3.35},
		"Tunnel_B3_B4": {"c": 29.4, "r": 17.8, "min_y": 3.15, "max_y": 3.35},
		"Tunnel_B2_B4": {"c": 37.5, "r": 15.2, "min_y": 3.15, "max_y": 3.35},
		"B4_Camara_Circular": {"c": 29.2, "r": 11.8, "min_y": 3.15, "max_y": 3.35},
		"Tunnel_B4_B5": {"c": 32.5, "r": 5.4, "min_y": 3.15, "max_y": 3.65},
		"B5_Santuario_Sinensa": {"c": 38.8, "r": 4.5, "min_y": 3.45, "max_y": 3.65},
		"Tunnel_B4_B6": {"c": 20.8, "r": 10.3, "min_y": 3.15, "max_y": 3.35},
		"B6_Cueva_Cristal": {"c": 12.8, "r": 13.8, "min_y": 3.15, "max_y": 3.60},
		"B6_Grieta_Oeste": {"c": 6.0, "r": 15.2, "min_y": 3.50, "max_y": 3.85},
	}
	for probe_name in floor_probes.keys():
		var p: Dictionary = floor_probes[probe_name]
		var wp := PleamarStruct.cell_to_world(float(p["c"]), float(p["r"]), 0.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(wp.x, 16.0, wp.z), Vector3(wp.x, -8.0, wp.z))
		var hit: Dictionary = space.intersect_ray(q)
		check(not hit.is_empty(), "Colisión física de suelo detectada en " + probe_name)
		if not hit.is_empty():
			var hy := float(hit.position.y)
			check(hy >= float(p["min_y"]) and hy <= float(p["max_y"]),
				"Cota física exacta en %s: %.2fm (esperado %.2f..%.2fm)" % [probe_name, hy, float(p["min_y"]), float(p["max_y"])])

	# 5. Cámara adaptativa Exterior <-> Interior y Revelado Progresivo Sala por Sala (60b44b5e & a9b9bed5)
	var ext_vault := scene.find_child("ExteriorCliffAndMouthVault", true, false) as Node3D
	var shell_b2 := scene.find_child("RoomShell_b2", true, false) as Node3D
	var shell_b4 := scene.find_child("RoomShell_b4", true, false) as Node3D
	var shell_b6 := scene.find_child("RoomShell_b6", true, false) as Node3D
	scene.call("apply_camera_preset", "exterior", true)
	await _step_frames(6)
	check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL and not bool(cam.get("in_interior_cave")),
		"En Exterior, PleamarCamera usa proyección ortográfica 2.5D")
	check(ext_vault != null and ext_vault.visible and shell_b4 != null and shell_b4.visible and shell_b6 != null and shell_b6.visible,
		"En Exterior, la bóveda B1 y todas las techumbres de salas interiores permanecen cerradas")

	# Simular que Mía entra en B1, luego B4 y luego B6 en modo seguimiento (revelado sala por sala)
	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	if mia:
		cam.call("set_target_character", mia)
		mia.global_position = PleamarStruct.cell_to_world(36.5, 29.9, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)
		await _step_frames(35)
		check(bool(cam.get("in_interior_cave")) and cam.projection == Camera3D.PROJECTION_PERSPECTIVE,
			"Al entrar en B1, PleamarCamera cambia automáticamente a Perspectiva interior 3D")
		check(float(cam.get("current_pitch")) >= 32.0,
			"En interior B1, la inclinación sube a perspectiva interior legible (actual: %.1f°)" % float(cam.get("current_pitch")))
		check(ext_vault != null and not ext_vault.visible and shell_b4 != null and shell_b4.visible,
			"Al entrar en B1, solo se revela B1 mientras B4/B6 siguen cubiertas (sala por sala)")

		# Entrar en B4: se revela B4 mientras B2 y B6 siguen cerradas
		mia.global_position = PleamarStruct.cell_to_world(29.2, 11.8, PleamarStruct.ELEV_CAVE_MAIN + 0.08)
		await _step_frames(35)
		check(shell_b4 != null and not shell_b4.visible and shell_b2 != null and shell_b2.visible and shell_b6 != null and shell_b6.visible,
			"Al entrar en B4, se abre B4 y las salas no visitadas (B2/B6) siguen ocultas")

		# Volver al exterior sobre la pasarela NW
		mia.global_position = PleamarStruct.cell_to_world(24.8, 35.4, PleamarStruct.ELEV_WALKWAY_SUBMERGED + 0.08)
		await _step_frames(35)
		check(not bool(cam.get("in_interior_cave")) and cam.projection == Camera3D.PROJECTION_ORTHOGONAL,
			"Al salir de nuevo al exterior, PleamarCamera regresa a proyección ortográfica 2.5D")
		check(ext_vault != null and ext_vault.visible and shell_b4 != null and shell_b4.visible,
			"Al salir al exterior, la bóveda y techumbres vuelven a cerrarse completamente")

	# 5b. Verificación exhaustiva de a9b9bed5 (0 saltos falsos a exterior), 439ddcc5 (sin charcos en camino NW) y c3313b40 (paso despejado escalera SE)
	var false_exterior_cells := 0
	for r in range(PleamarStruct.GRID_ROWS):
		for c in range(PleamarStruct.GRID_COLS):
			var k := PleamarStruct.get_cell_kind(c, r)
			if k in [
				PleamarStruct.CellKind.B2_LOWER_FLOOR, PleamarStruct.CellKind.B2_UPPER_FLOOR,
				PleamarStruct.CellKind.B2_EAST_STAIR, PleamarStruct.CellKind.TUNNEL_FLOOR,
				PleamarStruct.CellKind.B3_FLOOR, PleamarStruct.CellKind.B4_FLOOR,
				PleamarStruct.CellKind.B5_FLOOR, PleamarStruct.CellKind.B6_FLOOR,
				PleamarStruct.CellKind.B1_TO_B2_STAIR,
			]:
				var fy := PleamarStruct.get_floor_height_at_cell(c, r)
				var z := PleamarStruct.get_zone_at(PleamarStruct.cell_to_world(float(c), float(r), fy + 0.08))
				if not PleamarStruct.is_zone_inside_cave(str(z.get("id", "exterior"))):
					false_exterior_cells += 1
	check(false_exterior_cells == 0, "Cero saltos falsos a 'exterior' en todas las celdas interiores y los 5 túneles (errores: %d)" % false_exterior_cells)

	var nw_puddle_notches := 0
	for r in range(29, 36):
		for c in range(13, 27):
			if PleamarStruct.get_cell_kind(c, r) == PleamarStruct.CellKind.OPEN_SEA:
				var n_rock := PleamarStruct.get_cell_kind(c, r - 1) == PleamarStruct.CellKind.ROCK_WALL
				var s_walk := PleamarStruct.get_cell_kind(c, r + 1) in [PleamarStruct.CellKind.TIDAL_WALKWAY, PleamarStruct.CellKind.CLIFF_STAIR_W]
				if n_rock and s_walk:
					nw_puddle_notches += 1
	check(nw_puddle_notches == 0, "Pasarela costera NW continua sin charcos/muescas contra el acantilado (actual: %d)" % nw_puddle_notches)

	# Paso físico libre en la escalera exterior SE (c3313b40)
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.42
	cap_shape.height = 1.5
	var east_stair_blocked := 0
	for pt_cell: Vector2 in [Vector2(36.0, 37.0), Vector2(38.8, 37.8), Vector2(42.4, 38.6), Vector2(45.2, 39.0)]:
		var wp := PleamarStruct.cell_to_world(pt_cell.x, pt_cell.y, 0.0)
		var rq := PhysicsRayQueryParameters3D.create(Vector3(wp.x, 15.0, wp.z), Vector3(wp.x, -4.0, wp.z))
		var rhit: Dictionary = space.intersect_ray(rq)
		if rhit.is_empty():
			east_stair_blocked += 1
			continue
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = cap_shape
		sq.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, float(rhit.position.y) + 1.05, wp.z))
		if not space.intersect_shape(sq, 1).is_empty():
			east_stair_blocked += 1
	check(east_stair_blocked == 0, "Escalera exterior SE con ancho y altura despejados para pasar sin atascos (bloqueos: %d)" % east_stair_blocked)

	# 6. Sistema de Mareas (Toggle DM): Bajamar vs Pleamar
	tide_ctrl.set_tide(false, true)
	await _step_frames(6)
	var ocean := scene.find_child("OceanAndB1Water", true, false) as Node3D
	var boat := scene.find_child("PleamarApproachRowboat", true, false) as Node3D
	var walkable_low: int = (grid.get("verified_cells") as Array).size()
	var tidal_cells_low := 0
	for vc in (grid.get("verified_cells") as Array):
		if str(vc.get("material", "")) == "tidal-basalt":
			tidal_cells_low += 1

	check(is_equal_approx(ocean.position.y, 0.0), "Bajamar sitúa el mar a Y = 0,00 m")
	check(is_equal_approx(float(tide_ctrl.call("get_b1_center_depth_meters")), 4.5), "Bajamar: profundidad central B1 = 4,50 m")
	check(is_equal_approx(float(tide_ctrl.call("get_walkway_submersion_meters")), 0.0), "Bajamar: pasarelas laterales de 1,5 m descubiertas (0,0 m inmersión)")
	check(tidal_cells_low >= 15, "Bajamar: WalkableGrid habilita las casillas de las pasarelas de basalto (actual: %d)" % tidal_cells_low)
	var boat_y_low := boat.position.y

	tide_ctrl.set_tide(true, true)
	await _step_frames(6)
	var walkable_high: int = (grid.get("verified_cells") as Array).size()
	var tidal_cells_high := 0
	for vc in (grid.get("verified_cells") as Array):
		if str(vc.get("material", "")) == "tidal-basalt":
			tidal_cells_high += 1

	check(is_equal_approx(ocean.position.y, 3.0), "Pleamar sube el nivel del mar +3,00 m (Y = +3,00 m)")
	check(is_equal_approx(float(tide_ctrl.call("get_b1_center_depth_meters")), 7.5), "Pleamar: profundidad central B1 = 7,50 m")
	check(float(tide_ctrl.call("get_walkway_submersion_meters")) >= 2.4, "Pleamar: pasarelas laterales inundadas bajo ~2,45 m de agua")
	check(tidal_cells_high == 0 and walkable_low > walkable_high, "Pleamar retira las pasarelas inundadas del WalkableGrid seco (low=%d -> high=%d)" % [walkable_low, walkable_high])
	check(is_equal_approx(boat.position.y - boat_y_low, 3.0), "El bote exterior sube exactamente +3,00 m con la Pleamar")

	if mia:
		check(bool(mia.get("in_deep_water")), "En Pleamar, el personaje sobre la pasarela de B1 pasa automáticamente a estado de nado (in_deep_water)")
	tide_ctrl.set_tide(false, true)
	await _step_frames(6)
	if mia:
		check(not bool(mia.get("in_deep_water")), "Al volver a Bajamar, el personaje recupera apoyo seco sobre la pasarela de 1,5 m")

	# 7. Autoridad de juego y privacidad (barra DM oculta en Jugador y Proyector)
	var dm_layer := scene.get_node_or_null("PleamarDmControlLayer") as CanvasLayer
	vtt_ui.set_role("dm")
	check(dm_layer != null and dm_layer.visible, "Barra de Mareas DM visible para el rol DM")
	vtt_ui.set_role("player")
	check(dm_layer != null and not dm_layer.visible, "Barra de Mareas DM estrictamente oculta en vista Jugador")
	vtt_ui.set_role("projector")
	check(dm_layer != null and not dm_layer.visible, "Barra de Mareas DM estrictamente oculta en vista Proyector")

	print("PLEAMAR_PHASE1_SUMMARY PASS=%d FAIL=%d WALKABLE_LOW=%d WALKABLE_HIGH=%d" % [passed, failed, walkable_low, walkable_high])
	scene.free()
	quit(0 if failed == 0 else 1)
