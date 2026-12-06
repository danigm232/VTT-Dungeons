extends SceneTree
## Captures all 18 mandatory 1920x1080 Forward+ screenshots for Travel System 2D V3.1 (Fase 13).

const OUT_DIR := "../../output/travel-2d-v3-1/qa"

func _initialize() -> void:
	call_deferred("_run")

func _save_shot(fname: String, manifest: Array, meta: Dictionary) -> void:
	for _i in range(4):
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path("res://").path_join(OUT_DIR).simplify_path()
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var fp := abs_dir.path_join(fname)
	img.save_png(fp)
	var entry := meta.duplicate(true)
	entry["file"] = fname
	manifest.append(entry)
	print("CAPTURED_V31=%s (%dx%d)" % [fname, img.get_width(), img.get_height()])

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var ctrl := TravelController.new()
	root.add_child(ctrl)
	await process_frame
	await process_frame

	var manifest: Array = []

	# 1. Selección de formación (preparación)
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 0.30, "clock_seconds": 9 * 3600, "weather": "clear", "enable_prep": true})
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node.set_player_controls_visible(true)
	ctrl.dm_panel.visible = false
	await _save_shot("v31_01_formation_prep.png", manifest, {"id": 1, "title": "1. Selección de formación (fase de preparación)"})

	# 2. Formación de 3 personajes
	ctrl.apply_dm_command({"action": "dm_confirm_preparation"})
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.ui_node.set_details_expanded(true)
	await _save_shot("v31_02_formation_3_party.png", manifest, {"id": 2, "title": "2. Formación de tres personajes (Mía, Mike, Trinity)"})

	# 3. Formación de 5 personajes (3 héroes + Blepp + Explorador)
	ctrl.apply_dm_command({"action": "dm_add_participant", "participant": {"id": "npc_blepp", "name": "Blepp", "role": "Kobold guía", "control_kind": "ally_npc", "sprite_id": "sw-kobold"}})
	ctrl.apply_dm_command({"action": "dm_add_participant", "participant": {"id": "comp_scout", "name": "Explorador", "role": "Compañero", "control_kind": "companion", "sprite_id": "rogue"}})
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node._formation_drawer_open = true
	ctrl.emit_snapshot()
	await _save_shot("v31_03_formation_5_party.png", manifest, {"id": 3, "title": "3. Formación dinámica de cinco personajes"})
	ctrl.ui_node._formation_drawer_open = false

	# Reset to canonical 3-hero party for gameplay & UI views
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 2.95, "clock_seconds": 11 * 3600, "weather": "clear", "default_auto_march": false})
	ctrl.ui_node.set_details_expanded(false)

	# 4. Interfaz del jugador durante un viaje (Layer 15, cero controles DM)
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node.set_player_controls_visible(true)
	ctrl.dm_panel.visible = false
	ctrl.emit_snapshot()
	await _save_shot("v31_04_player_interface.png", manifest, {"id": 4, "title": "4. Interfaz del jugador durante el viaje (sin controles DM)"})

	# 5. Interfaz general del DM durante un viaje (Layer 25, cabecera continua + 7 áreas)
	ctrl.ui_node.set_player_controls_visible(false)
	ctrl.dm_panel.visible = true
	ctrl.dm_panel.drawer_tab = "layout"
	ctrl.dm_panel.drawer_open = true
	ctrl.dm_panel._rebuild_drawer()
	ctrl.emit_snapshot()
	await _save_shot("v31_05_dm_general_interface.png", manifest, {"id": 5, "title": "5. Interfaz general del DM durante el viaje (7 áreas)"})

	# 6. Vista limpia del proyector (solo mundo + HUD público discreto, cero controles privados)
	ctrl.dm_panel.visible = false
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.ui_node.set_hud_visible(true)
	ctrl.emit_snapshot()
	await _save_shot("v31_06_projector_clean.png", manifest, {"id": 6, "title": "6. Vista limpia del proyector (sin controles privados)"})

	# 7. Movimiento individual (Mía avanzando y desplazándose en profundidad de sendero)
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node.set_player_controls_visible(true)
	for _i in range(28):
		ctrl.set_actor_manual_input("cleric", Vector2(1.0, 0.7), true)
		ctrl.step_individual_gameplay(0.05)
	ctrl.emit_snapshot()
	await _save_shot("v31_07_individual_movement.png", manifest, {"id": 7, "title": "7. Movimiento individual manual (avance y profundidad)"})

	# 8. Marcha automática activada
	ctrl.set_actor_auto_march("cleric", true, "", true)
	ctrl.set_actor_auto_march("wizard", true, "", true)
	ctrl.set_actor_auto_march("rogue", true, "", true)
	for _i in range(18):
		ctrl.step_individual_gameplay(0.05)
	ctrl.emit_snapshot()
	await _save_shot("v31_08_auto_march.png", manifest, {"id": 8, "title": "8. Marcha automática opcional activa"})

	# 9. Un personaje adelantándose (Trinity adelanta al grupo por el borde inferior del camino)
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.95, "clock_seconds": 13 * 3600, "weather": "breeze", "default_auto_march": false})
	ctrl.ui_node.set_projector_clean_mode(true)
	for _i in range(60):
		ctrl.set_actor_manual_input("rogue", Vector2(1.0, 0.65), true)
		ctrl.step_individual_gameplay(0.05)
	ctrl.emit_snapshot()
	await _save_shot("v31_09_overtaking.png", manifest, {"id": 9, "title": "9. Adelantamiento de un personaje en el Gran Mirador"})

	# 10. Un personaje deteniéndose a observar mientras compañeros avanzan
	ctrl.set_actor_auto_march("cleric", true, "", true)
	ctrl.set_actor_auto_march("wizard", true, "", true)
	ctrl.stop_actor("rogue", "", true)
	ctrl.interact_near("rogue", "mirador_vista")
	for _i in range(24):
		ctrl.step_individual_gameplay(0.05)
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node.set_player_controls_visible(true)
	ctrl.emit_snapshot()
	await _save_shot("v31_10_actor_stopped.png", manifest, {"id": 10, "title": "10. Personaje detenido observando mientras compañeros marchan"})

	# 11. Separación excesiva + cámara adaptativa + indicadores de borde
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 5.8, "clock_seconds": 14 * 3600, "weather": "clear", "default_auto_march": false})
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": true})
	ctrl.actor_states["cleric"]["world_x"] = 5.8 * ctrl.PX_PER_KM + 880.0
	ctrl.actor_states["wizard"]["world_x"] = 5.8 * ctrl.PX_PER_KM + 40.0
	ctrl.actor_states["rogue"]["world_x"] = 5.8 * ctrl.PX_PER_KM - 880.0
	ctrl.apply_dm_command({"action": "dm_set_allow_wide_split", "value": false})
	ctrl.presentation.update_camera_for_group(ctrl.main_camera, 1.0, ctrl.actor_states, ctrl.environment, ctrl.progress.direction, false, false, 0.0, "P1.3", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
	ctrl.emit_snapshot()
	await _save_shot("v31_11_separation_warning.png", manifest, {"id": 11, "title": "11. Separación excesiva, cámara adaptativa e indicadores de borde"})

	# 12. Reagrupamiento real caminando
	ctrl.apply_dm_command({"action": "dm_regroup_all"})
	for _i in range(210):
		ctrl.step_individual_gameplay(0.08)
	ctrl.presentation.update_camera_for_group(ctrl.main_camera, 1.0, ctrl.actor_states, ctrl.environment, ctrl.progress.direction, false, false, 0.0, "P1.3", ctrl.environment.world_length_px, -1.0, false, ctrl.TACTICAL_PX_PER_M)
	ctrl.emit_snapshot()
	await _save_shot("v31_12_regrouping.png", manifest, {"id": 12, "title": "12. Reagrupamiento mediante desplazamiento real"})

	# 13, 14 & 16: Movimiento ambiental en P1.2 (misma cámara EXACTA: Calma vs Viento fuerte vs Tormenta)
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 2.46, "clock_seconds": 13 * 3600, "weather": "clear", "default_auto_march": false})
	ctrl.progress.paused = true
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.ui_node.set_hud_visible(false)
	ctrl.apply_dm_command({"action": "dm_set_wind", "value": "calm"})
	await _save_shot("v31_13_env_static_calm.png", manifest, {"id": 13, "title": "13. Movimiento ambiental · Cámara inmóvil en Calma (P1.2)"})

	ctrl.apply_dm_command({"action": "set_weather", "value": "breeze"})
	ctrl.apply_dm_command({"action": "dm_set_wind", "value": "strong"})
	for _i in range(12):
		await process_frame
	await _save_shot("v31_14_env_wind_foliage.png", manifest, {"id": 14, "title": "14. Vegetación con viento fuerte (misma cámara P1.2 · copas flexibles, rocas rígidas)"})

	# 16. Tormenta (misma cámara EXACTA P1.2, cero efecto gelatina)
	ctrl.apply_dm_command({"action": "set_weather", "value": "storm"})
	ctrl.apply_dm_command({"action": "dm_set_wind", "value": "storm"})
	for _i in range(18):
		await process_frame
	await _save_shot("v31_16_storm.png", manifest, {"id": 16, "title": "16. Tormenta costera (misma cámara P1.2 · lluvia 2 planos, rocas rígidas)"})

	# 15. Rocas basálticas y arco costero completamente estáticos en P2.2 bajo viento fuerte
	ctrl.setup_session({"route_id": "P2", "direction": "outbound", "resume_km": 2.72, "clock_seconds": 12 * 3600, "weather": "breeze", "default_auto_march": false})
	ctrl.progress.paused = true
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.ui_node.set_hud_visible(false)
	ctrl.apply_dm_command({"action": "dm_set_wind", "value": "strong"})
	for _i in range(12):
		await process_frame
	await _save_shot("v31_15_env_static_rocks.png", manifest, {"id": 15, "title": "15. Rocas basálticas y arco costero completamente estáticos bajo viento fuerte (P2.2)"})

	# 17. Desplazamiento marítimo (P3 bote compartido + selector asientos jugador)
	ctrl.setup_session({"route_id": "P3", "direction": "outbound", "resume_km": 0.42, "clock_seconds": 15 * 3600, "weather": "breeze", "default_auto_march": true})
	ctrl.ui_node.set_projector_clean_mode(false)
	ctrl.ui_node.set_hud_visible(true)
	ctrl.ui_node.set_player_controls_visible(true)
	for _i in range(16):
		ctrl.step_individual_gameplay(0.05)
	ctrl.emit_snapshot()
	await _save_shot("v31_17_maritime_boat.png", manifest, {"id": 17, "title": "17. Desplazamiento marítimo compartido (P3 · bote único y asientos)"})

	# 18. Llegada al destino / acceso al escenario 2.5D (Pleamar B1)
	ctrl.setup_session({"route_id": "P1", "direction": "outbound", "resume_km": 9.92, "clock_seconds": 16 * 3600, "weather": "clear", "default_auto_march": false})
	ctrl.ui_node.set_projector_clean_mode(true)
	ctrl.ui_node.set_hud_visible(true)
	ctrl.emit_snapshot()
	await _save_shot("v31_18_arrival_destination.png", manifest, {"id": 18, "title": "18. Llegada al destino (Cuevas de Pleamar B1 · enlace a 2.5D)"})

	var abs_dir := ProjectSettings.globalize_path("res://").path_join(OUT_DIR).simplify_path()
	var mf := FileAccess.open(abs_dir.path_join("capture_manifest_v31.json"), FileAccess.WRITE)
	mf.store_string(JSON.stringify({"captures": manifest}, "\t"))
	mf.close()
	print("CAPTURE_V31_COMPLETE count=%d" % manifest.size())
	quit(0)
