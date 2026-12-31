class_name PlayerToken
extends CharacterBody3D

# ==============================================================================
# TOKEN 2.5D CANONICO DE PERSONAJE - EL RETIRO DEL DRAGON
# ==============================================================================

const Structure = preload("res://scripts/retreat_structure.gd")
const Catalog = preload("res://scripts/character_sprite_catalog.gd")
const Registry = preload("res://characters/registry.gd")
const SeatSurface = preload("res://scripts/seated_character_surface.gd")
const RowboatMotion = preload("res://scripts/rowboat_motion.gd")
const RestSurface = preload("res://scripts/resting_character_surface.gd")
const AquaticState = preload("res://scripts/aquatic_state.gd")
const AquaticEffects = preload("res://scripts/aquatic_vfx.gd")

@export var token_name: String = "Mia"
@export var token_texture: Texture2D
@export var target_height: float = 1.95
@export var speed: float = 6.0
@export var camera: Camera3D
@export var is_active_player: bool = false
@export var is_npc: bool = false
@export var has_carried_light: bool = true
@export var ring_color: Color = Color(0.95, 0.78, 0.32, 0.88)

@export var hframes: int = 1
@export var vframes: int = 1
@export var default_frame: int = 0

@onready var sprite: Sprite3D = get_node_or_null("Sprite3D") as Sprite3D
@onready var collision: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
@onready var _retreat_boundary := get_node_or_null("../TacticalGridOverlay") as TacticalGridOverlay

signal zone_changed(new_zone: Dictionary)
signal rest_released(bed_id: String)
signal seat_released(seat_id: String)

var carried_light: OmniLight3D
var torch_sparks: GPUParticles3D
var contact_shadow: MeshInstance3D
var selection_ring: MeshInstance3D
var action_vfx_sprite: Sprite3D
var _seat_surface: MeshInstance3D
var _seat_heading := Vector3.ZERO
var _seat_feet := Vector3.ZERO
var _seat_drape_radius := 0.0
var resting_on := ""
var seated_on := ""
var _rest_bed: Dictionary = {}
var _rest_surface: MeshInstance3D
var _action_is_gentle_pray: bool = false

var char_key: String = "cleric"
var char_profile: Dictionary = {}
var anim_clips: Dictionary = {}

# Estado de zona y locomocion
var current_zone: Dictionary = {}
var current_elevation: float = 0.25
var input_override: Vector2 = Vector2.ZERO
var is_transitioning: bool = false

# Estado de animacion y clips 8-dir
var _pose_world_heading := Vector3.ZERO
var facing_dir: String = "s":
	set(value):
		facing_dir = value
		_pose_world_heading = Vector3.ZERO
var current_anim: String = "idle"
# Shoulder line above the authored foot pivot, measured at 90 px per stature.
# One value per view preserves the vertical movement within each stroke.
const SWIM_WATERLINE := {
	"sw-maria": {"n": 65, "ne": 69, "e": 16, "se": 35, "s": 17, "sw": 36, "w": 16, "nw": 70},
	"sw-mike": {"n": 64, "ne": 64, "e": 30, "se": 22, "s": 18, "sw": 27, "w": 19, "nw": 67},
	"sw-mia": {"n": 57, "ne": 33, "e": 18, "se": 28, "s": 16, "sw": 28, "w": 18, "nw": 33},
}
var _swim_line := 0.0
var active_clip_frames: Array = []
var active_clip_definition := ""
var active_clip_fps: float = 4.0
var active_clip_loop: bool = true
var active_clip_flip_h: bool = false
var active_clip_drawn_motion: bool = false
var _compass_idle := false
var active_clip_grounded_pose: bool = false
var anim_frame_idx: int = 0
var anim_timer: float = 0.0
var action_lock_timer: float = 0.0
var action_anim_name: String = ""

# Estados jugables
var is_sprinting: bool = false
var is_stealth: bool = false
var is_sitting: bool = false
var is_prone: bool = false
var is_defeated: bool = false
var is_in_combat_stance: bool = false
var in_water: bool = false
var in_shallow_water: bool = false
var in_deep_water: bool = false
var in_open_ocean: bool = false
var in_lagoon: bool = false
var aquatic := AquaticState.new()
var aquatic_effects: Node3D
var _aquatic_environment: Node
var _layout_builder: Node
var _suffocation_speed_factor: float = 1.0
var _sea_current_notice_cd: float = 0.0
const WET_MAX_DISTANCE_M: float = 15.0

var wetness_remaining_s: float = 0.0
var _wetness_max_s: float = 150.0
var wet_distance_remaining_m: float = 0.0
var _was_in_water: bool = false
var _footprint_step_dist: float = 0.0
var _sand_step_dist: float = 0.0
var _audio_step_dist: float = 0.0
var _footprint_left: bool = false
var _last_wet_world_pos: Vector3 = Vector3.INF
var _splash_cooldown: float = 0.0
var _splash_particles: GPUParticles3D = null
var _wet_footprints: Array[Dictionary] = []

static var _shared_footprint_tex: Texture2D = null

# Salto parabolico y micro-animaciones procedurales
var is_jumping: bool = false
var jump_timer: float = 0.0
var jump_duration: float = 0.56
var jump_peak_height: float = 1.05
var walk_cycle: float = 0.0
var idle_breath_time: float = 0.0
var hit_elapsed := 1.0
var hit_direction := Vector3.ZERO
var vfx_timer: float = 0.0
var vfx_duration: float = 0.38
var vfx_mode: String = ""
var npc_ai_timer: float = 0.0
var current_height_scale: float = 1.0
var current_floor_offset: float = 0.0

# Antorcha viva
var is_torch_lit: bool = false
var flicker_time: float = 0.0

# Silueta rayo-X cuando la ficha queda detrás de roca/muros
var silhouette_mesh: MeshInstance3D
var _silhouette_mat: ShaderMaterial
static var _silhouette_shader_res: Shader
var _world_occluded: bool = false
var _occ_check_timer: float = 0.0

static var _shared_slash_tex: Texture2D
static var _shared_spell_tex: Texture2D

func _ready() -> void:
	floor_max_angle = deg_to_rad(68.0)
	floor_snap_length = 0.65
	add_to_group("party_tokens")
	if not is_npc:
		collision_layer = 5
		collision_mask = 3
	safe_margin = 0.04
	floor_constant_speed = true
	floor_stop_on_slope = true

	# Mantener el transform de la escena; solo usar spawn canonico si no hay posicion asignada
	if global_position.is_equal_approx(Vector3.ZERO):
		global_position = Structure.LANDMARKS["spawn"]["world_pos"]

	var resolve_src: String = token_name if not token_name.is_empty() else String(name)
	var defer_hidden_npc: bool = is_npc and not visible and get_script() == preload("res://scripts/player_token.gd")
	if not char_profile.is_empty():
		anim_clips = char_profile
	elif not defer_hidden_npc:
		_load_character_profile(resolve_src)
	else:
		char_key = Catalog.resolve_character_key(resolve_src)
		preload("res://sprites/character_stature.gd").apply(self, char_key)
		visibility_changed.connect(_on_deferred_visibility_changed)

	setup_sprite_visuals()
	build_contact_shadow()
	build_selection_ring()
	build_action_vfx()
	if has_carried_light and not is_npc:
		build_carried_lantern()
	if not is_npc:
		aquatic_effects = AquaticEffects.new()
		aquatic_effects.name = "AquaticEffects"
		add_child(aquatic_effects)

	set_active(is_active_player)
	if not char_profile.is_empty():
		_resolve_and_apply_clip("idle", "s", true)

	current_zone = Structure.get_zone_at(global_position)
	current_elevation = global_position.y

func _on_deferred_visibility_changed() -> void:
	if visible and char_profile.is_empty():
		var resolve_src: String = token_name if not token_name.is_empty() else String(name)
		_load_character_profile(resolve_src)
		_resolve_and_apply_clip("idle", facing_dir, true)

func _load_character_profile(resolve_src: String) -> void:
	char_key = Catalog.resolve_character_key(resolve_src)
	preload("res://sprites/character_stature.gd").apply(self,char_key)
	anim_clips = Catalog.get_character_clips(char_key)
	char_profile = anim_clips
	var reg_def: Dictionary = Registry.character(resolve_src)
	if reg_def.is_empty():
		var alias_key := "mia" if char_key == "cleric" else ("mike" if char_key == "wizard" else ("maria" if char_key == "rogue" else char_key))
		reg_def = Registry.character(alias_key)
	if not reg_def.is_empty() and not Registry.data().get("animations", {}).is_empty():
		char_profile = Registry.with_animations(char_profile.duplicate(true), reg_def)
		anim_clips = char_profile

func setup_sprite_visuals() -> void:
	if sprite:
		sprite.hframes = 1
		sprite.vframes = 1
		sprite.frame = 0
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = true
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		sprite.render_priority = 10
		preload("res://characters/adaptive_character_lighting.gd").attach(self)
		if sprite.texture == null and token_texture:
			sprite.texture = token_texture
			_update_sprite_scale_from_tex(token_texture, 1.0)
	_setup_occlusion_silhouette()

	if collision:
		# An instanced PackedScene shares subresources unless explicitly isolated.
		# Stature belongs to this miniature, never to the next actor loaded.
		if collision.shape: collision.shape=collision.shape.duplicate()
		if collision.shape is CapsuleShape3D:
			var cap := collision.shape as CapsuleShape3D
			cap.height = target_height * 0.95
			cap.radius = 0.36
			collision.position.y = cap.height * 0.5
		elif collision.shape is CylinderShape3D:
			var cyl := collision.shape as CylinderShape3D
			cyl.height = target_height * 0.95
			cyl.radius = 0.40
			collision.position.y = target_height * 0.5

func set_active(active: bool) -> void:
	is_active_player = active
	if selection_ring:
		selection_ring.visible = is_active_player and not is_npc
	if carried_light:
		carried_light.visible = is_torch_lit
		carried_light.light_energy = (2.6 if is_active_player else 1.4) if is_torch_lit else 0.0
	_sync_torch_sparks()

func set_torch_mode(lit: bool, animate: bool = true) -> void:
	is_torch_lit = lit
	if animate and is_active_player and not is_npc:
		play_action_animation("interact", 0.42)
	if carried_light:
		carried_light.visible = is_torch_lit
		if is_torch_lit:
			carried_light.light_color = Color("#ff9a35")
			carried_light.omni_range = 20.0
			carried_light.omni_attenuation = 1.1
			carried_light.shadow_enabled = false
			carried_light.light_energy = 2.6 if is_active_player else 1.4
		else:
			carried_light.light_energy = 0.0
	_sync_torch_sparks()

func play_action_animation(action: String, duration: float = 0.62) -> void:
	var norm := action.to_lower()
	_action_is_gentle_pray = false
	if norm in ["stoke_fire", "open_chest", "gather", "crouch_work", "firewood"]:
		norm = "crouch_work"
	elif norm in ["use_torch", "talk", "search", "study", "open_door", "use_well", "pull_lever", "water_plants", "read", "examine", "cook", "winch"]:
		norm = "interact"
	elif norm in ["pray", "shrine", "warm_hands", "meditate_gesture"]:
		norm = "pray"
		_action_is_gentle_pray = true
	elif norm == "attack-arrow":
		norm = "attack_arrow"
	elif norm == "attack-throw":
		norm = "attack_throw"
	elif norm in ["combat-idle", "ready"]:
		norm = "combat_idle"

	match norm:
		"sit":
			if not resting_on.is_empty():
				_release_prop_pose()
			is_sitting = true
			is_prone = false
			action_lock_timer = 0.0
			var sit_state := "sit_on_prop" if (get_meta("prop_pose", "") == "sit_on_prop" and not char_profile.get("dir_states", {}).get("sit_on_prop", {}).is_empty()) else "sit"
			_resolve_and_apply_clip(sit_state, facing_dir, true)
			return
		"prone":
			is_prone = true
			is_sitting = false
			_release_prop_pose()
			action_lock_timer = 0.0
			_resolve_and_apply_clip("prone", facing_dir, true)
			return
		"defeated":
			is_defeated = true
			is_sitting = false
			_release_prop_pose()
			action_lock_timer = 0.0
			_resolve_and_apply_clip("defeated", facing_dir, true)
			return
		"idle":
			action_lock_timer = 0.0
			action_anim_name = ""
			is_sitting = false
			_release_prop_pose()
			is_prone = false
			is_defeated = false
			_resolve_and_apply_clip("idle", facing_dir, true)
			return
		"jump":
			_start_jump()
			return

	is_sitting = false
	_release_prop_pose()
	action_anim_name = norm
	action_lock_timer = duration
	anim_frame_idx = 0
	anim_timer = 0.0
	_resolve_and_apply_clip(norm, facing_dir, true)
	if not active_clip_loop and active_clip_frames.size() > 1:
		action_lock_timer = maxf(action_lock_timer, active_clip_frames.size() / maxf(1.0, active_clip_fps))

	if norm in ["attack", "attack_arrow", "attack_throw", "spell"]:
		_trigger_action_vfx(norm)
	elif norm.begins_with("hit"):
		hit_elapsed = 0.0
		var octant := preload("res://sprites/sprite_facing.gd").DIRECTIONS.find(facing_dir)
		hit_direction = -Vector3(cos(octant * PI / 4), 0, sin(octant * PI / 4))

func set_stance(stance: String) -> void:
	if not resting_on.is_empty():
		_release_prop_pose()
	match stance:
		"stealth":
			is_stealth = not is_stealth
			is_sitting = false
			is_prone = false
		"sit":
			is_sitting = not is_sitting
			is_prone = false
			is_stealth = false
		"prone":
			is_prone = not is_prone
			is_sitting = false
			is_stealth = false
		"combat":
			is_in_combat_stance = not is_in_combat_stance
		"reset":
			is_stealth = false
			is_sitting = false
			is_prone = false
			is_defeated = false
			is_in_combat_stance = false
	if not is_sitting:
		_release_prop_pose()

func is_resting_on_prop() -> bool:
	return not resting_on.is_empty() or (is_sitting and has_meta("prop_seat_pos")) or bool(get_meta("resting_on_prop", false))

func _release_prop_pose() -> void:
	var had_seat := has_meta("prop_seat_pos")
	var had_legacy := has_meta("resting_on_prop")
	if not had_seat and not had_legacy and resting_on.is_empty() and seated_on.is_empty():
		return
	var fallback_y := global_position.y
	var back_pos: Vector3 = get_meta("pre_interact_pos", get_meta("pre_rest_pos", Vector3(global_position.x, fallback_y, global_position.z)))
	if has_meta("prop_seat_pos"):
		remove_meta("prop_seat_pos")
	if has_meta("prop_pose"):
		remove_meta("prop_pose")
	if has_meta("resting_on_prop"):
		remove_meta("resting_on_prop")
	if has_meta("pre_rest_pos"):
		remove_meta("pre_rest_pos")
	if has_meta("hammock_sway"):
		remove_meta("hammock_sway")
	_seat_heading = Vector3.ZERO
	_seat_feet = Vector3.ZERO
	_seat_drape_radius = 0.0
	_pose_world_heading = Vector3.ZERO
	_clear_seat_surface()
	var bed_id := resting_on
	var seat_id := seated_on
	resting_on = ""
	seated_on = ""
	_rest_bed = {}
	if is_instance_valid(_rest_surface):
		_rest_surface.hide()
		if sprite:
			sprite.show()
	if has_meta("pre_interact_pos"):
		remove_meta("pre_interact_pos")
	global_position = back_pos
	if not bed_id.is_empty():
		rest_released.emit(bed_id)
	if not seat_id.is_empty():
		seat_released.emit(seat_id)

func stand_from_bed() -> void:
	if not resting_on.is_empty() or is_sitting or not seated_on.is_empty() or has_meta("prop_seat_pos") or has_meta("resting_on_prop"):
		is_sitting = false
		is_prone = false
		_release_prop_pose()
		_resolve_and_apply_clip("idle", facing_dir, true)

func stand_from_seat() -> void:
	stand_from_bed()

func rest_footprint() -> Vector2:
	var clip: Dictionary = char_profile.get("clips", {}).get("rest_on_prop", {})
	if clip.is_empty() or clip.get("frames", []).is_empty():
		return Vector2(0.70, 1.65)
	var pose: Dictionary = clip.frames[0]
	var height := target_height * float(pose.height_scale)
	var texture: Texture2D = pose.tex
	if texture == null or texture.get_height() <= 0:
		return Vector2(0.70, 1.65)
	return Vector2(height * float(texture.get_width()) / float(texture.get_height()),
		height * (1.0 - float(pose.visual_pivot.y)))

func attach_to_bed(bed_id: String, bed: Dictionary) -> void:
	_release_prop_pose()
	is_sitting = false
	is_stealth = false
	is_prone = false
	action_lock_timer = 0.0
	action_anim_name = ""
	resting_on = bed_id
	_rest_bed = bed
	set_meta("pre_interact_pos", global_position)
	set_meta("resting_on_prop", true)
	var head: Vector3 = bed.head
	var forward: Vector3 = bed.forward
	global_position = head + forward * (rest_footprint().y * 0.5)
	set_meta("prop_seat_pos", global_position)
	set_meta("prop_pose", "rest_on_prop")
	face_world_direction(forward)
	_resolve_and_apply_clip("rest_on_prop", facing_dir, true)
	_update_rest_surface("rest_on_prop")
	_sync_occlusion_silhouette(0.0)

func attach_to_seat(slot: Vector3, heading: Vector3, feet: Vector3, seat_id: String = "", drape_radius: float = 0.0) -> void:
	_release_prop_pose()
	is_sitting = true
	is_prone = false
	is_stealth = false
	action_lock_timer = 0.0
	action_anim_name = ""
	seated_on = seat_id
	set_meta("pre_interact_pos", global_position)
	set_meta("resting_on_prop", true)
	global_position = slot
	set_meta("prop_seat_pos", slot)
	set_meta("prop_pose", "sit_on_prop")
	var clean_heading := heading
	clean_heading.y = 0.0
	if clean_heading.length_squared() < 0.0001:
		clean_heading = Vector3.BACK
	else:
		clean_heading = clean_heading.normalized()
	face_world_direction(clean_heading)
	_seat_heading = clean_heading
	_seat_feet = feet
	_seat_drape_radius = drape_radius
	# A high seat lets the feet hang instead of stretching a short character.
	_seat_feet.y = maxf(feet.y, slot.y - target_height * 0.30)
	var sit_state := "sit_on_prop" if not char_profile.get("dir_states", {}).get("sit_on_prop", {}).is_empty() else "sit"
	_resolve_and_apply_clip(sit_state, facing_dir, true)
	_update_seat_surface(sit_state)
	_sync_occlusion_silhouette(0.0)

func _start_jump() -> void:
	if is_jumping or is_defeated:
		return
	is_sitting = false
	_release_prop_pose()
	is_prone = false
	is_jumping = true
	jump_timer = 0.0
	action_anim_name = "jump"
	action_lock_timer = jump_duration
	anim_frame_idx = 0
	anim_timer = 0.0
	_resolve_and_apply_clip("jump", facing_dir, true)

func _unhandled_input(event: InputEvent) -> void:
	var Prefs = preload("res://player/player_preferences.gd")
	if Prefs.is_capturing_key():
		return
	var combat=get_meta("combat_controller") if has_meta("combat_controller") else null
	if combat and event is InputEventKey and event.pressed and not event.is_echo() and combat.shortcut(self,event.keycode):
		get_viewport().set_input_as_handled()
		return
	if not _camera_allows_keyboard() or is_npc or is_transitioning or get_meta("retreat_dialogue_open", false):
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var kev := event as InputEventKey
		if kev.alt_pressed or kev.meta_pressed:
			return
		var kc := kev.keycode
		var is_stealth_key: bool = Prefs.matches_key("stealth", kc)
		if kev.ctrl_pressed and not is_stealth_key:
			return
		if Prefs.matches_key("jump", kc):
			_start_jump()
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("actions_wheel", kc):
			play_action_animation("attack", 0.56)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("spells_wheel", kc):
			var rng_state := "attack_arrow" if char_key == "rogue" else "spell"
			play_action_animation(rng_state, 0.65)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("hit_anim", kc):
			play_action_animation("hit", 0.45)
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("torch", kc):
			if not bool(get_meta("inventory_input_managed", false)):
				set_torch_mode(not is_torch_lit)
				get_viewport().set_input_as_handled()
		elif is_stealth_key:
			set_stance("stealth")
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("sit", kc):
			set_stance("sit")
			get_viewport().set_input_as_handled()
		elif Prefs.matches_key("prone", kc):
			set_stance("prone")
			get_viewport().set_input_as_handled()
		elif kc == KEY_U:
			if toggle_dive():
				get_viewport().set_input_as_handled()

func toggle_dive() -> bool:
	if is_npc or is_defeated or is_transitioning or not aquatic.surface_available:
		return false
	var combat: Node = get_meta("combat_controller") if has_meta("combat_controller") else null
	if combat and not combat.can_move(self):
		return false
	aquatic.wants_dive = not aquatic.wants_dive
	is_sitting = false
	is_prone = false
	is_jumping = false
	return true

func _update_aquatic_breath(seconds: float, turn_ended: bool = false) -> void:
	if is_npc:
		return
	var con_val := 12
	var water_breathing := false
	var combat: Node = get_meta("combat_controller") if has_meta("combat_controller") else null
	if combat and combat.get("rules"):
		var id := str(get_meta("combat_id", ""))
		var actor: Dictionary = combat.rules.actors.get(id, {})
		if not actor.is_empty():
			con_val = int(actor.get("abilities", {}).get("CON", 12))
			water_breathing = bool(actor.get("traits", {}).get("waterBreathing", false))
			aquatic.update_breath(con_val, water_breathing, seconds, turn_ended)
			actor["swimming"] = aquatic.in_water
			actor["underwater"] = aquatic.submerged
			var base_speed: float = maxf(1.0, float(actor.get("speed", 9.0)))
			_suffocation_speed_factor = maxf(0.0, 1.0 - 1.5 * aquatic.suffocation_exhaustion / base_speed)
			if combat.rules.has_method("set_suffocation_level"):
				combat.rules.set_suffocation_level(id, aquatic.suffocation_exhaustion)
			return
	aquatic.update_breath(con_val, water_breathing, seconds, turn_ended)
	_suffocation_speed_factor = maxf(0.25, 1.0 - 0.14 * float(aquatic.suffocation_exhaustion))

func _get_retreat_layout_builder() -> Node:
	if is_instance_valid(_layout_builder):
		return _layout_builder
	var parent_n := get_parent()
	if parent_n:
		_layout_builder = parent_n.find_child("RetreatLayoutBuilder", true, false)
		if not is_instance_valid(_layout_builder):
			_layout_builder = parent_n.find_child("PleamarCaveBuilder", true, false)
	if not is_instance_valid(_layout_builder) and get_tree():
		var cur := get_tree().current_scene
		if cur:
			_layout_builder = cur.find_child("RetreatLayoutBuilder", true, false)
			if not is_instance_valid(_layout_builder):
				_layout_builder = cur.find_child("PleamarCaveBuilder", true, false)
		if not is_instance_valid(_layout_builder) and get_tree().root:
			_layout_builder = get_tree().root.find_child("RetreatLayoutBuilder", true, false)
			if not is_instance_valid(_layout_builder):
				_layout_builder = get_tree().root.find_child("PleamarCaveBuilder", true, false)
	return _layout_builder

func _dir_from_vector(v: Vector2) -> String:
	var ang := atan2(v.y, v.x)
	var octant := int(round(ang / (PI / 4.0))) % 8
	if octant < 0:
		octant += 8
	const OCTANT_DIRS: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
	return OCTANT_DIRS[octant]

func face_world_direction(heading: Vector3) -> void:
	heading.y = 0.0
	if heading.length_squared() <= 0.0001:
		return
	facing_dir = preload("res://sprites/sprite_facing.gd").world_octant(heading)
	_pose_world_heading = heading.normalized()

func world_heading_for_pose(direction: String) -> Vector3:
	if is_sitting and _seat_heading != Vector3.ZERO:
		return _seat_heading
	return _pose_world_heading if direction == facing_dir else Vector3.ZERO

func _set_movement_facing(input_dir: Vector2) -> void:
	facing_dir = _dir_from_vector(input_dir)
	_pose_world_heading = Vector3.ZERO

func _move_character_body(_delta: float) -> void:
	var before := global_position
	var walking := (not is_npc and is_instance_valid(_retreat_boundary) and not is_jumping
		and Vector2(velocity.x, velocity.z).length_squared() > 0.0001)
	# Record support before sliding. After a blocked step, Godot can report
	# that the body is airborne until the next floor snap.
	var was_supported: bool = walking and (is_on_floor() or _retreat_boundary.has_walk_support(before, get_rid(), 0.14))
	move_and_slide()
	if not was_supported or Vector2(before.x, before.z).distance_squared_to(Vector2(global_position.x, global_position.z)) < 0.000001:
		return
	if _retreat_boundary.has_walk_support(Vector3(global_position.x, before.y, global_position.z), get_rid(), floor_snap_length):
		return
	global_position = before
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	if has_meta(RowboatMotion.POSE_META):
		RowboatMotion.present(self, delta)
		return
	var sheet_open := bool(get_meta("character_sheet_open", false))
	var talking := bool(get_meta("retreat_dialogue_open", false))
	if (sheet_open or talking or bool(get_meta("inventory_modal_open", false)) or bool(get_meta("player_settings_modal", false))):
		input_override = Vector2.ZERO
		velocity.x = 0; velocity.z = 0
		if sheet_open or talking:
			velocity = Vector3.ZERO
			# The real actor keeps its existing idle/state renderer while translation is blocked.
			idle_breath_time += delta
			if action_lock_timer > 0.0:
				action_lock_timer = maxf(0.0, action_lock_timer - delta)
				if action_lock_timer <= 0.0: action_anim_name = ""
			_process_pose_visuals(delta, Vector2.ZERO, _resolve_desired_state(Vector2.ZERO))
		return
	idle_breath_time += delta
	hit_elapsed = minf(1.0, hit_elapsed + delta)
	_update_action_vfx(delta)

	var lb := _get_retreat_layout_builder()
	var sea_y: float = Structure.ELEV_SEA
	if lb and lb.has_method("get_sea_level_y"):
		sea_y = float(lb.call("get_sea_level_y"))
	var seabed_y: float = -3.4
	var has_aquatic_floor := false
	if lb and lb.has_method("sample_aquatic_floor_height"):
		seabed_y = float(lb.call("sample_aquatic_floor_height", global_position.x, global_position.z))
		has_aquatic_floor = true
	# Evitar que una lectura fuera de malla (> sea_y) mientras el jugador flota en el agua rompa la flotación (c4a4a894)
	if has_aquatic_floor and seabed_y > sea_y + 0.15 and global_position.y <= sea_y - 0.18 and not is_on_floor():
		seabed_y = minf(global_position.y - 1.1, sea_y - 2.4)
	var in_coastal_basin := has_aquatic_floor and (global_position.x >= -26.0 and global_position.x <= 54.0 and global_position.z >= 88.0 and global_position.z <= 150.0)
	var water_col_depth := sea_y - seabed_y
	in_lagoon = lb != null and lb.has_method("is_in_interior_lagoon") and bool(lb.call("is_in_interior_lagoon", global_position.x, global_position.z))

	var on_pier := (global_position.x >= 17.4 and global_position.x <= 28.0 and global_position.z >= 109.2 and global_position.z <= 115.1 and global_position.y >= sea_y + 0.22)
	var near_or_below_sea := (not on_pier) and global_position.y <= (sea_y + (0.20 if in_deep_water else 0.14))
	var swim_depth_thresh := 0.36 if in_deep_water else 0.50
	var is_wading_band := near_or_below_sea and ((has_aquatic_floor and water_col_depth > -0.10 and water_col_depth < swim_depth_thresh) or (not has_aquatic_floor and global_position.y > sea_y - 0.45))
	var is_swim_band: bool = near_or_below_sea and ((has_aquatic_floor and water_col_depth >= swim_depth_thresh) or (not has_aquatic_floor and (global_position.y <= sea_y - (0.22 if in_deep_water else 0.45) or str(current_zone.get("id", "")) == "ocean")))
	in_shallow_water = is_wading_band and not is_swim_band
	in_deep_water = is_swim_band
	in_open_ocean = in_deep_water
	in_water = in_shallow_water or in_deep_water
	# Desactivar floor_snap al nadar o saltar para impedir que el personaje pegue saltitos contra el fondo/escollos (c4a4a894)
	floor_snap_length = 0.0 if (in_deep_water or is_jumping) else 0.65

	if not is_npc:
		if not is_instance_valid(_aquatic_environment):
			_aquatic_environment = get_tree().root.find_child("VttRoleUi", true, false)
		var climate := "clear"
		var reduced := false
		if _aquatic_environment:
			if _aquatic_environment.has_method("get_env_weather"):
				climate = str(_aquatic_environment.call("get_env_weather"))
			if _aquatic_environment.has_method("get_env_reduced_effects"):
				reduced = bool(_aquatic_environment.call("get_env_reduced_effects"))
		var immersion := clampf(sea_y - global_position.y, 0.0, target_height) if in_water else 0.0
		var dive_ok := in_deep_water and water_col_depth >= AquaticState.MIN_DIVE_COLUMN_DEPTH
		aquatic.sample(delta, in_deep_water, dive_ok, immersion, target_height, climate, false)
		_update_aquatic_breath(0.0)
		if aquatic_effects:
			var heading := Vector3(velocity.x, 0.0, velocity.z)
			var moving_in_water := (in_deep_water or in_shallow_water) and heading.length_squared() > 0.06
			aquatic_effects.update_water(sea_y, heading.normalized(), moving_in_water, aquatic.submerged, aquatic.can_breathe(), reduced)
	if _sea_current_notice_cd > 0.0:
		_sea_current_notice_cd = maxf(0.0, _sea_current_notice_cd - delta)

	var input_dir := input_override
	var can_move := (not is_npc and _camera_allows_keyboard()) or input_override.length_squared() > 0.0001
	is_sprinting = false
	if has_meta("_jump_plan"):
		if preload("res://combat/action_targeting.gd").has_manual_move(self):
			remove_meta("_jump_plan"); is_jumping = false; jump_timer = 0.0
		else:
			var jres: Dictionary = preload("res://combat/action_targeting.gd").tick_jump_plan(self, delta)
			if bool(jres.get("active", false)):
				_process_pose_visuals(delta, jres.get("input_dir", Vector2.ZERO), str(jres.get("desired_state", "jump")))
				_update_carried_torch_flicker(delta)
				return

	if not is_transitioning and can_move:
		if input_dir == Vector2.ZERO and _camera_allows_keyboard() and not is_npc:
			var Prefs = preload("res://player/player_preferences.gd")
			if not Prefs.is_capturing_key():
				if Input.is_action_pressed("ui_right") or Prefs.is_held("move_right"):
					input_dir.x += 1.0
				if Input.is_action_pressed("ui_left") or Prefs.is_held("move_left"):
					input_dir.x -= 1.0
				if Input.is_action_pressed("ui_down") or Prefs.is_held("move_down"):
					input_dir.y += 1.0
				if Input.is_action_pressed("ui_up") or Prefs.is_held("move_up"):
					input_dir.y -= 1.0
				is_sprinting = Prefs.is_held("sprint")

		input_dir = input_dir.normalized()
		if input_dir.length_squared() > 0.04:
			if is_sitting or not resting_on.is_empty() or has_meta("prop_seat_pos") or (is_prone and bool(get_meta("resting_on_prop", false))):
				is_sitting = false
				is_prone = false
				_release_prop_pose()
			else:
				is_sitting = false
			_set_movement_facing(input_dir)

		if has_meta("prop_seat_pos") or (bool(get_meta("resting_on_prop", false)) and (is_sitting or is_prone or not resting_on.is_empty()) and input_dir.length_squared() <= 0.04):
			velocity = Vector3.ZERO
			if has_meta("prop_seat_pos"):
				global_position = get_meta("prop_seat_pos") as Vector3
		else:
			if in_deep_water:
				var desired_submerge := AquaticState.SURFACE_FOOT_OFFSET
				if aquatic.wants_dive and water_col_depth >= AquaticState.MIN_DIVE_COLUMN_DEPTH:
					# Desciende progresivamente siguiendo la profundidad real del fondo marino o la laguna
					desired_submerge = clampf(water_col_depth * 0.68, 1.15, minf(3.65, water_col_depth - 0.30))
				var target_y := maxf(seabed_y + 0.24, sea_y - desired_submerge)
				var y_err := target_y - global_position.y
				if absf(y_err) < 0.025:
					velocity.y = 0.0
				else:
					var target_vy := clampf(y_err * 4.2, -2.2, 2.2)
					velocity.y = lerpf(velocity.y, target_vy, minf(1.0, delta * 10.0))
			elif not is_on_floor():
				velocity.y -= 18.0 * delta
			else:
				velocity.y = -0.5

			var speed_mult := 1.0
			if is_defeated:
				speed_mult = 0.0
			elif is_prone:
				speed_mult = 0.38
			elif in_deep_water:
				speed_mult = 0.62 if aquatic.submerged else 0.72
			elif in_shallow_water:
				speed_mult = 0.85
			elif is_stealth:
				speed_mult = 0.62
			elif is_sprinting:
				speed_mult = 1.55
			speed_mult *= _suffocation_speed_factor

			var world_dir := _camera_relative_dir(input_dir)
			velocity.x = world_dir.x * speed * speed_mult
			velocity.z = world_dir.z * speed * speed_mult
			if in_deep_water and lb and lb.has_method("sample_sea_current_push"):
				var current_push: Vector3 = lb.call("sample_sea_current_push", global_position)
				if current_push.length_squared() > 0.01:
					velocity.x += current_push.x
					velocity.z += current_push.z
					if _sea_current_notice_cd <= 0.0 and not is_npc and is_active_player:
						_sea_current_notice_cd = 4.2
						if is_instance_valid(_aquatic_environment) and _aquatic_environment.get("player_hud"):
							var ph = _aquatic_environment.get("player_hud")
							if ph and ph.has_method("show_toast"):
								ph.show_toast("La corriente de alta mar te devuelve hacia la cala.")
								_aquatic_environment.set("toast_timer", 3.2)
			var combat=get_meta("combat_controller") if has_meta("combat_controller") else null
			var before:=global_position
			if combat and not combat.can_move(self):
				velocity.x = 0
				velocity.z = 0
				if in_deep_water:
					velocity.y = 0
			_move_character_body(delta)
			if combat: combat.moved(self,before)

		var min_x := -20.0
		var min_z := 0.25
		var max_x := float(Structure.GRID_COLS) * Structure.TILE_METERS - 0.25
		var max_z := 147.0
		var scene_root := get_tree().current_scene
		if scene_root and scene_root.has_meta("map_bounds_xz"):
			var b: Rect2 = scene_root.get_meta("map_bounds_xz")
			min_x = b.position.x
			min_z = b.position.y
			max_x = b.position.x + b.size.x
			max_z = b.position.y + b.size.y
		global_position.x = clampf(global_position.x, min_x, max_x)
		global_position.z = clampf(global_position.z, min_z, max_z)

		if in_coastal_basin:
			var floor_guard := seabed_y + 0.04
			if global_position.y < floor_guard:
				global_position.y = floor_guard
				velocity.y = maxf(0.0, velocity.y)
			if global_position.y < -9.5:
				global_position.y = sea_y - AquaticState.SURFACE_FOOT_OFFSET
				velocity = Vector3.ZERO
		elif global_position.y < -1.5:
			if scene_root and scene_root.has_meta("map_bounds_xz"):
				global_position.y = 0.6
			else:
				var fallback_zone := Structure.get_zone_at(global_position)
				global_position.y = maxf(0.25, float(fallback_zone.get("elevation_min", 0.25))) + 0.35
			velocity = Vector3.ZERO
	else:
		velocity = Vector3.ZERO
		input_dir = Vector2.ZERO
		if has_meta("prop_seat_pos"):
			global_position = get_meta("prop_seat_pos") as Vector3
		elif in_deep_water:
			var hold_submerge := AquaticState.SURFACE_FOOT_OFFSET
			if aquatic.wants_dive and water_col_depth >= AquaticState.MIN_DIVE_COLUMN_DEPTH:
				hold_submerge = clampf(water_col_depth * 0.68, 1.15, minf(3.65, water_col_depth - 0.30))
			var hold_y := maxf(seabed_y + 0.24, sea_y - hold_submerge)
			velocity.y = clampf((hold_y - global_position.y) * 5.2, -2.6, 2.6)
			move_and_slide()
			velocity = Vector3.ZERO
		elif not is_on_floor():
			# Aplicar apoyo vertical suave al iniciar sobre el suelo si aun no reposa
			velocity.y = -4.0
			move_and_slide()
			if not in_coastal_basin and global_position.y < -0.8:
				global_position.y = maxf(0.25, float(current_zone.get("elevation_min", 0.25))) + 0.35
			velocity = Vector3.ZERO

	var new_zone := Structure.get_zone_at(global_position)
	if new_zone.get("id", "") != current_zone.get("id", ""):
		current_zone = new_zone
		emit_signal("zone_changed", current_zone)
	current_elevation = global_position.y

	if is_npc and not is_defeated and str(get_meta("npc_condition_pose", "")).is_empty():
		_process_npc_ambience(delta)

	if action_lock_timer > 0.0:
		action_lock_timer -= delta
		if action_lock_timer <= 0.0:
			action_anim_name = ""

	if is_jumping:
		jump_timer += delta
		if jump_timer >= jump_duration:
			is_jumping = false
			jump_timer = 0.0

	_update_wetness_and_footprints(delta, input_dir)
	var desired_state := _resolve_desired_state(input_dir)
	_process_pose_visuals(delta, input_dir, desired_state)

func _process_pose_visuals(delta: float, input_dir: Vector2, desired_state: String) -> void:
	if desired_state != current_anim or _needs_direction_refresh(desired_state):
		_resolve_and_apply_clip(desired_state, facing_dir, desired_state != current_anim)

	_process_frame_animation(delta)
	_apply_procedural_motion(delta, input_dir, desired_state)
	_update_carried_torch_flicker(delta)

func _camera_relative_dir(input_dir: Vector2) -> Vector3:
	if input_dir.length_squared() <= 0.0001:
		return Vector3.ZERO
	var active_cam := camera if camera else get_viewport().get_camera_3d()
	if active_cam and active_cam.has_method("screen_vector_to_world"):
		return active_cam.screen_vector_to_world(input_dir)
	if active_cam:
		var basis := active_cam.global_transform.basis
		var right_v := Vector3(basis.x.x, 0.0, basis.x.z)
		var fwd_v := Vector3(basis.z.x, 0.0, basis.z.z)
		if right_v.length_squared() > 0.0001 and fwd_v.length_squared() > 0.0001:
			return (right_v.normalized() * input_dir.x + fwd_v.normalized() * input_dir.y).normalized()
	return Vector3(input_dir.x, 0.0, input_dir.y).normalized()

func _resolve_desired_state(input_dir: Vector2) -> String:
	var is_moving := input_dir.length_squared() > 0.04
	if is_defeated:
		return "defeated"
	var condition_pose: String = str(get_meta("npc_condition_pose", ""))
	if condition_pose == "condition_derribada" and is_moving: return "crawl"
	if not condition_pose.is_empty(): return condition_pose
	if current_anim.begins_with("condition_"): return "idle"
	if action_lock_timer > 0.0 and action_anim_name != "":
		return action_anim_name
	if is_jumping:
		return "jump"
	if not resting_on.is_empty():
		return "rest_on_prop"
	if is_prone:
		return "crawl" if is_moving else "prone"
	if is_sitting:
		if get_meta("prop_pose", "") == "sit_on_prop" and not char_profile.get("dir_states", {}).get("sit_on_prop", {}).is_empty():
			return "sit_on_prop"
		return "sit"
	if in_deep_water:
		return "dive" if aquatic.submerged else "swim"
	if is_stealth:
		return "stealth"
	if is_moving:
		if is_torch_lit and not char_profile.get("dir_torch_walk", {}).is_empty():
			return "torch_run" if is_sprinting else "torch_walk"
		return "run" if is_sprinting else "walk"
	if is_npc:
		return "idle" if char_profile.has("npc_species") else current_anim
	if is_torch_lit and not char_profile.get("dir_torch_idle", {}).is_empty():
		return "torch_idle"
	return "combat_idle" if is_in_combat_stance else "idle"

func _needs_direction_refresh(state: String) -> bool:
	if state == "rest_on_prop":
		return false
	return state.begins_with("hit") or not char_profile.get("dir_states", {}).get(state, {}).is_empty() or state in ["idle", "combat_idle", "walk", "run", "attack", "stealth", "swim", "dive", "crawl", "jump", "torch_walk", "torch_run", "torch_idle"]

func _process_npc_ambience(delta: float) -> void:
	# Authored NPCs retain their heading; ambient timers cannot trigger flight.
	if char_profile.has("npc_species"): return
	npc_ai_timer += delta
	if char_key == "zombie":
		var cycle := fmod(npc_ai_timer, 8.0)
		var next_s := "idle" if cycle < 5.0 else "combat_idle"
		if action_lock_timer <= 0.0 and current_anim != next_s:
			_resolve_and_apply_clip(next_s, facing_dir, true)
	elif char_key == "harpy":
		var cycle := fmod(npc_ai_timer, 7.5)
		var next_s := "idle" if cycle < 4.2 else "run"
		if action_lock_timer <= 0.0 and current_anim != next_s:
			_resolve_and_apply_clip(next_s, facing_dir, true)

func _resolve_and_apply_clip(state: String, dir: String, reset_idx: bool) -> void:
	var previous_phase := (float(anim_frame_idx) + anim_timer * active_clip_fps) / maxf(1.0, active_clip_frames.size())
	var locomotion := ["walk", "run", "torch_walk", "torch_run"]
	var preserve_stride := current_anim in locomotion and state in locomotion and not active_clip_frames.is_empty()
	var view_dir: String = preload("res://sprites/sprite_facing.gd").view_direction(self,dir)
	# Keep Mía's outfit consistent through the two unarmoured views.
	var source_dir := view_dir
	if state == "swim" and view_dir in ["w", "sw"]:
		var opposite := "e" if view_dir == "w" else "se"
		var views: Dictionary = char_profile.get("dir_states", {}).get(state, {})
		if views.get(view_dir, {}).get("modular_definition", "") == "sw-mia-swim-" + view_dir and views.has(opposite):
			source_dir = opposite
	var clip := _pick_clip_from_profile(state, source_dir)
	if source_dir != view_dir and clip.get("modular_definition", "") != "sw-mia-swim-" + source_dir:
		source_dir = view_dir
		clip = _pick_clip_from_profile(state, view_dir)
	var preserve_registered_idle: bool = state != current_anim and current_anim in ["idle", "combat_idle", "ready"] and state in ["idle", "combat_idle", "ready"] and str(clip.get("modular_definition", "")).begins_with("sw-") and not active_clip_frames.is_empty() and not clip.get("frames", []).is_empty() and active_clip_frames[0].get("tex") == clip.frames[0].get("tex")
	current_anim = state
	if clip.is_empty():
		return
	var keep_breath: bool = _compass_idle and bool(clip.get("compass_idle", false)) and (reset_idx or active_clip_frames.size() != clip.frames.size())
	_compass_idle = bool(clip.get("compass_idle", false))
	active_clip_frames = clip.get("frames", [])
	active_clip_definition = str(clip.get("modular_definition", ""))
	active_clip_fps = float(clip.get("fps", 4.0))
	active_clip_loop = bool(clip.get("loop", true))
	active_clip_flip_h = bool(clip.get("flip_h", false)) != (source_dir != view_dir)
	_swim_line = 0.0
	if state == "swim":
		var swimmer := str(clip.get("modular_definition", "")).trim_suffix("-swim-" + source_dir)
		_swim_line = float(SWIM_WATERLINE.get(swimmer, {}).get(source_dir, 0)) / 90.0
	active_clip_drawn_motion = bool(clip.get("drawn_motion", false)) or (state in ["walk", "run"] and active_clip_frames.size() >= 8)
	active_clip_grounded_pose = bool(clip.get("grounded_pose", false))

	if (state == "attack_arrow" or state == "attack_throw") and view_dir in ["w", "nw", "sw"]:
		active_clip_flip_h = true
	if (state in ["interact", "crouch_work", "pray"]) and view_dir in ["w", "nw", "sw"]:
		active_clip_flip_h = true

	if (preserve_stride or preserve_registered_idle or keep_breath) and not active_clip_frames.is_empty():
		var progress := fmod(previous_phase, 1.0) * active_clip_frames.size()
		anim_frame_idx = int(progress)
		anim_timer = (progress - anim_frame_idx) / maxf(1.0, active_clip_fps)
	elif reset_idx:
		anim_frame_idx = 0
		anim_timer = 0.0
	elif active_clip_frames.size() > 0:
		anim_frame_idx = anim_frame_idx % active_clip_frames.size()
	update_sprite_frame()

func _pick_clip_from_profile(state: String, dir: String) -> Dictionary:
	if state.begins_with("hit") and char_key in ["cleric", "wizard", "rogue"]:
		var reaction := preload("res://sprites/sprite_facing.gd").impact_clip(char_profile, dir, state)
		if not reaction.is_empty(): return reaction
	var modular_visual=get_node_or_null("CharacterVisual")
	if modular_visual: state=modular_visual.animation_for(state)
	if not is_npc and state in ["idle", "combat_idle"]:
		var rest := preload("res://characters/compass_idle.gd").resolve(char_key, state, dir)
		if not rest.is_empty(): return rest
	var authored: Dictionary = char_profile.get("dir_states", {}).get(state, {})
	if state == "row":
		return Registry.load_deferred_clip(authored.get(dir, {}))
	if authored.has(dir):
		var directional: Dictionary = authored[dir]
		if state not in Registry.SWIMMING_ACTIONS:
			return directional
		var loaded := Registry.load_deferred_clip(directional)
		if not loaded.is_empty():
			return loaded
	if state == "dive":
		return _pick_clip_from_profile("swim", dir)
	if state == "sit_on_prop": state = "sit"
	if state in ["torch_walk", "torch_run", "torch_idle"]:
		var directions: Dictionary = char_profile.get("dir_torch_idle" if state == "torch_idle" else "dir_torch_walk", {})
		if directions.has(dir):
			var torch_clip: Dictionary = directions[dir].duplicate()
			if state == "torch_run":
				torch_clip["fps"] = 18.0
			return torch_clip
	var clips: Dictionary = char_profile.get("clips", {})
	var d_walk: Dictionary = char_profile.get("dir_walk", {})
	var d_run: Dictionary = char_profile.get("dir_run", {})
	var d_idle: Dictionary = char_profile.get("dir_idle", {})
	var d_atk: Dictionary = char_profile.get("dir_attack", {})

	match state:
		"walk":
			if d_walk.has(dir): return d_walk[dir]
			if clips.has("walk"): return clips["walk"]
		"run":
			if d_run.has(dir): return d_run[dir]
			if clips.has("run"): return clips["run"]
			if d_walk.has(dir): return d_walk[dir]
		"attack":
			if d_atk.has(dir): return d_atk[dir]
			if clips.has("attack"): return clips["attack"]
		"climb":
			if clips.has("climb"): return clips["climb"]
			if d_idle.has("n"): return d_idle["n"]
		"crouch_work":
			# Animación dibujada de 8 fotogramas agachándose y manipulando (avivar fuego, abrir baúles, recoger leña)
			if clips.has("backpack_take"):
				var cw: Dictionary = clips["backpack_take"].duplicate()
				cw["fps"] = 10.0
				cw["loop"] = false
				return cw
			if clips.has("interact"): return clips["interact"]
			if d_idle.has(dir): return d_idle[dir]
		"pray":
			# Gesto solemne con manos alzadas (altares, estatua de Astalagan, calentar manos)
			if clips.has("spell"):
				var pr: Dictionary = clips["spell"].duplicate()
				pr["fps"] = 7.0
				pr["loop"] = false
				return pr
			if clips.has("interact"): return clips["interact"]
			if clips.has("backpack_take"): return clips["backpack_take"]
			if d_idle.has(dir): return d_idle[dir]
		"interact":
			if clips.has("interact"): return clips["interact"]
			# Mia y Mike usan su ciclo dibujado de 8 fotogramas en lugar de quedar congelados en idle
			if clips.has("backpack_take"):
				var ic: Dictionary = clips["backpack_take"].duplicate()
				ic["fps"] = 11.0
				ic["loop"] = false
				return ic
			if d_idle.has(dir): return d_idle[dir]
		"spell", "stealth", "dodge", "swim", "jump", "hit", "prone", "crawl", "defeated", "sit", "attack_arrow", "attack_throw", "combat_idle":
			if clips.has(state): return clips[state]
			if d_idle.has(dir): return d_idle[dir]
		"idle":
			if d_idle.has(dir): return d_idle[dir]
			if clips.has("idle"): return clips["idle"]

	if clips.has(state):
		return clips[state]
	if d_idle.has(dir):
		return d_idle[dir]
	if clips.has("idle"):
		return clips["idle"]
	if d_idle.has("s"):
		return d_idle["s"]
	return {}

func _process_frame_animation(delta: float) -> void:
	if active_clip_frames.size() <= 1:
		return
	var frame_dur := 1.0 / maxf(1.0, active_clip_fps)
	anim_timer += delta
	while anim_timer >= frame_dur:
		anim_timer -= frame_dur
		if anim_frame_idx + 1 < active_clip_frames.size():
			anim_frame_idx += 1
		elif active_clip_loop:
			anim_frame_idx = 0
		update_sprite_frame()

func update_sprite_frame() -> void:
	if not sprite or active_clip_frames.is_empty():
		return
	var idx := clampi(anim_frame_idx, 0, active_clip_frames.size() - 1)
	if _compass_idle and not preload("res://characters/compass_idle.gd").materialize(active_clip_frames, idx):
		return
	var fdata: Dictionary = active_clip_frames[idx]
	var tex := fdata.get("tex", null) as Texture2D
	if not tex:
		return
	current_height_scale = float(fdata.get("height_scale", 1.0))
	current_floor_offset = float(fdata.get("floor_offset", 0.0))
	set_meta("sprite_silhouette_size",fdata.get("silhouette_size",Vector2(.65,1)))
	if sprite.texture != tex:
		sprite.texture = tex
	var want_flip := active_clip_flip_h or bool(fdata.get("flip_h", false))
	if sprite.flip_h != want_flip:
		sprite.flip_h = want_flip
	_update_sprite_scale_from_tex(tex, current_height_scale)

func _update_sprite_scale_from_tex(tex: Texture2D, h_scale: float) -> void:
	if not sprite or not tex:
		return
	var th := float(tex.get_height())
	if th > 0.0:
		sprite.pixel_size = (target_height * h_scale) / th
	_sync_occlusion_silhouette(0.0)

func _setup_occlusion_silhouette() -> void:
	if is_npc or not sprite:
		return
	if silhouette_mesh == null:
		if _silhouette_shader_res == null:
			var sh := Shader.new()
			sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D sprite_tex : source_color, filter_linear_mipmap;
uniform vec4 sprite_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.78, 0.36, 0.50);
uniform bool flip_x = false;
uniform float lean_z = 0.0;

varying float v_view_dist;

void vertex() {
	float c = cos(lean_z);
	float s = sin(lean_z);
	vec2 rxy = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	VERTEX.x = rxy.x;
	VERTEX.y = rxy.y;
	vec3 scale_v = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 cam_up = vec3(0.0, 1.0, 0.0);
	vec3 cam_fwd = cross(cam_right, cam_up);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(cam_right * scale_v.x, 0.0),
		vec4(cam_up * scale_v.y, 0.0),
		vec4(cam_fwd * scale_v.z, 0.0),
		MODEL_MATRIX[3]
	);
	v_view_dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec2 local_uv = vec2(flip_x ? (1.0 - UV.x) : UV.x, UV.y);
	vec2 tex_sz = max(vec2(textureSize(sprite_tex, 0)), vec2(1.0));
	vec2 half_px = vec2(0.5) / tex_sz;
	vec2 min_uv = sprite_uv_rect.xy + half_px;
	vec2 max_uv = sprite_uv_rect.xy + sprite_uv_rect.zw - half_px;
	vec2 uv = clamp(sprite_uv_rect.xy + local_uv * sprite_uv_rect.zw, min_uv, max(min_uv, max_uv));
	vec4 tex_col = texture(sprite_tex, uv);
	float tex_a = tex_col.a;
	if (tex_a < 0.25) {
		discard;
	}
	float scene_raw_d = texture(depth_tex, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_raw_d, 1.0);
	float scene_dist = -(scene_view.z / max(abs(scene_view.w), 0.0001));
	if (scene_dist >= v_view_dist - 0.36) {
		discard;
	}
	vec2 step_uv = vec2(2.4) / tex_sz;
	float a_n = (uv.y - step_uv.y >= sprite_uv_rect.y) ? texture(sprite_tex, uv + vec2(0.0, -step_uv.y)).a : 0.0;
	float a_s = (uv.y + step_uv.y <= sprite_uv_rect.y + sprite_uv_rect.w) ? texture(sprite_tex, uv + vec2(0.0, step_uv.y)).a : 0.0;
	float a_e = (uv.x + step_uv.x <= sprite_uv_rect.x + sprite_uv_rect.z) ? texture(sprite_tex, uv + vec2(step_uv.x, 0.0)).a : 0.0;
	float a_w = (uv.x - step_uv.x >= sprite_uv_rect.x) ? texture(sprite_tex, uv + vec2(-step_uv.x, 0.0)).a : 0.0;
	float min_neighbor = min(min(a_n, a_s), min(a_e, a_w));
	float rim = clamp((tex_a - min_neighbor) * 1.85, 0.0, 1.0);
	vec3 inner_col = mix(vec3(0.42, 0.34, 0.20), tex_col.rgb * 1.15, 0.45);
	vec3 rim_col = silhouette_color.rgb;
	ALBEDO = mix(inner_col, rim_col, rim);
	ALPHA = mix(0.24, 0.80, rim) * smoothstep(0.25, 0.60, tex_a);
}
"""
			_silhouette_shader_res = sh
		_silhouette_mat = ShaderMaterial.new()
		_silhouette_mat.shader = _silhouette_shader_res
		_silhouette_mat.render_priority = 11
		silhouette_mesh = MeshInstance3D.new()
		silhouette_mesh.name = "OcclusionSilhouette"
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		silhouette_mesh.mesh = qm
		silhouette_mesh.material_override = _silhouette_mat
		silhouette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(silhouette_mesh)
	_sync_occlusion_silhouette(0.0)

func _sync_occlusion_silhouette(lean_z: float) -> void:
	if not silhouette_mesh or not _silhouette_mat or not sprite:
		return
	var show := (not is_npc) and _world_occluded and visible and sprite.visible and sprite.texture != null
	silhouette_mesh.visible = show
	if not show:
		return
	var tex := sprite.texture
	var shader_tex: Texture2D = tex
	var uv_rect := Vector4(0.0, 0.0, 1.0, 1.0)
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		if at.atlas != null:
			shader_tex = at.atlas
			var aw := maxf(float(at.atlas.get_width()), 1.0)
			var ah := maxf(float(at.atlas.get_height()), 1.0)
			var reg := at.region
			if reg.size.x > 0.0 and reg.size.y > 0.0:
				uv_rect = Vector4(reg.position.x / aw, reg.position.y / ah, reg.size.x / aw, reg.size.y / ah)
	silhouette_mesh.position = sprite.position
	silhouette_mesh.scale = Vector3(
		float(tex.get_width()) * sprite.pixel_size * sprite.scale.x,
		float(tex.get_height()) * sprite.pixel_size * sprite.scale.y,
		1.0
	)
	_silhouette_mat.set_shader_parameter("sprite_tex", shader_tex)
	_silhouette_mat.set_shader_parameter("sprite_uv_rect", uv_rect)
	_silhouette_mat.set_shader_parameter("flip_x", sprite.flip_h)
	_silhouette_mat.set_shader_parameter("lean_z", lean_z)

func _apply_procedural_motion(delta: float, input_dir: Vector2, state: String) -> void:
	if not sprite:
		return
	var base_y := (target_height * current_height_scale) * 0.5
	var jump_y := 0.0
	var bob_y := 0.0
	var rot_z := 0.0
	var sx := 1.0
	var sy := 1.0
	var mod := Color.WHITE

	var dir_sign := 1.0 if facing_dir in ["e", "ne", "se"] else (-1.0 if facing_dir in ["w", "nw", "sw"] else 0.0)
	var is_directional_sprite_cycle := state.begins_with("torch_") or state.begins_with("backpack_") or state in ["crouch_work", "pray", "sit_on_prop", "rest_on_prop"] or (char_key == "rogue" and state in ["walk", "run", "attack", "stealth", "swim", "climb", "jump", "interact"])

	if state in ["idle", "combat_idle", "sit"]:
		var breath := 0.0 if _compass_idle else sin(idle_breath_time * (3.4 if state == "combat_idle" else 2.2))
		sy = 1.0 + breath * 0.015
		sx = 1.0 - breath * 0.008
		if state == "sit" and not active_clip_drawn_motion:
			base_y *= 0.88
		if is_npc and char_key == "harpy":
			bob_y += absf(breath) * 0.03
		elif is_npc and char_key == "zombie":
			rot_z += breath * 0.035

	if state in ["walk", "run"]:
		var speed_hz := 14.0 if state == "run" else 10.5
		walk_cycle += delta * speed_hz
		if not is_directional_sprite_cycle and not (active_clip_drawn_motion and is_in_group("retreat_residents")):
			bob_y = absf(sin(walk_cycle)) * (0.11 if state == "run" else 0.07)
			rot_z = sin(walk_cycle) * (0.08 if state == "run" else 0.045) - dir_sign * (0.07 if state == "run" else 0.03)
			sy = 1.0 + cos(walk_cycle * 2.0) * 0.025
		else:
			bob_y = absf(sin(walk_cycle * 0.5)) * 0.02
	elif state == "stealth":
		if char_key != "rogue":
			sy = 0.85
			sx = 1.06
			base_y *= 0.85
		if input_dir.length_squared() > 0.04:
			walk_cycle += delta * 7.5
			bob_y = absf(sin(walk_cycle)) * 0.03
			rot_z = sin(walk_cycle) * 0.035
		mod = Color(0.76, 0.80, 0.90, 0.92)
	elif state in ["swim", "dive"]:
		walk_cycle += delta * (5.4 if state == "dive" else 6.5)
		bob_y = sin(walk_cycle) * 0.07 - (0.20 if state == "dive" else 0.14)
		rot_z = cos(walk_cycle * 0.7) * (0.16 if state == "dive" else 0.12)
		mod = Color(0.62, 0.88, 0.96, 0.94) if state == "dive" else Color(0.80, 0.95, 1.0, 0.96)
	elif state == "interact":
		var p := clampf(1.0 - (action_lock_timer / 0.62), 0.0, 1.0)
		var reach := sin(p * PI)
		if char_key != "rogue" and active_clip_frames.size() <= 1:
			rot_z = -dir_sign * reach * 0.11
			bob_y = reach * 0.05
			sx = 1.0 + reach * 0.04
	elif state == "crouch_work":
		pass
	elif state == "pray":
		var p_pr := clampf(1.0 - (action_lock_timer / 0.85), 0.0, 1.0)
		var glow_w := sin(p_pr * PI)
		mod = Color(1.0 + glow_w * 0.14, 1.0 + glow_w * 0.10, 1.0 - glow_w * 0.02)
	elif state in ["attack", "attack_arrow", "attack_throw", "spell"]:
		var p := clampf(1.0 - (action_lock_timer / 0.62), 0.0, 1.0)
		var lunge := sin(p * PI)
		if state == "spell":
			bob_y = lunge * 0.12
			sy = 1.0 + lunge * 0.08
			mod = Color(1.32, 1.24, 0.92) if char_key == "cleric" else Color(0.82, 1.18, 1.48)
		elif char_key != "rogue":
			rot_z = -dir_sign * lunge * 0.18
			bob_y = lunge * 0.08
			sx = 1.0 + lunge * 0.06
	elif state in ["prone", "crawl", "defeated"]:
		var drawn_lying: bool=sprite.texture!=null and sprite.texture.get_width()>sprite.texture.get_height()*1.2
		rot_z = 0.0 if drawn_lying else deg_to_rad(-74.0)
		base_y = maxf(.18,target_height*current_height_scale*.5) if drawn_lying else .46
		if state == "crawl":
			walk_cycle += delta * 8.0
			bob_y = absf(sin(walk_cycle)) * 0.04
		elif state == "prone":
			var p_breath := sin(idle_breath_time * 1.65)
			sy = 1.0 + p_breath * 0.012
			bob_y = p_breath * 0.008
	else:
		walk_cycle = 0.0

	if is_jumping:
		var t := clampf(jump_timer / jump_duration, 0.0, 1.0)
		jump_y = sin(t * PI) * jump_peak_height
		if char_key != "rogue":
			sy = 1.0 + sin(t * PI) * 0.10
			sx = 1.0 - sin(t * PI) * 0.05

	# Authored poses already contain limb movement and posture. Preserve their
	# proportions instead of bending/flattening the entire drawing a second time,
	# except for procedural rest states (prone/sit/crawl/defeated) that use idle frames.
	if active_clip_drawn_motion and (active_clip_grounded_pose or not (state in ["prone", "crawl", "defeated", "sit"])):
		rot_z = 0.0
		sx = 1.0
		sy = 1.0
		bob_y = 0.0
		base_y = target_height * current_height_scale * (0.5 + current_floor_offset) + (0.0 if state in ["sit_on_prop", "rest_on_prop"] else 0.018)

	if state == "swim" and _swim_line > 0.0 and in_deep_water:
		# Align the torso with the water surface without moving the collision body.
		base_y = target_height * (current_height_scale * (0.5 + current_floor_offset) - _swim_line) + AquaticState.SURFACE_FOOT_OFFSET

	if in_water and state not in ["swim", "dive"]:
		mod = mod * Color(0.84, 0.95, 1.0)

	sprite.position = Vector3(0.0, base_y + jump_y + bob_y + (0.018 if not active_clip_drawn_motion else 0.0), 0.0)
	if absf(rot_z) > 0.25:
		sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var cam_node := camera if camera else (get_viewport().get_camera_3d() if get_viewport() else null)
		var cam_yaw := cam_node.global_rotation.y if cam_node else 0.0
		sprite.rotation = Vector3(0.0, cam_yaw, rot_z)
	else:
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.rotation = Vector3(0.0, 0.0, rot_z)
	sprite.scale = Vector3(sx, sy, 1.0)
	if has_meta("npc_condition_color"): mod = mod * get_meta("npc_condition_color")
	if state.begins_with("hit") and not is_npc:
		sprite.position += preload("res://sprites/sprite_facing.gd").recoil(hit_direction, hit_elapsed)
	sprite.modulate = mod * (Color(1.22, 1.20, 1.16) if (sprite.shaded and mod == Color.WHITE) else Color.WHITE)
	_update_seat_surface(state)
	_update_rest_surface(state)
	if not is_npc:
		_occ_check_timer += delta
		if _occ_check_timer >= 0.08:
			_occ_check_timer = 0.0
			_world_occluded = _is_occluded_by_static_world()
	_sync_occlusion_silhouette(rot_z)

	if contact_shadow:
		contact_shadow.visible = state not in ["sit_on_prop", "rest_on_prop", "swim", "dive"] and not (in_deep_water and aquatic.submerged)
		var alt_factor := clampf(1.0 - (jump_y / (jump_peak_height * 1.45)), 0.35, 1.0)
		var state_shadow := 0.85 if state == "sit" else (1.25 if state in ["prone", "crawl", "defeated"] else 1.0)
		# La huella se adapta a la estatura canónica del actor (kobolds < Trinity < Mia < Mike < Runara)
		var stature_shadow := clampf(target_height * current_height_scale / 1.78, 0.44, 1.18)
		if state in ["prone", "crawl", "defeated"]:
			stature_shadow = clampf(target_height / 1.82, 0.7, 1.12)
		var airborne := clampf(jump_y / maxf(jump_peak_height, 0.01), 0.0, 1.0)
		if char_key == "harpy" and state in ["run", "fly"]:
			airborne = 0.7
		contact_shadow.scale = Vector3(alt_factor * state_shadow * stature_shadow, 1.0, alt_factor * state_shadow * stature_shadow)
		var shadow_mat := contact_shadow.material_override as StandardMaterial3D
		if shadow_mat:
			# Cuanto más lejos del suelo, más tenue la sombra de contacto
			shadow_mat.albedo_color.a = lerpf(1.0, 0.38, airborne)
	if selection_ring:
		var sitting_prop := state in ["sit_on_prop", "rest_on_prop"]
		selection_ring.visible = is_active_player and not is_npc and not sitting_prop
		var m := selection_ring.material_override as StandardMaterial3D
		if m:
			m.albedo_color.a = 0.0 if sitting_prop else (0.28 if is_stealth else ring_color.a)
			m.emission_enabled = not sitting_prop and not is_stealth
			# Pulso lento del anillo (respeta el movimiento reducido y atenúa emisión en sigilo)
			var loading_node := get_node_or_null("/root/SkillLoading")
			var calm: bool = loading_node != null and bool(loading_node.get("reduced"))
			var stealth_mul := 0.0 if (sitting_prop or is_stealth) else 1.0
			if calm:
				m.emission_energy_multiplier = 1.5 * stealth_mul
				selection_ring.scale = Vector3.ONE
			else:
				var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0028)
				m.emission_energy_multiplier = lerpf(1.25, 1.85, pulse) * stealth_mul
				var ring_scale := 1.0 + pulse * 0.025
				selection_ring.scale = Vector3(ring_scale, 1.0, ring_scale)

func _is_occluded_by_static_world() -> bool:
	if not is_inside_tree():
		return false
	var vp := get_viewport()
	var w3d := get_world_3d()
	if vp == null or w3d == null:
		return false
	var cam := camera if camera else vp.get_camera_3d()
	if not is_instance_valid(cam):
		return false
	var space := w3d.direct_space_state
	var cam_to_eye := cam.global_basis.z.normalized()
	var target_pts := [
		global_position + Vector3(0.0, target_height * 0.56, 0.0),
		global_position + Vector3(0.0, target_height * 0.82, 0.0),
	]
	var center_pt: Vector3 = target_pts[0]
	var center_start: Vector3 = cam.global_position if cam.projection == Camera3D.PROJECTION_PERSPECTIVE else (center_pt + cam_to_eye * 34.0)
	var center_dir: Vector3 = (center_pt - center_start).normalized()
	var npc_q := PhysicsRayQueryParameters3D.create(center_start, center_pt - center_dir * 0.25, 2)
	npc_q.exclude = [get_rid()]
	var npc_hit := space.intersect_ray(npc_q)
	var hits := 0
	var closest_wall_dist := INF
	for pt in target_pts:
		var ray_start: Vector3 = cam.global_position if cam.projection == Camera3D.PROJECTION_PERSPECTIVE else (pt + cam_to_eye * 34.0)
		var ray_dir: Vector3 = (pt - ray_start).normalized()
		var q := PhysicsRayQueryParameters3D.create(ray_start, pt - ray_dir * 0.38, 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var collider: Object = hit.get("collider")
			if not (collider is CharacterBody3D):
				hits += 1
				closest_wall_dist = minf(closest_wall_dist, ray_start.distance_to(hit["position"] as Vector3))
	if hits < 1:
		return false
	if not npc_hit.is_empty():
		var npc_dist := center_start.distance_to(npc_hit["position"] as Vector3)
		if npc_dist <= closest_wall_dist + 0.5:
			return false
	return true

func active_prop_surface() -> MeshInstance3D:
	if is_instance_valid(_rest_surface) and _rest_surface.visible:
		return _rest_surface
	if is_instance_valid(_seat_surface) and _seat_surface.visible:
		return _seat_surface
	return null

func _update_rest_surface(state: String) -> void:
	if state != "rest_on_prop" or active_clip_frames.is_empty():
		if is_instance_valid(_rest_surface) and _rest_surface.visible:
			_rest_surface.hide()
			if sprite:
				sprite.show()
		return
	var frame0: Dictionary = active_clip_frames[0]
	if not frame0.has("rest_contour") or _rest_bed.is_empty():
		return
	if not _rest_surface:
		_rest_surface = RestSurface.new()
		_rest_surface.name = "RestingCharacterSurface"
		add_child(_rest_surface)
		_rest_surface.hide()
	if not _rest_surface.visible:
		_rest_surface.fit(sprite, frame0, _rest_bed)
		_rest_surface.show()
	if active_clip_frames.size() > 1:
		_rest_surface.set_pose_texture(sprite.texture)
	if bool(get_meta("hammock_sway", false)):
		_rest_surface.rotation.z = sin(idle_breath_time * 1.45) * 0.04
	else:
		_rest_surface.rotation.z = 0.0
	if sprite:
		sprite.hide()

func _update_seat_surface(state: String) -> void:
	var view := camera if camera else (get_viewport().get_camera_3d() if get_viewport() else null)
	if state != "sit_on_prop" or has_meta(RowboatMotion.POSE_META) or not view or active_clip_frames.is_empty():
		_clear_seat_surface()
		return
	var frame: Dictionary = active_clip_frames[clampi(anim_frame_idx, 0, active_clip_frames.size() - 1)]
	if not frame.has("sole_contact"):
		_clear_seat_surface()
		return
	if not _seat_surface:
		_seat_surface = SeatSurface.new()
		_seat_surface.name = "SeatedCharacterSurface"
		add_child(_seat_surface)
	_seat_surface.fit(sprite, view, frame.visual_pivot, frame.sole_contact, _seat_feet, _seat_heading,
		frame.get("tool_grip_uv", Vector2.INF), _seat_hand_target(), _seat_drape_radius)
	_seat_surface.show()
	sprite.hide()

func _seat_hand_target() -> Vector3:
	return Vector3.INF

func _clear_seat_surface() -> void:
	if is_instance_valid(_seat_surface) and _seat_surface.visible:
		_seat_surface.hide()
		if sprite:
			sprite.show()

func _trigger_action_vfx(mode_name: String) -> void:
	vfx_mode = mode_name
	vfx_timer = vfx_duration
	if action_vfx_sprite:
		action_vfx_sprite.visible = true
		var sneak_frames: Array = char_profile.get("sneak_fx", [])
		if mode_name == "attack" and char_key == "rogue" and sneak_frames.size() > 0:
			var first: Dictionary = sneak_frames[0]
			action_vfx_sprite.texture = first["tex"]
			action_vfx_sprite.pixel_size = 1.65 / float(first["tex"].get_height())
			action_vfx_sprite.modulate = Color(1.0, 0.95, 0.85, 0.95)
		else:
			action_vfx_sprite.texture = _get_generated_fx_tex(mode_name)
			action_vfx_sprite.pixel_size = 1.60 / 128.0
			if mode_name == "spell":
				action_vfx_sprite.modulate = Color("#ffd97a") if char_key == "cleric" else Color("#7cdbff")
			else:
				action_vfx_sprite.modulate = Color("#f6ebd0")
		var d_x := 0.55 if facing_dir in ["e", "ne", "se"] else (-0.55 if facing_dir in ["w", "nw", "sw"] else 0.0)
		action_vfx_sprite.position = Vector3(d_x, target_height * 0.52, 0.12)

func _update_action_vfx(delta: float) -> void:
	if not action_vfx_sprite or vfx_timer <= 0.0:
		if action_vfx_sprite and action_vfx_sprite.visible:
			action_vfx_sprite.visible = false
		return
	vfx_timer -= delta
	var progress := clampf(1.0 - (vfx_timer / vfx_duration), 0.0, 1.0)
	var sneak_frames: Array = char_profile.get("sneak_fx", [])
	if vfx_mode == "attack" and char_key == "rogue" and sneak_frames.size() >= 2 and progress > 0.5:
		var second: Dictionary = sneak_frames[1]
		action_vfx_sprite.texture = second["tex"]
	action_vfx_sprite.modulate.a = 1.0 - progress
	var sc := 0.78 + progress * 0.52
	action_vfx_sprite.scale = Vector3(sc, sc, 1.0)

func _get_generated_fx_tex(mode_name: String) -> Texture2D:
	if mode_name == "spell":
		if not _shared_spell_tex:
			var grad := Gradient.new()
			grad.set_color(0, Color(1.0, 1.0, 1.0, 0.92))
			grad.set_color(0.45, Color(0.85, 0.95, 1.0, 0.45))
			grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
			var gt := GradientTexture2D.new()
			gt.gradient = grad
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 128
			gt.height = 128
			_shared_spell_tex = gt
		return _shared_spell_tex
	if not _shared_slash_tex:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(128):
			for x in range(128):
				var fx := (float(x) - 64.0) / 54.0
				var fy := (float(y) - 64.0) / 54.0
				var r := sqrt(fx * fx + fy * fy)
				var ang := atan2(fy, fx)
				var crescent := clampf(1.0 - absf(r - 0.72) * 8.0, 0.0, 1.0) * clampf(1.0 - absf(ang + 0.3) * 0.95, 0.0, 1.0)
				if crescent > 0.02:
					img.set_pixel(x, y, Color(1.0, 0.96, 0.85, crescent))
		_shared_slash_tex = ImageTexture.create_from_image(img)
	return _shared_slash_tex

func build_action_vfx() -> void:
	action_vfx_sprite = Sprite3D.new()
	action_vfx_sprite.name = "ActionVfxSprite"
	action_vfx_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	action_vfx_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	action_vfx_sprite.render_priority = 12
	action_vfx_sprite.visible = false
	add_child(action_vfx_sprite)

func _update_carried_torch_flicker(delta: float) -> void:
	if carried_light and is_torch_lit:
		flicker_time += delta
		var base_e := 2.6 if is_active_player else 1.4
		var flicker := sin(flicker_time * 4.5) * 0.08 + cos(flicker_time * 7.2) * 0.04
		carried_light.light_energy = base_e + flicker

func _sync_torch_sparks() -> void:
	if not torch_sparks:
		return
	torch_sparks.visible = is_torch_lit and char_profile.get("dir_torch_walk", {}).is_empty()
	torch_sparks.amount_ratio = 1.0 if is_torch_lit else 0.25
	var pm := torch_sparks.process_material as ParticleProcessMaterial
	if pm:
		pm.initial_velocity_max = 1.45 if is_torch_lit else 0.45
		pm.scale_max = 0.20 if is_torch_lit else 0.10
		pm.color = Color(1.0, 0.72, 0.28, 0.95) if is_torch_lit else Color(1.0, 0.85, 0.50, 0.55)

func build_contact_shadow() -> void:
	contact_shadow = MeshInstance3D.new()
	contact_shadow.name = "ContactShadow"
	contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var plane := PlaneMesh.new()
	plane.size = Vector2(1.1, 1.1)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.04, 0.05, 0.75))
	grad.set_color(1, Color(0.02, 0.04, 0.05, 0.0))

	var circle_tex := GradientTexture2D.new()
	circle_tex.gradient = grad
	circle_tex.fill = GradientTexture2D.FILL_RADIAL
	circle_tex.fill_from = Vector2(0.5, 0.5)
	circle_tex.fill_to = Vector2(1.0, 0.5)
	circle_tex.width = 64
	circle_tex.height = 64

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = circle_tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 2

	contact_shadow.mesh = plane
	contact_shadow.material_override = mat
	contact_shadow.position = Vector3(0, 0.02, 0)
	add_child(contact_shadow)

func build_selection_ring() -> void:
	selection_ring = MeshInstance3D.new()
	selection_ring.name = "SelectionRing"
	selection_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.52
	torus.rings = 32
	torus.ring_segments = 16

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = ring_color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = ring_color
	mat.emission_energy_multiplier = 1.6
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 3

	selection_ring.mesh = torus
	selection_ring.material_override = mat
	selection_ring.position = Vector3(0, 0.035, 0)
	selection_ring.visible = is_active_player and not is_npc
	add_child(selection_ring)

func build_carried_lantern() -> void:
	carried_light = OmniLight3D.new()
	carried_light.name = "CarriedLantern"
	carried_light.position = Vector3(0.25, 0.95, 0.15)
	carried_light.light_color = Color("#ff9a35")
	carried_light.light_energy = 0.0
	carried_light.omni_range = 20.0
	carried_light.omni_attenuation = 1.1
	carried_light.shadow_enabled = false
	carried_light.visible = false
	add_child(carried_light)

	torch_sparks = GPUParticles3D.new()
	torch_sparks.name = "TorchSparks"
	torch_sparks.amount = 18
	torch_sparks.lifetime = 0.85
	torch_sparks.preprocess = 1.0
	torch_sparks.randomness = 0.6
	torch_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.09
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0.0, 0.65, 0.0)
	pm.scale_min = 0.05
	pm.scale_max = 0.10
	pm.color = Color(1.0, 0.85, 0.50, 0.55)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.45
	torch_sparks.process_material = pm

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.92, 0.65, 0.95))
	grad.set_color(1, Color(1.0, 0.45, 0.10, 0.0))
	var spark_tex := GradientTexture2D.new()
	spark_tex.gradient = grad
	spark_tex.fill = GradientTexture2D.FILL_RADIAL
	spark_tex.fill_from = Vector2(0.5, 0.5)
	spark_tex.fill_to = Vector2(1.0, 0.5)
	spark_tex.width = 32
	spark_tex.height = 32

	var mat_sp := StandardMaterial3D.new()
	mat_sp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_sp.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_sp.albedo_texture = spark_tex
	mat_sp.vertex_color_use_as_albedo = true
	mat_sp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_sp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_sp.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	q.material = mat_sp
	torch_sparks.draw_pass_1 = q
	carried_light.add_child(torch_sparks)
	_sync_torch_sparks()

func _camera_allows_keyboard() -> bool:
	if bool(get_meta("combat_text_input",false)): return false
	if (bool(get_meta("inventory_modal_open", false)) or bool(get_meta("player_settings_modal", false))):
		return false
	var active_camera := get_viewport().get_camera_3d()
	if active_camera and active_camera.has_method("accepts_token_input"):
		return active_camera.accepts_token_input(self)
	return is_active_player

func set_equipment_appearance(portrait_texture: Texture2D, animation_profile: Dictionary) -> bool:
	if portrait_texture == null or animation_profile.get("dir_idle", {}).is_empty():
		return false
	char_profile = animation_profile
	set_meta("appearance_portrait", portrait_texture)
	_resolve_and_apply_clip("idle", facing_dir, true)
	_sync_torch_sparks()
	return true

func _exit_tree() -> void:
	for fp in _wet_footprints:
		var m: Node3D = fp.get("mesh")
		if is_instance_valid(m):
			m.queue_free()
	_wet_footprints.clear()

static func get_footprint_evaporation_profile(weather_id: String, phase_id: String) -> Dictionary:
	var w := weather_id.to_lower()
	var p := phase_id.to_lower()
	var dry_rate := 1.0
	var footprint_life_s := 140.0
	if w == "fog" or w == "mist":
		dry_rate = 0.68
		footprint_life_s = 185.0
	elif w in ["rain", "storm"]:
		dry_rate = 0.72
		footprint_life_s = 145.0
	else:
		if p == "day":
			dry_rate = 1.28
			footprint_life_s = 72.0
		elif p in ["dawn", "dusk"]:
			dry_rate = 0.96
			footprint_life_s = 135.0
		else:
			dry_rate = 0.78
			footprint_life_s = 170.0
	return {"dry_rate": dry_rate, "footprint_life_s": footprint_life_s}

func _resolve_wet_climate() -> Dictionary:
	var w := str(get_meta("weather_override", ""))
	var p := str(get_meta("phase_override", ""))
	var sr := get_tree().current_scene if get_tree() else null
	if w.is_empty() and sr:
		var builder: Node = sr.get_node_or_null("RetreatLayoutBuilder")
		if builder == null:
			builder = sr.get("layout_builder")
		if is_instance_valid(builder) and "weather_audio" in builder and is_instance_valid(builder.get("weather_audio")):
			w = str(builder.get("weather_audio").get("weather"))
		if p.is_empty() and is_instance_valid(builder) and builder.has_method("get_time_of_day"):
			p = str(builder.call("get_time_of_day"))
	if w.is_empty():
		w = "clear"
	if p.is_empty():
		p = "day"
	return {"weather": w, "phase": p}

func get_wetness_remaining() -> float:
	return wetness_remaining_s

func get_wet_footprint_count() -> int:
	return _wet_footprints.size()

func get_current_footstep_surface(climate_weather: String = "clear") -> String:
	if in_water:
		return "water"
	var on_pier := (global_position.x >= 17.4 and global_position.x <= 28.0 and global_position.z >= 109.2 and global_position.z <= 115.1 and global_position.y >= 0.22)
	if on_pier:
		return "wood"
	if global_position.y >= 0.08 and global_position.y <= 1.65 and global_position.x <= 28.8 and global_position.z >= 78.0:
		return "sand"
	var surf_id := str(current_zone.get("surface_id", ""))
	if surf_id in ["pleamar", "island-pleamar-low"]:
		return "sand"
	if surf_id in ["observatorio", "island-observatory"] and climate_weather in ["rain", "storm"]:
		return "sand"
	if surf_id == "a2":
		return "wood"
	return "stone"

func _trigger_footstep_audio(surf: String = "", heavy: bool = false) -> void:
	if is_npc:
		return
	var sr: Node = get_tree().current_scene if (get_tree() and get_tree().current_scene) else get_parent()
	if sr == null:
		return
	var builder: Node = sr.get_node_or_null("RetreatLayoutBuilder")
	if builder == null:
		builder = sr.get("layout_builder")
	if is_instance_valid(builder) and "weather_audio" in builder:
		var wa: Node = builder.get("weather_audio")
		if is_instance_valid(wa) and wa.has_method("play_footstep_sfx"):
			var chosen := surf if not surf.is_empty() else get_current_footstep_surface()
			wa.call("play_footstep_sfx", chosen, heavy)

static func _get_footprint_texture() -> Texture2D:
	if _shared_footprint_tex != null:
		return _shared_footprint_tex
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for py in range(48):
		for px in range(32):
			var u := (float(px) - 15.5) / 10.5
			var v := (float(py) - 23.5) / 20.0
			var fore := Vector2(u * 1.02, (v + 0.34) * 1.38).length()
			var heel := Vector2(u * 1.18, (v - 0.56) * 1.85).length()
			var bridge := maxf(absf(u * 1.55), absf(v) * 1.25)
			var a := 0.0
			if fore < 1.0:
				a = maxf(a, clampf((1.0 - fore) * 2.4, 0.0, 1.0))
			if heel < 1.0:
				a = maxf(a, clampf((1.0 - heel) * 2.4, 0.0, 1.0))
			if bridge < 0.72 and v > -0.25 and v < 0.45:
				a = maxf(a, 0.72)
			if a > 0.01:
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * 0.90))
	_shared_footprint_tex = ImageTexture.create_from_image(img)
	return _shared_footprint_tex

func _ensure_splash_particles() -> void:
	if is_instance_valid(_splash_particles):
		return
	var gp := GPUParticles3D.new()
	gp.name = "WaterSplashParticles"
	gp.emitting = false
	gp.one_shot = true
	gp.amount = 18
	gp.lifetime = 0.45
	gp.explosiveness = 0.86
	gp.fixed_fps = 30

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	pm.emission_ring_height = 0.05
	pm.emission_ring_radius = 0.28
	pm.emission_ring_inner_radius = 0.12
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 52.0
	pm.initial_velocity_min = 1.25
	pm.initial_velocity_max = 2.65
	pm.gravity = Vector3(0.0, -9.2, 0.0)
	pm.scale_min = 0.06
	pm.scale_max = 0.12
	pm.color = Color(0.90, 0.96, 0.99, 0.92)
	gp.process_material = pm

	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.14
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.97, 1.0, 0.90)
	sm.material = mat
	gp.draw_pass_1 = sm
	add_child(gp)
	_splash_particles = gp

func _emit_water_splash(pos: Vector3, heavy: bool = false) -> void:
	_ensure_splash_particles()
	if is_instance_valid(_splash_particles):
		_splash_particles.global_position = Vector3(pos.x, maxf(0.04, pos.y + 0.14), pos.z)
		_splash_particles.amount = 22 if heavy else 14
		_splash_particles.restart()
		_splash_particles.emitting = true
	var sr := get_tree().current_scene if get_tree() else null
	if sr:
		var ring_m := MeshInstance3D.new()
		ring_m.name = "SplashRing"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.18
		tm.outer_radius = 0.25
		tm.rings = 16
		tm.ring_segments = 6
		ring_m.mesh = tm
		ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat := StandardMaterial3D.new()
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(0.92, 0.97, 0.99, 0.82 if heavy else 0.62)
		ring_m.material_override = rmat
		var container: Node = sr.get_node_or_null("WetFootprints")
		if container == null:
			container = Node3D.new()
			container.name = "WetFootprints"
			sr.add_child(container)
		container.add_child(ring_m)
		ring_m.global_position = Vector3(pos.x, 0.045, pos.z)
		ring_m.scale = Vector3(0.75, 0.18, 0.75)
		if ring_m.is_inside_tree():
			var tw := ring_m.create_tween()
			tw.set_parallel(true)
			tw.tween_property(ring_m, "scale", Vector3(2.4 if heavy else 1.85, 0.18, 2.4 if heavy else 1.85), 0.52).set_ease(Tween.EASE_OUT)
			tw.tween_property(rmat, "albedo_color:a", 0.0, 0.52).set_ease(Tween.EASE_OUT)
			tw.chain().tween_callback(ring_m.queue_free)
		else:
			ring_m.queue_free()

func _spawn_wet_footprint(pos: Vector3, heading_xz: Vector2, wetness_ratio: float, max_life: float, sand_mode: bool = false) -> void:
	var root_parent: Node = get_tree().current_scene if (get_tree() and get_tree().current_scene) else get_parent()
	if root_parent == null:
		return
	var container := root_parent.get_node_or_null("WetFootprints")
	if container == null:
		container = Node3D.new()
		container.name = "WetFootprints"
		root_parent.add_child(container)

	_footprint_left = not _footprint_left
	var lat := Vector2(-heading_xz.y, heading_xz.x) * (0.14 if _footprint_left else -0.14)
	var fp_pos := Vector3(pos.x + lat.x, pos.y + 0.022, pos.z + lat.y)

	var mi := MeshInstance3D.new()
	mi.name = "SandFootprint" if sand_mode else "WetFootprint"
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.28, 0.42)
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 1
	mat.albedo_texture = _get_footprint_texture()
	var init_a := 0.36
	var tint := Color(0.38, 0.31, 0.21)
	if not sand_mode:
		var w_clamped := clampf(wetness_ratio, 0.0, 1.0)
		init_a = clampf(0.05 + w_clamped * 0.78, 0.05, 0.83)
		tint = Color(0.24, 0.19, 0.15).lerp(Color(0.06, 0.048, 0.035), w_clamped)
	mat.albedo_color = Color(tint.r, tint.g, tint.b, init_a)
	mi.material_override = mat

	container.add_child(mi)
	mi.global_position = fp_pos
	mi.rotation = Vector3(0.0, atan2(heading_xz.x, heading_xz.y), 0.0)
	_wet_footprints.append({
		"mesh": mi,
		"mat": mat,
		"age": 0.0,
		"max_life": max_life,
		"orig_alpha": init_a,
	})
	while _wet_footprints.size() > 160:
		var old_fp: Dictionary = _wet_footprints.pop_front()
		var om: Node3D = old_fp.get("mesh")
		if is_instance_valid(om):
			om.queue_free()

func _update_wetness_and_footprints(delta: float, _input_dir: Vector2) -> void:
	if _last_wet_world_pos == Vector3.INF:
		_last_wet_world_pos = global_position
	var delta_xz := Vector2(global_position.x - _last_wet_world_pos.x, global_position.z - _last_wet_world_pos.z)
	var step_dist := delta_xz.length()
	_last_wet_world_pos = global_position

	_splash_cooldown = maxf(0.0, _splash_cooldown - delta)
	var climate := _resolve_wet_climate()
	var weather_s := str(climate["weather"])
	var profile := get_footprint_evaporation_profile(weather_s, str(climate["phase"]))
	var dry_rate := float(profile["dry_rate"])
	var fp_life := float(profile["footprint_life_s"])
	var surf := get_current_footstep_surface(weather_s)

	if not is_npc and not has_meta("prop_seat_pos") and step_dist > 0.002 and step_dist < 4.0:
		_audio_step_dist += step_dist
		while _audio_step_dist >= 0.58:
			_audio_step_dist -= 0.58
			_trigger_footstep_audio(surf, false)

	if in_water:
		var entered := not _was_in_water
		wetness_remaining_s = _wetness_max_s
		wet_distance_remaining_m = WET_MAX_DISTANCE_M
		_footprint_step_dist = 0.0
		_sand_step_dist = 0.0
		if entered:
			_emit_water_splash(global_position, true)
			_trigger_footstep_audio("water", true)
			_splash_cooldown = 0.34
		elif step_dist > 0.012 and _splash_cooldown <= 0.0:
			_emit_water_splash(global_position, false)
			_splash_cooldown = 0.34
	else:
		if wetness_remaining_s > 0.0 and wet_distance_remaining_m > 0.0:
			wetness_remaining_s = maxf(0.0, wetness_remaining_s - delta * dry_rate)
			if step_dist > 0.002 and step_dist < 4.0:
				_footprint_step_dist += step_dist
				var heading := delta_xz / step_dist
				while _footprint_step_dist >= 0.56 and wetness_remaining_s > 0.0 and wet_distance_remaining_m > 0.01:
					_footprint_step_dist -= 0.56
					var dist_ratio := clampf(wet_distance_remaining_m / WET_MAX_DISTANCE_M, 0.0, 1.0)
					var time_ratio := clampf(wetness_remaining_s / _wetness_max_s, 0.0, 1.0)
					var wet_intensity := pow(minf(dist_ratio, time_ratio), 1.35)
					_spawn_wet_footprint(global_position, heading, wet_intensity, fp_life, false)
					wet_distance_remaining_m = maxf(0.0, wet_distance_remaining_m - 0.56)
		else:
			if wet_distance_remaining_m <= 0.0:
				wetness_remaining_s = maxf(0.0, wetness_remaining_s - delta * dry_rate)
			if surf == "sand" and step_dist > 0.002 and step_dist < 4.0 and not has_meta("prop_seat_pos"):
				_sand_step_dist += step_dist
				var sand_heading := delta_xz / step_dist
				while _sand_step_dist >= 0.62:
					_sand_step_dist -= 0.62
					_spawn_wet_footprint(global_position, sand_heading, 0.42, 42.0, true)
	_was_in_water = in_water

	var idx := _wet_footprints.size() - 1
	while idx >= 0:
		var fp := _wet_footprints[idx]
		fp["age"] = float(fp["age"]) + delta
		var max_l: float = maxf(1.0, float(fp["max_life"]))
		if float(fp["age"]) >= max_l:
			var m: Node3D = fp.get("mesh")
			if is_instance_valid(m):
				m.queue_free()
			_wet_footprints.remove_at(idx)
		else:
			var rem := clampf(1.0 - (float(fp["age"]) / max_l), 0.0, 1.0)
			var mat: StandardMaterial3D = fp.get("mat")
			if is_instance_valid(mat):
				mat.albedo_color.a = float(fp["orig_alpha"]) * (rem * rem)
		idx -= 1
