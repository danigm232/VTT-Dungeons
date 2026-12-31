class_name ShipEnvironment
extends Node3D

const Geometry = preload("res://scripts/ship_geometry.gd")
const Waves = preload("res://scripts/ocean_waves.gd")
const Structure = preload("res://scripts/wreck_structure.gd")
const SeaStateProfile = preload("res://scripts/sea_state_profile.gd")
const TIMES = ["day", "dusk", "night"]
const WEATHER = ["clear", "rain", "storm", "fog"]
const TIDES = ["low", "rising", "high"]
var time_of_day := "day"
var weather := "clear"
var tide_state := "rising"
var _ocean_mesh_node: MeshInstance3D = null
var _ocean_base_y: float = -3.05
var wetness := 0.0
var target_wetness := 0.0
var reduced_effects := false
var exterior_fog_density := 0.002
var ready_for_review := false
var wet_materials: Array[Dictionary] = []
var shader_materials: Array[ShaderMaterial] = []
var actors: Array[Node3D] = []
var local_lights: Array[Dictionary] = []
var vessel: Node3D
var sun: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var water: ShaderMaterial
var hold_water: ShaderMaterial
var _last_swimmers := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _last_hold_swimmers := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var vfx: Node3D
var roof: Node3D
var controls: PanelContainer
var hud_layer: CanvasLayer
var hud_toggle_button: Button
var external_ui_managed: bool = false
var _shadow_blockers_node: Node3D = null
var _c9_caustic_mat: ShaderMaterial = null
var _c8_flood_mat: ShaderMaterial = null
var _c8_shaft_mat: ShaderMaterial = null
var _c9_shaft_mat: ShaderMaterial = null
var _c9_portal_mat: ShaderMaterial = null
var _c8_pool_decal_mat: StandardMaterial3D = null
var _shadow_lights: Array[Dictionary] = []
var _last_zone_sig: String = ""
var _actor_light_tick: int = 0
var _ext_fog_color := Color("#a6bec8")
var _ext_fog_aerial := 0.56
var _ext_ambient_color := Color("#93b0bd")
var _ext_ambient_energy := 0.56

func _ready() -> void:
	initialize.call_deferred()

func initialize() -> void:
	var main := get_parent()
	vessel = main.get_node("ShipVessel")
	sun = main.get_node("SunLight")
	environment = main.get_node("WorldEnvironment").environment
	sky_material = environment.sky.sky_material
	_ocean_mesh_node = main.get_node("OceanWater") as MeshInstance3D
	_ocean_base_y = _ocean_mesh_node.position.y
	water = _ocean_mesh_node.get_active_material(0)
	var mt := get_node_or_null("/root/MapTransition")
	if mt:
		if mt.has_signal("tide_state_changed"):
			var cb := Callable(self, "_on_global_tide_changed")
			if not mt.is_connected("tide_state_changed", cb):
				mt.connect("tide_state_changed", cb)
		var g_tide := str(mt.get("tide_state"))
		if not g_tide.is_empty():
			tide_state = SeaStateProfile.normalize_tide(g_tide)
	var hold_surface := vessel.find_child("C9_WaterSurface", true, false) as MeshInstance3D
	if hold_surface:
		hold_water = hold_surface.get_active_material(0) as ShaderMaterial
	if water and vessel:
		water.set_shader_parameter("hull_inv_matrix", vessel.global_transform.affine_inverse())
		water.set_shader_parameter("hull_mask_enabled", 1.0)
	vfx = vessel.get_node("Vfx")
	roof = vessel.get_node("RoofCutout")
	_build_horizon(main.get_node("OceanWater"))
	_optimize_scene_geometry(main)
	_catalogue_surfaces(main)
	_batch_static_containers(main)
	_build_shadow_blockers(main)
	sun.light_cull_mask = 1 # Skylight cannot illuminate a cutaway cabin through its missing roof.
	var primary_exterior_shadows := ["SternAdmiralLantern", "Lantern_C1_Mid"]
	var primary_interior_shadows := ["Lantern_C4_Captain", "Lantern_C5_Galley", "Lantern_C6_Crew_A", "Lantern_C7_Mess", "Lantern_C8_Aft", "Lantern_C8_StairPost", "Lantern_C8_Bow", "C9_SternBreachGlow"]
	for light: OmniLight3D in main.find_children("*", "OmniLight3D", true, false):
		var lid := str(main.get_path_to(light))
		var room_mask := mask_at(vessel.to_local(light.global_position))
		if "SubmergedHold_C9" in lid:
			room_mask = 64
		elif "LowerDeck_C8" in lid:
			room_mask = 32
		light.light_cull_mask = room_mask | 128
		if light.get_parent() is CharacterBody3D:
			continue
		var is_ext_shadow := light.name in primary_exterior_shadows
		var is_int_shadow := light.name in primary_interior_shadows
		if is_int_shadow:
			light.shadow_bias = 0.028
			light.shadow_normal_bias = 0.95
			light.shadow_blur = 1.65
		var light_entry := {
			"node": light,
			"room": room_mask,
			"base_energy": light.light_energy,
			"ext_shadow": is_ext_shadow,
			"int_shadow": is_int_shadow,
		}
		local_lights.append(light_entry)
		if is_ext_shadow or is_int_shadow:
			_shadow_lights.append(light_entry)
		light.shadow_enabled = false
		if light.name in ["C9_DepthGlimmer", "C9_HoldAmbient"]:
			light.light_energy = 0.0 # Only the breach, hatch spill and carried lamps provide light below.
	var caustic_init := vessel.find_child("C9_CausticsOverlay", true, false) as MeshInstance3D
	if caustic_init:
		_c9_caustic_mat = caustic_init.get_active_material(0) as ShaderMaterial
	var flood_init := vessel.find_child("C8_FloodWater", true, false) as MeshInstance3D
	if flood_init:
		_c8_flood_mat = flood_init.get_active_material(0) as ShaderMaterial
	var c8_sh_holder := vessel.find_child("C8LightShaft_P11Stair", true, false)
	if c8_sh_holder:
		var c8_cone := c8_sh_holder.get_node_or_null("ShaftCone") as MeshInstance3D
		if c8_cone:
			_c8_shaft_mat = c8_cone.material_override as ShaderMaterial
		var c8_pool := c8_sh_holder.get_node_or_null("ShaftPoolDecal") as MeshInstance3D
		if c8_pool:
			_c8_pool_decal_mat = c8_pool.material_override as StandardMaterial3D
	var c9_sh := vessel.find_child("UnderwaterLightShaft", true, false) as MeshInstance3D
	if c9_sh:
		_c9_shaft_mat = c9_sh.material_override as ShaderMaterial
	var c9_portal := vessel.find_child("C9_SternPortalBackdrop", true, false) as MeshInstance3D
	if c9_portal:
		_c9_portal_mat = c9_portal.material_override as ShaderMaterial
	for actor in vessel.get_children():
		_register_actor(actor)
	vessel.child_entered_tree.connect(_register_actor)
	vessel.child_exiting_tree.connect(_unregister_actor)
	_build_controls()
	ready_for_review = true
	apply_state(true)

func _register_actor(actor: Node) -> void:
	if actor is PlayerToken and actor not in actors:
		actors.append(actor)

func _unregister_actor(actor: Node) -> void:
	if actor is PlayerToken:
		actors.erase(actor)

func mask_at(p: Vector3) -> int:
	if p.x < Structure.STERN_X - 0.5 or p.x > Structure.BOW_X + 0.5 or absf(p.z) > Structure.get_beam_at(clampf(p.x, Structure.STERN_X, Structure.BOW_X)) + 0.5: return 1
	if p.y < -4.15: return 64
	if p.y < -1.1: return 32
	if p.y < 2.75 and p.x < -13.3 and p.x > -30.8: return 2 if p.z < 0 else 4
	if p.y < 2.75 and p.x > 13.3 and p.x < 30.8: return 8 if p.z < 0 else 16
	return 1

func _optimize_scene_geometry(main: Node3D) -> void:
	# 1. Reducir teselación sobredimensionada en primitivas pequeñas (SphereMesh 64x32 = 4,224 tris en gemas/cabezas)
	#    y desactivar proyección de sombras en micro-decoración (< 0.72m) y planos horizontales base.
	for mesh_inst: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if not mesh_inst.mesh:
			continue
		var m := mesh_inst.mesh
		if m is SphereMesh:
			var sm := m as SphereMesh
			if sm.radius <= 0.45 and sm.radial_segments > 14:
				sm.radial_segments = 14
				sm.rings = 8
			elif sm.radius <= 1.25 and sm.radial_segments > 20:
				sm.radial_segments = 20
				sm.rings = 10
		elif m is TorusMesh:
			var tm := m as TorusMesh
			if tm.outer_radius <= 0.40 and tm.rings > 16:
				tm.rings = 16
				tm.ring_segments = 8
		elif m is CylinderMesh:
			var cm := m as CylinderMesh
			if maxf(cm.top_radius, cm.bottom_radius) <= 0.16 and cm.radial_segments > 10:
				cm.radial_segments = 10
				cm.rings = 1

		var nm := String(mesh_inst.name)
		var is_flat_base := (
			nm.begins_with("Floor_") or nm.begins_with("Deck_") or nm.begins_with("CaptainCarpet")
			or nm == "ConstructionShell" or nm == "SeabedTerrain" or nm == "OceanHorizon"
			or "Water" in nm or "Caustics" in nm or "Shadow" in nm or "BlobShadow" in nm
		)
		if is_flat_base:
			mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue

		if mesh_inst.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			var aabb := mesh_inst.get_aabb()
			var max_dim := aabb.size.length() * mesh_inst.scale.length() * 0.577
			var parent_nm := String(mesh_inst.get_parent().name) if mesh_inst.get_parent() else ""
			var protected := ("Door" in parent_nm or "Bulkhead" in nm or "Hull" in nm or "Frame" in nm or "Mast" in nm or "Beam" in nm or "Stanchion" in nm or "Rail" in nm or "Blocker" in parent_nm or "Rib" in nm or "Dragon" in parent_nm or "Chest" in nm or "Anchor" in nm)
			if max_dim < 0.72 and not protected:
				mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			# EXP01-R2 Fase 10: Underwater submerged meshes & far outer perimeter reefs do not cast visible deck shadows
			if mesh_inst.is_inside_tree() and not protected:
				var wpos := mesh_inst.global_position
				var top_y := wpos.y + aabb.end.y * maxf(0.1, absf(mesh_inst.scale.y))
				if top_y < -3.05 or absf(wpos.x) > 38.0 or absf(wpos.z) > 24.0:
					mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _batch_static_containers(main: Node3D) -> void:
	# 2. Fusionar hojas estáticas anónimas por (material, capa de sala, sombra) DESPUÉS de _catalogue_surfaces
	#    para respetar C4/C5/C6/C7 y variantes húmedas sin cruzar salas ni romper nodos con nombre.
	var safe_batch_containers := [
		"C3_BrowBalustrade", "C2_BrowBalustrade", "SternGallery",
		"Bulwark_Waist_Port", "Bulwark_Waist_Front",
		"HullLowerStanchions_C8", "HullHoldStanchions_C9",
		"Bunk_16", "Bunk_18", "Bunk_21", "MainMastRigging",
		"C3_AgingAndNarrative", "Zone_C1_MainDeck", "Zone_C2_Forecastle",
		"Zone_C3_PoopDeck", "AftCabins_C4_C5",
		"ForeCabins_C6_C7", "LowerDeck_C8", "SubmergedHold_C9",
		"C8_TripleADressing", "C9_TripleADressing",
		"SternReef", "BowReef", "DragonBones", "Ribs", "VertebraeSpine",
		"BowDragonRemains", "DistantSkeletalSpires", "ShipHull", "ShipConstruction", "Rigging",
	]
	for cname in safe_batch_containers:
		var node := main.find_child(cname, true, false) as Node3D
		if node:
			Geometry.merge_static_meshes(node)
	for lan_node: Node3D in main.find_children("LanternHousing", "Node3D", true, false):
		Geometry.merge_static_meshes(lan_node)

func _catalogue_surfaces(main: Node3D) -> void:
	var variants: Dictionary = {}
	for mesh: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		var id := str(main.get_path_to(mesh))
		if "Stairs_C1_C8" in id or "LanternGroup_C8" in id:
			mesh.layers = 1 | 32
			continue
		var interior := "AftCabins_C4_C5" in id or "ForeCabins_C6_C7" in id or "LowerDeck_C8" in id or "SubmergedHold_C9" in id
		if interior:
			var center := vessel.to_local(mesh.to_global(mesh.get_aabb().get_center()))
			if "SubmergedHold_C9" in id:
				mesh.layers = 64
			elif "LowerDeck_C8" in id:
				mesh.layers = 32
			else:
				mesh.layers = mask_at(center)
			if "Floor_Aft" in id or "Spine_Aft" in id: mesh.layers = 2 | 4
			if "Floor_Fore" in id or "Spine_Fore" in id: mesh.layers = 8 | 16
			# Los mamparos frontales exteriores dan al combés/cubierta principal abierta C1; deben recibir sol directo (capa 1)
			if "Bulkhead_Front" in id or "Outboard" in id or "UnderStair" in id or "Door" in id or "Wall_" in id:
				mesh.layers = 1 | mask_at(center)
			continue
		if not mesh.mesh: continue
		for surface in range(mesh.mesh.get_surface_count()):
			var original := mesh.get_active_material(surface)
			var wettable: bool = original is StandardMaterial3D and original.albedo_texture != null and original.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			var wet_shader: bool = original is ShaderMaterial and ("hull_weathered" in original.shader.resource_path or "kenney_weathered" in original.shader.resource_path or "cloth_sail" in original.shader.resource_path or "wreck_plank" in original.shader.resource_path or "coastal_basalt" in original.shader.resource_path or "dragon_bone" in original.shader.resource_path)
			if not wettable and not wet_shader: continue
			var key := original.get_instance_id()
			var variant: Material
			if variants.has(key):
				variant = variants[key]
			else:
				variant = original.duplicate()
				variants[key] = variant
				if wettable:
					wet_materials.append({"material": variant, "albedo": variant.albedo_color, "roughness": variant.roughness, "specular": variant.metallic_specular})
				else:
					shader_materials.append(variant)
			if mesh.material_override: mesh.material_override = variant
			else: mesh.set_surface_override_material(surface, variant)

func set_weather(value: String, immediate: bool = false) -> bool:
	if value not in WEATHER: return false
	weather = value
	target_wetness = 1.0 if value == "storm" else (0.7 if value == "rain" else 0.0)
	if immediate: wetness = target_wetness
	if ready_for_review: apply_state(immediate)
	return true

func _build_shadow_blockers(main: Node3D) -> void:
	# Cutaway walls must keep blocking the neighbouring room's light even while
	# their visible faces are hidden. These copies cast shadows only, never collide.
	var blockers := Node3D.new()
	blockers.name = "InteriorShadowBlockers"
	blockers.visible = false
	add_child(blockers)
	_shadow_blockers_node = blockers
	for original: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if not original.mesh or not (original.name.begins_with("Bulkhead") or original.name.begins_with("HullInner")): continue
		var copy := MeshInstance3D.new()
		copy.name = str(original.name) + "_Shadow"
		copy.mesh = original.mesh
		copy.layers = original.layers
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		blockers.add_child(copy)
		copy.global_transform = original.global_transform

func set_time_of_day(value: String) -> bool:
	if value not in TIMES: return false
	time_of_day = value
	if ready_for_review: apply_state(true)
	return true

func set_tide_state(value: String) -> bool:
	var norm := SeaStateProfile.normalize_tide(value)
	if norm not in TIDES: return false
	tide_state = norm
	if ready_for_review: apply_state(true)
	return true

func _on_global_tide_changed(new_tide: String) -> void:
	set_tide_state(new_tide)

func set_reduced_effects(value: bool) -> void:
	reduced_effects = value
	if ready_for_review: apply_state(true)

func _process(delta: float) -> void:
	if not ready_for_review: return
	var next_wetness := move_toward(wetness, target_wetness, delta * 0.18)
	if not is_equal_approx(next_wetness, wetness):
		wetness = next_wetness
		_apply_wetness()
	sync_zone_lighting(true)
	_sync_swimmer_visibility()

func _sync_swimmer_visibility() -> void:
	if not water:
		return
	var swimmers := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
	var hold_swimmers := swimmers.duplicate()
	var sea_count := 0
	var hold_count := 0
	for actor in actors:
		if not is_instance_valid(actor) or not actor is PlayerToken or actor.is_npc or not actor.is_visible_in_tree() or not actor.aquatic.in_water:
			continue
		# The local reveal covers the body and the rising bubbles during a dive.
		var centre: Vector3 = actor.global_position + Vector3.UP * actor.target_height * (0.49 if actor.aquatic.submerged else 0.27)
		var radius := maxf(1.2, actor.target_height * 0.87) if actor.aquatic.submerged else maxf(0.8, actor.target_height * 0.68)
		var optical_volume := Vector4(centre.x, centre.y, centre.z, radius)
		if actor.in_open_ocean and sea_count < swimmers.size():
			swimmers[sea_count] = optical_volume
			sea_count += 1
		elif actor.aquatic.submerged and hold_count < hold_swimmers.size():
			hold_swimmers[hold_count] = optical_volume
			hold_count += 1
	if swimmers != _last_swimmers:
		_last_swimmers = swimmers
		water.set_shader_parameter("swimmers", swimmers)
	if hold_water and hold_swimmers != _last_hold_swimmers:
		_last_hold_swimmers = hold_swimmers
		hold_water.set_shader_parameter("swimmers", hold_swimmers)

func _apply_wetness() -> void:
	for entry in wet_materials:
		var mat: StandardMaterial3D = entry["material"]
		mat.albedo_color = entry["albedo"] * Color(1.0 - wetness * 0.22, 1.0 - wetness * 0.19, 1.0 - wetness * 0.16, 1.0)
		mat.roughness = lerpf(entry["roughness"], 0.46, wetness)
		mat.metallic_specular = lerpf(entry["specular"], 0.28, wetness)
	for mat in shader_materials:
		mat.set_shader_parameter("rain_wetness", wetness)
		if "cloth_sail" in mat.shader.resource_path:
			mat.set_shader_parameter("wind_amplitude", 0.035 if reduced_effects else (0.24 if weather == "storm" else 0.12))
			mat.set_shader_parameter("tear_flutter", 0.06 if reduced_effects else (0.45 if weather == "storm" else 0.22))

func apply_state(_immediate: bool = true) -> void:
	var night := time_of_day == "night"
	var dusk := time_of_day == "dusk"
	var overcast := weather in ["rain", "storm", "fog"]
	# Atmósfera marina de mayor contraste y profundidad (sol cálido vs sombra atlántica fría, golden-hour más expresivo y bruma costera)
	var overcast_mul := (0.76 if night else 0.58) if overcast else 1.0
	sun.light_energy = (0.48 if night else (1.24 if dusk else 1.48)) * overcast_mul
	sun.light_color = Color("#9ec2eb") if night else (Color("#ffbe76") if dusk else Color("#fff2dc"))
	sun.rotation_degrees = Vector3(-19 if dusk else (-44 if night else -46), -34 if night else (-32 if dusk else -40), 0)
	_ext_ambient_color = Color("#5b7da6") if night else (Color("#7b8fa6") if dusk else Color("#7ea2b8"))
	_ext_ambient_energy = 0.36 if night else (0.40 if dusk else 0.50)
	environment.ambient_light_color = _ext_ambient_color
	environment.ambient_light_energy = _ext_ambient_energy
	environment.ssao_intensity = 0.96
	environment.ssao_power = 1.18
	environment.ssao_radius = 0.88
	environment.glow_intensity = 0.30
	environment.glow_bloom = 0.04
	exterior_fog_density = 0.0115 if weather == "fog" else (0.0044 if weather == "storm" else 0.0023)
	# EXP01-R2 Fase 10: Analytic exponential fog + aerial perspective avoids heavy 3D froxel volumetric raymarching on MX350!
	environment.volumetric_fog_enabled = false
	environment.fog_enabled = true
	environment.fog_density = exterior_fog_density * (1.28 if weather == "fog" else 0.88)
	_ext_fog_color = Color("#4d6988") if night else (Color("#b89586") if dusk else Color("#9db8c6"))
	_ext_fog_aerial = 0.70 if weather == "fog" else 0.60
	environment.fog_light_color = _ext_fog_color
	environment.fog_aerial_perspective = _ext_fog_aerial
	environment.volumetric_fog_density = exterior_fog_density
	environment.volumetric_fog_albedo = Color("#4d6988") if night else (Color("#b08d7e") if dusk else Color("#9cb4bd"))
	environment.volumetric_fog_emission_energy = 0.0
	sky_material.sky_top_color = Color("#0e1b30") if night else (Color("#4a4566") if dusk else Color("#4f7b96"))
	sky_material.sky_horizon_color = Color("#344c68") if night else (Color("#d49e7c") if dusk else Color("#b6ccd0"))
	if overcast:
		sky_material.sky_top_color = sky_material.sky_top_color.lerp(Color("#3b5060") if night else Color("#4e626d"), 0.48)
		sky_material.sky_horizon_color = sky_material.sky_horizon_color.lerp(Color("#546b7d") if night else Color("#788c95"), 0.42)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	sky_material.ground_bottom_color = Color("#0a1524") if night else (Color("#272530") if dusk else Color("#15303c"))
	var fresnel_col: Color = sky_material.sky_horizon_color.lerp(Color("#3f6f7e"), 0.36)
	var distant_col: Color = Color("#133644")
	var fresnel_str: float = 0.52
	if night:
		fresnel_col = Color("#284360").lerp(sky_material.sky_horizon_color, 0.45)
		distant_col = Color("#102234")
		fresnel_str = 0.56
	elif dusk:
		fresnel_col = Color("#48546b").lerp(sky_material.sky_horizon_color, 0.36)
		distant_col = Color("#16293b")
		fresnel_str = 0.54
	if overcast:
		fresnel_col = fresnel_col.lerp(Color("#465d6a"), 0.40)
		distant_col = distant_col.lerp(Color("#1d303c"), 0.40)
	var sea := SeaStateProfile.compute(tide_state, weather, reduced_effects)
	var amp: float = float(sea["pecio_wave_amp"])
	var spd: float = float(sea["pecio_wave_speed"])
	var foam_d: float = float(sea["pecio_foam_dist"])
	var storm_f: float = float(sea["storm_factor"])
	var tide_e: float = float(sea["tide_energy"])
	var tide_y := lerpf(-0.26, 0.28, tide_e)
	if is_instance_valid(_ocean_mesh_node):
		_ocean_mesh_node.position.y = _ocean_base_y + tide_y
	water.set_shader_parameter("fresnel_sky_color", fresnel_col)
	water.set_shader_parameter("distant_color_tint", distant_col)
	water.set_shader_parameter("fresnel_strength", fresnel_str)
	water.set_shader_parameter("wave_amplitude", amp)
	water.set_shader_parameter("wave_speed", spd)
	water.set_shader_parameter("foam_distance", foam_d)
	water.set_shader_parameter("storm_factor", storm_f)
	water.set_shader_parameter("tide_energy", tide_e)
	var breach_light := vessel.find_child("C9_SternBreachGlow", true, false) as OmniLight3D
	if breach_light: breach_light.light_energy = 0.55 if night else (1.90 if dusk else 4.20)
	Waves.current_amplitude = amp
	Waves.current_speed = spd
	Waves.current_tide_offset = tide_y
	var boat := get_parent().find_child("Rowboat", true, false)
	if boat:
		boat.wave_amplitude = Waves.current_amplitude
		if "wave_speed" in boat:
			boat.wave_speed = Waves.current_speed
	if vfx and vfx.has_method("set_time_lighting"):
		vfx.call("set_time_lighting", time_of_day, weather)
	_apply_wetness()
	_last_zone_sig = ""
	sync_zone_lighting(true)

func sync_zone_lighting(from_process: bool = false) -> void:
	var zone_sig := "%s|%s|%s|%d" % [roof.current_interior_state, time_of_day, weather, int(reduced_effects)]
	var zone_changed := (zone_sig != _last_zone_sig)
	_actor_light_tick += 1
	if from_process and not zone_changed and (_actor_light_tick % 4 != 0):
		return
	var active_mask := 1
	match roof.current_interior_state:
		"aft_c4_port": active_mask = 2
		"aft_c5_stbd": active_mask = 4
		"aft_c4_c5": active_mask = 2 | 4
		"fore_c6_port": active_mask = 8
		"fore_c7_stbd": active_mask = 16
		"fore_c6_c7": active_mask = 8 | 16
		"lower_c8_bilge": active_mask = 32
		"lower_c9_hold": active_mask = 64
		"lower_c8_c9": active_mask = 32 | 64
	var interior: bool = roof.current_interior_state != "exterior"
	var in_lower_bilge: bool = roof.current_interior_state in ["lower_c8_bilge", "lower_c9_hold", "lower_c8_c9"]
	var exterior_dark := time_of_day != "day"
	if zone_changed:
		_last_zone_sig = zone_sig
		if is_instance_valid(_shadow_blockers_node):
			_shadow_blockers_node.visible = interior
		if is_instance_valid(sun):
			sun.visible = not in_lower_bilge
		var wx_mul := 0.56 if weather == "storm" else (0.70 if weather in ["rain", "fog"] else 1.0)
		var fx_mul := 0.62 if reduced_effects else 1.0
		var shaft_mul := (0.20 if time_of_day == "night" else (0.62 if time_of_day == "dusk" else 1.0)) * wx_mul
		var cabin_day_mul := (0.14 if time_of_day == "night" else (0.58 if time_of_day == "dusk" else 1.0)) * wx_mul
		var lower_fill_mul := (0.14 if time_of_day == "night" else (0.54 if time_of_day == "dusk" else 1.0)) * (0.78 if weather == "storm" else 1.0)
		var c8_shaft_light_col := Color("#6a94be") if time_of_day == "night" else (Color("#f0bc88") if time_of_day == "dusk" else Color("#d6ebe4"))
		for entry in local_lights:
			var lnode: OmniLight3D = entry["node"]
			var active_room: bool = (entry["room"] & active_mask) != 0
			lnode.visible = active_room
			if lnode.has_meta("c8_shaft_base_energy"):
				lnode.light_energy = float(lnode.get_meta("c8_shaft_base_energy")) * shaft_mul
				lnode.light_color = c8_shaft_light_col
			elif lnode.name in ["C4_InteriorFill", "C4_SternWindowGlow", "C5_InteriorFill", "C5_WindowGlow", "C6_InteriorFill", "C6_PortraitDaylight", "C7_InteriorFill", "C7_WindowGlow"]:
				lnode.light_energy = float(entry["base_energy"]) * cabin_day_mul
			elif lnode.name in ["C8_WaterGlimmer", "C8_AftFill", "C8_ForeFill", "C8_BowFill", "C8_MidPortBounce", "HoldBreachWater_Glow", "HoldStairHatch_Glow", "HoldBowSpill_Glow", "HoldChestSpill_Glow", "C9_SternPortalBacklight"]:
				lnode.light_energy = float(entry["base_energy"]) * lower_fill_mul
			elif lnode.name == "C9_SternBreachGlow":
				lnode.light_energy = (0.55 if time_of_day == "night" else (1.90 if time_of_day == "dusk" else 4.20)) * wx_mul
		if in_lower_bilge:
			# Sentina C8 en penumbra húmeda y Bodega C9 submarina oscura/opresiva fiel al canon (sin neón)
			var is_c9: bool = roof.current_interior_state == "lower_c9_hold"
			environment.background_mode = Environment.BG_COLOR
			environment.background_color = Color("#02080c") if is_c9 else Color("#060e14")
			environment.fog_light_color = Color("#041118") if is_c9 else Color("#0a1820")
			environment.fog_aerial_perspective = 0.0
			environment.fog_sun_scatter = 0.0
			environment.ambient_light_color = (Color("#091a24") if time_of_day == "night" else (Color("#102936") if time_of_day == "dusk" else Color("#163544"))) if is_c9 else (Color("#182c3a") if time_of_day == "night" else (Color("#526068") if time_of_day == "dusk" else Color("#6e8884")))
			environment.ambient_light_energy = (0.05 if time_of_day == "night" else (0.11 if time_of_day == "dusk" else 0.21)) if is_c9 else (0.14 if time_of_day == "night" else (0.23 if time_of_day == "dusk" else 0.31))
			environment.ssao_intensity = 1.18
			environment.glow_intensity = 0.18 if is_c9 else 0.22
			environment.glow_bloom = 0.015 if is_c9 else 0.025
		else:
			environment.background_mode = Environment.BG_SKY
			environment.fog_light_color = _ext_fog_color
			environment.fog_aerial_perspective = _ext_fog_aerial
			environment.ambient_light_color = _ext_ambient_color
			environment.ambient_light_energy = _ext_ambient_energy
			environment.ssao_intensity = 0.96
			environment.glow_intensity = 0.30
			environment.glow_bloom = 0.04
		var eff_fog := (0.0034 if roof.current_interior_state == "lower_c9_hold" else (0.0014 if in_lower_bilge else 0.0006)) if interior else exterior_fog_density
		environment.volumetric_fog_density = eff_fog
		environment.fog_density = eff_fog * (1.28 if weather == "fog" and not interior else 0.88)
		vfx.set_environment(weather, interior, reduced_effects)
		if _c9_caustic_mat:
			_c9_caustic_mat.set_shader_parameter("light_energy", (0.06 if time_of_day == "night" else (0.18 if time_of_day == "dusk" else 0.34)) * wx_mul)
		if _c8_flood_mat:
			_c8_flood_mat.set_shader_parameter("caustic_energy", (0.04 if time_of_day == "night" else (0.10 if time_of_day == "dusk" else 0.14)) * wx_mul)
			_c8_flood_mat.set_shader_parameter("daylight_tint", Color(0.28, 0.42, 0.56, 1.0) if time_of_day == "night" else (Color(0.86, 0.72, 0.58, 1.0) if time_of_day == "dusk" else Color(0.88, 0.96, 0.94, 1.0)))
		if _c8_shaft_mat:
			_c8_shaft_mat.set_shader_parameter("shaft_color", Color(0.42, 0.62, 0.82, 1.0) if time_of_day == "night" else (Color(0.95, 0.74, 0.48, 1.0) if time_of_day == "dusk" else Color(0.82, 0.94, 0.90, 1.0)))
			_c8_shaft_mat.set_shader_parameter("intensity", (0.05 if time_of_day == "night" else (0.16 if time_of_day == "dusk" else 0.21)) * wx_mul * fx_mul)
		if _c8_pool_decal_mat:
			var pcol := Color(0.42, 0.62, 0.80, 0.08) if time_of_day == "night" else (Color(0.94, 0.76, 0.54, 0.18) if time_of_day == "dusk" else Color(0.78, 0.94, 0.90, 0.24))
			pcol.a *= wx_mul
			_c8_pool_decal_mat.albedo_color = pcol
		if _c9_shaft_mat:
			_c9_shaft_mat.set_shader_parameter("shaft_color", Color(0.10, 0.30, 0.40, 1.0) if time_of_day == "night" else (Color(0.16, 0.44, 0.54, 1.0) if time_of_day == "dusk" else Color(0.20, 0.54, 0.64, 1.0)))
			_c9_shaft_mat.set_shader_parameter("intensity", (0.04 if time_of_day == "night" else (0.10 if time_of_day == "dusk" else 0.16)) * wx_mul * fx_mul)
		if _c9_portal_mat:
			_c9_portal_mat.set_shader_parameter("portal_energy", (0.22 if time_of_day == "night" else (0.54 if time_of_day == "dusk" else 0.92)) * wx_mul)
	# Solo las luces activas Y encendidas proyectan sombra (ahorra 100% de shadow passes de faroles apagados en MX350)
	for entry in _shadow_lights:
		var lnode: OmniLight3D = entry["node"]
		var active_room: bool = (entry["room"] & active_mask) != 0
		var lit_now: bool = lnode.light_energy > 0.05
		var want_shadow := false
		if entry.get("ext_shadow", false):
			want_shadow = active_room and exterior_dark and lit_now
		elif entry.get("int_shadow", false):
			want_shadow = active_room and interior and lit_now
		if lnode.shadow_enabled != want_shadow:
			lnode.shadow_enabled = want_shadow
	var fill_tint := Color("#d0dded") if time_of_day == "night" else (Color("#ffe5c9") if time_of_day == "dusk" else Color("#f2f4f0"))
	var fill_energy := 0.29 if time_of_day == "day" else (0.24 if time_of_day == "dusk" else 0.20)
	if weather != "clear":
		fill_tint = fill_tint.lerp(Color("#b8c9d2"), .45)
		fill_energy *= 0.84
	var c9_has_carried_light := false
	for actor: PlayerToken in actors:
		var lp := vessel.to_local(actor.global_position)
		var room := mask_at(lp)
		if (active_mask & 32) != 0 and room == 1 and lp.y < -0.58 and absf(lp.x) <= 30.8 and absf(lp.z) <= Structure.get_beam_at(clampf(lp.x, Structure.STERN_X, Structure.BOW_X)) + 0.5:
			room = 32
		var light := actor.carried_light
		var lamp_mask := room | 128
		if light and light.light_cull_mask != lamp_mask:
			light.light_cull_mask = lamp_mask
		if room == 64 and light and light.visible and light.light_energy > 0.25:
			c9_has_carried_light = true
		var tint := fill_tint
		var energy := fill_energy
		if room == 64:
			tint = Color("#284e60") if time_of_day == "night" else (Color("#3a6a7c") if time_of_day == "dusk" else Color("#4a8092"))
			energy = (0.28 if c9_has_carried_light else (0.06 if time_of_day == "night" else (0.10 if time_of_day == "dusk" else 0.14)))
		elif room == 32:
			tint = Color("#7c9eb8") if time_of_day == "night" else (Color("#c8b69e") if time_of_day == "dusk" else Color("#a8cec6"))
			energy = 0.15 if time_of_day == "night" else (0.24 if time_of_day == "dusk" else 0.32)
		elif room != 1:
			tint = Color("#eedbc4")
			energy = 0.22
		actor.set_area_lighting(room, tint, energy)
	if _c9_caustic_mat and roof.current_interior_state == "lower_c9_hold":
		var wx_c9 := 0.56 if weather == "storm" else (0.70 if weather in ["rain", "fog"] else 1.0)
		var base_c9_e := (0.06 if time_of_day == "night" else (0.18 if time_of_day == "dusk" else 0.34)) * wx_c9
		_c9_caustic_mat.set_shader_parameter("light_energy", base_c9_e + (0.18 if c9_has_carried_light else 0.0))

func _build_horizon(ocean: MeshInstance3D) -> void:
	var st := Geometry.begin(ocean.get_active_material(0))
	for side in range(4):
		for i in range(128):
			var t0 := -1.0 + 2.0 * float(i) / 128.0
			var t1 := -1.0 + 2.0 * float(i + 1) / 128.0
			var a: Vector3
			var b: Vector3
			var c: Vector3
			var d: Vector3
			if side < 2:
				var sign_z := -1.0 if side == 0 else 1.0
				a = Vector3(t0 * 140, 0, sign_z * 120); b = Vector3(t1 * 140, 0, sign_z * 120)
				c = Vector3(t1 * 1000, 0, sign_z * 1000); d = Vector3(t0 * 1000, 0, sign_z * 1000)
			else:
				var sign_x := -1.0 if side == 2 else 1.0
				a = Vector3(sign_x * 140, 0, t0 * 120); b = Vector3(sign_x * 140, 0, t1 * 120)
				c = Vector3(sign_x * 1000, 0, t1 * 1000); d = Vector3(sign_x * 1000, 0, t0 * 1000)
			if side in [0, 3]: Geometry.quad(st, d, c, b, a)
			else: Geometry.quad(st, a, b, c, d)
	var horizon := Geometry.commit(ocean, "OceanHorizon", st)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_controls() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 110
	add_child(hud_layer)
	var anchor := Control.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(anchor)
	hud_toggle_button = Button.new()
	hud_toggle_button.text = "Ambiente · F6"
	hud_toggle_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hud_toggle_button.position = Vector2(-175, 18)
	hud_toggle_button.size = Vector2(155, 34)
	hud_toggle_button.visible = not external_ui_managed
	anchor.add_child(hud_toggle_button)
	controls = PanelContainer.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls.position = Vector2(-265, 62)
	controls.custom_minimum_size = Vector2(245, 0)
	anchor.add_child(controls)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	controls.add_child(box)
	var title := Label.new(); title.text = "Hora y tiempo"; box.add_child(title)
	var times := OptionButton.new()
	for label in ["Día", "Atardecer", "Noche"]: times.add_item(label)
	times.item_selected.connect(func(index): set_time_of_day(TIMES[index]))
	box.add_child(times)
	var climates := OptionButton.new()
	for label in ["Despejado", "Lluvia", "Tormenta", "Bruma"]: climates.add_item(label)
	climates.item_selected.connect(func(index): set_weather(WEATHER[index]))
	box.add_child(climates)
	var gentle := CheckButton.new(); gentle.text = "Efectos suaves"
	gentle.toggled.connect(set_reduced_effects); box.add_child(gentle)
	controls.hide()
	hud_toggle_button.pressed.connect(func(): controls.visible = not controls.visible)

func set_external_ui_managed(managed: bool) -> void:
	external_ui_managed = managed
	if hud_toggle_button:
		hud_toggle_button.visible = not external_ui_managed
	if external_ui_managed and controls:
		controls.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		controls.visible = not controls.visible
		get_viewport().set_input_as_handled()
