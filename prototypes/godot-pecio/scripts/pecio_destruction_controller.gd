class_name PecioDestructionController
extends Node3D

# ==============================================================================
# CONTROLADOR INTEGRAL DE DESTRUCCIÓN, FÍSICAS Y FUEGO DE EL PECIO (FASES 2-4)
# - Fase 2: Puertas C4-C7 rompibles (CA/PG), suelos débiles y claraboyas C3
#   fracturables con astillas RigidBody3D y recálculo en vivo de WALKABLE_GRID.
# - Fase 3: Caída física del Palo Mayor (4 direcciones: bow/stern/port/stbd)
#   por gravedad angular real, rotura de obenques/barandillas, creación de
#   pasarela/rampa pisable sobre el tronco caído y recálculo de WALKABLE_GRID.
# - Fase 4: Sistema de fuego y combustión realista (velas, nido C10, puertas,
#   mástil, cubierta seca, fogón C5) con propagación por celdas, extinción por
#   agua (C8/C9) y lluvia/tormenta, marcas de carbonizado y tope de 2 OmniLight3D.
# - Persistencia completa en PecioWorldState + restauración limpia desde DM HUD.
# ==============================================================================

const WreckStructure = preload("res://scripts/wreck_structure.gd")
const PecioDebrisPhysics = preload("res://scripts/pecio_debris_physics.gd")
const PecioDestructionHud = preload("res://scripts/pecio_destruction_hud.gd")
const SfxKit = preload("res://scripts/pecio_sfx_kit.gd")

signal mast_collapsed(fall_dir: String)
signal door_shattered(door_id: String)
signal floor_breached(panel_id: String)
signal fire_state_changed(zone_id: String, burning: bool)
signal action_roll_completed(roll_info: Dictionary)

const MAST_MAX_HP := 60
const MAX_FIRE_LIGHTS := 2
const FIRE_SPREAD_INTERVAL := 6.5

# Nodos inflamables con coordenadas locales en ShipVessel, conectividad y resistencia al agua
const FIRE_ZONES := {
	"mast_base":    {"pos": Vector3(0.35, 0.20, -0.48),  "neighbors": ["sails", "deck_c1_mid"], "exterior": true,  "label": "Base del Palo Mayor"},
	"sails":        {"pos": Vector3(0.35, 9.20, -0.48),  "neighbors": ["mast_base", "c10_nest", "deck_c1_mid"], "exterior": true, "label": "Velamen rasgado"},
	"c10_nest":     {"pos": Vector3(0.35, 15.25, -0.48), "neighbors": ["sails"], "exterior": true,  "label": "Nido de la Arpía (C10)"},
	"deck_c1_mid":  {"pos": Vector3(0.5, 0.10, 1.5),     "neighbors": ["mast_base", "deck_c1_aft", "deck_c1_fore"], "exterior": true, "label": "Cubierta C1 centro"},
	"deck_c1_aft":  {"pos": Vector3(-8.5, 0.10, 0.5),    "neighbors": ["deck_c1_mid", "door:c4-barred-door", "door:c5-door", "deck_c3"], "exterior": true, "label": "Cubierta C1 popa"},
	"deck_c1_fore": {"pos": Vector3(8.5, 0.10, 0.5),     "neighbors": ["deck_c1_mid", "door:c6-door", "door:c7-door", "deck_c2"], "exterior": true, "label": "Cubierta C1 proa"},
	"deck_c2":      {"pos": Vector3(19.5, 3.08, 0.0),    "neighbors": ["deck_c1_fore"], "exterior": true, "label": "Castillo de Proa C2"},
	"deck_c3":      {"pos": Vector3(-19.5, 3.08, 0.0),   "neighbors": ["deck_c1_aft"], "exterior": true, "label": "Alcázar de Popa C3"},
	"door:c4-barred-door": {"pos": Vector3(-13.5, 0.85, -1.8), "neighbors": ["deck_c1_aft"], "exterior": true, "label": "Puerta C4"},
	"door:c5-door":        {"pos": Vector3(-13.5, 0.85,  5.2), "neighbors": ["deck_c1_aft"], "exterior": true, "label": "Puerta C5"},
	"door:c6-door":        {"pos": Vector3( 13.5, 0.85, -1.8), "neighbors": ["deck_c1_fore"], "exterior": true, "label": "Puerta C6"},
	"door:c7-door":        {"pos": Vector3( 13.5, 0.85,  5.2), "neighbors": ["deck_c1_fore"], "exterior": true, "label": "Puerta C7"},
}

var ship_vessel: Node3D
var debris_pool: PecioDebrisPhysics
var _sfx_player: AudioStreamPlayer
var _fire_root: Node3D
var _fallen_mast_bridge_body: StaticBody3D
var _c10_orig_parents: Dictionary = {}
var _c10_orig_transforms: Dictionary = {}
var _hud: PecioDestructionHud
var _target_ring: MeshInstance3D
var _target_ring_mat: StandardMaterial3D
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _hud_poll_timer: float = 0.0
var _shroud_hits := {"port": 0, "stbd": 0}
var _weak_plank_hits: Dictionary = {}
var _last_roll_info: Dictionary = {}
var _aim_context: Dictionary = {}

# Estado de Fase 3 (Palo Mayor)
var mast_hp: int = MAST_MAX_HP
var mast_state: String = "intact" # "intact" | "cracked" | "falling" | "fallen"
var mast_fall_dir: String = ""    # "bow" | "stern" | "port" | "stbd"
var shrouds_port_cut: bool = false
var shrouds_stbd_cut: bool = false
var _fall_angle: float = 0.0
var _fall_omega: float = 0.0
var _fall_target_angle: float = 1.42
var _fall_axis: Vector3 = Vector3(0.0, 0.0, -1.0)
var _fall_bounces: int = 0
var _fall_shrouds_snapped: bool = false
var _fall_impacted: bool = false

# Estado de Fase 4 (Fuego)
var active_fires: Dictionary = {} # zone_id -> Dictionary{node, light, scorch, age, spread_timer, rain_timer, burn_dps_timer}
var sail_burn_progress: float = 0.0
var stove_is_lit: bool = false
var _fire_time: float = 0.0
static var _fire_particle_tex: ImageTexture = null

func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "DestructionSfx"
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)
	call_deferred("_post_ready_bind")

func _post_ready_bind() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	ship_vessel = root.find_child("ShipVessel", true, false) as Node3D
	if not ship_vessel:
		return
	debris_pool = ship_vessel.find_child("DestructionDebris", false, false) as PecioDebrisPhysics
	if not debris_pool:
		debris_pool = PecioDebrisPhysics.new()
		debris_pool.name = "DestructionDebris"
		ship_vessel.add_child(debris_pool)
	_fire_root = ship_vessel.find_child("ShipFireRoot", false, false) as Node3D
	if not _fire_root:
		_fire_root = Node3D.new()
		_fire_root.name = "ShipFireRoot"
		ship_vessel.add_child(_fire_root)
	_hud = get_node_or_null("PecioDestructionHud") as PecioDestructionHud
	if not _hud:
		_hud = PecioDestructionHud.new()
		add_child(_hud)
	_ensure_target_ring()
	_sync_from_world_state()

func _ensure_target_ring() -> void:
	if is_instance_valid(_target_ring) or not is_instance_valid(ship_vessel):
		return
	var tor := TorusMesh.new()
	tor.inner_radius = 0.88
	tor.outer_radius = 1.02
	tor.rings = 24
	tor.ring_segments = 8
	_target_ring_mat = StandardMaterial3D.new()
	_target_ring_mat.albedo_color = Color(0.95, 0.78, 0.34, 0.72)
	_target_ring_mat.emission_enabled = true
	_target_ring_mat.emission = Color(0.95, 0.68, 0.24)
	_target_ring_mat.emission_energy_multiplier = 1.4
	_target_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_target_ring = MeshInstance3D.new()
	_target_ring.name = "DestructionTargetRing"
	_target_ring.mesh = tor
	_target_ring.material_override = _target_ring_mat
	_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_ring.visible = false
	ship_vessel.add_child(_target_ring)

func _trigger_camera_shake(strength: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 0.55))

func _spawn_impact_vfx(local_pos: Vector3, tint: Color, ring_radius: float = 1.25, is_glass: bool = false) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_fire_root):
		return
	var fx_root := Node3D.new()
	fx_root.position = local_pos
	_fire_root.add_child(fx_root)

	# 1. Onda expansiva sutil (anillo que se abre y desvanece)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.34
	tm.rings = 18
	tm.ring_segments = 6
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(tint.r, tint.g, tint.b, 0.78)
	rmat.emission_enabled = true
	rmat.emission = tint
	rmat.emission_energy_multiplier = 1.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_root.add_child(ring)

	# 2. Nube rápida de serrín/polvo o destellos de cristal (12 partículas one-shot)
	var gp := GPUParticles3D.new()
	gp.amount = 12
	gp.lifetime = 0.65
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 75.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.2 if not is_glass else 4.4
	pm.gravity = Vector3(0.0, -4.5 if not is_glass else -6.5, 0.0)
	pm.scale_min = 0.35
	pm.scale_max = 0.95
	pm.color = Color(0.84, 0.72, 0.54, 0.65) if not is_glass else Color(0.75, 0.92, 1.0, 0.85)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42) if not is_glass else Vector2(0.22, 0.22)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = _get_fire_tex()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dmat.vertex_color_use_as_albedo = true
	dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = dmat
	gp.draw_pass_1 = qm
	gp.emitting = true
	fx_root.add_child(gp)

	var tw := fx_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(ring_radius * 2.4, 1.0, ring_radius * 2.4), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_interval(0.55)
	tw.chain().tween_callback(fx_root.queue_free)

func _spawn_steam_puff(local_pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_fire_root):
		return
	var gp := GPUParticles3D.new()
	gp.position = local_pos + Vector3(0.0, 0.4, 0.0)
	gp.amount = 14
	gp.lifetime = 1.1
	gp.one_shot = true
	gp.explosiveness = 0.65
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.45
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 45.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.15, 1.2, 0.0)
	pm.scale_min = 0.8
	pm.scale_max = 1.8
	pm.color = Color(0.82, 0.88, 0.92, 0.48)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.85, 0.85)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _get_fire_tex()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = smat
	gp.draw_pass_1 = qm
	gp.emitting = true
	_fire_root.add_child(gp)
	var tw := gp.create_tween()
	tw.tween_interval(1.35)
	tw.tween_callback(gp.queue_free)

func _get_world_state() -> Node:
	return null

func _ws():
	if not is_inside_tree():
		return null
	var ui := get_tree().root.find_child("VttRoleUi", true, false)
	if ui and "world_state" in ui:
		return ui.world_state
	return null

func _notify(msg: String) -> void:
	if not is_inside_tree():
		return
	var inv := get_tree().root.find_child("InventoryManager", true, false)
	if inv and inv.has_method("show_notification"):
		inv.show_notification(msg)

func _play_creak_or_crash(pitch: float = 0.82) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(_sfx_player):
		return
	_sfx_player.stream = SfxKit.make_wood_creak()
	_sfx_player.pitch_scale = pitch
	_sfx_player.play()

func _sync_from_world_state() -> void:
	var ws = _ws()
	if not ws:
		return
	# Restaurar estado persistente de puertas rotas, claraboyas, fogón, obenques, mástil y fuegos
	for did in ws.destroyed_doors.keys():
		if bool(ws.destroyed_doors[did]):
			var d := _find_door_by_id(str(did))
			if d and not d.is_destroyed:
				d.set_destroyed(true)
	for pid in ws.destroyed_props.keys():
		if bool(ws.destroyed_props[pid]):
			_apply_prop_broken_visual(str(pid), true)
	if bool(ws.shrouds_cut.get("port", false)):
		cut_shrouds("port", true)
	if bool(ws.shrouds_cut.get("stbd", false)):
		cut_shrouds("stbd", true)
	if ws.stove_lit:
		set_galley_stove_lit(true, true)
	if ws.mast_state == "fallen" and not str(ws.mast_fall_dir).is_empty():
		collapse_mast(str(ws.mast_fall_dir), true)
	for fz in ws.burned_zones.keys():
		if bool(ws.burned_zones[fz]):
			ignite_target(str(fz), true)

# ==============================================================================
# FASE 2 · DESTRUCCIÓN DE PUERTAS, SUELOS, CLARABOYAS Y PROPS
# ==============================================================================
func _find_door_by_id(door_id: String) -> InteractiveDoor:
	if not is_inside_tree():
		return null
	for n in get_tree().root.find_children("Door*", "Node3D", true, false):
		if n is InteractiveDoor and (n as InteractiveDoor).door_id == door_id:
			return n as InteractiveDoor
	return null

func damage_door(door_id: String, amount: int, damage_type: String = "bludgeoning") -> Dictionary:
	var door := _find_door_by_id(door_id)
	if not door:
		return {"ok": false, "reason": "door_not_found"}
	var res: Dictionary = door.apply_damage(amount, damage_type)
	var impulse := Vector3(door.swing_side * 1.2, 0.45, 0.0)
	if debris_pool:
		debris_pool.spawn_splinter_burst(door.position + Vector3(0.0, 1.0, 0.0), 7 if bool(res["newly_destroyed"]) else 3, impulse, 4.2 if bool(res["newly_destroyed"]) else 2.2, "#6c5238", 1.0)
	_play_creak_or_crash(0.68 if bool(res["newly_destroyed"]) else 1.08)
	if bool(res["newly_destroyed"]):
		var ws = _ws()
		if ws:
			ws.destroyed_doors[door_id] = true
			if door_id == "c4-barred-door":
				ws.c4_door_unbarred = true
				ws.c4_zombies_alerted = true
			ws.save_state()
		_notify("💥 ¡%s hecha astillas! El paso queda despejado." % door.door_title)
		emit_signal("door_shattered", door_id)
		_schedule_grid_rebuild()
	else:
		_notify("🪓 %s dañada (%d/%d PG)." % [door.door_title, int(res["hp"]), door.max_hp])
	return {"ok": true, "destroyed": bool(res["destroyed"]), "hp": int(res["hp"])}

func destroy_door(door_id: String, silent: bool = false) -> bool:
	var door := _find_door_by_id(door_id)
	if not door:
		return false
	if silent:
		door.set_destroyed(true)
		var ws = _ws()
		if ws:
			ws.destroyed_doors[door_id] = true
			ws.save_state()
		_schedule_grid_rebuild()
		return true
	var r := damage_door(door_id, door.max_hp * 2, "bludgeoning")
	return bool(r.get("destroyed", false))

func break_floor_panel(panel_id: String, silent: bool = false) -> bool:
	if not is_inside_tree():
		return false
	# 1. Trampas de tablones débiles en C1 (WeakPlankTrap)
	for node in get_tree().get_nodes_in_group("destructible_floors"):
		if node is WeakPlankTrap and (node as WeakPlankTrap).trap_id == panel_id:
			var trap := node as WeakPlankTrap
			if trap.is_broken:
				return true
			trap.break_without_actor()
			if not silent:
				if debris_pool:
					debris_pool.spawn_splinter_burst(trap.position + Vector3(0.0, 0.08, 0.0), 7, Vector3(0.0, -1.2, 0.0), 3.4, "#5c4630", 1.1)
				_play_creak_or_crash(0.62)
				_notify("🕳 ¡Tablones de cubierta C1 destrozados (%s)! Se abre caída directa y luz hacia la sentina C8." % panel_id)
			emit_signal("floor_breached", panel_id)
			_schedule_grid_rebuild()
			return true

	# 2. Claraboyas de C3 (Skylight_C3_Port / Skylight_C3_Stbd)
	if panel_id in ["Skylight_C3_Port", "Skylight_C3_Stbd"]:
		var ok := _apply_prop_broken_visual(panel_id, true)
		if ok:
			var ws = _ws()
			if ws:
				ws.destroyed_props[panel_id] = true
				ws.save_state()
			if not silent:
				var sky_n := get_tree().root.find_child(panel_id, true, false) as Node3D
				if sky_n and debris_pool:
					var lp := ship_vessel.to_local(sky_n.global_position) if ship_vessel else sky_n.position
					debris_pool.spawn_splinter_burst(lp + Vector3(0.0, 0.15, 0.0), 8, Vector3(0.0, -1.0, 0.0), 3.8, "#8ab8c4", 0.9, true)
				_play_creak_or_crash(1.35)
				_notify("💥 ¡Claraboya %s fracturada! Entra luz directa hacia los camarotes inferiores." % panel_id)
			emit_signal("floor_breached", panel_id)
			return true
	return false

func _apply_prop_broken_visual(prop_name: String, broken: bool) -> bool:
	if not is_inside_tree():
		return false
	var target := get_tree().root.find_child(prop_name, true, false) as Node3D
	if not target:
		return false
	if prop_name.begins_with("Skylight_C3_"):
		for ch in target.get_children():
			if ch is MeshInstance3D and not ("Frame" in ch.name):
				ch.visible = not broken
		# Al romper una claraboya de C3, se refuerza ligeramente la luz natural del camarote inferior (C4/C5)
		var cabin_l_name := "C4_InteriorFill" if "Port" in prop_name else "C5_InteriorFill"
		var l := get_tree().root.find_child(cabin_l_name, true, false) as OmniLight3D
		if l:
			l.light_energy = 3.85 if broken else (2.95 if "Port" in prop_name else 3.10)
		return true
	# Otros props destruibles (ej. NavalBallista_C2, barriles/cajas)
	target.visible = not broken
	for col in target.find_children("*", "CollisionShape3D", true, false):
		(col as CollisionShape3D).set_deferred("disabled", broken)
	return true

# ==============================================================================
# FASE 3 · CAÍDA FÍSICA DEL PALO MAYOR (MODIFICACIÓN REAL DEL MAPA Y WALKABLE_GRID)
# ==============================================================================
func cut_shrouds(side: String, silent: bool = false) -> bool:
	if side not in ["port", "stbd"] or not is_inside_tree():
		return false
	var node_name := "Shrouds_Port" if side == "port" else "Shrouds_Stbd"
	var grp := get_tree().root.find_child(node_name, true, false) as Node3D
	if side == "port":
		shrouds_port_cut = true
	else:
		shrouds_stbd_cut = true
	if grp:
		grp.visible = false
	var ws = _ws()
	if ws:
		ws.shrouds_cut[side] = true
		ws.save_state()
	if not silent:
		if debris_pool:
			var sz := -9.5 if side == "port" else 9.5
			debris_pool.spawn_splinter_burst(Vector3(-0.4, 2.2, sz), 5, Vector3(0.0, 1.0, -signf(sz)), 3.2, "#6c5a3e", 0.75)
		_play_creak_or_crash(1.42)
		var lean_dir := "estribor" if side == "port" else "babor"
		_notify("⚔ Obenques de %s cortados: la tensión inclina el Palo Mayor hacia %s." % ["babor" if side == "port" else "estribor", lean_dir])
		# Inclinar ligeramente el palo por tensión asimétrica si sigue en pie
		var pivot := _get_mast_pivot()
		if pivot and mast_state in ["intact", "cracked"]:
			var lean_x := 4.5 if (shrouds_port_cut and not shrouds_stbd_cut) else (-4.5 if (shrouds_stbd_cut and not shrouds_port_cut) else 0.0)
			pivot.rotation_degrees.x = lean_x
		if shrouds_port_cut and shrouds_stbd_cut and mast_hp <= int(MAST_MAX_HP * 0.5):
			collapse_mast("stbd")
	return true

func damage_mast(amount: int, damage_type: String = "slashing", preferred_dir: String = "") -> Dictionary:
	if mast_state in ["falling", "fallen"]:
		return {"state": mast_state, "hp": 0}
	var mult := 1.4 if damage_type in ["fire", "slashing", "bludgeoning"] else 1.0
	var dmg := maxi(1, int(round(float(amount) * mult)))
	mast_hp = maxi(0, mast_hp - dmg)
	if debris_pool:
		debris_pool.spawn_splinter_burst(Vector3(0.35, 0.75, -0.48), 5, Vector3(0.0, 0.8, 0.6), 3.4, "#5d4832", 0.95)
	_play_creak_or_crash(0.75)
	if mast_hp <= int(MAST_MAX_HP * 0.5) and mast_state == "intact":
		mast_state = "cracked"
		var pivot := _get_mast_pivot()
		if pivot:
			pivot.rotation_degrees.z = -4.5
		var ws = _ws()
		if ws:
			ws.mast_state = "cracked"
			ws.save_state()
		_notify("⚠ ¡El Palo Mayor cruje peligrosamente (%d/%d PG)! Un golpe más o fuego lo derribará." % [mast_hp, MAST_MAX_HP])
	if mast_hp <= 0:
		var dir := preferred_dir
		if dir.is_empty():
			if shrouds_port_cut and not shrouds_stbd_cut:
				dir = "stbd"
			elif shrouds_stbd_cut and not shrouds_port_cut:
				dir = "port"
			else:
				dir = "bow"
		collapse_mast(dir, false)
	return {"state": mast_state, "hp": mast_hp, "fall_dir": mast_fall_dir}

func _get_mast_pivot() -> Node3D:
	if not is_inside_tree():
		return null
	return get_tree().root.find_child("MastFallPivot", true, false) as Node3D

func collapse_mast(fall_dir: String = "bow", instant: bool = false) -> bool:
	if fall_dir not in ["bow", "stern", "port", "stbd"]:
		fall_dir = "bow"
	if mast_state == "falling":
		return false
	var pivot := _get_mast_pivot()
	if not pivot:
		return false

	mast_fall_dir = fall_dir
	mast_hp = 0
	_fall_bounces = 0
	_fall_shrouds_snapped = false
	_fall_impacted = false

	# Eje de rotación físico y ángulo objetivo según topografía real del barco (C2/C3 a +3.0 m vs bordas a +0.85 m)
	match fall_dir:
		"bow":
			_fall_axis = Vector3(0.0, 0.0, -1.0) # Inclina +Y hacia +X (proa / castillo C2)
			_fall_target_angle = deg_to_rad(78.5)
		"stern":
			_fall_axis = Vector3(0.0, 0.0, 1.0)  # Inclina +Y hacia -X (popa / alcázar C3)
			_fall_target_angle = deg_to_rad(78.5)
		"stbd":
			_fall_axis = Vector3(1.0, 0.0, 0.0)  # Inclina +Y hacia +Z (estribor / mar y bote)
			_fall_target_angle = deg_to_rad(86.5)
		"port":
			_fall_axis = Vector3(-1.0, 0.0, 0.0) # Inclina +Y hacia -Z (babor / costillas y arrecife)
			_fall_target_angle = deg_to_rad(86.5)

	# Revelar muñón astillado en cubierta, acoplar Nido C10 al pivote y desactivar escalera vertical P10 a la cofa
	pivot.basis = Basis.IDENTITY
	_attach_c10_to_mast_pivot(true)
	var stump := get_tree().root.find_child("MainMastBrokenStump", true, false) as Node3D
	if stump:
		stump.visible = true
	var ladder_mesh := get_tree().root.find_child("CrowsNestRopeLadder", true, false) as Node3D
	if ladder_mesh:
		ladder_mesh.visible = false
	for trans_name in ["LadderCofa", "CofaExit"]:
		var tn := get_tree().root.find_child(trans_name, true, false) as Node3D
		if tn:
			tn.visible = false
			tn.set_process(false)

	if instant or DisplayServer.get_name() == "headless":
		_snap_all_shrouds_for_fall()
		pivot.basis = Basis(_fall_axis, _fall_target_angle)
		_fall_angle = _fall_target_angle
		_finish_mast_impact(instant)
		return true

	mast_state = "falling"
	_fall_angle = 0.04
	_fall_omega = 0.18
	_play_creak_or_crash(0.55)
	_notify("🌲💥 ¡EL PALO MAYOR SE DESPLOMA hacia %s!" % _dir_label_es(fall_dir))
	return true

func _dir_label_es(d: String) -> String:
	match d:
		"bow": return "Proa (Castillo C2)"
		"stern": return "Popa (Alcázar C3)"
		"stbd": return "Estribor (Mar / Bote)"
		"port": return "Babor (Costillas / Arrecife)"
		_: return d

func _attach_c10_to_mast_pivot(attach: bool) -> void:
	if not is_inside_tree():
		return
	var pivot := _get_mast_pivot()
	if not pivot:
		return
	for nm in ["Zone_C10_CrowsNest", "PickupGemsCofa"]:
		var n := get_tree().root.find_child(nm, true, false) as Node3D
		if not n:
			continue
		if attach:
			if n.get_parent() != pivot:
				_c10_orig_parents[nm] = n.get_parent()
				_c10_orig_transforms[nm] = n.transform
				n.reparent(pivot, true)
		else:
			if _c10_orig_parents.has(nm) and is_instance_valid(_c10_orig_parents[nm]):
				var orig_p: Node = _c10_orig_parents[nm]
				if n.get_parent() != orig_p:
					n.reparent(orig_p, false)
				if _c10_orig_transforms.has(nm):
					n.transform = _c10_orig_transforms[nm]

func _snap_all_shrouds_for_fall() -> void:
	if _fall_shrouds_snapped or not is_inside_tree():
		return
	_fall_shrouds_snapped = true
	shrouds_port_cut = true
	shrouds_stbd_cut = true
	for sn in ["Shrouds_Port", "Shrouds_Stbd"]:
		var g := get_tree().root.find_child(sn, true, false) as Node3D
		if g:
			g.visible = false

func _finish_mast_impact(silent: bool = false) -> void:
	if _fall_impacted:
		return
	_fall_impacted = true
	mast_state = "fallen"

	# 1. Consecuencias físicas sobre la estructura del barco según la dirección de caída
	match mast_fall_dir:
		"bow":
			var brow := get_tree().root.find_child("C2_BrowBalustrade", true, false) as Node3D
			if brow: brow.visible = false
			break_floor_panel("c1_weak_plank_2", true)
		"stern":
			var brow := get_tree().root.find_child("C3_BrowBalustrade", true, false) as Node3D
			if brow: brow.visible = false
			break_floor_panel("c1_weak_plank_1", true)
			var ws_a = _ws()
			if ws_a:
				ws_a.c4_zombies_alerted = true
		"stbd":
			var bul := get_tree().root.find_child("Bulwark_Waist_Front", true, false) as Node3D
			if bul: bul.visible = false
			break_floor_panel("c1_weak_plank_3", true)
		"port":
			var bul := get_tree().root.find_child("Bulwark_Waist_Port", true, false) as Node3D
			if bul: bul.visible = false
			break_floor_panel("c1_weak_plank_4", true)

	# 2. Colisionador pisable del tronco caído (rampa transitable C1->C2, C1->C3 o pasarela al mar)
	_build_fallen_mast_walkable_bridge(mast_fall_dir)

	# 3. Estallido físico de astillas RigidBody3D en la zona de impacto
	if not silent and debris_pool:
		var impact_pt := _mast_impact_point_local(mast_fall_dir)
		debris_pool.spawn_splinter_burst(impact_pt, 14, Vector3(0.0, 1.0, 0.0), 5.2, "#5b452f", 1.35)
		_play_creak_or_crash(0.45)
		_notify("💥 ¡El Palo Mayor ha caído hacia %s! El mapa del barco y la rejilla táctica se han actualizado." % _dir_label_es(mast_fall_dir))

	# 4. Persistencia + recálculo en vivo de WALKABLE_GRID
	var ws = _ws()
	if ws:
		ws.mast_state = "fallen"
		ws.mast_fall_dir = mast_fall_dir
		ws.shrouds_cut["port"] = true
		ws.shrouds_cut["stbd"] = true
		ws.save_state()
	emit_signal("mast_collapsed", mast_fall_dir)
	_schedule_grid_rebuild()

func _mast_impact_point_local(dir: String) -> Vector3:
	match dir:
		"bow": return Vector3(13.2, 2.85, -0.48)
		"stern": return Vector3(-12.8, 2.85, -0.48)
		"stbd": return Vector3(0.35, 0.75, 10.6)
		"port": return Vector3(0.35, 0.75, -10.8)
		_: return Vector3(0.35, 0.5, -0.48)

func _build_fallen_mast_walkable_bridge(dir: String) -> void:
	if not is_instance_valid(ship_vessel):
		return
	if is_instance_valid(_fallen_mast_bridge_body):
		_fallen_mast_bridge_body.queue_free()
		_fallen_mast_bridge_body = null
	var sb := StaticBody3D.new()
	sb.name = "FallenMastBridgeCol"
	ship_vessel.add_child(sb)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	var p0 := Vector3(0.35, 0.52, -0.48)
	var p1 := _mast_impact_point_local(dir)
	var span := p0.distance_to(p1)
	if dir in ["bow", "stern"]:
		bx.size = Vector3(span, 0.48, 1.35)
		cs.shape = bx
		cs.position = (p0 + p1) * 0.5
		var pitch := atan2(p1.y - p0.y, absf(p1.x - p0.x))
		cs.rotation.z = pitch if dir == "bow" else -pitch
	else:
		bx.size = Vector3(1.35, 0.48, span)
		cs.shape = bx
		cs.position = (p0 + p1) * 0.5
		var roll := atan2(p1.y - p0.y, absf(p1.z - p0.z))
		cs.rotation.x = -roll if dir == "stbd" else roll
	sb.add_child(cs)
	_fallen_mast_bridge_body = sb

func _build_fallen_mast_grid_cells() -> Array:
	if mast_state != "fallen" or mast_fall_dir.is_empty():
		return []
	var cells: Array = []
	var p0 := Vector3(0.35, 0.78, -0.48)
	var p1 := _mast_impact_point_local(mast_fall_dir) + Vector3(0.0, 0.25, 0.0)
	var steps := 8
	var hw := 0.68
	for i in range(steps):
		var a := float(i) / float(steps)
		var b := float(i + 1) / float(steps)
		var q0 := p0.lerp(p1, a)
		var q1 := p0.lerp(p1, b)
		if mast_fall_dir in ["bow", "stern"]:
			cells.append({
				"corners": [
					Vector3(q0.x, q0.y, q0.z - hw), Vector3(q1.x, q1.y, q1.z - hw),
					Vector3(q1.x, q1.y, q1.z + hw), Vector3(q0.x, q0.y, q0.z + hw),
				],
				"material": "wood",
			})
		else:
			cells.append({
				"corners": [
					Vector3(q0.x - hw, q0.y, q0.z), Vector3(q0.x + hw, q0.y, q0.z),
					Vector3(q1.x + hw, q1.y, q1.z), Vector3(q1.x - hw, q1.y, q1.z),
				],
				"material": "wood",
			})
	return cells

func _schedule_grid_rebuild() -> void:
	if not is_inside_tree():
		return
	var grid := get_tree().root.find_child("TacticalGrid", true, false)
	if not grid or not grid.has_method("rebuild_dynamic_map"):
		return
	var holes: Array = []
	for node in get_tree().get_nodes_in_group("destructible_floors"):
		if node is WeakPlankTrap and (node as WeakPlankTrap).is_broken:
			holes.append({"pos": (node as WeakPlankTrap).position, "radius": 0.92})
	var extra := _build_fallen_mast_grid_cells()
	grid.call("rebuild_dynamic_map", extra, holes)

# ==============================================================================
# FASE 4 · SISTEMA DE FUEGO, COMBUSTIÓN Y PROPAGACIÓN REALISTA (MX350 SAFE)
# ==============================================================================
static func _get_fire_tex() -> ImageTexture:
	if _fire_particle_tex != null:
		return _fire_particle_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - smoothstep(0.0, 1.0, d), 0.0, 1.0), 1.65)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	img.generate_mipmaps()
	_fire_particle_tex = ImageTexture.create_from_image(img)
	return _fire_particle_tex

func set_galley_stove_lit(lit: bool, silent: bool = false) -> bool:
	if not is_inside_tree():
		return false
	stove_is_lit = lit
	var ember := get_tree().root.find_child("GalleyStoveEmberBed", true, false) as MeshInstance3D
	if ember and ember.material_override is StandardMaterial3D:
		var m := ember.material_override as StandardMaterial3D
		m.emission_enabled = lit
		m.albedo_color = Color("#5a1c08") if lit else Color("#1e1a18")
	var sl := get_tree().root.find_child("GalleyStoveFireLight", true, false) as OmniLight3D
	if sl:
		sl.light_energy = 2.6 if lit else 0.0
	var ws = _ws()
	if ws:
		ws.stove_lit = lit
		ws.save_state()
	if not silent:
		_notify("🔥 Fogón de la cocina C5 %s." % ("encendido (brasas vivas)" if lit else "apagado"))
	emit_signal("fire_state_changed", "c5_stove", lit)
	return true

func ignite_target(zone_id: String, silent: bool = false) -> bool:
	if zone_id == "c5_stove":
		return set_galley_stove_lit(true, silent)
	if zone_id in ["c8_bilge", "c9_hold"]:
		if not silent:
			_notify("💧 La madera está empapada/sumergida: el fuego no puede prender aquí.")
		return false
	if not FIRE_ZONES.has(zone_id):
		return false
	if active_fires.has(zone_id):
		return true
	if not is_instance_valid(_fire_root):
		_post_ready_bind()
	if not is_instance_valid(_fire_root):
		return false

	# Comprobar clima exterior en tormenta/lluvia fuerte
	var cfg: Dictionary = FIRE_ZONES[zone_id]
	var env := get_tree().root.find_child("ShipEnvironment", true, false)
	var wx: String = str(env.get("weather")) if env else "clear"
	if bool(cfg["exterior"]) and wx == "storm" and not silent:
		_notify("🌧 La tormenta impide que prenda el fuego en %s." % str(cfg["label"]))
		return false

	var local_pos: Vector3 = cfg["pos"]
	var fire_node := Node3D.new()
	fire_node.name = "FireZone_" + zone_id.replace(":", "_")
	fire_node.position = WreckStructure.get_world_pos(local_pos.x, local_pos.y, local_pos.z) if local_pos.y < 4.0 else local_pos
	_fire_root.add_child(fire_node)

	# 1. Marca de carbonizado en el suelo/superficie (0 texturas pesadas)
	var scorch := MeshInstance3D.new()
	var spl := PlaneMesh.new()
	spl.size = Vector2(2.1, 2.1)
	scorch.mesh = spl
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _get_fire_tex()
	smat.albedo_color = Color(0.05, 0.04, 0.03, 0.72)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.96
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	scorch.material_override = smat
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scorch.position = Vector3(0.0, 0.035, 0.0)
	fire_node.add_child(scorch)

	# 2. Partículas multicapa de llamas (mezcla normal para conservar color vivo de día), humo carbón y brasas
	var gp := GPUParticles3D.new()
	gp.name = "FireFlames"
	gp.amount = 22
	gp.lifetime = 0.85
	gp.preprocess = 0.5
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.68, 0.18, 0.68) if zone_id != "sails" else Vector3(0.55, 1.8, 3.0)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.85
	pm.initial_velocity_max = 1.75
	pm.gravity = Vector3(0.22, 1.6, 0.0)
	pm.scale_min = 0.50
	pm.scale_max = 1.10
	var f_grad := Gradient.new()
	f_grad.set_color(0, Color(1.0, 0.88, 0.26, 0.96))
	f_grad.add_point(0.32, Color(1.0, 0.42, 0.07, 0.94))
	f_grad.add_point(0.72, Color(0.72, 0.12, 0.02, 0.68))
	f_grad.set_color(1, Color(0.22, 0.04, 0.02, 0.0))
	var f_ramp := GradientTexture1D.new()
	f_ramp.gradient = f_grad
	pm.color_ramp = f_ramp
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.76, 1.06)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_texture = _get_fire_tex()
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fmat.vertex_color_use_as_albedo = true
	fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = fmat
	gp.draw_pass_1 = qm
	fire_node.add_child(gp)

	# 2b. Columna de humo carbón denso ascendente (legible a plena luz del día)
	var smoke := GPUParticles3D.new()
	smoke.name = "FireSmoke"
	smoke.amount = 14
	smoke.lifetime = 2.8
	smoke.preprocess = 1.0
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(0.45, 0.25, 0.45) if zone_id != "sails" else Vector3(0.45, 1.4, 2.2)
	spm.direction = Vector3(0.22, 1.0, 0.10)
	spm.spread = 16.0
	spm.initial_velocity_min = 0.85
	spm.initial_velocity_max = 1.45
	spm.gravity = Vector3(0.32, 0.55, 0.12)
	spm.scale_min = 1.05
	spm.scale_max = 2.40
	var s_grad := Gradient.new()
	s_grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	s_grad.add_point(0.22, Color(1.0, 1.0, 1.0, 0.72))
	s_grad.add_point(0.68, Color(1.0, 1.0, 1.0, 0.36))
	s_grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var s_ramp := GradientTexture1D.new()
	s_ramp.gradient = s_grad
	spm.color_ramp = s_ramp
	smoke.process_material = spm
	var sqm := QuadMesh.new()
	sqm.size = Vector2(1.25, 1.25)
	var skmat := StandardMaterial3D.new()
	skmat.albedo_texture = _get_fire_tex()
	skmat.albedo_color = Color(0.09, 0.08, 0.075, 1.0)
	skmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skmat.vertex_color_use_as_albedo = true
	skmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sqm.material = skmat
	smoke.draw_pass_1 = sqm
	smoke.position = Vector3(0.0, 0.90, 0.0)
	fire_node.add_child(smoke)

	# 2c. Brasas vivas flotando con la brisa marina
	var embers := GPUParticles3D.new()
	embers.name = "FireEmbers"
	embers.amount = 10
	embers.lifetime = 1.7
	embers.preprocess = 0.6
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var epm := ParticleProcessMaterial.new()
	epm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	epm.emission_box_extents = Vector3(0.65, 0.35, 0.65)
	epm.direction = Vector3(0.3, 1.0, 0.08)
	epm.spread = 38.0
	epm.initial_velocity_min = 1.2
	epm.initial_velocity_max = 2.6
	epm.gravity = Vector3(0.35, 0.85, 0.0)
	epm.scale_min = 0.09
	epm.scale_max = 0.17
	epm.color = Color(1.0, 0.72, 0.18, 0.98)
	embers.process_material = epm
	var eqm := QuadMesh.new()
	eqm.size = Vector2(0.24, 0.24)
	eqm.material = fmat
	embers.draw_pass_1 = eqm
	fire_node.add_child(embers)

	# 3. Luz dinámica de fuego respetando presupuesto estricto MX350 (máximo 2 OmniLight3D de incendio activas)
	var fl: OmniLight3D = null
	if _count_active_fire_lights() < MAX_FIRE_LIGHTS:
		fl = OmniLight3D.new()
		fl.name = "FireDynamicLight"
		fl.position = Vector3(0.0, 0.85, 0.0)
		fl.light_color = Color("#ff7e28")
		fl.light_energy = 3.2
		fl.omni_range = 13.0
		fl.omni_attenuation = 1.12
		fl.shadow_enabled = false
		fire_node.add_child(fl)

	active_fires[zone_id] = {
		"node": fire_node,
		"light": fl,
		"scorch": scorch,
		"age": 0.0,
		"spread_timer": 0.0,
		"rain_timer": 0.0,
		"dps_timer": 0.0,
	}
	var ws = _ws()
	if ws:
		ws.burned_zones[zone_id] = true
		ws.save_state()
	if zone_id == "c10_nest":
		var ui := get_tree().root.find_child("VttRoleUi", true, false)
		if ui and ui.has_method("resolve_harpy"):
			ui.call("resolve_harpy", "fled")
	if not silent:
		_notify("🔥 ¡Fuego prendido en %s! Se propagará por la madera seca si no se apaga." % str(cfg["label"]))
	emit_signal("fire_state_changed", zone_id, true)
	return true

func _count_active_fire_lights() -> int:
	var c := 0
	for entry in active_fires.values():
		if is_instance_valid(entry.get("light")):
			c += 1
	return c

func extinguish_zone(zone_id: String, silent: bool = false) -> void:
	if zone_id == "c5_stove":
		set_galley_stove_lit(false, silent)
		return
	if not active_fires.has(zone_id):
		return
	var entry: Dictionary = active_fires[zone_id]
	var fn: Node3D = entry.get("node") as Node3D
	if is_instance_valid(fn):
		if not silent:
			_spawn_steam_puff(fn.position)
		fn.queue_free()
	active_fires.erase(zone_id)
	var ws = _ws()
	if ws:
		ws.burned_zones.erase(zone_id)
		ws.save_state()
	if not silent:
		_notify("💧 Fuego extinguido en %s." % str(FIRE_ZONES.get(zone_id, {}).get("label", zone_id)))
	emit_signal("fire_state_changed", zone_id, false)

func extinguish_all_fires(silent: bool = false) -> void:
	for zid in active_fires.keys().duplicate():
		extinguish_zone(str(zid), true)
	if stove_is_lit:
		set_galley_stove_lit(false, true)
	if not silent:
		_notify("💧 Todos los fuegos del barco han sido apagados.")

func _set_sails_burn_shader(amount: float) -> void:
	if not is_inside_tree():
		return
	var sails := get_tree().root.find_child("TatteredSails", true, false)
	if not sails:
		return
	for ch in sails.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is ShaderMaterial:
			((ch as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("burn_amount", clampf(amount, 0.0, 1.0))

# ==============================================================================
# BUCLE FÍSICO DE CAÍDA DEL MÁSTIL Y PROPAGACIÓN DE FUEGO
# ==============================================================================
func _physics_process(delta: float) -> void:
	# 1. Física angular real del palo mayor cayendo (péndulo invertido acelerado por gravedad + rebote amortiguado)
	if mast_state == "falling":
		var pivot := _get_mast_pivot()
		if pivot:
			var alpha_acc := (3.0 * 9.81 / (2.0 * 11.5)) * sin(clampf(_fall_angle + 0.16, 0.16, PI * 0.5))
			_fall_omega += alpha_acc * delta * 2.15
			_fall_angle += _fall_omega * delta
			if _fall_angle > deg_to_rad(18.0) and not _fall_shrouds_snapped:
				_snap_all_shrouds_for_fall()
			if _fall_angle >= _fall_target_angle:
				_fall_angle = _fall_target_angle
				if _fall_bounces == 0:
					_fall_bounces = 1
					_fall_omega = -_fall_omega * 0.24
					_finish_mast_impact(false)
					_trigger_camera_shake(0.42)
					_spawn_impact_vfx(_mast_impact_point_local(mast_fall_dir), Color(0.95, 0.72, 0.40), 2.8, false)
				else:
					_fall_omega = 0.0
					pivot.basis = Basis(_fall_axis, _fall_target_angle)
			else:
				pivot.basis = Basis(_fall_axis, _fall_angle)

	# 2. Simulación de incendios activos (parpadeo, quemado de velas, daño estructural, propagación y lluvia)
	if active_fires.is_empty():
		return
	_fire_time += delta
	var env := get_tree().root.find_child("ShipEnvironment", true, false)
	var wx: String = str(env.get("weather")) if env else "clear"
	var to_extinguish: Array[String] = []
	var to_spread: Array[String] = []

	for zid in active_fires.keys():
		var entry: Dictionary = active_fires[zid]
		entry["age"] = float(entry["age"]) + delta
		entry["spread_timer"] = float(entry["spread_timer"]) + delta
		entry["dps_timer"] = float(entry["dps_timer"]) + delta
		var fl: OmniLight3D = entry.get("light") as OmniLight3D
		if is_instance_valid(fl):
			fl.light_energy = 2.85 + sin(_fire_time * 13.0 + float(zid.hash() % 11)) * 0.55 + cos(_fire_time * 21.0) * 0.25

		var cfg: Dictionary = FIRE_ZONES.get(zid, {})
		if bool(cfg.get("exterior", true)) and wx in ["rain", "storm"]:
			entry["rain_timer"] = float(entry["rain_timer"]) + delta
			if float(entry["rain_timer"]) >= (3.0 if wx == "storm" else 5.5):
				to_extinguish.append(str(zid))
				continue

		# Quemado visual progresivo de velas rasgadas
		if zid == "sails" and sail_burn_progress < 1.0:
			sail_burn_progress = minf(1.0, sail_burn_progress + delta * 0.14)
			_set_sails_burn_shader(sail_burn_progress)

		# Daño estructural por fuego cada 2.5 s
		if float(entry["dps_timer"]) >= 2.5:
			entry["dps_timer"] = 0.0
			if str(zid).begins_with("door:"):
				damage_door(str(zid).trim_prefix("door:"), 5, "fire")
			elif zid == "mast_base" and mast_state in ["intact", "cracked"]:
				damage_mast(10, "fire")

		# Propagación orgánica a celdas vecinas secas cada 6.5 s (máximo 6 focos simultáneos por MX350)
		if float(entry["spread_timer"]) >= FIRE_SPREAD_INTERVAL and active_fires.size() + to_spread.size() < 6:
			entry["spread_timer"] = 0.0
			for nb in cfg.get("neighbors", []):
				if not active_fires.has(nb) and not (nb in to_spread):
					to_spread.append(str(nb))
					break

	for ex in to_extinguish:
		extinguish_zone(ex, false)
	for sp in to_spread:
		ignite_target(sp, true)

# ==============================================================================
# RESTAURACIÓN COMPLETA DE INTEGRIDAD DEL BARCO (CONTROL DM / REJUGABILIDAD)
# ==============================================================================
func restore_ship_integrity(silent: bool = false) -> void:
	extinguish_all_fires(true)
	if is_instance_valid(debris_pool):
		debris_pool.clear_all_debris()

	# Restaurar Palo Mayor, obenques, velas, cofa y barandillas
	mast_hp = MAST_MAX_HP
	mast_state = "intact"
	mast_fall_dir = ""
	shrouds_port_cut = false
	shrouds_stbd_cut = false
	_shroud_hits = {"port": 0, "stbd": 0}
	_weak_plank_hits.clear()
	sail_burn_progress = 0.0
	_fall_angle = 0.0
	_fall_omega = 0.0
	_fall_impacted = false
	_fall_shrouds_snapped = false
	_set_sails_burn_shader(0.0)

	var pivot := _get_mast_pivot()
	if pivot:
		pivot.basis = Basis.IDENTITY
	_attach_c10_to_mast_pivot(false)
	var stump := get_tree().root.find_child("MainMastBrokenStump", true, false) as Node3D
	if stump: stump.visible = false
	for rn in ["Shrouds_Port", "Shrouds_Stbd", "CrowsNestRopeLadder", "C2_BrowBalustrade", "C3_BrowBalustrade", "Bulwark_Waist_Front", "Bulwark_Waist_Port"]:
		var n := get_tree().root.find_child(rn, true, false) as Node3D
		if n: n.visible = true
	for tn_name in ["LadderCofa", "CofaExit"]:
		var tn := get_tree().root.find_child(tn_name, true, false) as Node3D
		if tn:
			tn.visible = true
			tn.set_process(true)
	if is_instance_valid(_fallen_mast_bridge_body):
		_fallen_mast_bridge_body.queue_free()
		_fallen_mast_bridge_body = null

	# Restaurar puertas, tablones débiles y claraboyas
	for d_name in ["DoorC4", "DoorC5", "DoorC6", "DoorC7"]:
		var d := get_tree().root.find_child(d_name, true, false) as InteractiveDoor
		if d: d.set_destroyed(false)
	for node in get_tree().get_nodes_in_group("destructible_floors"):
		if node is WeakPlankTrap:
			(node as WeakPlankTrap).restore_intact()
	for sky_n in ["Skylight_C3_Port", "Skylight_C3_Stbd"]:
		_apply_prop_broken_visual(sky_n, false)

	var ws = _ws()
	if ws:
		ws.mast_state = "intact"
		ws.mast_fall_dir = ""
		ws.shrouds_cut.clear()
		ws.destroyed_doors.clear()
		ws.destroyed_props.clear()
		ws.burned_zones.clear()
		ws.c1_weak_planks_broken.clear()
		ws.stove_lit = false
		ws.save_state()

	_schedule_grid_rebuild()
	if not silent:
		_notify("♻ Integridad estructural de El Rosa de los Vientos restaurada por completo.")

func _process(delta: float) -> void:
	# 1. Sacudida de cámara amortiguada por impactos y colapso del Palo Mayor
	if _shake_strength > 0.002:
		_shake_time += delta * 46.0
		var cam := get_tree().root.find_child("TacticalCamera", true, false) as Camera3D if is_inside_tree() else null
		if cam:
			cam.h_offset = sin(_shake_time * 1.13) * _shake_strength
			cam.v_offset = cos(_shake_time * 1.71) * _shake_strength * 0.72
		_shake_strength = maxf(0.0, _shake_strength - delta * 0.95)
		if _shake_strength <= 0.002 and cam:
			cam.h_offset = 0.0
			cam.v_offset = 0.0

	# 2. Pulso suave del anillo 3D diegético solo cuando el jugador apunta con la Rueda de Acciones
	if is_instance_valid(_target_ring) and _target_ring.visible:
		var rr: float = float(_aim_context.get("ring_radius", 1.0))
		var pulse := 1.0 + sin(float(Time.get_ticks_msec()) * 0.0065) * 0.07
		_target_ring.scale = Vector3(rr * pulse, 1.0, rr * pulse)
		if _target_ring_mat:
			var rc: Color = _aim_context.get("ring_color", Color(0.95, 0.78, 0.34, 0.78))
			_target_ring_mat.albedo_color = Color(rc.r, rc.g, rc.b, 0.62 + sin(float(Time.get_ticks_msec()) * 0.0065) * 0.16)
			_target_ring_mat.emission = rc

# ==============================================================================
# INTEGRACIÓN CON LA RUEDA DE ACCIONES DEL JUGADOR (CONSECUENCIAS REALES + CD D&D)
# ==============================================================================
func _get_hero_label(hero: Node3D) -> String:
	if not hero:
		return "Héroe"
	var ck := str(hero.get("char_key"))
	match ck:
		"cleric": return "Mia"
		"rogue": return "Maria"
		"wizard": return "Mike"
	var tn := str(hero.get("token_name")).strip_edges()
	return tn if not tn.is_empty() else "Héroe"

func _get_hero_mods(hero: Node3D) -> Dictionary:
	var ck := str(hero.get("char_key")) if hero else ""
	match ck:
		"rogue":  return {"str": 1, "cut": 3, "fire": 2, "cast": 2}
		"wizard": return {"str": 0, "cut": 1, "fire": 3, "cast": 5}
		"cleric": return {"str": 2, "cut": 1, "fire": 2, "cast": 4}
		_:        return {"str": 1, "cut": 2, "fire": 2, "cast": 3}

func _consume_guidance(hero: Node3D) -> int:
	if hero and bool(hero.get_meta("guidance_bonus_active", false)):
		hero.set_meta("guidance_bonus_active", false)
		return randi_range(1, 4)
	return 0

func _roll_d20_check(hero: Node3D, action_name: String, skill: String, mod: int, dc: int, outcome_fn: Callable, auto_hit: bool = false) -> Dictionary:
	var d20 := 20 if auto_hit else randi_range(1, 20)
	var guidance := 0 if auto_hit else _consume_guidance(hero)
	var crit := (not auto_hit) and (d20 == 20)
	var fumble := (not auto_hit) and (d20 == 1)
	var total := d20 + mod + guidance
	var success := auto_hit or crit or (not fumble and total >= dc)
	var outcome_text := str(outcome_fn.call(success, crit, fumble, total))
	var info := {
		"actor": _get_hero_label(hero),
		"action": action_name,
		"skill": skill,
		"d20": d20,
		"mod": mod,
		"guidance": guidance,
		"total": total,
		"dc": dc,
		"crit": crit,
		"fumble": fumble,
		"success": success,
		"auto": auto_hit,
		"outcome": outcome_text,
	}
	_last_roll_info = info
	if is_instance_valid(_hud):
		_hud.show_roll_result(info)
	emit_signal("action_roll_completed", info)
	return info

func _get_weather() -> String:
	var env := get_tree().root.find_child("ShipEnvironment", true, false) if is_inside_tree() else null
	return str(env.get("weather")) if env else "clear"

func _predicted_mast_dir() -> String:
	if shrouds_port_cut and not shrouds_stbd_cut:
		return "stbd"
	if shrouds_stbd_cut and not shrouds_port_cut:
		return "port"
	return "bow"

func _classify_wheel_action(action: Dictionary, actor: Node3D) -> Dictionary:
	var aid := str(action.get("id", "")).to_lower()
	var dtype := str(action.get("damageType", "")).to_lower()
	var label := str(action.get("label", aid)).split("·")[0].strip_edges()
	var dipped := str(actor.get_meta("dipped_element", "")).to_lower() if is_instance_valid(actor) else ""
	var has_fire_torch := is_instance_valid(actor) and bool(actor.get("is_torch_lit")) and not bool(actor.get("is_arcane_light"))

	var is_fire := aid in ["burning-hands", "throw-oil", "prestidigitation"] or dtype in ["fuego", "fire"] or dipped == "fire"
	var is_cold := aid in ["ray-of-frost"] or dtype in ["frío", "frio", "cold"]
	var is_radiant := aid in ["sacred-flame"] or dtype in ["radiante", "radiant"]
	var is_force := aid in ["magic-missile", "mage-hand"] or dtype in ["fuerza", "force"]
	var is_slashing := aid in ["handaxe", "thrown-handaxe", "shortsword", "dagger"] or dtype in ["cortante", "slashing", "perforante", "piercing"]
	var is_bludgeoning := aid in ["mace", "shove", "throw-object", "zombie-slam"] or dtype in ["contundente", "bludgeoning"]
	var is_use_fire := (aid == "use-object" and has_fire_torch)
	if is_use_fire:
		is_fire = true

	var can_break := is_slashing or is_bludgeoning or is_force or is_radiant or aid == "burning-hands"
	return {
		"id": aid,
		"label": label,
		"damage_type": dtype,
		"is_fire": is_fire,
		"is_cold": is_cold,
		"is_radiant": is_radiant,
		"is_force": is_force,
		"is_slashing": is_slashing,
		"is_bludgeoning": is_bludgeoning,
		"can_break": can_break,
		"auto_fire": aid in ["burning-hands", "throw-oil"],
		"auto_hit": bool(action.get("automaticHit", false)) or aid in ["magic-missile", "burning-hands", "throw-oil"],
		"dipped_fire": dipped == "fire",
	}

func _find_structure_near_local(lp: Vector3, cls: Dictionary) -> Dictionary:
	# 0. Si es un conjuro de FRÍO (Rayo de escarcha), priorizar fuegos activos para extinguirlos
	if bool(cls.get("is_cold", false)):
		var best_fz := ""
		var best_fd := 3.4
		for zid in active_fires.keys():
			var zp: Vector3 = FIRE_ZONES.get(zid, {}).get("pos", Vector3.INF)
			if zp.is_finite():
				var d := lp.distance_to(zp)
				if d < best_fd:
					best_fd = d
					best_fz = str(zid)
		if not best_fz.is_empty():
			return {
				"kind": "active_fire",
				"id": best_fz,
				"title": "Incendio · " + str(FIRE_ZONES[best_fz]["label"]),
				"state": "Ardiendo",
				"hp": 0,
				"max_hp": 0,
				"world_local_pos": FIRE_ZONES[best_fz]["pos"],
				"ring_radius": 1.35,
				"ring_color": Color(0.45, 0.85, 1.0),
			}

	var best := {}
	var best_d := 2.85

	# 1. Puertas rompibles/inflamables C4-C7
	for d_name in ["DoorC4", "DoorC5", "DoorC6", "DoorC7"]:
		var d := get_tree().root.find_child(d_name, true, false) as InteractiveDoor
		if d and not d.is_destroyed:
			var dist := lp.distance_to(d.position)
			if dist < best_d:
				best_d = dist
				var zid := "door:" + d.door_id
				var st := "Ardiendo" if active_fires.has(zid) else ("Agrietada" if d.hp < d.max_hp else "Intacta")
				best = {
					"kind": "door",
					"id": d.door_id,
					"title": d.door_title,
					"state": st,
					"hp": d.hp,
					"max_hp": d.max_hp,
					"world_local_pos": d.position,
					"ring_radius": 0.95,
					"ring_color": Color(0.95, 0.72, 0.28),
				}

	# 2. Tablones débiles C1
	for node in get_tree().get_nodes_in_group("destructible_floors"):
		if node is WeakPlankTrap and not (node as WeakPlankTrap).is_broken:
			var trap := node as WeakPlankTrap
			var dist := lp.distance_to(trap.position)
			if dist < minf(best_d, 2.2):
				best_d = dist
				var hits := int(_weak_plank_hits.get(trap.trap_id, 0))
				best = {
					"kind": "floor",
					"id": trap.trap_id,
					"title": "Tablones débiles de C1",
					"state": "Resquebrajado" if hits > 0 else "Frágil",
					"hp": maxi(1, 2 - hits),
					"max_hp": 2,
					"world_local_pos": trap.position,
					"ring_radius": 1.05,
					"ring_color": Color(0.92, 0.58, 0.26),
				}

	# 3. Claraboyas C3
	for sky_name in ["Skylight_C3_Port", "Skylight_C3_Stbd"]:
		var sk := get_tree().root.find_child(sky_name, true, false) as Node3D
		if sk:
			var ws = _ws()
			if ws and bool(ws.destroyed_props.get(sky_name, false)):
				continue
			var sk_lp := ship_vessel.to_local(sk.global_position)
			var dist := lp.distance_to(sk_lp)
			if dist < minf(best_d, 2.4):
				best_d = dist
				best = {
					"kind": "skylight",
					"id": sky_name,
					"title": "Claraboya de Alcázar C3",
					"state": "Cristal sucio",
					"hp": 1,
					"max_hp": 1,
					"world_local_pos": sk_lp,
					"ring_radius": 0.90,
					"ring_color": Color(0.55, 0.88, 0.98),
				}

	# 4. Obenques de babor/estribor
	for side_cfg in [["port", Vector3(-0.5, 0.2, -9.8), "Obenques de babor", "estribor"], ["stbd", Vector3(-0.5, 0.2, 9.8), "Obenques de estribor", "babor"]]:
		var s_key: String = side_cfg[0]
		var s_pos: Vector3 = side_cfg[1]
		var cut_done := shrouds_port_cut if s_key == "port" else shrouds_stbd_cut
		if not cut_done:
			var dist := lp.distance_to(s_pos)
			if dist < minf(best_d, 2.85):
				best_d = dist
				var sh_hits := int(_shroud_hits.get(s_key, 0))
				best = {
					"kind": "shrouds",
					"id": s_key,
					"title": str(side_cfg[2]),
					"state": "Deshilachado" if sh_hits > 0 else "Tenso",
					"hp": maxi(1, 2 - sh_hits),
					"max_hp": 2,
					"side_lean": str(side_cfg[3]),
					"world_local_pos": s_pos,
					"ring_radius": 1.15,
					"ring_color": Color(0.95, 0.80, 0.36),
				}

	# 5. Palo Mayor (base y fuste inferior)
	if mast_state in ["intact", "cracked"]:
		var mast_pos := Vector3(0.35, 0.2, -0.48)
		var horiz := Vector2(lp.x - mast_pos.x, lp.z - mast_pos.z).length()
		if horiz <= 2.3 and lp.y >= -0.6 and lp.y <= 5.5 and horiz < best_d:
			best_d = horiz
			var m_state := "Ardiendo" if active_fires.has("mast_base") else ("Crujiendo" if mast_state == "cracked" else ("Astillado" if mast_hp < MAST_MAX_HP else "Intacto"))
			best = {
				"kind": "mast",
				"id": "mast_base",
				"title": "Palo Mayor de El Rosa",
				"state": m_state,
				"hp": mast_hp,
				"max_hp": MAST_MAX_HP,
				"world_local_pos": mast_pos,
				"ring_radius": 1.35,
				"ring_color": Color(0.96, 0.62, 0.24) if mast_state == "cracked" else Color(0.95, 0.78, 0.34),
			}

	# 6. Fogón de cocina C5 (para fuego/frío/uso)
	if bool(cls.get("is_fire", false)) or bool(cls.get("is_cold", false)):
		var stove_pos := Vector3(-22.2, 0.2, 4.4)
		var dist_st := lp.distance_to(stove_pos)
		if dist_st < minf(best_d, 2.5):
			best_d = dist_st
			best = {
				"kind": "stove",
				"id": "c5_stove",
				"title": "Fogón de Cocina C5",
				"state": "Brasas vivas" if stove_is_lit else "Apagado",
				"hp": 0,
				"max_hp": 0,
				"world_local_pos": stove_pos,
				"ring_radius": 0.95,
				"ring_color": Color(1.0, 0.48, 0.18),
			}

	# 7. Velamen / Nido C10 / Cubierta seca para acciones ígneas o radiantes
	if best.is_empty() and (bool(cls.get("is_fire", false)) or bool(cls.get("is_radiant", false))) and lp.y >= -1.1:
		var best_fz2 := ""
		var best_d2 := 4.8
		for zid in FIRE_ZONES.keys():
			if active_fires.has(zid):
				continue
			var zp: Vector3 = FIRE_ZONES[zid]["pos"]
			var d := lp.distance_to(zp)
			if d < best_d2:
				best_d2 = d
				best_fz2 = str(zid)
		if not best_fz2.is_empty():
			best = {
				"kind": "flammable",
				"id": best_fz2,
				"title": str(FIRE_ZONES[best_fz2]["label"]),
				"state": "Seco / Inflamable",
				"hp": 0,
				"max_hp": 0,
				"world_local_pos": FIRE_ZONES[best_fz2]["pos"],
				"ring_radius": 1.20,
				"ring_color": Color(1.0, 0.46, 0.16),
			}
	return best

func clear_aim_preview() -> void:
	_aim_context.clear()
	if is_instance_valid(_hud):
		_hud.update_context({})
	if is_instance_valid(_target_ring):
		_target_ring.visible = false

func preview_wheel_action_at_world_point(world_pos: Vector3, action: Dictionary, actor: Node3D) -> Dictionary:
	if action.is_empty() or not is_instance_valid(ship_vessel) or not world_pos.is_finite():
		clear_aim_preview()
		return {}
	var cls := _classify_wheel_action(action, actor)
	if not bool(cls["can_break"]) and not bool(cls["is_fire"]) and not bool(cls["is_cold"]):
		clear_aim_preview()
		return {}
	var lp := ship_vessel.to_local(world_pos)
	var found := _find_structure_near_local(lp, cls)
	if found.is_empty():
		clear_aim_preview()
		return {}

	# Comprobar alcance real de la acción armada de la rueda
	var range_d: Dictionary = action.get("range", {})
	var max_r := float(range_d.get("longMeters", range_d.get("normalMeters", 2.2))) + 0.85
	if is_instance_valid(actor):
		var target_global := ship_vessel.to_global(found["world_local_pos"] as Vector3)
		var dist_actor := actor.global_position.distance_to(target_global)
		if dist_actor > max_r:
			found["in_range"] = false
			found["effect_label"] = "%s · Fuera de alcance (%.1f / %.1f m)" % [str(cls["label"]), dist_actor, max_r]
			found["hint"] = "Acércate o usa un arma arrojadiza / conjuro a distancia."
			found["ring_color"] = Color(0.68, 0.42, 0.38)
		else:
			found["in_range"] = true
			_populate_preview_labels(found, cls)
	else:
		found["in_range"] = true
		_populate_preview_labels(found, cls)

	_aim_context = found
	if is_instance_valid(_hud):
		_hud.update_context(found)
	if is_instance_valid(_target_ring):
		_target_ring.visible = true
		_target_ring.position = (found["world_local_pos"] as Vector3) + Vector3(0.0, 0.08, 0.0)
	return found

func _populate_preview_labels(found: Dictionary, cls: Dictionary) -> void:
	var kind := str(found["kind"])
	var act_lbl := str(cls["label"])
	var wx := _get_weather()
	var fire_dc := 15 if wx == "rain" else 10
	match kind:
		"active_fire":
			found["effect_label"] = "❄ %s · Extingue el fuego al impacto" % act_lbl
			found["hint"] = "El frío apaga las llamas y libera vapor sobre cubierta."
		"door":
			var dc := 15 if str(found["id"]) == "c4-barred-door" else 12
			if bool(cls["auto_fire"]):
				found["effect_label"] = "🔥 %s · Incendia la puerta y daña la madera" % act_lbl
			elif bool(cls["is_bludgeoning"]):
				found["effect_label"] = "💥 %s (Contundente ×1.35) · CD %d" % [act_lbl, dc]
			else:
				found["effect_label"] = "⚔ %s · Daño estructural · CD %d" % [act_lbl, dc]
			found["hint"] = "Romper C4 o fallar con estrépito alerta a los zombis." if str(found["id"]) == "c4-barred-door" else "Al llegar a 0 PG la puerta salta en astillas y abre el paso."
		"floor":
			found["effect_label"] = "🕳 %s · Fractura tablones débiles · CD 10" % act_lbl
			found["hint"] = "Abre una caída directa y haz de luz hacia la sentina C8."
		"skylight":
			found["effect_label"] = "💎 %s · Estalla el vidrio de claraboya · CD 10" % act_lbl
			found["hint"] = "Deja pasar luz natural directa hacia los camarotes inferiores."
		"shrouds":
			var dc_s := 11 if bool(cls["is_slashing"]) else 14
			found["effect_label"] = "✂ %s · Cortar jarcia · CD %d" % [act_lbl, dc_s]
			found["hint"] = "Al partirse, el Palo Mayor se inclinará hacia %s y bajará su CD a 12." % str(found.get("side_lean", "estribor"))
		"mast":
			var any_cut := shrouds_port_cut or shrouds_stbd_cut
			var dc_m := 12 if any_cut else 15
			if bool(cls["auto_fire"]):
				found["effect_label"] = "🔥 %s · Prende la base del Palo Mayor" % act_lbl
			elif bool(cls["is_slashing"]):
				found["effect_label"] = "🪓 %s (Cortante ×1.4) · CD %d" % [act_lbl, dc_m]
			else:
				found["effect_label"] = "⚔ %s · Daña el Palo Mayor · CD %d" % [act_lbl, dc_m]
			found["hint"] = "Caída prevista: → %s%s" % [_dir_label_es(_predicted_mast_dir()), " (CD reducido por obenques)" if any_cut else ""]
		"stove":
			found["effect_label"] = "🔥 %s · %s el Fogón de Cocina C5" % [act_lbl, "Apaga" if bool(cls["is_cold"]) else "Enciende"]
			found["hint"] = "A cubierto de la lluvia en la cocina del barco."
		"flammable":
			if wx == "storm":
				found["effect_label"] = "🌧 Tormenta activa · El fuego no prende en exterior"
			elif bool(cls["auto_fire"]):
				found["effect_label"] = "🔥 %s · Prende fuego al instante" % act_lbl
			else:
				found["effect_label"] = "🔥 %s · Prender madera seca · CD %d" % [act_lbl, fire_dc]
			found["hint"] = "El incendio se propaga cada 6.5 s y puede apagarse con frío o lluvia."

func resolve_wheel_action_at_world_point(world_pos: Vector3, action: Dictionary, actor: Node3D, damage_amount: int = 0) -> Dictionary:
	clear_aim_preview()
	if action.is_empty() or not is_instance_valid(ship_vessel) or not world_pos.is_finite():
		return {"handled": false}
	var cls := _classify_wheel_action(action, actor)
	var lp := ship_vessel.to_local(world_pos)
	var mods := _get_hero_mods(actor)
	var wx := _get_weather()
	var act_lbl := str(cls["label"])

	# Efecto especial de área: Manos ardientes (burning-hands) o Frasco de aceite (throw-oil)
	if bool(cls["auto_fire"]):
		if lp.y < -1.1:
			_notify("💧 Humedad/agua en cubiertas inferiores: %s no puede prender aquí." % act_lbl)
			return {"handled": true, "ignited": 0}
		if wx == "storm":
			_notify("🌧 La tormenta apaga el fuego de %s antes de que prenda." % act_lbl)
			return {"handled": true, "ignited": 0}
		var rad := 4.8 if str(cls["id"]) == "burning-hands" else 2.8
		var ignited_labels: Array[String] = []
		for zid in FIRE_ZONES.keys():
			var zp: Vector3 = FIRE_ZONES[zid]["pos"]
			if lp.distance_to(zp) <= rad and not active_fires.has(zid):
				if ignite_target(str(zid), true):
					ignited_labels.append(str(FIRE_ZONES[zid]["label"]))
		if lp.distance_to(Vector3(-22.2, 0.2, 4.4)) <= rad:
			set_galley_stove_lit(true, true)
			ignited_labels.append("Fogón C5")
		# Daño directo de llamas a puertas/mástil dentro del cono
		for d_name in ["DoorC4", "DoorC5", "DoorC6", "DoorC7"]:
			var d := get_tree().root.find_child(d_name, true, false) as InteractiveDoor
			if d and not d.is_destroyed and lp.distance_to(d.position) <= rad:
				damage_door(d.door_id, maxi(8, damage_amount), "fire")
		if mast_state in ["intact", "cracked"] and lp.distance_to(Vector3(0.35, 0.4, -0.48)) <= rad:
			damage_mast(maxi(10, damage_amount), "fire", _predicted_mast_dir())
		if not ignited_labels.is_empty():
			_spawn_impact_vfx(lp + Vector3(0.0, 0.3, 0.0), Color(1.0, 0.46, 0.12), 2.1, false)
			_trigger_camera_shake(0.18)
			_roll_d20_check(actor, act_lbl, "Fuego en área", int(mods["fire"]), 10, func(_ok, _c, _f, _t) -> String:
				return "¡Fuego vivo en %s!" % ", ".join(ignited_labels.slice(0, 3))
			, true)
			return {"handled": true, "ignited": ignited_labels.size()}
		return {"handled": false}

	var found := _find_structure_near_local(lp, cls)
	if found.is_empty():
		return {"handled": false}
	var kind := str(found["kind"])
	var tid := str(found["id"])
	var tpos: Vector3 = found["world_local_pos"]
	var base_dmg := maxi(7, damage_amount) if damage_amount > 0 else (10 if bool(cls["is_bludgeoning"]) or bool(cls["is_slashing"]) else 8)

	match kind:
		"active_fire":
			extinguish_zone(tid, false)
			_spawn_impact_vfx(tpos + Vector3(0.0, 0.4, 0.0), Color(0.55, 0.90, 1.0), 1.6, true)
			_roll_d20_check(actor, act_lbl, "Frío", int(mods["cast"]), 8, func(_ok, _c, _f, _t) -> String:
				return "❄ ¡Incendio apagado con vapor y escarcha!"
			, true)
			return {"handled": true, "extinguished": tid}

		"door":
			var d := _find_door_by_id(tid)
			if not d:
				return {"handled": false}
			var dc := 15 if tid == "c4-barred-door" else 12
			var mult := 1.35 if bool(cls["is_bludgeoning"]) else 1.0
			var mod_v := int(mods["cast"]) if bool(cls["is_force"]) or bool(cls["is_radiant"]) else int(mods["str"])
			var skill_lbl := "Arcano" if bool(cls["is_force"]) or bool(cls["is_radiant"]) else "Atletismo"
			_roll_d20_check(actor, "%s → %s" % [act_lbl, d.door_title], skill_lbl, mod_v, dc, func(ok: bool, crit: bool, fumble: bool, _tot: int) -> String:
				if ok:
					var dmg := int(round(float(base_dmg) * mult * (2.0 if crit else 1.0)))
					_spawn_impact_vfx(d.position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.80, 0.35), 1.45, false)
					_trigger_camera_shake(0.22 if crit else 0.12)
					var res := damage_door(tid, dmg, "bludgeoning" if bool(cls["is_bludgeoning"]) else "slashing")
					if bool(cls["is_fire"]) and wx != "storm":
						ignite_target("door:" + tid, true)
					if bool(res.get("destroyed", false)):
						return "¡-%d PG! La puerta vuela en astillas." % dmg
					return "-%d PG · La madera cruje (%d/%d PG)." % [dmg, int(res.get("hp", 0)), d.max_hp]
				_play_creak_or_crash(1.22)
				_spawn_impact_vfx(d.position + Vector3(0.0, 1.0, 0.0), Color(0.85, 0.55, 0.30), 0.85, false)
				_trigger_camera_shake(0.06)
				if tid == "c4-barred-door":
					var ws = _ws()
					if ws: ws.c4_zombies_alerted = true
				return "¡El golpe rebota y alerta a los zombis!" if (fumble and tid == "c4-barred-door") else "La madera aguanta el impacto."
			, bool(cls["auto_hit"]))
			return {"handled": true, "kind": "door"}

		"floor":
			var mod_f := int(mods["cast"]) if bool(cls["is_force"]) else int(mods["str"])
			_roll_d20_check(actor, "%s → Tablones C1" % act_lbl, "Atletismo", mod_f, 10, func(ok: bool, crit: bool, _fumble: bool, _tot: int) -> String:
				var hits := int(_weak_plank_hits.get(tid, 0)) + (2 if (crit or bool(cls["auto_hit"]) or bool(cls["is_bludgeoning"])) else (1 if ok else 0))
				_weak_plank_hits[tid] = hits
				_spawn_impact_vfx(tpos + Vector3(0.0, 0.1, 0.0), Color(0.95, 0.65, 0.28), 1.30, false)
				_trigger_camera_shake(0.15 if ok else 0.05)
				if hits >= 2:
					break_floor_panel(tid)
					return "¡Los tablones ceden! Caída abierta a la sentina C8."
				if ok:
					_play_creak_or_crash(1.05)
					return "La madera se resquebraja (un golpe más la abrirá)."
				_play_creak_or_crash(1.30)
				return "El tablón cruje, pero todavía aguanta."
			, bool(cls["auto_hit"]))
			return {"handled": true, "kind": "floor"}

		"skylight":
			_roll_d20_check(actor, "%s → Claraboya C3" % act_lbl, "Ataque", int(mods["str"]), 10, func(ok: bool, _c: bool, _f: bool, _t: int) -> String:
				if ok:
					_spawn_impact_vfx(tpos + Vector3(0.0, 0.15, 0.0), Color(0.62, 0.90, 1.0), 1.35, true)
					_trigger_camera_shake(0.11)
					break_floor_panel(tid)
					return "¡El vidrio estalla! Entra luz directa hacia abajo."
				_play_creak_or_crash(1.45)
				return "El marco de hierro desvía el impacto."
			, bool(cls["auto_hit"]))
			return {"handled": true, "kind": "skylight"}

		"shrouds":
			var side_label := "babor" if tid == "port" else "estribor"
			var dc_s := 11 if bool(cls["is_slashing"]) else 14
			var mod_s := int(mods["cut"]) if bool(cls["is_slashing"]) else int(mods["str"])
			_roll_d20_check(actor, "%s → Obenques (%s)" % [act_lbl, side_label], "Cortante", mod_s, dc_s, func(ok: bool, crit: bool, _f: bool, _t: int) -> String:
				var hits := int(_shroud_hits.get(tid, 0)) + (2 if crit else (1 if ok else 0))
				_shroud_hits[tid] = hits
				_spawn_impact_vfx(tpos + Vector3(0.0, 1.2, 0.0), Color(0.95, 0.85, 0.45), 1.20, false)
				_trigger_camera_shake(0.16 if hits >= 2 else 0.06)
				if hits >= 2:
					cut_shrouds(tid)
					return "¡Jarcias partidas! El Palo Mayor se inclina y baja su CD a 12."
				if ok:
					_play_creak_or_crash(1.38)
					return "Cuerda deshilachada (un corte más la parte)."
				return "El golpe resbala en el cabo húmedo."
			, bool(cls["auto_hit"]))
			return {"handled": true, "kind": "shrouds"}

		"mast":
			var dc_m := 12 if (shrouds_port_cut or shrouds_stbd_cut) else 15
			var mod_m := int(mods["cast"]) if bool(cls["is_force"]) or bool(cls["is_radiant"]) else int(mods["str"])
			var dmg_kind := "slashing" if bool(cls["is_slashing"]) else ("bludgeoning" if bool(cls["is_bludgeoning"]) else "fire")
			_roll_d20_check(actor, "%s → Palo Mayor" % act_lbl, "Atletismo" if mod_m == int(mods["str"]) else "Arcano", mod_m, dc_m, func(ok: bool, crit: bool, _f: bool, _t: int) -> String:
				if ok:
					var raw := maxi(14, base_dmg + 4) * (2 if crit else 1)
					_spawn_impact_vfx(tpos + Vector3(0.0, 0.7, 0.0), Color(1.0, 0.74, 0.28), 1.70, false)
					_trigger_camera_shake(0.24 if crit else 0.13)
					var res := damage_mast(raw, dmg_kind, _predicted_mast_dir())
					if bool(cls["is_fire"]) and wx != "storm":
						ignite_target("mast_base", true)
					if str(res.get("state", "")) in ["falling", "fallen"]:
						return "¡EL PALO MAYOR SE DESPLOMA hacia %s!" % _dir_label_es(_predicted_mast_dir())
					return "Daño al mástil · Restan %d/%d PG." % [int(res.get("hp", 0)), MAST_MAX_HP]
				_play_creak_or_crash(0.95)
				_spawn_impact_vfx(tpos + Vector3(0.0, 0.6, 0.0), Color(0.75, 0.60, 0.40), 0.90, false)
				_trigger_camera_shake(0.06)
				return "El tronco mojado resiste el impacto."
			, bool(cls["auto_hit"]))
			return {"handled": true, "kind": "mast"}

		"stove":
			var want_lit := not bool(cls["is_cold"])
			set_galley_stove_lit(want_lit, false)
			_roll_d20_check(actor, act_lbl + " → Fogón C5", "Fuego" if want_lit else "Frío", int(mods["fire"]), 8, func(_ok, _c, _f, _t) -> String:
				return "¡Brasas vivas en el fogón C5!" if want_lit else "❄ Fogón apagado con vapor."
			, true)
			return {"handled": true, "kind": "stove"}

		"flammable":
			if wx == "storm":
				_notify("🌧 La tormenta impide que prenda %s." % str(found["title"]))
				return {"handled": true, "kind": "flammable"}
			var dc_f := (15 if wx == "rain" else 10) + (1 if bool(cls["is_radiant"]) else 0)
			_roll_d20_check(actor, "%s → %s" % [act_lbl, str(found["title"])], "Fuego", int(mods["fire"]), dc_f, func(ok: bool, _c: bool, _f: bool, _t: int) -> String:
				if ok:
					ignite_target(tid)
					_spawn_impact_vfx(tpos, Color(1.0, 0.48, 0.14), 1.45, false)
					return "🔥 ¡Fuego vivo en %s!" % str(found["title"])
				_spawn_steam_puff(tpos)
				return "El salitre evita que prenda esta vez."
			, false)
			return {"handled": true, "kind": "flammable"}

	return {"handled": false}

func resolve_wheel_instant_action(kind: String, actor: Node3D) -> String:
	if not is_instance_valid(actor) or not is_instance_valid(ship_vessel):
		return ""
	var lp := ship_vessel.to_local(actor.global_position)
	var mods := _get_hero_mods(actor)
	var wx := _get_weather()

	match kind:
		"prestidigitation":
			if lp.distance_to(Vector3(-22.2, 0.2, 4.4)) <= 3.8:
				set_galley_stove_lit(not stove_is_lit, true)
				return "Fogón de cocina C5 %s con Prestidigitación." % ("encendido" if stove_is_lit else "apagado")
			if lp.y >= -1.1 and wx != "storm":
				for zid in FIRE_ZONES.keys():
					var zp: Vector3 = FIRE_ZONES[zid]["pos"]
					if lp.distance_to(zp) <= 3.6:
						if active_fires.has(zid):
							extinguish_zone(str(zid), true)
							return "Chispas arcanas apagan %s." % str(FIRE_ZONES[zid]["label"])
						var ok_res := _roll_d20_check(actor, "Prestidigitación → " + str(FIRE_ZONES[zid]["label"]), "Arcano", int(mods["fire"]), 15 if wx == "rain" else 10, func(ok: bool, _c: bool, _f: bool, _t: int) -> String:
							if ok:
								ignite_target(str(zid), true)
								return "🔥 ¡Chispas arcanas prenden %s!" % str(FIRE_ZONES[zid]["label"])
							_spawn_steam_puff(zp)
							return "Las chispas chisporrotean sin prender la madera húmeda."
						)
						return str(ok_res.get("outcome", ""))
			return ""

		"thaumaturgy":
			var opened: Array[String] = []
			for d_name in ["DoorC5", "DoorC6", "DoorC7"]:
				var d := get_tree().root.find_child(d_name, true, false) as InteractiveDoor
				if d and not d.is_destroyed and not d.is_open and lp.distance_to(d.position) <= 9.0:
					d.toggle_door()
					opened.append(d.door_title)
			if not opened.is_empty():
				_trigger_camera_shake(0.10)
				return "Puerta abierta de golpe por Taumaturgia (%s)." % ", ".join(opened)
			return ""

		"search":
			var notes: Array[String] = []
			for node in get_tree().get_nodes_in_group("destructible_floors"):
				if node is WeakPlankTrap and not (node as WeakPlankTrap).is_broken:
					var trap := node as WeakPlankTrap
					if lp.distance_to(trap.position) <= 8.5:
						_spawn_impact_vfx(trap.position + Vector3(0.0, 0.08, 0.0), Color(0.96, 0.80, 0.34), 1.15, false)
						if not ("Tablones podridos en C1" in notes):
							notes.append("Tablones podridos en C1")
			if mast_state in ["intact", "cracked"] and lp.distance_to(Vector3(0.35, 0.2, -0.48)) <= 8.5:
				notes.append("Base y obenques del Palo Mayor (%d/%d PG)" % [mast_hp, MAST_MAX_HP])
			return " · Estructuras frágiles detectadas: %s" % ", ".join(notes) if not notes.is_empty() else ""

	return ""

func has_nearby_fire_source(world_pos: Vector3, radius: float = 3.2) -> bool:
	if not is_instance_valid(ship_vessel) or not world_pos.is_finite():
		return false
	var lp := ship_vessel.to_local(world_pos)
	if stove_is_lit and lp.distance_to(Vector3(-22.2, 0.2, 4.4)) <= radius:
		return true
	for zid in active_fires.keys():
		var zp: Vector3 = FIRE_ZONES.get(zid, {}).get("pos", Vector3.INF)
		if zp.is_finite() and lp.distance_to(zp) <= radius:
			return true
	return false

func _get_active_hero() -> PlayerToken:
	if not is_inside_tree():
		return null
	for n in get_tree().root.find_children("*Token", "CharacterBody3D", true, false):
		if n is PlayerToken and (n as PlayerToken).is_active_player and not (n as PlayerToken).is_npc:
			return n as PlayerToken
	return null
