extends Node

## Controlador modular y reutilizable de iluminación adaptativa HD-2D para cualquier
## Sprite3D de personaje jugador, compañero, PNJ o monstruo (Retiro, Pecio, Campamentos).
## - Se engancha con 1 sola línea (`preload("res://characters/adaptive_character_lighting.gd").attach(self)`) en `setup_sprite_visuals()`.
## - Sincroniza `frame_texture`, `frame_region`, `flip_sign`, `billboard_fixed_y` y sombras reales
##   sin romper overlays modulares (`CharacterVisual`), contornos kobold ni poses sentadas/tumbadas.

const SHADER_RES: Shader = preload("res://characters/adaptive_character_lighting.gdshader")

var _token: Node3D
var _sprite: Sprite3D
var _mat: ShaderMaterial
var _last_tex: Texture2D
var _last_flip_h: bool = false
var _last_billboard: int = -1
var _last_seated_mat: StandardMaterial3D
var _env_timer: float = 0.0

static func attach(token: Node3D, opts: Dictionary = {}) -> Node:
	if not is_instance_valid(token):
		return null
	var existing := token.get_node_or_null("AdaptiveCharacterLighting")
	if is_instance_valid(existing):
		return existing
	var sprite: Sprite3D = token.get("sprite") as Sprite3D
	if not is_instance_valid(sprite):
		return null
	var ctrl: Node = new()
	ctrl.name = "AdaptiveCharacterLighting"
	ctrl._token = token
	ctrl._sprite = sprite
	ctrl._setup_material(opts)
	token.add_child(ctrl)
	return ctrl

func _setup_material(opts: Dictionary) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER_RES
	if opts.has("albedo_gain"):
		_mat.set_shader_parameter("albedo_gain", float(opts["albedo_gain"]))
	if opts.has("bounce_color"):
		_mat.set_shader_parameter("bounce_color", opts["bounce_color"])
	if opts.has("bounce_energy"):
		_mat.set_shader_parameter("bounce_energy", float(opts["bounce_energy"]))
	if opts.has("local_light_boost"):
		_mat.set_shader_parameter("local_light_boost", float(opts["local_light_boost"]))
	if opts.has("rim_strength"):
		_mat.set_shader_parameter("rim_strength", float(opts["rim_strength"]))
	_sprite.shaded = true
	_sprite.material_override = _mat
	if not _sprite.texture_changed.is_connected(_sync_texture):
		_sprite.texture_changed.connect(_sync_texture)
	_sync_texture()
	_sync_state()

func get_shader_material() -> ShaderMaterial:
	return _mat

func set_area_bounce(color: Color, energy: float) -> void:
	if _mat:
		_mat.set_shader_parameter("bounce_color", color)
		_mat.set_shader_parameter("bounce_energy", energy)

func set_wetness_bands(wet_lower: Vector4, wet_upper: Vector4, sil: Vector4 = Vector4(0.0, 0.0, 1.0, 1.0)) -> void:
	if _mat:
		_mat.set_shader_parameter("wet_lower", wet_lower)
		_mat.set_shader_parameter("wet_upper", wet_upper)
		if sil.z > 0.001 and sil.w > 0.001:
			_mat.set_shader_parameter("silhouette", sil)

func _ready() -> void:
	process_priority = 42

func _process(delta: float) -> void:
	if not is_instance_valid(_sprite) or not is_instance_valid(_mat):
		return
	if _sprite.material_override != _mat:
		_sprite.material_override = _mat
	if _sprite.texture != _last_tex:
		_sync_texture()
	_sync_state()
	_env_timer += delta
	if _env_timer >= 0.35:
		_env_timer = 0.0
		_sync_environment_bounce()
		_sync_prop_surfaces()

func _sync_texture() -> void:
	if not is_instance_valid(_sprite) or not is_instance_valid(_mat):
		return
	var tex := _sprite.texture
	_last_tex = tex
	if tex == null:
		return
	var source: Texture2D = tex
	var region := Vector4(0.0, 0.0, 1.0, 1.0)
	if tex is AtlasTexture:
		var atlas := tex as AtlasTexture
		if atlas.atlas != null:
			source = atlas.atlas
			var sz := Vector2(source.get_size())
			var r := atlas.region
			if sz.x > 0.0 and sz.y > 0.0 and r.has_area():
				region = Vector4(r.position.x / sz.x, r.position.y / sz.y, r.size.x / sz.x, r.size.y / sz.y)
	_mat.set_shader_parameter("frame_texture", source)
	_mat.set_shader_parameter("frame_region", region)

func _sync_state() -> void:
	if _sprite.flip_h != _last_flip_h:
		_last_flip_h = _sprite.flip_h
		_mat.set_shader_parameter("flip_sign", -1.0 if _last_flip_h else 1.0)
	var bb := int(_sprite.billboard)
	if bb != _last_billboard:
		_last_billboard = bb
		_mat.set_shader_parameter("billboard_fixed_y", bb == int(BaseMaterial3D.BILLBOARD_FIXED_Y))

func _sync_environment_bounce() -> void:
	# Ajusta suavemente el rebote mínimo legible según día/atardecer/noche para mantener contraste
	# dramático entre zonas iluminadas por sol/velas y sombras reales sin hundir los sprites a negro.
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var layout := tree.current_scene.get_node_or_null("RetreatLayoutBuilder")
	if is_instance_valid(layout) and layout.has_method("get_time_of_day"):
		var tod := str(layout.call("get_time_of_day"))
		if tod == "night":
			set_area_bounce(Color(0.36, 0.48, 0.70), 0.074)
		elif tod == "dusk":
			set_area_bounce(Color(0.62, 0.50, 0.60), 0.080)
		else:
			set_area_bounce(Color(0.58, 0.72, 0.82), 0.084)

func _sync_prop_surfaces() -> void:
	# Asegura que los personajes sentados también reciban iluminación y sombras dinámicas reales
	if not is_instance_valid(_token):
		return
	var seat := _token.get_node_or_null("SeatedCharacterSurface") as MeshInstance3D
	if is_instance_valid(seat) and seat.material_override is StandardMaterial3D:
		var sm := seat.material_override as StandardMaterial3D
		if sm != _last_seated_mat:
			_last_seated_mat = sm
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			sm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			sm.roughness = 0.90
			sm.metallic_specular = 0.08
