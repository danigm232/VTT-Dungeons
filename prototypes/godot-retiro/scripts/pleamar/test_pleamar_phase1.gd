extends SceneTree

## Suite automatizada de validación técnica y geométrica para la FASE 1 de Las Cuevas de Pleamar:
## Verifica grid 55x41 (1,5 m), alturas canónicas (12 m B1, 15 m B2, 6 m B3-B6, 4,5 m túneles),
## columnas hexagonales de basalto escalables, Sistema de Mareas (Pleamar +3 m / Bajamar 0 m),
## dos niveles de B2 (+3 m) con escalera oriental, estanque superior, cascada animada y estanque inferior,
## rocas interiores de B6, colisiones físicas, WalkableGrid reactivo y privacidad de la barra DM.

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
	print("=== TEST PLEAMAR PHASE 1 (BLOCKOUT 3D, VERTICALIDAD Y MAREAS) ===")

	# 1. Invariantes del Grid 55x41 y cotas canónicas
	check(is_equal_approx(PleamarStruct.TILE_METERS, 1.5), "Escala canónica: 1 casilla = 1,5 m")
	check(PleamarStruct.GRID_COLS == 55 and PleamarStruct.GRID_ROWS == 41, "Dimensiones exactas del mapa top-down: 55x41 casillas (82,5 x 61,5 m)")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_B1, 12.0), "Boca y túnel B1 de 12 m de altura")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_B2, 15.0), "Caverna B2 de 15 m de altura")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_CHAMBER, 6.0), "Cámaras B3-B6 con techos de 6 m")
	check(is_equal_approx(PleamarStruct.CEIL_HEIGHT_TUNNEL, 4.5), "Túneles conectores de 4,5 m de altura")
	check(is_equal_approx(PleamarStruct.ELEV_B2_UPPER - PleamarStruct.ELEV_CAVE_MAIN, 3.0), "Desnivel exacto de +3,0 m en la terraza norte de B2")
	check(is_equal_approx(PleamarStruct.ELEV_TIDE_HIGH - PleamarStruct.ELEV_TIDE_LOW, 3.0), "Variación mareal exacta de 3,0 m entre Pleamar y Bajamar")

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
	check(builder != null and tide_ctrl != null and cutaway_ctrl != null and grid != null and vtt_ui != null, "Nodos modulares principales presentes en PleamarCoves")

	# 3. Verificación de columnas hexagonales de basalto escalables y escaleras naturales
	var wall_body := scene.find_child("ClimbableBasaltWallsBody", true, false) as StaticBody3D
	check(wall_body != null and bool(wall_body.get_meta("climbable_basalt", false)), "Paredes de columnas de basalto marcadas como escalables (climbable_basalt)")
	check(wall_body != null and wall_body.get_child_count() > 200, "Colisionadores físicos de pared generados alrededor de todas las cámaras")

	for node_name in [
		"MM_ExteriorBasaltCliff",
		"MM_CavernHexBasaltWalls",
		"MM_ForegroundCutawayBasaltRim",
		"MM_TidalWalkwayHexColumns",
		"ExteriorWestCliffStaircase",
		"ExteriorEastCliffStaircase",
		"B1ToB2NorthThresholdStair",
		"B1ToB2SouthThresholdStair",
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

	# Verificar que la malla unitaria de basalto tiene prismas hexagonales reales
	var hex_mmi := scene.find_child("MM_CavernHexBasaltWalls", true, false) as MultiMeshInstance3D
	check(hex_mmi != null and hex_mmi.multimesh != null and hex_mmi.multimesh.instance_count > 400, "MultiMesh de columnas hexagonales activo (>400 prismas en 1 draw call)")

	# 4. Verificación física por raycast en las 6 cámaras (B1-B6), terraza norte B2 (+3 m) y los 5 túneles de 4,5 m
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var floor_probes := {
		"Exterior_Stair_West": {"c": 6.5, "r": 25.0, "min_y": 4.0, "max_y": 8.5},
		"Exterior_Stair_East": {"c": 40.5, "r": 38.2, "min_y": 3.5, "max_y": 7.5},
		"B1_Walkway_North": {"c": 31.0, "r": 32.0, "min_y": 0.45, "max_y": 0.65},
		"B1_Walkway_South": {"c": 37.0, "r": 34.0, "min_y": 0.45, "max_y": 0.65},
		"B1_Center_Seabed": {"c": 35.0, "r": 33.0, "min_y": -4.65, "max_y": -4.35},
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

	# 5. Sistema de Mareas (Toggle DM): Bajamar vs Pleamar
	tide_ctrl.set_tide(false, true) # Bajamar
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

	# Conmutar a Pleamar (+3,0 m)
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

	# Comprobar que PlayerToken en B1 detecta natación automática en Pleamar y suelo seco en Bajamar
	var mia := scene.get_node_or_null("PlayerToken") as Node3D
	if mia:
		check(bool(mia.get("in_deep_water")), "En Pleamar, el personaje sobre la pasarela de B1 pasa automáticamente a estado de nado (in_deep_water)")
	tide_ctrl.set_tide(false, true)
	await _step_frames(6)
	if mia:
		check(not bool(mia.get("in_deep_water")), "Al volver a Bajamar, el personaje recupera apoyo seco sobre la pasarela de 1,5 m")

	# 6. Autoridad de juego y privacidad (barra DM oculta en Jugador y Proyector)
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
