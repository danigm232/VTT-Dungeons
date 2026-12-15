extends Node
## One library per 3D map. Only the local DM can arm placement.
const Registry = preload("res://characters/registry.gd")
const Catalogue = preload("res://combat/combat_catalogue.gd")
const Kit = preload("res://scripts/vtt_ui_theme.gd")
const Profiles = {"sw-ghoul": "c8-ghoul", "anteros": "anteros-temple", "silverfarben": "aoife"}
var ui: Node
var entries := {}
var search := LineEdit.new()
var choices := OptionButton.new()
var place := Button.new()
var hint: Label
var pending := ""
var serial := 0

func setup(owner_ui: Node, saved: Array) -> void:
	name = "NpcLibrary"
	ui = owner_ui
	var host: Control = ui.dm_hud.enemy_tabs_row.get_parent().get_parent()
	var box := VBoxContainer.new()
	host.add_child(box)
	host.move_child(box, 0)
	search.placeholder_text = "Buscar PNJ o monstruo…"
	search.clear_button_enabled = true
	box.add_child(search)
	var row := HBoxContainer.new()
	box.add_child(row)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.fit_to_longest_item = false
	choices.clip_text = true
	row.add_child(choices)
	Kit.style_button(place, "primary", 5, 8, 4)
	row.add_child(place)
	hint = Kit.make_label("", 14, Kit.COL_GOLD_BRIGHT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	for key in Registry.data().characters:
		if key in ["mia", "mike", "maria"]: continue
		var definition: Dictionary = Registry.character(key)
		if definition.source.kind in ["legacy-profile", "individual-frames"]:
			entries[key] = definition
	search.text_changed.connect(filter)
	search.text_submitted.connect(func(_text): arm())
	choices.item_selected.connect(func(_index): cancel())
	place.pressed.connect(func():
		if pending.is_empty(): arm()
		else: cancel()
	)
	ui.role_changed.connect(func(_role): cancel(); search.clear(); filter(""))
	filter("")
	for record in saved:
		if entries.has(record.key):
			spawn(record.key, record.position, record)

static func fold(value: String) -> String:
	return value.strip_edges().to_lower().replace("á","a").replace("é","e").replace("í","i").replace("ó","o").replace("ú","u").replace("ü","u")

func filter(query: String) -> void:
	choices.clear()
	var term := fold(query)
	for key in entries:
		var label: String = entries[key].name
		if not fold(label + " " + key).contains(term): continue
		choices.add_item(label)
		choices.set_item_metadata(choices.item_count - 1, key)
	choices.disabled = choices.item_count == 0
	place.disabled = choices.disabled
	cancel()
	if choices.disabled:
		hint.text = "Sin coincidencias"
		hint.show()

func arm() -> void:
	if ui.current_role != "dm" or choices.selected < 0: return
	pending = choices.get_item_metadata(choices.selected)
	search.release_focus()
	place.text = "Cancelar"
	hint.text = "Clic en el suelo para colocar · Esc cancela"
	if Catalogue.profile(Profiles.get(pending, pending)).is_empty():
		hint.text += " · Ficha básica"
	hint.show()

func cancel() -> void:
	pending = ""
	place.text = "Colocar"
	hint.hide()

func _input(event: InputEvent) -> void:
	if pending.is_empty() or ui.current_role != "dm": return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index != MOUSE_BUTTON_LEFT or ui.map_interaction._is_pointer_over_blocking_ui(): return
	get_viewport().set_input_as_handled()
	var hit: Dictionary = ui.map_interaction._pick(event.position)
	if hit.is_empty() or hit.collider is CharacterBody3D or hit.normal.y < 0.45:
		hint.text = "Elige una superficie libre · Esc cancela"
		return
	if spawn(pending, hit.position + Vector3.UP * 0.12):
		cancel()
	else:
		hint.text = "No se pudo colocar aquí · Prueba otro punto"

func spawn(key: String, point: Vector3, saved: Dictionary = {}) -> bool:
	if not entries.has(key) or (saved.is_empty() and ui.current_role != "dm"): return false
	# A just-revealed collider may still be disabled until the next physics tick.
	if saved.is_empty():
		for existing in ui.tokens_by_node.values():
			if not is_instance_valid(existing) or not existing.visible: continue
			var offset: Vector3 = existing.global_position - point
			if absf(offset.y) < 0.5 and Vector2(offset.x, offset.z).length() < 0.6:
				return false
	var definition: Dictionary = entries[key]
	var profile := Registry.profile(key)
	if profile.is_empty(): return false
	var source: String = ui.main_ctrl.scene_file_path.get_base_dir().path_join("player_token.tscn")
	var body = load(source).instantiate()
	var number: int = saved.get("number", serial + 1)
	var id := "dm-npc-%d" % number
	body.name = "DmNpc%d" % number
	body.token_name = key
	body.is_npc = true
	body.is_active_player = false
	body.has_carried_light = false
	if "camera" in body: body.camera = ui.camera
	body.char_profile = profile
	body.char_key = definition.source.get("key", key)
	body.target_height = definition.get("heightMeters", body.target_height)
	preload("res://sprites/character_stature.gd").apply(body, body.char_key)
	body.position = ui.main_ctrl.to_local(point)
	body.visible = saved.get("revealed", true)
	body.set_meta("npc_reinforcement_visible", body.visible)
	ui.main_ctrl.add_child(body)
	if saved.is_empty() and not ui.map_interaction.can_place(body, point):
		ui.main_ctrl.remove_child(body)
		body.queue_free()
		return false
	serial = maxi(serial, number)
	body.remove_from_group("party_tokens")
	if not body.visible:
		body.set_physics_process(false)
		if body.collision: body.collision.disabled = true
	var template: String = Profiles.get(key, key)
	var stats := Catalogue.profile(template)
	var actions := Catalogue.actions(template)
	var maximum := int(stats.get("maxHp", 38 if key == "harpy" else 10))
	var actor := {
		"id": id, "node_name": String(body.name), "name": "%s · %d" % [definition.name, number],
		"library_key": key, "number": number, "kind": "enemy", "color": Kit.COL_GOLD,
		"hp": saved.get("hp", maximum), "hp_max": maximum, "ac": stats.get("armorClass", 10),
		"speed": stats.get("speedMeters", 9), "initiative_bonus": stats.get("initiativeBonus", 0),
		"revealed": body.visible, "zone": "Ficha básica · DM" if stats.is_empty() else "Añadido por el DM",
		"traits": stats.get("traits", []).duplicate(), "actions": [], "summary": definition.name
	}
	for action in actions: actor.actions.append(action.label)
	ui.enemies.append(actor)
	ui.tokens_by_node[actor.node_name] = body
	var combat = ui.combat_controller
	combat.rules.register(actor, actions, stats)
	body.set_meta("combat_id", id)
	body.set_meta("combat_controller", combat)
	combat._sync_positions()
	if saved.is_empty():
		ui.selected_enemy_id = id
		ui.map_interaction.selected = body
		ui.refresh_all()
		combat.refresh()
	return true

func snapshot() -> Array:
	var result := []
	for actor in ui.enemies:
		if not actor.has("library_key"): continue
		var body: Node3D = ui.tokens_by_node.get(actor.node_name)
		if is_instance_valid(body):
			result.append({"key": actor.library_key, "number": actor.number, "position": body.global_position,
				"revealed": body.visible, "hp": ui.combat_controller.rules.actors[actor.id].hp})
	return result
