extends SceneTree

## Suite automatizada de validación técnica para la FASE 2 (Dirección de Arte HD-2D, Iluminación y Atmósfera)
## de Las Cuevas de Pleamar:
## Verifica biomas cromáticos B1-B6, shader de remolinos de esporas tornasoladas en B1,
## bosque de hongos sanos vs marchitos con manchas negras + partículas de humedad en B2,
## suelo podrido y nido gelatinoso de estirges en B3, 6 cúmulos gigantes verde/cian en círculo en B4,
## cristales de paredes y Colmenilla Rubí gigante en B5, y estrictamente CERO hongos + humo sulfúrico +
## cristales morados + rastro de hollín + cristal naranja con resplandor parpadeante en B6.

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
	print("=== TEST PLEAMAR PHASE 2 (DIRECCIÓN DE ARTE HD-2D, ILUMINACIÓN Y ATMÓSFERA) ===")
	var packed := load("res://scenes/pleamar_coves.tscn") as PackedScene
	check(packed != null, "Carga limpia de res://scenes/pleamar_coves.tscn")
	if not packed:
		quit(1)
		return

	var scene: Node3D = packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	await _step_frames(8)

	var builder := scene.get_node_or_null("PleamarCaveBuilder")
	var art := scene.get_node_or_null("PleamarPhase2ArtBuilder")
	check(builder != null and art != null, "PleamarCaveBuilder y PleamarPhase2ArtBuilder presentes")

	# 1. Mejoras Globales PBR + Rejilla Sutil (~13%) + Vegetación Costera Colgante
	var floor_mat := builder.get("mat_floor_stone") as ShaderMaterial
	check(floor_mat != null and floor_mat.shader != null and floor_mat.shader.code.contains("puddle_core"),
		"Global: Suelo de basalto PBR con charcos especulares (puddle_core) activo")
	var stair_mat := builder.get("mat_basalt_stair_worn") as ShaderMaterial
	check(stair_mat != null and float(stair_mat.get_shader_parameter("worn_stair_mode")) > 0.5,
		"Exterior: Escaleras naturales usan material de peldaño desgastado sin musgo plano")
	check(scene.find_child("MM_CoastalVegetationDrapes", true, false) != null,
		"Exterior: Vegetación costera / musgo colgante 3D presente en cornisas")
	var grid := scene.find_child("TacticalGrid", true, false)
	var grid_mat := grid.get("material") as ShaderMaterial if grid else null
	check(grid_mat != null and float(grid_mat.get_shader_parameter("opacity")) <= 0.16 and not bool(grid_mat.get_shader_parameter("contrast_mode")),
		"Global: Rejilla táctica atenuada (~13%) con tinte frío azulado y desvanecimiento radial")

	# 2. B1: Shader de agua con remolinos finos + espuma de bote + hongos en paredes laterales + bruma
	var ocean_mat := builder.get("mat_ocean_water") as ShaderMaterial
	check(ocean_mat != null and ocean_mat.shader != null and ocean_mat.shader.code.contains("EMISSION") and ocean_mat.shader.code.contains("swirl_band") and ocean_mat.shader.code.contains("boat_foam"),
		"B1: Shader de agua marina profunda con remolinos finos bioluminiscentes y espuma alrededor del bote")
	for n in ["B1_Light_CyanWall", "B1_Light_VioletWall", "B1_Light_MagentaDeep", "MM_B1_CoastalGlowMushrooms", "MM_B1_LateralWallShelfMushrooms", "B1HumidMistSheet", "B1SporeDriftParticles"]:
		check(scene.find_child(n, true, false) != null, "B1 elemento presente: " + n)

	# 3. B2: Bosque denso multiescala + ondas en estanques + marchitos entremezclados + heartcap + bruma
	var b2_giant := scene.find_child("MM_B2_HealthyGiantMushrooms", true, false) as MultiMeshInstance3D
	var b2_fil := scene.find_child("MM_B2_HealthyFilaments", true, false) as MultiMeshInstance3D
	var b2_with := scene.find_child("MM_B2_WitheredSpottedMushrooms", true, false) as MultiMeshInstance3D
	check(b2_giant != null and b2_giant.multimesh.instance_count >= 20, "B2: Setas gigantes sanas pobladas (actual: %d)" % (b2_giant.multimesh.instance_count if b2_giant else 0))
	check(b2_fil != null and b2_fil.multimesh.instance_count >= 50, "B2: Filamentos y sotobosque fúngico poblado (actual: %d)" % (b2_fil.multimesh.instance_count if b2_fil else 0))
	check(b2_with != null and b2_with.multimesh.instance_count >= 15, "B2: Hongos marchitos con manchas negras entremezclados (actual: %d)" % (b2_with.multimesh.instance_count if b2_with else 0))
	for n in [
		"Prop_B2_Heartcap_1", "Prop_B2_Heartcap_2", "Prop_B2_Heartcap_3",
		"Prop_B2_VioletFungus_1", "Prop_B2_VioletFungus_2", "Prop_B2_VioletFungus_3",
		"B2HumidMistSheet", "B2WaterfallMistParticles", "B2BioluminescentSpores",
	]:
		check(scene.find_child(n, true, false) != null, "B2 elemento presente: " + n)

	# 4. B3: Montículos de abono/vegetación podrida + Nido de estirges bulboso translúcido adherido a pared (sin lava)
	for n in ["CavernB3RottingFloorMesh", "MM_B3_CompostMounds", "MM_B3_RottingVegetation", "Prop_B3_StirgeNest", "StirgeNestGelatinousMesh", "B3_Light_StirgeNestGlow"]:
		check(scene.find_child(n, true, false) != null, "B3 elemento presente: " + n)

	# 5. B4: Exactamente 6 cúmulos gigantes en círculo + hongos secundarios + neblina sulfúrica anticipando B6
	for i in range(1, 7):
		var c_node := scene.find_child("Prop_B4_CircleCluster_%d" % i, true, false)
		check(c_node != null, "B4: Cúmulo gigante del círculo #%d presente" % i)
	for n in ["MM_B4_SecondaryFloorMushrooms", "B4HumidCircleMist", "B4WestSulfurForeshadowMist", "B4SporeRingParticles"]:
		check(scene.find_child(n, true, false) != null, "B4 elemento presente: " + n)

	# 6. B5: Cristales incrustados en zócalos rocosos + Colmenilla Rubí tamaño barril con pliegues cerebrales
	for n in ["MM_B5_SanctuaryMushrooms", "MM_B5_CrystalRockSockets", "MM_B5_WallCrystals", "Prop_B5_RubyMorel", "RubyMorelGlowingCap", "B5_Light_RubyMorel", "B5_Light_RubyCenterWash", "B5RubyMorelSpores"]:
		check(scene.find_child(n, true, false) != null, "B5 elemento presente: " + n)

	# 7. B6: CERO hongos + humo sulfúrico FBM en capas + cristal naranja incrustado en grieta oeste con sombras largas + hollín en paredes y suelo
	var art_b6 := scene.find_child("Phase2Art_B6", true, false) as Node3D
	check(art_b6 != null, "Contenedor Phase2Art_B6 presente")
	var b6_has_mushrooms := false
	if art_b6:
		for ch in art_b6.find_children("*", "", true, false):
			var lname := ch.name.to_lower()
			if lname.contains("mush") or lname.contains("fung") or lname.contains("morel") or lname.contains("spore"):
				b6_has_mushrooms = true
	check(not b6_has_mushrooms, "Canon B6 verificado: CERO hongos ni esporas vivas en la Cueva del Cristal")

	for n in [
		"B6SulfurSmokeGroup", "B6SulfurMistLayer_Low", "B6SulfurMistLayer_Mid", "B6SulfurSmokeParticles", "B6PurpleToxicGasParticles",
		"Prop_B6_PurpleCrystals", "MM_B6_PurpleCrystalSockets", "MM_B6_PurpleCrystalSpikes", "B6_Light_PurpleCrystals",
		"B6SootTrailDecals", "SootPatch_0", "SootWallScorch_0",
		"B6_WestWallFissureSocket", "Prop_B6_OrangeCrystal", "MM_B6_OrangeOothecaCrystal", "B6_Light_OrangeCrystalFlicker",
	]:
		check(scene.find_child(n, true, false) != null, "B6 elemento presente: " + n)

	var orange_l := scene.find_child("B6_Light_OrangeCrystalFlicker", true, false) as OmniLight3D
	check(orange_l != null and orange_l.shadow_enabled, "B6: Luz titilante del cristal naranja proyecta sombras dinámicas largas")
	if orange_l:
		var e0 := orange_l.light_energy
		await _step_frames(12)
		var e1 := orange_l.light_energy
		check(not is_equal_approx(e0, e1), "B6: Resplandor del cristal naranja parpadea dinámicamente (%.2f -> %.2f)" % [e0, e1])

	print("PLEAMAR_PHASE2_SUMMARY PASS=%d FAIL=%d" % [passed, failed])
	scene.free()
	quit(0 if failed == 0 else 1)
