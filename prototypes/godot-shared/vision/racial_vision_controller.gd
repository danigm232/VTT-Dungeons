class_name RacialVisionController
extends Node

## Sistema reutilizable multi-mapa de Visión Racial D&D 5e (PHB Cap. 8 · Visión y Luz)
## para Dungeons VTT (Godot 4.7.2 Forward+ · optimizado para GeForce MX350 · 2 GB VRAM).
##
## Perfiles canónicos de la expedición:
## - Mía (Enana de las Colinas · Clériga): Visión en la oscuridad 18 m (60 pies)
##   * Penumbra -> luz brillante (color); Oscuridad -> penumbra en escala de grises hasta 18 m.
## - Mike (Alto Elfo · Mago): Visión en la oscuridad 18 m (60 pies)
##   * Idéntica regla D&D 5e en escala de grises hasta 18 m.
## - María / Trinity (Mediana Piesligeros · Pícara): Visión normal (0 m oscuridad)
##   * Sin visión en la oscuridad: en cueva/noche sin antorcha ni conjuro Luz sufre oscuridad intensa.
## - Silverfarben / Aoife (Enana · Maga): Visión en la oscuridad 18 m (60 pies).
##
## Situacional:
## - En exterior diurno o en modo DM / Proyector / Vista General: visión nítida normal (efecto 0).
## - En interior de caverna / noche / zona sin luz solar (modo Jugador): adapta iluminación local
##   personal + filtro de postproceso sutil (desaturación plateada 18 m vs viñeta de oscuridad).

signal vision_state_changed(state: Dictionary)

const RACIAL_PROFILES := {
	"mia": {
		"race": "Enana de las Colinas",
		"mode": "darkvision",
		"range_m": 18.0,
		"label": "Visión en la oscuridad 18 m",
	},
	"cleric": {
		"race": "Enana de las Colinas",
		"mode": "darkvision",
		"range_m": 18.0,
		"label": "Visión en la oscuridad 18 m",
	},
	"mike": {
		"race": "Alto Elfo",
		"mode": "darkvision",
		"range_m": 18.0,
		"label": "Visión en la oscuridad 18 m",
	},
	"wizard": {
		"race": "Alto Elfo",
		"mode": "darkvision",
		"range_m": 18.0,
		"label": "Visión en la oscuridad 18 m",
	},
	"aoife": {
		"race": "Enana",
		"mode": "darkvision",
		"range_m": 18.0,
		"label": "Visión en la oscuridad 18 m",
	},
	"maria": {
		"race": "Mediana Piesligeros",
		"mode": "normal",
		"range_m": 0.0,
		"label": "Visión normal",
	},
	"trinity": {
		"race": "Mediana Piesligeros",
		"mode": "normal",
		"range_m": 0.0,
		"label": "Visión normal",
	},
	"rogue": {
		"race": "Mediana Piesligeros",
		"mode": "normal",
		"range_m": 0.0,
		"label": "Visión normal",
	},
}

var camera: Camera3D = null
var vtt_ui: Node = null
var party: Array[Node3D] = []
var active_token: Node3D = null
var hide_ui: bool = false

## Callable opcional: () -> Dictionary { "is_dark_env": bool, "ambient_light_level": float (0=oscuridad, 0.5=penumbra, 1=brillante), "zone_id": String }
var environment_query_fn: Callable = Callable()

var _overlay_layer: CanvasLayer = null
var _overlay_rect: ColorRect = null
var _overlay_mat: ShaderMaterial = null
var _personal_dv_light: OmniLight3D = null

var _hud_layer: CanvasLayer = null
var _hud_pill: PanelContainer = null
var _hud_label: Label = null

var _cur_desat: float = 0.0
var _cur_vignette: float = 0.0
var _cur_dv_lift: float = 0.0
var _cur_color_radius: float = 0.25
var _cur_outer_radius: float = 0.65
var _last_summary: String = ""
var current_state: Dictionary = {}

static func get_racial_profile(token_or_key) -> Dictionary:
	var key := ""
	if token_or_key is String:
		key = (token_or_key as String).strip_edges().to_lower()
	elif is_instance_valid(token_or_key):
		var cid := str(token_or_key.get_meta("combat_id", "")).strip_edges().to_lower()
		if not cid.is_empty() and RACIAL_PROFILES.has(cid):
			key = cid
		elif "char_key" in token_or_key:
			key = str(token_or_key.get("char_key")).strip_edges().to_lower()
		if key.is_empty() or not RACIAL_PROFILES.has(key):
			var tname := str(token_or_key.get("token_name")).strip_edges().to_lower() if "token_name" in token_or_key else str(token_or_key.name).to_lower()
			if tname.contains("mia") or tname.contains("mía"):
				key = "mia"
			elif tname.contains("mike") or tname.contains("wizard"):
				key = "mike"
			elif tname.contains("trinity") or tname.contains("maría") or tname.contains("maria") or tname.contains("rogue"):
				key = "maria"
			elif tname.contains("silver") or tname.contains("aoife"):
				key = "aoife"
	if RACIAL_PROFILES.has(key):
		return (RACIAL_PROFILES[key] as Dictionary).duplicate(true)
	return {"race": "Humanoide", "mode": "normal", "range_m": 0.0, "label": "Visión normal"}

func setup(
	cam: Camera3D,
	ui_node: Node,
	party_tokens: Array[Node3D],
	active_tok: Node3D,
	env_query: Callable = Callable(),
	ui_hidden: bool = false
) -> void:
	camera = cam
	vtt_ui = ui_node
	party = party_tokens
	active_token = active_tok
	environment_query_fn = env_query
	hide_ui = ui_hidden
	_build_overlay()
	_build_personal_light()
	_build_hud_pill()
	_update_vision(1.0)

func set_active_token(tok: Node3D) -> void:
	active_token = tok
	_update_vision(0.45)

func get_current_state() -> Dictionary:
	return current_state.duplicate(true)

func _build_personal_light() -> void:
	if is_instance_valid(_personal_dv_light):
		return
	_personal_dv_light = OmniLight3D.new()
	_personal_dv_light.name = "RacialDarkvisionFillLight"
	_personal_dv_light.light_color = Color(0.74, 0.84, 0.96)
	_personal_dv_light.omni_range = 18.0
	_personal_dv_light.omni_attenuation = 1.25
	_personal_dv_light.light_energy = 0.0
	_personal_dv_light.shadow_enabled = false
	_personal_dv_light.visible = false
	var host := get_parent()
	if host is Node3D:
		host.add_child(_personal_dv_light)
	else:
		add_child(_personal_dv_light)

func _build_overlay() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "RacialVisionOverlayLayer"
	_overlay_layer.layer = 10 # Por detrás del HUD (layer 120), solo afecta al mundo 3D
	add_child(_overlay_layer)

	_overlay_rect = ColorRect.new()
	_overlay_rect.name = "RacialVisionFilterRect"
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_rect.color = Color(1.0, 1.0, 1.0, 1.0)

	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 hero_uv = vec2(0.5, 0.5);
uniform float aspect = 1.777;
uniform float desat_amount : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_amount : hint_range(0.0, 1.0) = 0.0;
uniform float darkvision_lift : hint_range(0.0, 0.35) = 0.0;
uniform float color_radius : hint_range(0.02, 1.5) = 0.22;
uniform float outer_radius : hint_range(0.10, 2.0) = 0.62;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	vec2 d = (uv - hero_uv) * vec2(aspect, 1.0);
	float dist = length(d);

	// Banda de transición desde el halo iluminado en color hacia visión en grises (oscuridad D&D 5e)
	float outside_color = smoothstep(color_radius * 0.65, color_radius * 1.35, dist);
	float far_dark = smoothstep(outer_radius * 0.72, outer_radius * 1.38, dist);

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// Preservar parcialmente puntos muy brillantes (antorchas, lava, cristales mágicos)
	float bright_preserve = smoothstep(0.42, 0.92, max(col.r, max(col.g, col.b)));
	float eff_desat = desat_amount * outside_color * (1.0 - bright_preserve * 0.45);

	// Escala de grises plateada fría estilo D&D 5e / BG3 Darkvision
	vec3 dv_gray = vec3(luma * 0.92, luma * 0.98, luma * 1.07);
	vec3 graded = mix(col, dv_gray, eff_desat);

	// Realce suave de lectura en sombras dentro de los 18 m de Visión en la oscuridad
	float dv_zone = (1.0 - far_dark) * darkvision_lift;
	graded += vec3(0.75, 0.85, 0.98) * dv_zone * (1.0 - luma) * 0.48;

	// Oscurecimiento más allá del alcance de visión (dramático para Mediana sin antorcha)
	float dark_factor = clamp(vignette_amount * far_dark * (1.0 - bright_preserve * 0.35), 0.0, 0.88);
	graded *= (1.0 - dark_factor);

	COLOR = vec4(graded, 1.0);
}
"""
	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = sh
	_overlay_rect.material = _overlay_mat
	_overlay_rect.visible = false
	_overlay_layer.add_child(_overlay_rect)

func _build_hud_pill() -> void:
	if hide_ui or DisplayServer.get_name() == "headless":
		return
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "RacialVisionHudLayer"
	_hud_layer.layer = 124
	add_child(_hud_layer)

	_hud_pill = PanelContainer.new()
	_hud_pill.name = "RacialVisionBadge"
	_hud_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.10, 0.86)
	sb.border_color = Color(0.58, 0.72, 0.82, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	_hud_pill.add_theme_stylebox_override("panel", sb)
	_hud_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_hud_pill.offset_left = 16
	_hud_pill.offset_top = 60
	_hud_pill.visible = false
	_hud_layer.add_child(_hud_pill)

	_hud_label = Label.new()
	_hud_label.name = "RacialVisionLabel"
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_label.add_theme_font_size_override("font_size", 11)
	_hud_label.add_theme_color_override("font_color", Color(0.84, 0.91, 0.96))
	_hud_pill.add_child(_hud_label)

func _has_nearby_light_source(tok: Node3D) -> Dictionary:
	var self_torch := bool(tok.get("is_torch_lit")) if "is_torch_lit" in tok else false
	var self_cantrip := bool(tok.get_meta("light_cantrip_active", false))
	if self_torch or self_cantrip:
		return {"lit": true, "self": true, "radius_m": 12.0, "source": "Conjuro Luz" if self_cantrip else "Antorcha viva"}
	for other in party:
		if not is_instance_valid(other) or other == tok:
			continue
		var o_lit := (bool(other.get("is_torch_lit")) if "is_torch_lit" in other else false) or bool(other.get_meta("light_cantrip_active", false))
		if o_lit and other.global_position.distance_to(tok.global_position) <= 10.5:
			return {"lit": true, "self": false, "radius_m": 10.0, "source": "Luz de aliado"}
	return {"lit": false, "self": false, "radius_m": 0.0, "source": "Sin fuente de luz"}

func _process(delta: float) -> void:
	_update_vision(minf(1.0, delta * 5.5))

func _update_vision(alpha: float) -> void:
	if not is_instance_valid(active_token):
		return
	var prof := get_racial_profile(active_token)
	var role := "player"
	if is_instance_valid(vtt_ui) and "current_role" in vtt_ui:
		role = str(vtt_ui.get("current_role"))
	var is_ov := is_instance_valid(camera) and bool(camera.get("is_overview")) if (is_instance_valid(camera) and "is_overview" in camera) else false
	var env_info := {"is_dark_env": false, "ambient_light_level": 1.0, "zone_id": "exterior"}
	if environment_query_fn.is_valid():
		var res = environment_query_fn.call(active_token)
		if res is Dictionary:
			env_info = res

	var is_dark_env := bool(env_info.get("is_dark_env", false))
	var amb_lvl := float(env_info.get("ambient_light_level", 1.0))
	var light_src := _has_nearby_light_source(active_token)
	var has_light := bool(light_src["lit"])
	var has_dv := str(prof["mode"]) == "darkvision" and float(prof["range_m"]) > 0.0

	var target_desat := 0.0
	var target_vig := 0.0
	var target_lift := 0.0
	var target_col_r := 0.35
	var target_out_r := 0.95
	var target_light_energy := 0.0
	var situation_note := "Luz diurna"

	if role != "player" or is_ov or not is_dark_env:
		situation_note = "Vista DM" if role == "dm" else ("Proyector" if role == "projector" else "Luz exterior")
	else:
		if has_dv:
			# Enana (Mía) y Alto Elfo (Mike): Visión en la oscuridad 18 m (60 pies)
			if has_light:
				target_desat = 0.36
				target_vig = 0.14
				target_lift = 0.08
				target_col_r = 0.32
				target_out_r = 0.78
				target_light_energy = 0.42
				situation_note = "%s · Color + grises hasta 18 m" % str(light_src["source"])
			else:
				# Sin antorcha dentro de la cueva: ve con claridad hasta 18 m en tonos plateados/grises (penumbra como luz brillante)
				var dim_factor := clampf(1.0 - amb_lvl, 0.35, 1.0)
				target_desat = 0.56 * dim_factor
				target_vig = 0.24 * dim_factor
				target_lift = 0.17 * dim_factor
				target_col_r = 0.10
				target_out_r = 0.72
				target_light_energy = 1.05 * dim_factor
				situation_note = "Cueva sin antorcha · Grises nítidos 18 m"
		else:
			# Mediana Piesligeros (María / Trinity): SIN Visión en la oscuridad
			if has_light:
				target_desat = 0.06
				target_vig = 0.38
				target_lift = 0.0
				target_col_r = 0.36
				target_out_r = 0.52
				target_light_energy = 0.0
				situation_note = "%s · Visión normal iluminada" % str(light_src["source"])
			else:
				# En cuevas con bioluminiscencia (amb_lvl ~0.42 en B1/B2/B4/B5), penumbra legible (~0.38);
				# en caverna oscura sin bioluminiscencia (B3 amb_lvl ~0.16), oscuridad intensa (~0.66).
				var dark_factor := clampf(1.0 - amb_lvl * 1.12, 0.42, 1.0)
				target_desat = 0.14
				target_vig = 0.72 * dark_factor
				target_lift = 0.0
				target_col_r = 0.14
				target_out_r = lerpf(0.28, 0.44, amb_lvl)
				target_light_energy = 0.0
				situation_note = "Sin visión nocturna · Enciende antorcha [V]"

	_cur_desat = lerpf(_cur_desat, target_desat, alpha)
	_cur_vignette = lerpf(_cur_vignette, target_vig, alpha)
	_cur_dv_lift = lerpf(_cur_dv_lift, target_lift, alpha)
	_cur_color_radius = lerpf(_cur_color_radius, target_col_r, alpha)
	_cur_outer_radius = lerpf(_cur_outer_radius, target_out_r, alpha)

	if is_instance_valid(_personal_dv_light):
		_personal_dv_light.global_position = active_token.global_position + Vector3(0.0, 1.65, 0.0)
		_personal_dv_light.light_energy = lerpf(_personal_dv_light.light_energy, target_light_energy, alpha)
		_personal_dv_light.visible = _personal_dv_light.light_energy > 0.02

	if is_instance_valid(_overlay_rect) and is_instance_valid(_overlay_mat):
		var active_fx := (_cur_desat > 0.01 or _cur_vignette > 0.01 or _cur_dv_lift > 0.005)
		_overlay_rect.visible = active_fx
		if active_fx and is_instance_valid(camera):
			var vp := camera.get_viewport()
			var vp_sz := vp.get_visible_rect().size if vp else Vector2(1280.0, 720.0)
			var screen_pt := camera.unproject_position(active_token.global_position + Vector3(0.0, 0.9, 0.0))
			var huv := Vector2(
				clampf(screen_pt.x / maxf(1.0, vp_sz.x), 0.05, 0.95),
				clampf(screen_pt.y / maxf(1.0, vp_sz.y), 0.05, 0.95)
			)
			_overlay_mat.set_shader_parameter("hero_uv", huv)
			_overlay_mat.set_shader_parameter("aspect", vp_sz.x / maxf(1.0, vp_sz.y))
			_overlay_mat.set_shader_parameter("desat_amount", _cur_desat)
			_overlay_mat.set_shader_parameter("vignette_amount", _cur_vignette)
			_overlay_mat.set_shader_parameter("darkvision_lift", _cur_dv_lift)
			_overlay_mat.set_shader_parameter("color_radius", _cur_color_radius)
			_overlay_mat.set_shader_parameter("outer_radius", _cur_outer_radius)

	var hero_name := str(active_token.get("token_name")) if "token_name" in active_token else str(active_token.name)
	var summary := "%s (%s) · %s · %s" % [hero_name, str(prof["race"]), str(prof["label"]), situation_note]
	current_state = {
		"hero": hero_name,
		"race": str(prof["race"]),
		"mode": str(prof["mode"]),
		"range_m": float(prof["range_m"]),
		"label": str(prof["label"]),
		"is_dark_env": is_dark_env,
		"has_light": has_light,
		"light_source": str(light_src["source"]),
		"desat_amount": target_desat,
		"vignette_amount": target_vig,
		"darkvision_light_energy": target_light_energy,
		"summary": summary,
	}

	if is_instance_valid(_hud_pill) and is_instance_valid(_hud_label):
		var show_badge := (not hide_ui) and (role == "player") and (not is_ov) and is_dark_env
		_hud_pill.visible = show_badge
		if show_badge and _hud_label.text != summary:
			_hud_label.text = summary
			_hud_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0) if has_dv else (Color(0.96, 0.86, 0.62) if has_light else Color(0.98, 0.66, 0.56)))

	if summary != _last_summary:
		_last_summary = summary
		vision_state_changed.emit(current_state)
