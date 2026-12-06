extends SceneTree

var stage := "before"
var out_dir := ""
var records: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
	out_dir = "res://../../output/dm-player-ui-audit-20261201/" + stage + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	_run.call_deferred()

func frames(count: int = 5) -> void:
	for i in range(count):
		await process_frame

func shot(name: String, note: String = "") -> void:
	await frames(4)
	RenderingServer.force_draw(false)
	await frames(2)
	var abs_path := ProjectSettings.globalize_path(out_dir + name + ".png")
	var img := root.get_texture().get_image()
	img.save_png(abs_path)
	records.append({"file": name + ".png", "width": img.get_width(), "height": img.get_height(), "note": note})
	print("CAPTURE ", stage, "/", name, ".png ", img.get_width(), "x", img.get_height())

func _run() -> void:
	root.size = Vector2i(1600, 900)
	root.content_scale_size = root.size
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	await frames(10)

	var ui = main.find_child("VttRoleUi", true, false)
	if ui == null:
		printerr("VttRoleUi not found")
		quit(1)
		return
	var cam = ui.camera
	if cam:
		cam.persist_preferences = false
		cam.set_process(false)
	ui.clock_running = false
	ui.clock_seconds = 43200
	ui.set_env_time("day")
	ui.set_env_weather("clear")
	ui.select_player_character("mike")
	ui.refresh_all()
	await frames(6)

	# --- DM INTERFACE CAPTURES (1600x900) ---
	ui.set_role("dm")
	await frames(8)
	var hud = ui.dm_hud
	hud._suppress_save = true
	hud.apply_layout_preset("balanced")
	hud.win_collapsed["combat"] = false
	hud._sync_windows()
	hud.drawer_open = false
	hud._rebuild_drawer()
	hud._active_map_tab = ""
	hud._rebuild_map_pop()
	hud.appearance.select_style("obsidian", false)
	await frames(8)
	await shot("dm-01-workspace-obsidian", "Escritorio DM · Obsidiana y latón (1600×900)")

	hud.appearance.select_style("parchment", false)
	await frames(8)
	await shot("dm-02-workspace-parchment", "Escritorio DM · Crónica de pergamino (1600×900)")

	hud.appearance.select_style("astral", false)
	await frames(8)
	await shot("dm-03-workspace-astral", "Escritorio DM · Atlas astral (1600×900)")

	# Back to obsidian for all drawers / popovers / windows
	hud.appearance.select_style("obsidian", false)
	await frames(6)

	for pair in [
		["layout", "dm-04-drawer-layout", "Cajón DM · Mesa y distribución"],
		["climate", "dm-05-drawer-climate", "Cajón DM · Clima y reloj"],
		["audio", "dm-06-drawer-audio", "Cajón DM · Paisaje sonoro"],
		["connection", "dm-07-drawer-connection", "Cajón DM · Conexión y proyector"],
		["settings", "dm-08-drawer-settings", "Cajón DM · Estilo y ajustes"]
	]:
		hud.drawer_open = true
		hud.drawer_tab = pair[0]
		hud._rebuild_drawer()
		await frames(6)
		await shot(pair[1], pair[2])

	hud.drawer_open = false
	hud._rebuild_drawer()
	await frames(4)

	for pair in [
		["scene", "dm-09-map-scene", "Herramientas de mapa · Escena y Zonas"],
		["camera", "dm-10-map-camera", "Herramientas de mapa · Cámara y cuadrícula"],
		["objects", "dm-11-map-objects", "Herramientas de mapa · Objetos y eventos"]
	]:
		hud._active_map_tab = pair[0]
		hud._rebuild_map_pop()
		await frames(6)
		await shot(pair[1], pair[2])

	hud._active_map_tab = ""
	hud._rebuild_map_pop()
	await frames(4)

	# Combat active + expanded combat tools + requests visible
	ui.perform_player_exploration_action({"label": "Inspeccionar cerradura", "detail": "Juego de Manos CD 13", "anim": "interact"})
	ui.start_combat()
	hud.win_visibility["requests"] = true
	hud.win_visibility["combat"] = true
	hud.win_collapsed["combat"] = false
	hud.win_collapsed["requests"] = false
	hud._sync_windows()
	var toggle_tools = hud.root.find_child("DmCombatToolsToggle", true, false)
	var shelf = hud.root.find_child("DmCombatToolShelf", true, false)
	if toggle_tools and shelf and not shelf.visible:
		toggle_tools.pressed.emit()
	ui.refresh_all()
	await frames(8)
	await shot("dm-12-combat-requests", "DM · Combate activo, Gestión del combate y Solicitudes")
	if toggle_tools and shelf and shelf.visible:
		toggle_tools.pressed.emit()
	ui.end_combat()
	await frames(4)

	# State picker modal (Estados de personajes)
	preload("res://characters/state_picker.gd").open(ui.combat_controller)
	hud.appearance.schedule_refresh(true)
	await frames(8)
	await shot("dm-13-state-picker", "DM · Diálogo Aspecto de los estados")
	if ui.combat_controller and ui.combat_controller.dialog:
		ui.combat_controller.dialog.hide()
	await frames(4)

	# Compact DM (1366x768)
	root.size = Vector2i(1366, 768)
	root.content_scale_size = root.size
	hud.apply_layout_preset("balanced")
	hud.appearance.schedule_refresh(true)
	await frames(8)
	await shot("dm-14-1366-compact", "DM · Escritorio compacto (1366×768)")

	# --- PLAYER SETTINGS & MODALS CAPTURES ---
	root.size = Vector2i(1600, 900)
	root.content_scale_size = root.size
	ui.set_role("player")
	await frames(6)
	ui.player_hud.open_modal("settings")
	await frames(6)

	for pair in [
		["wheel", "player-01-settings-wheel", "Configuración Jugador · Rosa y Controles"],
		["display", "player-02-settings-display", "Configuración Jugador · Mapa y HUD"],
		["keys", "player-03-settings-keys", "Configuración Jugador · Mapeo de Teclas"],
		["camera", "player-04-settings-camera", "Configuración Jugador · Cámara"]
	]:
		var tbtn = ui.player_hud.settings_modal.find_child("SettingsTab_" + pair[0], true, false)
		if tbtn and tbtn is Button:
			tbtn.pressed.emit()
		await frames(6)
		await shot(pair[1], pair[2])

	# Player settings at 1366x768
	root.size = Vector2i(1366, 768)
	root.content_scale_size = root.size
	var wheel_btn = ui.player_hud.settings_modal.find_child("SettingsTab_wheel", true, false)
	if wheel_btn and wheel_btn is Button:
		wheel_btn.pressed.emit()
	ui.preferences._layout_key = ""
	ui.preferences._layout_controls()
	await frames(6)
	await shot("player-05-settings-1366", "Configuración Jugador · Compacto (1366×768)")

	# Back to 1600x900 for Join Modal & HP Modal + Identity Menu
	root.size = Vector2i(1600, 900)
	root.content_scale_size = root.size
	ui.player_hud.open_modal("join")
	await frames(6)
	await shot("player-06-join-modal", "Jugador · Ventana Elige tu aventurero")

	ui.player_hud.open_modal("hp")
	await frames(6)
	await shot("player-07-hp-modal", "Jugador · Ventana Puntos de golpe")
	ui.player_hud.close_modals()

	ui.player_hud.identity_menu_open = true
	ui.player_hud.identity_menu.visible = true
	await frames(5)
	await shot("player-08-identity-menu", "Jugador · Menú desplegable de identidad")

	var out_json := ProjectSettings.globalize_path(out_dir + "capture.json")
	var fh := FileAccess.open(out_json, FileAccess.WRITE)
	if fh:
		fh.store_string(JSON.stringify({"stage": stage, "count": records.size(), "records": records}, "\t"))
	print("AUDIT CAPTURE DONE stage=", stage, " count=", records.size())
	main.queue_free()
	await process_frame
	quit(0)
