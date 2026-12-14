extends RefCounted

var table: Node

func _init(owner: Node) -> void:
	table = owner

func snapshot() -> Dictionary:
	var ui: Node = table.ui
	var scene_ready := is_instance_valid(ui)
	var doors: Array = []
	var exits: Array = []
	var enemies: Array = []
	var requests: Array = []
	var actors: Array = []
	if scene_ready:
		for actor in ui.actors:
			actors.append({"id": actor.id, "name": actor.name, "hp": actor.hp, "max": actor.hp_max})
		for enemy in ui.enemies:
			enemies.append({"id": enemy.id, "name": enemy.name, "revealed": enemy.get("revealed", false)})
		if ui.has_method("get_scene_doors"):
			for door in ui.get_scene_doors():
				doors.append({"id": str(table.active_map.get_path_to(door)), "label": str(door.name), "open": bool(door.get("is_open"))})
		if ui.has_method("get_scene_exits"):
			for exit_node in ui.get_scene_exits():
				exits.append({"id": str(exit_node.get("exit_id")), "label": str(exit_node.get("destination_label")), "locked": bool(exit_node.get("dm_locked"))})
		requests = ui.dm_requests.duplicate(true)
	var maps: Array = []
	for id in table.MAPS:
		maps.append({"id":id, "label":table.MAPS[id][0]})
	var travel: Dictionary = {}
	if table.scene_id == "travel":
		var travel_snapshot: Dictionary = table.get_travel_lan_snapshot()
		travel = {
			"route": travel_snapshot.get("route_name", ""),
			"clock": travel_snapshot.get("clock_hhmm", ""),
			"weather": travel_snapshot.get("weather", {}).get("weather_str", ""),
			"paused": travel_snapshot.get("progress", {}).get("paused", false),
		}
	return {
		"ok": true, "epoch": table.epoch, "scene": table.scene_id, "maps": maps,
		"routes": table.TRAVEL_MENU_ROUTES, "travel": travel,
		"projector": table.is_projector_window_open(), "seats": Array(table.lan.occupied_ids()),
		"party": table.ACTORS, "roll": table.get_pending_roll(), "requests": requests,
		"ready": scene_ready, "actors": actors, "enemies": enemies, "doors": doors, "exits": exits,
		"zones": ui.get_zones_list() if scene_ready else [],
		"weather": ui.get_env_weather() if scene_ready else table.env_weather,
		"clock": ui.clock_seconds if scene_ready else table.clock,
		"running": ui.clock_running if scene_ready else table.clock_running,
		"audio": table.audio_director.get_state(),
	}

func _result(ok: bool, error: String = "Orden no disponible en esta escena") -> Dictionary:
	return {"ok": true} if ok else {"ok": false, "error": error}

func execute(cmd: Dictionary) -> Dictionary:
	var action := str(cmd.get("action", ""))
	var id := str(cmd.get("id", ""))
	var value: Variant = cmd.get("value")
	var ui: Node = table.ui
	var audio: Node = table.audio_director
	match action:
		"audio_channel", "sfx_loop":
			if not value is Dictionary: return _result(false, "Ajustes de audio inválidos")
			for key in value:
				var setting: Variant = value[key]
				if key in ["playing", "loop"] and not setting is bool: return _result(false)
				if key in ["volume", "repeats", "rate"] and not (setting is float or setting is int): return _result(false)
				if key == "asset_id" and not setting is String: return _result(false)
			var changed: Dictionary = audio.set_channel(id, value) if action == "audio_channel" else audio.set_sfx_loop(id, value)
			if changed.get("ok", false): table.remote_audio_version += 1
			return changed
		"audio_preset":
			var changed: Dictionary = audio.apply_preset(id, ui.get_env_weather() if is_instance_valid(ui) else table.env_weather)
			if changed.get("ok", false): table.remote_audio_version += 1
			return changed
		"audio_mute":
			audio.set_muted(value == true)
			table.remote_audio_version += 1
			return _result(true)
		"sfx":
			if id.is_empty() or audio._find_entry(audio.SFX_LIBRARY, id).is_empty(): return _result(false)
			return audio.play_sfx(id, table)
		"map": return _result(table.MAPS.has(id) and table.switch_map(id))
		"route":
			if not table.TRAVEL_MENU_ROUTES.any(func(route): return route.id == id): return _result(false, "Ruta desconocida")
			return _result(table.start_travel_route(id, "return" if value == "return" else "outbound"))
		"projector":
			if value == true: table.open_projector_window()
			else: table.close_projector_window()
			return _result(true)
		"release":
			if not table.ACTORS.has(id): return _result(false)
			table.release_seat(id)
			return _result(true)
		"roll":
			if id.is_empty() or id != str(table.get_pending_roll().get("id", "")): return _result(false, "La solicitud cambió")
			table.resolve_pending_roll(value == true)
			return _result(true)
		"travel":
			if not value is Dictionary or str(value.get("action", "")) not in table.lan.ALLOWED_TRAVEL_DM_ACTIONS:
				return _result(false)
			return table.apply_travel_dm_command(value)
		"lightning":
			return _result(audio._trigger_scene_lightning(table))
	if not is_instance_valid(ui) or int(cmd.get("epoch", -1)) != table.epoch:
		return _result(false, "La escena cambió o todavía se está preparando")
	match action:
		"time":
			if id not in ["dawn", "day", "dusk", "night"]: return _result(false)
			ui.set_env_time(id)
		"weather":
			if id not in ["clear", "rain", "storm", "fog", "snow"]: return _result(false)
			if id == "snow" and not table.scene_id.begins_with("camp-"):
				return _result(false, "La nieve está disponible en los campamentos")
			ui.set_env_weather(id)
			return _result(ui.get_env_weather() == id, "Esta escena no admite ese clima")
		"reduced": ui.set_env_reduced_effects(value == true)
		"clock_run": ui.clock_running = value == true
		"clock_add":
			if not (value is int or value is float) or int(value) not in [600, 3600, 28800]: return _result(false)
			ui.advance_clock_seconds(int(value))
		"clock_set":
			if not (value is int or value is float) or value < 0 or value >= 1440: return _result(false)
			var minute := int(value)
			ui.set_env_time("night" if minute < 360 or minute >= 1260 else ("dusk" if minute >= 1080 else "day"))
			ui.clock_seconds = ui.clock_seconds - posmod(ui.clock_seconds, 86400) + minute * 60
			ui.refresh_all()
		"tide":
			var manager := table.get_node_or_null("/root/MapTransition")
			if table.scene_id != "retiro" or not manager or id not in ["low", "rising", "high"]: return _result(false)
			manager.set_tide_state(id)
		"zone", "party_zone":
			if not ui.get_zones_list().any(func(zone): return str(zone.get("id", "")) == id): return _result(false)
			if action == "zone": ui.focus_zone(id)
			elif ui.has_method("teleport_party_to_zone"): return _result(ui.teleport_party_to_zone(id) > 0)
			else: return _result(false)
		"grid": ui.set_grid_enabled(value == true)
		"camera":
			match id:
				"left": ui.cam_orbit(-1)
				"right": ui.cam_orbit(1)
				"reset": ui.cam_reset()
				"overview": ui.cam_overview_toggle()
				"share":
					if not is_instance_valid(ui.camera) or not "share_camera" in ui.camera: return _result(false)
					table.set_projector_camera_shared(value == true)
				_: return _result(false)
		"door":
			if not ui.has_method("get_scene_doors"): return _result(false)
			for door in ui.get_scene_doors():
				if str(table.active_map.get_path_to(door)) == id:
					door.toggle_door()
					return _result(true)
			return _result(false)
		"exit", "exit_lock":
			var method := "travel_to_exit" if action == "exit" else "toggle_exit_lock"
			return _result(ui.has_method(method) and ui.call(method, id))
		"request":
			if not ui.dm_requests.any(func(item): return str(item.get("id", "")) == id): return _result(false)
			ui.resolve_dm_request(id, value == true)
		"hp", "torch":
			if not table.ACTORS.has(id): return _result(false)
			if action == "hp":
				if not (value is int or value is float) or absf(value) > 100: return _result(false)
				ui.apply_hp_delta(id, int(value))
			else:
				ui.select_player_character(id)
				table._bind_inventory()
				ui.toggle_torch()
		"combat":
			match id:
				"start": ui.start_combat()
				"next": ui.next_combat_turn()
				"end": ui.end_combat()
				_: return _result(false)
		"initiative":
			if not is_instance_valid(ui.combat_controller) or not (value is int or value is float) or absf(value) > 100:
				return _result(false)
			var accepted: bool = ui.combat_controller.rules.submit_initiative(id, int(value))
			ui.refresh_all()
			return _result(accepted)
		"enemy_reveal", "enemy_focus":
			if not ui.enemies.any(func(enemy): return str(enemy.get("id", "")) == id): return _result(false)
			if action == "enemy_reveal": ui.toggle_enemy_revealed(id)
			else: ui.focus_enemy_token(id)
		"retreat":
			var milestones := {"zombies":"toggle_retreat_zombie_reappearance", "dining":"toggle_retreat_dining_gathering", "runara":"toggle_retreat_runara_revelation"}
			if not milestones.has(id) or not ui.has_method(milestones[id]): return _result(false)
			ui.call(milestones[id])
		"camp":
			if not table.scene_id.begins_with("camp-") or not ui.has_method("trigger_camp_activity") or id not in ["fire-toggle", "tend-fire", "short-rest", "long-rest"]: return _result(false)
			ui.trigger_camp_activity(id)
		_: return _result(false, "Orden desconocida")
	return _result(true)
