class_name PleamarNpcsBuilder
extends Node3D

## Población canónica de PNJ y criaturas de Las Cuevas de Pleamar (Cap. 2 · PDF págs. 18–21)
## reutilizando el pipeline oficial de sprites importados (`characters/imported/sw-*` + definiciones `sw-*.json`):
## - B1: 1 × Pulpo siervo espora (Grande, 2,85 m de referencia visual) en el canal.
## - B2: 2 × Brotes micónidos (Molen, Kraz · Pequeño, 0,75 m) abajo; 2 × Micónidos adultos (Hipsiz, Rugoso · Mediano, 1,65 m)
##       en terraza norte (+3 m); 3 × Hongos violetas (Mediano, 1,40 m) camuflados entre setas.
## - B3: 3 × Brotes micónidos (Bispo, Valup, Popple · 0,75 m) y 6 × Estirges (Diminuto, 0,35 m) en torno al nido SW.
## - B4: 6 × Micónidos adultos (Agric, Omphalo conscientes + Craterel, Pleuro, Subrufus, Virosa en trance de unión · 1,65 m).
## - B5: Sinensa (Grande, 2,70 m, postrado/inconsciente con tintado enfermizo violáceo) + 2 × Micónidos adultos (Auranta, Enoc · 1,65 m).
## - B6: 2 × Dracos de humo (Pequeño, 0,90 m) flotando en el humo sulfúrico + Serpiente de fuego (Mediano, 1,20 m) latente hasta Fase 3.

const PleamarStruct = preload("res://scripts/pleamar/pleamar_structure.gd")
const IDLES := "res://characters/scopes/pleamar-idles.json"
const OCTOPUS_CLIPS := "res://characters/scopes/pleamar-octopus.json"
const Octopus := preload("res://scripts/pleamar/pleamar_octopus.gd")
var octopus_action: Node3D
const LIGHTING := preload("res://characters/adaptive_character_lighting.gdshader")
var _clips: Dictionary = {}

# Sample the target across its shoulders. Only solid cave walls count,
# independent of camera cutaways or cosmetic props.
func combat_sight(origin: Vector3, destination: Vector3) -> Dictionary:
	var delta:=destination-origin
	delta.y=0
	var tile: float=PleamarStruct.TILE_METERS
	if delta.length()<tile*.5: return {}
	var side:=delta.normalized().cross(Vector3.UP)*tile*.28
	var steps:=ceili(delta.length()/(tile*.12))
	var first:=PleamarStruct.world_to_cell(origin)
	var last:=PleamarStruct.world_to_cell(destination)
	var obstacles:=0
	for offset in [-1,0,1]:
		var ray: Vector3=delta+side*offset
		for i in range(1,steps):
			var cell:=PleamarStruct.world_to_cell(origin+ray*(float(i)/steps))
			if cell==first or cell==last: continue
			if PleamarStruct.get_cell_kind(cell.x,cell.y)==PleamarStruct.CellKind.ROCK_WALL:
				obstacles+=1
				break
	return {"blocked":obstacles==3,"cover":2 if obstacles==2 else 0}

# Presentation only. Call after the wheel or map has resolved the action.
func party_action_clip(body: Node3D, pose: String) -> String:
	if not body is PlayerToken or body.is_npc or body.is_defeated: return ""
	if pose not in ["study","sample","gather","mineral","fracture"]: return ""
	var hero: String = {"cleric":"mia","wizard":"mike","rogue":"maria"}.get(body.char_key,"")
	if hero.is_empty() or not body.char_profile.has("clips"): return ""
	var view := preload("res://sprites/sprite_facing.gd").view_direction(body,body.facing_dir)
	var variant := pose+view.replace("w","e")
	var definition: Dictionary = _clips.get(hero+"-pleamar-"+variant,{})
	if definition.is_empty(): return ""
	var key := "pleamar_"+variant
	var library: Dictionary = body.char_profile.clips
	if not library.has(key):
		var frames := preload("res://characters/registry.gd")._animation_frames(definition)
		if frames.is_empty() or frames.size()!=definition.runtimeFrames.size(): return ""
		library[key]={"frames":frames,"fps":10.0,"loop":false,"drawn_motion":true}
	library[key].flip_h=view in ["sw","w","nw"]
	return key
var sinensa_recovered := false

var room_npc_groups: Dictionary = {} # room_id -> Node3D
var spawned_npcs: Dictionary = {}    # node_name -> Dictionary (metadata + Sprite3D + frames)
var octopus_node: Node3D = null
var fire_snake_node: Node3D = null
var octopus_ambushed: bool = false
var stirges_alerted: bool = false
var stirges_fluttering: bool = false
var _stirge_sfx_player: AudioStreamPlayer = null
var _stirge_sfx_cooldown: float = 0.0
var _stirge_entries: Array[Dictionary] = []
var _octopus_y_offset: float = -0.045

var _frame_cache: Dictionary = {}    # char_id -> { "frames": Array[Texture2D], "fps": float, "height_m": float, "ref_h": float, "pivot": Vector2, "orig_h": float, "loaded_h": float }
var _rest_cache_keys: Array[String] = []
var _fauna_cache_keys: Array[String] = []
const FAUNA_CACHE_LIMIT := 12
var _dir_idle_cache: Dictionary = {} # char_id -> { dir_id -> Array[Texture2D] }
const DIR_ORDER_8 := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
var _contact_shadow_mat: StandardMaterial3D
var _shared_shadow_mesh: PlaneMesh
var _shared_ring_mesh: TorusMesh
var _ring_mats: Dictionary = {}
var _anim_entries: Array[Dictionary] = []
var _sea_level_y: float = PleamarStruct.ELEV_TIDE_LOW

func build_all() -> void:
	PleamarStruct.ensure_grid()
	var rescue := "res://characters/scopes/pleamar-rescue.json"
	var presa := "res://characters/scopes/pleamar-presa.json"
	if not FileAccess.file_exists(presa) and OS.has_feature("editor"):
		presa = "res://characters/scopes/pleamar-presa.candidate.json"
	if not FileAccess.file_exists(rescue) and OS.has_feature("editor"):
		rescue = "res://characters/scopes/pleamar-rescue.candidate.json"
	var fall := "res://characters/scopes/pleamar-fall.json"
	if not FileAccess.file_exists(fall) and OS.has_feature("editor"):
		fall = "res://characters/scopes/pleamar-fall.candidate.json"
	var sever := "res://characters/scopes/pleamar-sever.json"
	if not FileAccess.file_exists(sever) and OS.has_feature("editor"):
		sever = "res://characters/scopes/pleamar-sever.candidate.json"
	var scar := "res://characters/scopes/pleamar-scar.json"
	if not FileAccess.file_exists(scar) and OS.has_feature("editor"):
		scar = "res://characters/scopes/pleamar-scar.candidate.json"
	for path in [IDLES, OCTOPUS_CLIPS, "res://characters/scopes/pleamar-duels.json", "res://characters/scopes/pleamar-sweep.json", "res://characters/scopes/pleamar-grip.json", rescue, presa, fall, sever, scar]:
		if FileAccess.file_exists(path):
			var pack = JSON.parse_string(FileAccess.get_file_as_string(path))
			if pack is Dictionary:
				_clips.merge(pack.get("animations", {}))
	for scope in ["pleamar-fauna","pleamar-colony","pleamar-plates","pleamar-embers","pleamar-shore","pleamar-cave","pleamar-care"]:
		var fauna := "res://characters/scopes/%s.json" % scope
		if not FileAccess.file_exists(fauna) and OS.has_feature("editor"):
			fauna = "res://characters/scopes/%s.candidate.json" % scope
		if FileAccess.file_exists(fauna):
			var animals = JSON.parse_string(FileAccess.get_file_as_string(fauna))
			if animals is Dictionary: _clips.merge(animals.get("animations", {}))
	_load_rest_cycles()
	_init_shared_materials()

	for rid: String in PleamarStruct.ROOM_IDS:
		var grp := Node3D.new()
		grp.name = "RoomNPCs_" + rid.to_upper()
		add_child(grp)
		room_npc_groups[rid] = grp

	_spawn_b1_creatures()
	_spawn_b2_inhabitants()
	_spawn_b3_inhabitants()
	_spawn_b4_circle_myconids()
	_spawn_b5_sinensa_sanctuary()
	_spawn_b6_elementals()

func _init_shared_materials() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.02, 0.03, 0.62))
	grad.set_color(1, Color(0.01, 0.02, 0.03, 0.0))
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(1.0, 0.5)
	rtex.width = 64
	rtex.height = 64
	_contact_shadow_mat = StandardMaterial3D.new()
	_contact_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_contact_shadow_mat.albedo_texture = rtex
	_contact_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_contact_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_contact_shadow_mat.render_priority = 1

	_shared_shadow_mesh = PlaneMesh.new()
	_shared_shadow_mesh.size = Vector2(2.4, 2.4)
	_shared_ring_mesh = TorusMesh.new()
	_shared_ring_mesh.inner_radius = 0.84
	_shared_ring_mesh.outer_radius = 1.0
	_shared_ring_mesh.rings = 18
	_shared_ring_mesh.ring_segments = 6

	var palette := {
		"myconid": Color(0.24, 0.88, 0.72, 0.65),
		"meld": Color(0.52, 0.76, 0.96, 0.58),
		"sinensa": Color(0.76, 0.36, 0.88, 0.72),
		"hostile": Color(0.92, 0.34, 0.24, 0.68),
		"elemental": Color(0.76, 0.86, 0.28, 0.65),
	}
	for k in palette:
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = palette[k]
		rm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_ring_mats[k] = rm

func _load_rest_cycles() -> void:
	var path := "res://characters/scopes/pleamar-current.json"
	if not FileAccess.file_exists(path) and OS.has_feature("editor"):
		path = "res://characters/scopes/pleamar-current.candidate.json"
	if not FileAccess.file_exists(path): return
	var pack = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not pack is Dictionary: return
	# Keep pose names, waterline, and camera logic of the original set.
	for clip in pack.get("animations", {}).values():
		var base := str(clip.production.base)
		if _clips.has(base) and clip.fps == 10 and clip.runtimeFrames.size() >= 30:
			_clips[base] = clip

func _load_character_asset(char_id: String, pose: String = "idle") -> Dictionary:
	var key := char_id + "-pleamar-" + pose
	if _frame_cache.has(key):
		if _fauna_cache_keys.has(key):
			_fauna_cache_keys.erase(key)
			_fauna_cache_keys.append(key)
		return _frame_cache[key]
	var clip: Dictionary = _clips.get(key, {})

	var def_path := "res://characters/definitions/characters/%s.json" % char_id
	var height_m := 1.5
	var ref_h := 380.0
	var fps := 2.5
	var pivot := Vector2(0.5, 0.975)

	if FileAccess.file_exists(def_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(def_path))
		if parsed is Dictionary:
			height_m = float(parsed.get("heightMeters", height_m))
			var src: Dictionary = parsed.get("source", {})
			ref_h = float(src.get("referenceHeightPixels", ref_h))
			fps = float(src.get("fps", fps))
			var pv: Array = src.get("pivot", [0.5, 0.975])
			if pv.size() >= 2:
				pivot = Vector2(float(pv[0]), float(pv[1]))

	var frames: Array[Texture2D] = []
	var orig_h := 0.0
	var loaded_h := 0.0
	var base_dir := "res://characters/imported/%s" % char_id
	var paths: Array = clip.get("runtimeFrames", [])
	if not paths.is_empty():
		ref_h = clip.referenceHeight
		fps = clip.fps
		pivot = Vector2(clip.pivot[0], clip.pivot[1])
	else:
		for idx in range(8):
			paths.append({"file": "%s/%02d-idle-%02d.png" % [base_dir, idx, idx + 1]})
	var rest_cycle := str(clip.get("id", "")).begins_with("sw-spore-octopus-pleamar-flow")
	var fauna_cycle: bool = clip.get("production", {}).get("rig") in ["scripts/bake-pleamar-fauna.mjs","scripts/bake-pleamar-plates.mjs","scripts/bake-pleamar-embers.mjs","scripts/bake-pleamar-shores.mjs"]
	for frame in paths:
		if (rest_cycle or fauna_cycle) and not frames.is_empty():
			frames.resize(paths.size())
			break
		var fpath: String = frame.file
		if not ResourceLoader.exists(fpath) and not FileAccess.file_exists(ProjectSettings.globalize_path(fpath)):
			continue
		var img: Image = null
		var abs_p := ProjectSettings.globalize_path(fpath)
		if FileAccess.file_exists(abs_p):
			img = Image.load_from_file(abs_p)
		elif ResourceLoader.exists(fpath):
			var rtex := load(fpath) as Texture2D
			if rtex:
				img = rtex.get_image()
		if img == null or img.is_empty():
			continue
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if orig_h <= 0.0:
			orig_h = float(img.get_height())
		var limit := 192 if char_id in ["sw-stirge", "sw-myconid-sprout"] else 320
		frames.append(_frame_texture(img, limit))
		if loaded_h <= 0.0:
			loaded_h = float(img.get_height())

	var bundle := {
		"pose": pose if not clip.is_empty() and frames.size() == paths.size() else "legacy",
		"frames": frames,
		"fps": fps,
		"height_m": height_m,
		"ref_h": maxf(16.0, ref_h),
		"orig_h": maxf(16.0, orig_h),
		"loaded_h": maxf(16.0, loaded_h),
		"pivot": pivot,
	}
	# Bound the number of long cycles retained when rotating around the octopus.
	if rest_cycle:
		if _rest_cache_keys.size() >= 4:
			_frame_cache.erase(_rest_cache_keys.pop_front())
		_rest_cache_keys.append(key)
	if fauna_cycle:
		# Current actors retain their own frame arrays while a pose is visible.
		if _fauna_cache_keys.size() >= FAUNA_CACHE_LIMIT:
			_frame_cache.erase(_fauna_cache_keys.pop_front())
		_fauna_cache_keys.append(key)
	_frame_cache[key] = bundle
	return bundle

func _frame_texture(img: Image, limit: int) -> Texture2D:
	if img.get_height() > limit:
		var sc := float(limit) / float(img.get_height())
		img.resize(maxi(4, roundi(float(img.get_width()) * sc)), limit, Image.INTERPOLATE_BILINEAR)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func rest_frame(char_id: String, pose: String, frames: Array, index: int) -> Texture2D:
	if frames[index] == null:
		var clip: Dictionary = _clips[char_id + "-pleamar-" + pose]
		var img := Image.load_from_file(ProjectSettings.globalize_path(clip.runtimeFrames[index].file))
		if img == null or img.is_empty(): return frames[0]
		if img.get_format() != Image.FORMAT_RGBA8: img.convert(Image.FORMAT_RGBA8)
		frames[index] = _frame_texture(img, 192 if char_id in ["sw-stirge","sw-myconid-sprout"] else 320)
	return frames[index]

## Carga los 8 ciclos de reposo direccionales (`s`, `se`, `e`, `ne`, `n`, `nw`, `w`, `sw`, 8 fases c/u) si existen en `characters/imported/<char_id>-dir-idle/`.
func _load_directional_idle(char_id: String) -> Dictionary:
	if _dir_idle_cache.has(char_id):
		return _dir_idle_cache[char_id]
	var base_dir := "res://characters/imported/%s-dir-idle" % char_id
	var abs_base := ProjectSettings.globalize_path(base_dir)
	var result: Dictionary = {}
	if not DirAccess.dir_exists_absolute(abs_base):
		_dir_idle_cache[char_id] = result
		return result
	var limit := 192 if char_id in ["sw-stirge", "sw-myconid-sprout"] else 320
	for d_id: String in DIR_ORDER_8:
		var frames: Array[Texture2D] = []
		for idx in range(10):
			var fpath := "%s/%s/%02d-idle-%02d.png" % [base_dir, d_id, idx, idx + 1]
			var abs_p := ProjectSettings.globalize_path(fpath)
			if not FileAccess.file_exists(abs_p):
				continue
			var img := Image.load_from_file(abs_p)
			if img == null or img.is_empty():
				continue
			if img.is_compressed():
				img.decompress()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			if img.get_height() > limit:
				var sc := float(limit) / float(img.get_height())
				img.resize(maxi(4, roundi(float(img.get_width()) * sc)), limit, Image.INTERPOLATE_BILINEAR)
			img.fix_alpha_edges()
			img.generate_mipmaps()
			frames.append(ImageTexture.create_from_image(img))
		if frames.size() >= 8:
			result[d_id] = frames
	_dir_idle_cache[char_id] = result
	return result

## Devuelve la dirección 2D de 8 puntos (`s..sw`) relativa a la cámara actual para un PNJ orientado a `facing_yaw` (0 = Sur/+Z, PI/2 = Este/+X).
func _pick_camera_relative_dir8(world_pos: Vector3, facing_yaw: float) -> String:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var cam_yaw := 0.0
	if is_instance_valid(cam):
		var to_cam := cam.global_position - world_pos
		to_cam.y = 0.0
		if to_cam.length_squared() > 0.001:
			cam_yaw = atan2(to_cam.x, to_cam.z)
	var rel := wrapf(facing_yaw - cam_yaw, -PI, PI)
	var sector := posmod(roundi(rel / (PI * 0.25)), 8)
	return DIR_ORDER_8[sector]

func _fit_sprite(spr: Sprite3D, asset: Dictionary, height_m: float) -> void:
	var tex: Texture2D = asset.frames[0]
	var pivot: Vector2 = asset.pivot
	spr.pixel_size = height_m * asset.orig_h / (asset.ref_h * asset.loaded_h)
	spr.offset = Vector2((0.5 - pivot.x) * tex.get_width(), (pivot.y - 0.5) * tex.get_height())
	_set_frame(spr, tex)

func _set_frame(spr: Sprite3D, tex: Texture2D) -> void:
	spr.texture = tex
	var mat := spr.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("frame_texture", tex)

func _switch_pose(e: Dictionary, pose: String) -> bool:
	var asset := _load_character_asset(e.char_id, pose)
	if asset.pose != pose:
		return false
	_fit_sprite(e.sprite, asset, e.visual_height)
	e.frames = asset.frames
	e.fps = asset.fps
	e.pose = pose
	e.elapsed = 0.0
	return true

func set_sinensa_recovered(recovered: bool) -> void:
	var e: Dictionary = spawned_npcs.get("NPC_B5_Sinensa", {})
	if e.is_empty(): return
	var next := "recovered" if recovered else "ill"
	if e.has("fauna"):
		# Do not flash the standing sprite before the first seated frame.
		e.fauna.set_role(next)
		e.fauna.tick(0.0)
	elif not _switch_pose(e,next):
		return
	sinensa_recovered = recovered
	e.prone = not recovered
	var controller = e.node.get_meta("combat_controller",null) if e.node.has_meta("combat_controller") else null
	if is_instance_valid(controller):
		var id: String = e.node.get_meta("combat_id","")
		var actor: Dictionary = controller.rules.actors.get(id,{})
		if not actor.is_empty() and not actor.defeated:
			if recovered: actor.conditions.erase("inconsciente")
			else: controller.rules.add_condition(id,"inconsciente")
			controller.rules.changed.emit()
	e.node.set_meta("display_name", "Sinensa (Líder micónido · %s)" % ("Recuperado" if recovered else "Inconsciente"))
	if is_instance_valid(controller) and controller.rules.actors.has(e.node.get_meta("combat_id","")):
		controller.rules.actors[e.node.get_meta("combat_id")].name=e.node.get_meta("display_name")
	e.node.set_meta("role_note", "Recuperado" if recovered else "Inconsciente con manchas moradas de la plaga")
	for id in ["NPC_B5_Auranta", "NPC_B5_Enoc"]:
		var healer: Dictionary = spawned_npcs[id]
		_switch_pose(healer, "idle" if recovered else "healer")
		if healer.has("fauna"): healer.fauna.set_role(healer.pose)

func _spawn_npc(
	room_id: String,
	node_name: String,
	display_name: String,
	char_id: String,
	world_pos: Vector3,
	faction: String,
	opts: Dictionary = {}
) -> Node3D:
	var parent: Node3D = room_npc_groups.get(room_id, self)
	var asset := _load_character_asset(char_id, opts.get("pose", "idle"))
	var frames: Array = asset["frames"]
	if frames.is_empty():
		return null

	var root_n := Node3D.new()
	root_n.name = node_name
	root_n.position = world_pos
	root_n.set_meta("pleamar_npc", true)
	root_n.set_meta("character_id", char_id)
	root_n.set_meta("display_name", display_name)
	root_n.set_meta("room_id", room_id)
	var height_m := float(asset["height_m"]) * float(opts.get("height_scale_mult", 1.0))
	root_n.set_meta("height_meters", height_m)
	root_n.set_meta("size_category", str(opts.get("size_cat", "Mediano")))
	# Manual del Jugador 2024, p. 25. El espacio de combate es independiente
	# del encuadre, de la parte sumergida o de la postura de la ilustración.
	if root_n.get_meta("size_category") == "Grande":
		root_n.set_meta("space_cells", Vector2i(2, 2))
		root_n.set_meta("space_meters", Vector2(2, 2) * PleamarStruct.TILE_METERS)
	if char_id in ["sw-myconid-adult","sw-myconid-sprout","sw-sinensa"]: root_n.set_meta("faction",faction)
	root_n.set_meta("role_note", str(opts.get("role", "")))
	parent.add_child(root_n)

	# El cuerpo de B1 mide 2,85 m en escena. La ilustración termina en la línea de agua.
	var visual_height := height_m * float(opts.get("visual_scale", 1.0))
	if asset.pose == "wide":
		visual_height *= 0.50

	var spr := Sprite3D.new()
	spr.name = "NpcSprite3D"
	spr.centered = true
	if char_id not in ["sw-stirge", "sw-fume-drake"] and asset.pose != "legacy":
		var mat := ShaderMaterial.new()
		mat.shader = LIGHTING
		mat.set_shader_parameter("bounce_color", Color(0.94, 0.96, 1.0))
		mat.set_shader_parameter("bounce_energy", 0.55 if char_id in ["sw-spore-octopus", "sw-sinensa"] else 0.32)
		mat.set_shader_parameter("local_light_boost", 0.72)
		mat.set_shader_parameter("rim_strength", 0.65)
		if char_id == "sw-spore-octopus":
			mat.set_shader_parameter("wet_lower", Vector4(1, 0.8, 0.5, 0.15))
		spr.material_override = mat
	_fit_sprite(spr, asset, visual_height)
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.alpha_scissor_threshold = 0.28
	if char_id == "sw-fume-drake":
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	spr.double_sided = true
	spr.flip_h = bool(opts.get("flip_h", false))
	# Sombras de contacto HD-2D en el suelo (sin shadow-pass extra por cada Sprite3D -> +FPS en MX350)
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var tint: Color = opts.get("tint", Color(1.12, 1.12, 1.12, 1.0))
	spr.modulate = tint
	if bool(opts.get("prone", false)) and asset.pose == "legacy":
		# Presentación postrada/inconsciente de Sinensa centrada sobre el santuario sin alterar su sprite original
		spr.offset = Vector2.ZERO
		spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		spr.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(8.0), deg_to_rad(78.0))
		spr.position = Vector3(0.0, 0.42, 0.0)
	elif str(opts.get("roost_mode", "")) in ["hanging", "wall_cling"]:
		# Estirges colgadas boca abajo o agarradas lateralmente a la pared/recoveco del nido (medio escondidas · canon PDF)
		spr.offset = Vector2.ZERO
		spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		spr.rotation = opts.get("roost_rot", Vector3.ZERO) as Vector3
		spr.position = Vector3(0.0, float(opts.get("hover_y", 0.0)), 0.0)
	else:
		spr.position = Vector3(0.0, float(opts.get("hover_y", 0.0)), 0.0)
	root_n.add_child(spr)

	# Sombra de contacto + anillo táctico discreto proporcional a la categoría de tamaño D&D (mallas compartidas)
	var foot_r: float = float(opts.get("ring_radius", clampf(height_m * 0.34, 0.24, 1.25)))
	if not bool(opts.get("no_shadow", false)):
		var sh := MeshInstance3D.new()
		sh.name = "ContactShadow"
		sh.mesh = _shared_shadow_mesh
		sh.scale = Vector3(foot_r, 1.0, foot_r)
		sh.material_override = _contact_shadow_mat
		sh.position = Vector3(0.0, 0.025, 0.0)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_n.add_child(sh)

	if not bool(opts.get("no_ring", false)):
		var ring := MeshInstance3D.new()
		ring.name = "FactionRing"
		ring.mesh = _shared_ring_mesh
		ring.material_override = _ring_mats.get(faction, _ring_mats["myconid"])
		ring.scale = Vector3(foot_r, 0.10, foot_r)
		ring.position = Vector3(0.0, 0.04, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_n.add_child(ring)

	if bool(opts.get("start_hidden", false)):
		root_n.visible = false

	var dir_idle_sets: Dictionary = {} if _clips.has(char_id+"-pleamar-front") else _load_directional_idle(char_id)
	var has_dir8 := dir_idle_sets.size() == 8
	var facing_yaw: float = float(opts.get("facing_yaw", -0.785 if bool(opts.get("flip_h", false)) else 0.785))
	var active_dir8 := "se"
	if has_dir8 and asset.pose == "idle":
		active_dir8 = _pick_camera_relative_dir8(world_pos, facing_yaw)
		frames = dir_idle_sets[active_dir8]
		spr.flip_h = false
		_set_frame(spr, frames[0])

	var entry := {
		"home_room": room_id,
		"visual_height": visual_height,
		"pose": asset.pose,
		"elapsed": -1.0,
		"node": root_n,
		"sprite": spr,
		"frames": frames,
		"dir_idle_sets": dir_idle_sets if has_dir8 else {},
		"facing_yaw": facing_yaw,
		"active_dir8": active_dir8,
		"fps": float(asset["fps"]) * float(opts.get("fps_mult", 1.0)),
		"phase": float(abs(node_name.hash()) % 100) * 0.13,
		"hover_y": float(opts.get("hover_y", 0.0)),
		"bob_amp": float(opts.get("bob_amp", 0.0)),
		"bob_speed": float(opts.get("bob_speed", 2.0)),
		"prone": bool(opts.get("prone", false)),
		"char_id": char_id,
		"height_m": height_m,
		"room_id": room_id,
	}
	if char_id in ["sw-myconid-adult","sw-myconid-sprout"]:
		preload("res://scripts/pleamar/pleamar_colony_appearance.gd").assign(entry)
	_anim_entries.append(entry)
	if opts.has("roost_mode"):
		entry.roost_mode = opts.roost_mode
		entry.roost_rot = opts.roost_rot
	if _clips.has(char_id+"-pleamar-front"):
		var fauna := preload("res://scripts/pleamar/pleamar_fauna_actions.gd").new()
		fauna.name = "FaunaActions"
		root_n.add_child(fauna)
		fauna.setup(self,entry)
		entry.fauna = fauna
	spawned_npcs[node_name] = entry
	return root_n

## Rectángulo de la ficha en coordenadas de la cuadrícula de Pleamar.
## Centrar en la intersección más próxima conserva el apoyo del sprite.
func large_creature_cells(actor: Node3D) -> Rect2i:
	if not is_instance_valid(actor) or not actor.has_meta("space_cells"):
		return Rect2i()
	var pos := actor.global_position
	var center := Vector2i((Vector2(pos.x, pos.z) / PleamarStruct.TILE_METERS).round())
	center += Vector2i(PleamarStruct.COL_OFFSET, PleamarStruct.ROW_OFFSET)
	return Rect2i(center - Vector2i.ONE, actor.get_meta("space_cells"))

func _spawn_b1_creatures() -> void:
	# B1: Pulpo siervo espora (Grande D&D · escala imponente 2,85 m sobre el canal navegable · 93f8e4b0)
	var octo_pos := PleamarStruct.cell_to_world(37.4, 32.1, _sea_level_y - 0.045)
	octopus_node = _spawn_npc("b1", "NPC_B1_SporeOctopus", "Pulpo siervo espora", "sw-spore-octopus", octo_pos, "hostile", {
		"pose": "wide", "start_hidden": true, "no_ring": true,
		"size_cat": "Grande",
		"role": "Guardián fúngico del túnel B1",
		"height_scale_mult": 1.90,
		"ring_radius": 1.68,
		"bob_amp": 0.0,
		"bob_speed": 1.55,
		"no_shadow": true,
		"tint": Color(1.0, 1.08, 1.17, 1.0),
	})
	if octopus_node:
		octopus_node.set_meta("combat_swimming",true)
		_add_waterline()
		if _clips.has("sw-spore-octopus-pleamar-slam"):
			octopus_action = Octopus.new()
			octopus_action.name = "OctopusActions"
			octopus_node.add_child(octopus_action)
			octopus_action.setup(self, spawned_npcs[octopus_node.name])

# Estela de contacto sobre el nivel del canal. Comparte visibilidad, rumbo de
# cámara y marea con el sprite. No hay señal en el agua mientras está oculto.
func _add_waterline() -> void:
	var sprite := octopus_node.get_node("NpcSprite3D") as Sprite3D
	var foam := MeshInstance3D.new()
	foam.name = "Waterline"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 3.8)
	foam.mesh = plane
	foam.position.y = 0.24
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
// Ancho y alto de textura en metros, cota UV del corte y signo horizontal.
uniform vec4 cut = vec4(1.0);
uniform float mass = 1.0;
uniform float immersion = 0.14;
varying vec2 surface;
varying float slope;

void vertex() {
	vec3 right = normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz);
	vec3 front = cross(right,vec3(0.,1.,0.));
	surface = vec2(VERTEX.x*length(MODEL_MATRIX[0].xyz), VERTEX.z);
	slope = clamp(MAIN_CAM_INV_VIEW_MATRIX[2].y / max(0.1,length(MAIN_CAM_INV_VIEW_MATRIX[2].xz)),0.3,1.6);
	// Conservar la medida horizontal al girar incluso con un plano no uniforme.
	vec3 world = MODEL_MATRIX[3].xyz + right*surface.x + front*surface.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world,1.);
}

float mask_at(vec2 uv) {
	return textureLod(skin,uv,0.0).a;
}

void fragment() {
	float x = surface.x;
	float z = surface.y;
	float t = TIME * 1.64;
	float u = 0.5 + cut.w*x/cut.x;
	float v = cut.z - (immersion+0.035)/cut.y;
	vec2 base = vec2(u,max(0.0,v));
	vec2 tap = vec2(.085*mass/cut.x,0.);
	// Leer la silueta real a la altura de la ola, incluso entre dos brazos.
	float center = mask_at(base);
	float sides = mask_at(base-tap)+mask_at(base+tap);
	float outer = mask_at(base-2.6*tap)+mask_at(base+2.6*tap);
	float footprint = center*.42+sides*.21+outer*.08;
	float swash = sin(8.*x+t)*.032+sin(19.*x-1.6*t)*.018+sin(42.*x+t)*.012;
	float roundness = max(0.,1.-pow(abs(2.*x/cut.x),2.));
	float dome = smoothstep(0.58,1.,roundness);
	float lip = 0.026 + mass*(0.045+footprint*mix(0.07,0.255*dome,step(1.,mass))) + swash;
	float d = z-lip;
	float contact = smoothstep(.015,.38,footprint);
	float streak = .5+.5*sin(37.*x+sin(13.*x+t)*2.5+t*1.7);
	float lace = 1.-smoothstep(.006,.032+.048*streak,abs(d));
	float ripple = pow(max(0.,cos(d*33.-t*3.+swash*13.)),5.);
	float broken = smoothstep(-.78,.65,sin(11.*x-t)+.52*sin(21.*x+t*1.6)+.45*streak);
	float white = contact*(lace*(.21+.68*broken)+ripple*.24*(1.-smoothstep(.07,.53,abs(d))));
	float shade = (footprint*.74+outer*.135)*(1.-smoothstep(.02,mass*1.07,abs(z-.05)));
	// Reflejo oblicuo roto por ondas. No se lee la porción sumergida.
	float dist = max(0.,d);
	float shake = sin(43.*z+t*2.+3.*x)+.53*sin(77.*z-t+6.*x);
	float h = immersion+dist*slope*.94+shake*min(.048,dist*.32);
	vec2 uv = vec2(u+shake*(.012+dist*.059)/cut.x,cut.z-h/cut.y);
	vec4 mirror = textureLod(skin,uv,0.);
	float reflection = mirror.a*step(0.,uv.y)*smoothstep(-.02,.08,d)*(1.-smoothstep(.08,1.48*mass,dist))*(.61+.13*shake);
	vec3 tint = mix(vec3(.002,.011,.029),mirror.rgb*vec3(.70,.80,.95)+vec3(.008,.04,.055),reflection*1.4);
	float opacity = max(shade*.94,reflection);
	// El borde frontal del manto se curva hacia la cámara antes de hundirse.
	float bridge = contact*smoothstep(-.10,.02,z)*(1.-smoothstep(-.055,.024,d));
	float submerged = mix(immersion+.08,0.015,smoothstep(.0,max(.08,lip),z));
	vec4 lower = textureLod(skin,vec2(u,clamp(cut.z-submerged/cut.y,0.,cut.z)),0.);
	tint = mix(tint,lower.rgb*vec3(.32,.44,.53)+vec3(.004,.021,.029),bridge*lower.a);
	opacity = max(opacity,bridge*.96);
	vec3 color = mix(tint,vec3(.26,.75,.84),clamp(white,0.,1.));
	ALBEDO = color;
	ALPHA = clamp(max(opacity,white)*smoothstep(.0,.13,cut.z*cut.y-immersion),0.,.97);
}
"""
	mat.render_priority = 2
	mat.set_shader_parameter("skin", sprite.texture)
	foam.material_override = mat
	foam.extra_cull_margin = 2.0
	octopus_node.add_child(foam)

func _spawn_b2_inhabitants() -> void:
	# B2 Inferior: 2 Brotes micónidos (Pequeño · 0,75 m): Molen y Kraz en claros visibles junto al estanque inferior
	_spawn_npc("b2", "NPC_B2_Molen", "Molen (Brote micónido)", "sw-myconid-sprout",
		PleamarStruct.cell_to_world(41.0, 23.0, PleamarStruct.ELEV_CAVE_MAIN), "myconid",
		{"size_cat": "Pequeño", "role": "Esparce fertilizante junto al estanque inferior", "ring_radius": 0.38, "flip_h": false, "tint": Color(1.18, 1.20, 1.18, 1.0)})
	_spawn_npc("b2", "NPC_B2_Kraz", "Kraz (Brote micónido)", "sw-myconid-sprout",
		PleamarStruct.cell_to_world(48.0, 24.0, PleamarStruct.ELEV_CAVE_MAIN), "myconid",
		{"size_cat": "Pequeño", "role": "Cuida los hongos del borde oriental", "ring_radius": 0.38, "flip_h": true, "tint": Color(1.18, 1.20, 1.18, 1.0)})

	# B2 Terraza Norte (+3 m): 2 Micónidos adultos (Mediano · 1,65 m): Hipsiz y Rugoso junto al estanque superior
	_spawn_npc("b2", "NPC_B2_Hipsiz", "Hipsiz (Micónido adulto)", "sw-myconid-adult",
		PleamarStruct.cell_to_world(41, 16, PleamarStruct.ELEV_B2_UPPER), "myconid",
		{"size_cat": "Mediano", "role": "Cuida los hongos del estanque superior", "ring_radius": 0.56, "flip_h": false, "facing_yaw": deg_to_rad(68.0), "tint": Color(1.18, 1.18, 1.16, 1.0)})
	_spawn_npc("b2", "NPC_B2_Rugoso", "Rugoso (Micónido adulto)", "sw-myconid-adult",
		PleamarStruct.cell_to_world(49, 16, PleamarStruct.ELEV_B2_UPPER), "myconid",
		{"size_cat": "Mediano", "role": "Vigila la terraza norte", "ring_radius": 0.56, "flip_h": true, "facing_yaw": deg_to_rad(-110.0), "tint": Color(1.18, 1.18, 1.16, 1.0)})

	# B2: 3 Hongos violetas (Mediano · 1,40 m) entremezclados en los parterres (listos para emboscada Fase 3)
	var vf_spots: Array[Dictionary] = [
		{"name": "NPC_B2_VioletFungus_1", "c": 40.6, "r": 20.6, "y": PleamarStruct.ELEV_CAVE_MAIN, "flip": false},
		{"name": "NPC_B2_VioletFungus_2", "c": 47.9, "r": 21.5, "y": PleamarStruct.ELEV_CAVE_MAIN, "flip": true},
		{"name": "NPC_B2_VioletFungus_3", "c": 47.4, "r": 14.2, "y": PleamarStruct.ELEV_B2_UPPER, "flip": true},
	]
	for vf in vf_spots:
		_spawn_npc("b2", str(vf["name"]), "Hongo violeta", "sw-violet-fungus",
			PleamarStruct.cell_to_world(float(vf["c"]), float(vf["r"]), float(vf["y"])), "hostile",
			{"size_cat": "Mediano", "role": "Emboscada fúngica (Fase 3)", "ring_radius": 0.52, "flip_h": bool(vf["flip"]), "fps_mult": 0.65, "no_ring": true, "tint": Color(1.22, 1.16, 1.28, 1.0)})

func _spawn_b3_inhabitants() -> void:
	# B3 Despensa: 3 Brotes micónidos (Pequeño · 0,75 m): Bispo, Valup y Popple
	_spawn_npc("b3", "NPC_B3_Bispo", "Bispo (Brote micónido)", "sw-myconid-sprout",
		PleamarStruct.cell_to_world(26.6, 22.8, PleamarStruct.ELEV_CAVE_MAIN), "myconid",
		{"size_cat": "Pequeño", "pose": "compost", "role": "Recolecta compost en B3", "ring_radius": 0.36, "tint": Color(1.24, 1.24, 1.24, 1.0)})
	_spawn_npc("b3", "NPC_B3_Valup", "Valup (Brote micónido)", "sw-myconid-sprout",
		PleamarStruct.cell_to_world(29.8, 22.2, PleamarStruct.ELEV_CAVE_MAIN), "myconid",
		{"size_cat": "Pequeño", "pose": "compost", "role": "Recolecta compost en B3", "ring_radius": 0.36, "flip_h": true, "tint": Color(1.24, 1.24, 1.24, 1.0)})
	_spawn_npc("b3", "NPC_B3_Popple", "Popple (Brote micónido)", "sw-myconid-sprout",
		PleamarStruct.cell_to_world(30.9, 25.4, PleamarStruct.ELEV_CAVE_MAIN), "myconid",
		{"size_cat": "Pequeño", "pose": "compost", "role": "Recolecta compost en B3", "ring_radius": 0.36, "flip_h": true, "tint": Color(1.24, 1.24, 1.24, 1.0)})

	# B3 Muros Norte flanqueando el paso B3->B4 (8ea868b8): 6 Estirges (Diminuto · 0,35 m) en reposo canónico:
	# 3 colgadas boca abajo bajo las cornisas rocosas (NW + NE) y 3 agarradas a las paredes de basalto (NW + NE).
	# Se desprenden a vuelo activo al invocar `set_stirges_alerted(true)` en Fase 3 (trigger de proximidad 1,5 m).
	_stirge_entries.clear()
	stirges_alerted = false
	stirges_fluttering = false
	var stirge_roosts: Array[Dictionary] = [
		# Flanco NW (izquierda del paso B3->B4)
		{"c": 25.45, "r": 20.75, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.62, "mode": "hanging",    "rot": Vector3(deg_to_rad(-14.0), deg_to_rad(18.0), deg_to_rad(172.0)), "swarm_c": 26.8, "swarm_r": 21.8, "swarm_hy": 1.55, "flip": false},
		{"c": 26.55, "r": 20.22, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.98, "mode": "hanging",    "rot": Vector3(deg_to_rad(-12.0), deg_to_rad(10.0), deg_to_rad(185.0)), "swarm_c": 27.6, "swarm_r": 21.4, "swarm_hy": 1.85, "flip": true},
		# Flanco NE (derecha del paso B3->B4, en cara visible dentro de B3!)
		{"c": 31.15, "r": 20.80, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.86, "mode": "hanging",    "rot": Vector3(deg_to_rad(-12.0), deg_to_rad(-14.0), deg_to_rad(170.0)), "swarm_c": 30.8, "swarm_r": 21.5, "swarm_hy": 1.95, "flip": true},
		# 3 agarradas a la pared (1 en flanco NW + 2 en flanco NE)
		{"c": 26.00, "r": 20.52, "y": PleamarStruct.ELEV_CAVE_MAIN + 1.82, "mode": "wall_cling", "rot": Vector3(deg_to_rad(-16.0), deg_to_rad(16.0), deg_to_rad(-22.0)), "swarm_c": 27.2, "swarm_r": 22.3, "swarm_hy": 1.45, "flip": false},
		{"c": 32.10, "r": 21.65, "y": PleamarStruct.ELEV_CAVE_MAIN + 2.38, "mode": "wall_cling", "rot": Vector3(deg_to_rad(-16.0), deg_to_rad(-22.0), deg_to_rad(22.0)), "swarm_c": 31.5, "swarm_r": 22.2, "swarm_hy": 1.75, "flip": true},
		{"c": 32.55, "r": 22.30, "y": PleamarStruct.ELEV_CAVE_MAIN + 1.78, "mode": "wall_cling", "rot": Vector3(deg_to_rad(-18.0), deg_to_rad(-26.0), deg_to_rad(-18.0)), "swarm_c": 31.0, "swarm_r": 22.8, "swarm_hy": 1.50, "flip": true},
	]
	for i in range(stirge_roosts.size()):
		var st := stirge_roosts[i]
		var roost_wp := PleamarStruct.cell_to_world(float(st["c"]), float(st["r"]), float(st["y"]))
		var s_name := "NPC_B3_Stirge_%d" % (i + 1)
		var s_node := _spawn_npc("b3", s_name, "Estirge (acechando en pared)", "sw-stirge", roost_wp, "hostile",
			{
				"size_cat": "Diminuto",
				"role": "Colgada/agarrada en los muros norte de B3 junto al paso a B4",
				"roost_mode": str(st["mode"]),
				"roost_rot": st["rot"],
				"visual_scale": 1.65, # Más visibles en silueta HD-2D conservando height_m=0.35 (5b0d3e20)
				"hover_y": 0.0,
				"bob_amp": 0.032,
				"bob_speed": 2.1 + float(i) * 0.25,
				"fps_mult": 0.95,
				"ring_radius": 0.26,
				"no_ring": true,
				"no_shadow": true,
				"flip_h": bool(st["flip"]),
				"tint": Color(1.52, 1.24, 1.08, 1.0),
			})
		if s_node and spawned_npcs.has(s_name):
			s_node.set_meta("roost_state", str(st["mode"]))
			# Sutil brillo ocular/contraluz ámbar-rojizo para legibilidad de las estirges posadas (5b0d3e20)
			if i in [0, 2, 4]:
				var rim_l := OmniLight3D.new()
				rim_l.name = "StirgeRoostGlintLight"
				rim_l.light_color = Color(0.98, 0.54, 0.28)
				rim_l.omni_range = 2.6
				rim_l.light_energy = 0.65
				rim_l.shadow_enabled = false
				rim_l.position = Vector3(0.0, 0.12, 0.35)
				s_node.add_child(rim_l)
			var se: Dictionary = spawned_npcs[s_name]
			se["roost_pos"] = roost_wp
			se["swarm_pos"] = PleamarStruct.cell_to_world(float(st["swarm_c"]), float(st["swarm_r"]), PleamarStruct.ELEV_CAVE_MAIN)
			se["swarm_hy"] = float(st["swarm_hy"])
			se["orbit_radius"] = 0.55 + float(i % 3) * 0.28
			se["orbit_speed"] = 2.4 + float(i) * 0.35
			_stirge_entries.append(se)

func _spawn_b4_circle_myconids() -> void:
	# B4 Cámara Circular: 6 Micónidos adultos (Mediano · 1,65 m) trazando el círculo interior
	# 2 conscientes (Agric y Omphalo) + 4 en trance onírico de unión (Craterel, Pleuro, Subrufus, Virosa)
	var b4_defs: Array[Dictionary] = [
		{"node": "NPC_B4_Agric",    "label": "Agric (Micónido adulto · Vigía)",      "c": 27.5, "r": 10.3, "faction": "myconid", "flip": false, "meld": false},
		{"node": "NPC_B4_Omphalo",  "label": "Omphalo (Micónido adulto · Vigía)",    "c": 30.9, "r": 10.3, "faction": "myconid", "flip": true,  "meld": false},
		{"node": "NPC_B4_Craterel", "label": "Craterel (Micónido adulto · Unión)",   "c": 31.6, "r": 12.1, "faction": "meld",    "flip": true,  "meld": true},
		{"node": "NPC_B4_Pleuro",   "label": "Pleuro (Micónido adulto · Unión)",     "c": 30.3, "r": 13.4, "faction": "meld",    "flip": true,  "meld": true},
		{"node": "NPC_B4_Subrufus", "label": "Subrufus (Micónido adulto · Unión)",   "c": 28.0, "r": 13.4, "faction": "meld",    "flip": false, "meld": true},
		{"node": "NPC_B4_Virosa",   "label": "Virosa (Micónido adulto · Unión)",     "c": 26.8, "r": 12.1, "faction": "meld",    "flip": false, "meld": true},
	]
	var b4_center := PleamarStruct.cell_to_world(29.2, 11.8, PleamarStruct.ELEV_CAVE_MAIN)
	for md in b4_defs:
		var is_meld := bool(md["meld"])
		var m_pos := PleamarStruct.cell_to_world(float(md["c"]), float(md["r"]), PleamarStruct.ELEV_CAVE_MAIN)
		var to_c := b4_center - m_pos
		var fyaw := atan2(to_c.x, to_c.z)
		_spawn_npc("b4", str(md["node"]), str(md["label"]), "sw-myconid-adult",
			m_pos,
			str(md["faction"]),
			{
				"size_cat": "Mediano",
				"role": "En trance de unión" if is_meld else "Cuida a sus congéneres en B4",
				"pose": "meld" if is_meld else "idle",
				"ring_radius": 0.54,
				"flip_h": bool(md["flip"]),
				"facing_yaw": fyaw,
				"fps_mult": 0.45 if is_meld else 1.0,
				"tint": Color(0.92, 0.96, 1.12, 1.0) if is_meld else Color(1.06, 1.06, 1.04, 1.0),
			})

func _spawn_b5_sinensa_sanctuary() -> void:
	# B5 Santuario: Sinensa (Grande · 2,70 m) postrado/inconsciente y enfermo en el centro + Auranta y Enoc (1,65 m)
	_spawn_npc("b5", "NPC_B5_Sinensa", "Sinensa (Líder micónido · Inconsciente)", "sw-sinensa",
		PleamarStruct.cell_to_world(38.4, 4.3, PleamarStruct.ELEV_B5_SANCTUARY), "sinensa",
		{
			"size_cat": "Grande",
			"role": "Líder micónido inconsciente con manchas moradas de la plaga",
			"prone": true,
			"pose": "ill", "no_ring": true,
			"visual_scale": 1.18,
			"ring_radius": 1.36,
			"tint": Color(0.98, 1.04, 1.10, 1.0),
		})
	_spawn_npc("b5", "NPC_B5_Auranta", "Auranta (Micónido adulto)", "sw-myconid-adult",
		PleamarStruct.cell_to_world(36.3, 4.7, PleamarStruct.ELEV_B5_SANCTUARY), "myconid",
		{"size_cat": "Mediano", "pose": "healer", "role": "Cuida de Sinensa con esporas de la colmenilla rubí", "ring_radius": 0.55, "flip_h": false, "tint": Color(1.18, 1.18, 1.18, 1.0)})
	_spawn_npc("b5", "NPC_B5_Enoc", "Enoc (Micónido adulto)", "sw-myconid-adult",
		PleamarStruct.cell_to_world(40.2, 5.1, PleamarStruct.ELEV_B5_SANCTUARY), "myconid",
		{"size_cat": "Mediano", "pose": "healer", "role": "Sopla esporas rubí sobre Sinensa", "ring_radius": 0.55, "flip_h": true, "tint": Color(1.18, 1.18, 1.18, 1.0)})

func _spawn_b6_elementals() -> void:
	# B6 Cueva del Cristal: 2 Dracos de humo (Pequeño · 0,90 m) con estela sulfúrica + brasas activas (806712a6)
	var drake1 := _spawn_npc("b6", "NPC_B6_FumeDrake_1", "Draco de humo", "sw-fume-drake",
		PleamarStruct.cell_to_world(9.2, 12.6, PleamarStruct.ELEV_CAVE_MAIN), "elemental",
		{
			"size_cat": "Pequeño",
			"role": "Acecha entre los gases sulfúricos de B6",
			"hover_y": 0.58,
			"bob_amp": 0.14,
			"bob_speed": 2.2,
			"ring_radius": 0.44,
			"flip_h": false,
			"tint": Color(1.34, 1.42, 1.26, 1.0),
		})
	var drake2 := _spawn_npc("b6", "NPC_B6_FumeDrake_2", "Draco de humo", "sw-fume-drake",
		PleamarStruct.cell_to_world(13.4, 15.0, PleamarStruct.ELEV_CAVE_MAIN), "elemental",
		{
			"size_cat": "Pequeño",
			"role": "Acecha entre los gases sulfúricos de B6",
			"hover_y": 0.68,
			"bob_amp": 0.16,
			"bob_speed": 2.5,
			"ring_radius": 0.44,
			"flip_h": true,
			"tint": Color(1.34, 1.42, 1.26, 1.0),
		})
	for dk in [drake1, drake2]:
		if is_instance_valid(dk):
			_attach_elemental_enemy_vfx(dk, Color(0.86, 0.72, 0.24), Color(1.0, 0.48, 0.12), 18, 0.95)

	# Serpiente de fuego (Mediano · 1,20 m): registrada y lista para eclosionar del huevo de obsidiana en Fase 3
	fire_snake_node = _spawn_npc("b6", "NPC_B6_FireSnake", "Serpiente de fuego", "sw-fire-snake",
		PleamarStruct.cell_to_world(6.4, 15.2, PleamarStruct.ELEV_B6_WEST_VENT), "hostile",
		{
			"size_cat": "Mediano",
			"role": "Latente dentro del huevo de obsidiana del cristal naranja (eclosiona en Fase 3)",
			"ring_radius": 0.56,
			"start_hidden": true,
			"tint": Color(1.26, 1.06, 0.92, 1.0),
		})
	if is_instance_valid(fire_snake_node):
		_attach_elemental_enemy_vfx(fire_snake_node, Color(1.0, 0.42, 0.08), Color(1.0, 0.84, 0.28), 26, 1.45)

func _attach_elemental_enemy_vfx(host: Node3D, col_a: Color, col_b: Color, count: int, light_energy: float) -> void:
	var aura := OmniLight3D.new()
	aura.name = "ElementalAuraLight"
	aura.light_color = col_b
	aura.omni_range = 4.2
	aura.light_energy = light_energy
	aura.shadow_enabled = false
	aura.position = Vector3(0.0, 0.85, 0.0)
	host.add_child(aura)

	var gp := CPUParticles3D.new()
	gp.name = "ElementalEmberTrail"
	gp.amount = count
	gp.lifetime = 1.45
	gp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	gp.emission_sphere_radius = 0.42
	gp.direction = Vector3(0.0, 1.0, 0.0)
	gp.spread = 48.0
	gp.gravity = Vector3(0.0, 0.55, 0.0)
	gp.initial_velocity_min = 0.45
	gp.initial_velocity_max = 1.45
	gp.scale_amount_min = 0.45
	gp.scale_amount_max = 1.15
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col_a.r, col_a.g, col_a.b, 0.48)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.18,0.55,1.0])
	fade.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT])
	gp.color_ramp = fade
	sm.material = mat
	gp.mesh = sm
	gp.position = Vector3(0.0, 0.65, 0.0)
	host.add_child(gp)

func set_fire_snake_hatched(hatched: bool) -> void:
	if is_instance_valid(fire_snake_node):
		fire_snake_node.visible = hatched
		if not hatched and fire_snake_node.has_node("FaunaActions"):
			fire_snake_node.get_node("FaunaActions").last_visible = false

## Fase 3 (B1): Alterna el Pulpo siervo espora entre acecho sumergido y emboscada activa emergida.
func b1_reinforcements() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for i in 2:
		var key := "NPC_B1_Stirge_%d" % (i+1)
		var node: Node3D = spawned_npcs.get(key,{}).get("node")
		if not is_instance_valid(node):
			var at := PleamarStruct.cell_to_world(36.2+i*2.15,32.9,_sea_level_y+1.45)
			node = _spawn_npc("b1",key,"Estirge del túnel %d" % (i+1),"sw-stirge",at,"hostile",
				{"size_cat":"Diminuto","role":"Refuerzo del túnel","bob_amp":0.09,"bob_speed":3.8,"no_shadow":true})
		if is_instance_valid(node): result.append(node)
	return result

func set_octopus_ambushed(active: bool, submerged: bool = false) -> void:
	octopus_ambushed = active
	# Hundir el ancla en -0.14 m al emerger en agua para garantizar que permanezca medio sumergido sin flotar (5e058bc9)
	_octopus_y_offset = -0.14 if active else -0.54
	if not is_instance_valid(octopus_node):
		return
	octopus_node.position.y = _sea_level_y + _octopus_y_offset
	octopus_node.set_meta("ambush_active", active)
	octopus_node.visible = active
	if octopus_action:
		octopus_action.reveal(active, submerged)

## Fase 3 (B2): Alterna cada Hongo violeta entre camuflaje pasivo y combate hostil con tentáculos activos.
func set_violet_fungus_revealed(idx: int, revealed: bool) -> void:
	var k := "NPC_B2_VioletFungus_%d" % (clampi(idx, 0, 2) + 1)
	if not spawned_npcs.has(k):
		return
	var e: Dictionary = spawned_npcs[k]
	var node: Node3D = e["node"]
	var spr: Sprite3D = e["sprite"]
	if not is_instance_valid(node) or not is_instance_valid(spr):
		return
	node.set_meta("combat_revealed", revealed)
	if e.has("fauna"): e.fauna.reset_ambush()
	node.scale = Vector3(1.10, 1.12, 1.10) if revealed else Vector3.ONE
	spr.modulate = Color(1.36, 1.06, 1.44, 1.0) if revealed else Color(1.06, 1.00, 1.12, 1.0)
	_switch_pose(e, "wake" if revealed else "camo")
	if revealed and e.has("fauna") and _clips.has("sw-violet-fungus-pleamar-plateawakens"):
		e.fauna._start("wake",1.0)
	e["bob_amp"] = 0.06 if revealed and not e.has("fauna") else 0.0
	e["bob_speed"] = 4.2

## Estado intermedio canónico (5b0d3e20): las estirges se despegan de las paredes y revolotean
## inquietas sobre sus posaderos al detectar luz de antorcha, línea de visión sin sigilo o ruido.
func set_stirges_fluttering(fluttering: bool) -> void:
	if stirges_alerted and fluttering:
		return
	if stirges_fluttering == fluttering:
		return
	stirges_fluttering = fluttering
	for i in range(_stirge_entries.size()):
		var e: Dictionary = _stirge_entries[i]
		var node: Node3D = e["node"]
		var spr: Sprite3D = e["sprite"]
		if not is_instance_valid(node) or not is_instance_valid(spr):
			continue
		if fluttering:
			var rpos: Vector3 = e["roost_pos"]
			node.position = rpos + Vector3(0.0, -0.25, 0.55)
			node.set_meta("roost_state", "fluttering")
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.rotation = Vector3.ZERO
			spr.shaded = false
			spr.modulate = Color(0.82, 0.74, 0.72, 1.0)
			e["hover_y"] = 0.0
			e["bob_amp"] = 0.22
			e["bob_speed"] = 5.2 + float(i) * 0.45
			e["fps"] = 7.6
		elif not stirges_alerted:
			node.position = e["roost_pos"] as Vector3
			node.set_meta("roost_state", str(e["roost_mode"]))
			spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			spr.rotation = e["roost_rot"] as Vector3
			spr.position = Vector3.ZERO
			spr.shaded = true
			spr.modulate = Color(1.52, 1.24, 1.08, 1.0)
			e["hover_y"] = 0.0
			e["bob_amp"] = 0.032
			e["bob_speed"] = 2.1 + float(i) * 0.25
			e["fps"] = 2.2
	if fluttering:
		_play_stirge_flutter_sfx()

func disturb_stirges_near(world_pos: Vector3, radius_m: float = 9.0, _reason: String = "") -> bool:
	if _stirge_entries.is_empty():
		return false
	var b3_center := PleamarStruct.cell_to_world(28.5, 22.0, PleamarStruct.ELEV_CAVE_MAIN)
	if world_pos.distance_to(b3_center) <= radius_m + 3.5:
		if not stirges_fluttering and not stirges_alerted:
			set_stirges_fluttering(true)
			return true
		elif stirges_fluttering and not stirges_alerted and world_pos.distance_to(b3_center) <= 6.0:
			set_stirges_alerted(true)
			return true
	return false

func _play_stirge_flutter_sfx() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now_s := float(Time.get_ticks_msec()) * 0.001
	if now_s - _stirge_sfx_cooldown < 1.8:
		return
	_stirge_sfx_cooldown = now_s
	if not is_instance_valid(_stirge_sfx_player):
		_stirge_sfx_player = AudioStreamPlayer.new()
		_stirge_sfx_player.name = "StirgeFlutterSfx"
		_stirge_sfx_player.volume_db = -11.0
		if AudioServer.get_bus_index("SFX") >= 0:
			_stirge_sfx_player.bus = "SFX"
		add_child(_stirge_sfx_player)
	var sample_rate := 22050
	var dur := 0.52
	var n_samples := int(sample_rate * dur)
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(sample_rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		# Zumbido de alas rápido (26 Hz mod) + chillido agudo intermitente
		var wing := sin(TAU * 185.0 * t) * (0.5 + 0.5 * sin(TAU * 28.0 * t)) * 0.35
		var chirp := sin(TAU * (1650.0 + 420.0 * sin(TAU * 16.0 * t)) * t) * maxf(0.0, sin(TAU * 9.0 * t)) * 0.28
		var s := clampf((wing + chirp) * env, -0.9, 0.9)
		var iv := int(s * 32767.0)
		pcm[i * 2] = iv & 0xFF
		pcm[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = pcm
	_stirge_sfx_player.stream = wav
	_stirge_sfx_player.play()

## Alterna el enjambre de 6 estirges de B3 entre su estado canónico oculto (colgadas/agarradas a la pared)
## y el estado de vuelo/ataque al dispararse la proximidad del nido en Fase 3.
func set_stirges_alerted(alerted: bool) -> void:
	stirges_alerted = alerted
	if alerted:
		stirges_fluttering = true
	else:
		stirges_fluttering = false
	for i in range(_stirge_entries.size()):
		var e: Dictionary = _stirge_entries[i]
		var node: Node3D = e["node"]
		var spr: Sprite3D = e["sprite"]
		if not is_instance_valid(node) or not is_instance_valid(spr):
			continue
		if alerted:
			node.position = e["swarm_pos"] as Vector3
			node.set_meta("roost_state", "swarming")
			spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			spr.rotation = Vector3.ZERO
			spr.shaded = false
			spr.modulate = Color(0.91, 0.82, 0.80, 1.0)
			e["hover_y"] = float(e["swarm_hy"])
			e["bob_amp"] = 0.20
			e["bob_speed"] = 4.6 + float(i) * 0.40
			e["fps"] = 8.2
		else:
			node.position = e["roost_pos"] as Vector3
			node.set_meta("roost_state", str(e["roost_mode"]))
			spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			spr.rotation = e["roost_rot"] as Vector3
			spr.position = Vector3.ZERO
			spr.shaded = true
			spr.modulate = Color(1.52, 1.24, 1.08, 1.0)
			e["hover_y"] = 0.0
			e["bob_amp"] = 0.032
			e["bob_speed"] = 2.1 + float(i) * 0.25
			e["fps"] = 2.2
	if alerted:
		_play_stirge_flutter_sfx()

func get_stirges_alerted() -> bool:
	return stirges_alerted

func get_stirges_fluttering() -> bool:
	return stirges_fluttering or stirges_alerted

func apply_sea_level_y(new_y: float) -> void:
	var rise := new_y-_sea_level_y
	for i in 2:
		var flyer: Node3D = spawned_npcs.get("NPC_B1_Stirge_%d" % (i+1),{}).get("node")
		if is_instance_valid(flyer): flyer.position.y += rise
	_sea_level_y = new_y
	if is_instance_valid(octopus_node):
		octopus_node.position.y = new_y + _octopus_y_offset

func apply_revealed_rooms(revealed_rooms: Array[String]) -> void:
	for rid: String in PleamarStruct.ROOM_IDS:
		var grp := room_npc_groups.get(rid, null) as Node3D
		if is_instance_valid(grp):
			grp.visible = true if rid == "b1" else revealed_rooms.has(rid)

func _process(delta: float) -> void:
	var t_now := float(Time.get_ticks_msec()) * 0.001
	for e in _anim_entries:
		var node: Node3D = e["node"]
		if not is_instance_valid(node) or not node.is_visible_in_tree() or (node == octopus_node and octopus_action):
			continue
		if e.has("fauna"):
			# Preserve the original hidden prop and the one-shot reveal in B2.
			if e.char_id == "sw-violet-fungus" and not node.get_meta("combat_revealed",false):
				continue
			if e.pose != "wake" or not e.fauna.state.is_empty():
				e.fauna.tick(delta)
				continue
		var spr: Sprite3D = e["sprite"]
		# Selección viva de dirección 8-vías en reposo (`idle`) relativa a la cámara (micónidos adultos)
		var dir_sets: Dictionary = e.get("dir_idle_sets", {})
		if e.pose == "idle" and not dir_sets.is_empty():
			var want_dir := _pick_camera_relative_dir8(node.global_position, float(e.get("facing_yaw", 0.0)))
			if want_dir != str(e.get("active_dir8", "")) and dir_sets.has(want_dir):
				e["active_dir8"] = want_dir
				e["frames"] = dir_sets[want_dir]
				spr.flip_h = false
		var frames: Array = e["frames"]
		if frames.size() > 1:
			if e.elapsed < 0:
				e.elapsed = e.phase
			e.elapsed += delta
			var step := floori(e.elapsed * e.fps)
			if e.pose == "wake" and step >= frames.size():
				_switch_pose(e, "idle")
				e.fps = 4.8
				continue
			var f_idx := step % frames.size()
			var next_tex: Texture2D = frames[f_idx]
			if spr.texture != next_tex:
				_set_frame(spr, next_tex)
		var bob_amp: float = float(e["bob_amp"])
		if bob_amp > 0.001 and not bool(e["prone"]):
			spr.position.y = float(e["hover_y"]) + sin(t_now * float(e["bob_speed"]) + float(e["phase"])) * bob_amp
		# Órbita en ocho para estirges revoloteando o en enjambre (5b0d3e20)
		if (stirges_fluttering or stirges_alerted) and e.has("orbit_radius"):
			var r_orb := float(e["orbit_radius"]) * (1.45 if stirges_alerted else 0.85)
			var w_orb := float(e["orbit_speed"]) * (1.35 if stirges_alerted else 1.0)
			var ph := t_now * w_orb + float(e["phase"])
			spr.position.x = sin(ph) * r_orb
			spr.position.z = sin(ph * 2.0) * r_orb * 0.55
			spr.flip_h = cos(ph) < 0.0
