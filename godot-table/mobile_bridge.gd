extends RefCounted

const CombatCatalogue := preload("res://combat/combat_catalogue.gd")
const ItemCatalogue := preload("res://inventory/item_catalogue.gd")
const SheetModel := preload("res://character_sheet/sheet_model.gd")
const CampaignData := preload("res://scripts/vtt_campaign_data.gd")
const Targeting := preload("res://combat/action_targeting.gd")

const PORTRAIT_FILES := {
	"mia": "res://character_sheet/art/v2/mia-portrait.png",
	"maria": "res://character_sheet/art/v2/maria-portrait.png",
	"mike": "res://character_sheet/art/v2/mike-portrait.png",
}

const POV_W := 720
const POV_H := 450
const POV_MIN_INTERVAL_MS := 75

var _pov_vp: SubViewport
var _pov_cam: Camera3D
var _pov_env_dv: Environment
var _pov_env_night: Environment
var _pov_mask: ColorRect
var _pov_mask_mat: ShaderMaterial
var _pov_cache: Dictionary = {} # actor_id -> {"at": int, "zoom": float, "bytes": PackedByteArray, "sig": String}
var _pov_pending: Dictionary = {} # actor_id -> {"zoom": float, "last_req": int}
var _pov_render_actor: String = ""
var _pov_last_ui: Node = null
var _portrait_cache: Dictionary = {}
var _icon_regex: RegEx

func portrait_png(actor_id: String) -> PackedByteArray:
	if _portrait_cache.has(actor_id):
		return _portrait_cache[actor_id]
	var path: String = PORTRAIT_FILES.get(actor_id, "")
	if path.is_empty() or not FileAccess.file_exists(path):
		return PackedByteArray()
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		return PackedByteArray()
	var img := Image.new()
	if img.load_png_from_buffer(raw) == OK and not img.is_empty():
		if img.get_width() > 256 or img.get_height() > 256:
			var sc := 192.0 / float(maxi(img.get_width(), img.get_height()))
			img.resize(maxi(32, int(round(img.get_width() * sc))), maxi(32, int(round(img.get_height() * sc))), Image.INTERPOLATE_LANCZOS)
		var out := img.save_png_to_buffer()
		if not out.is_empty():
			_portrait_cache[actor_id] = out
			return out
	_portrait_cache[actor_id] = raw
	return raw

func icon_svg(icon_key: String) -> PackedByteArray:
	var clean := icon_key.strip_edges().to_lower()
	if clean.is_empty() or clean.length() > 48:
		return PackedByteArray()
	for i in range(clean.length()):
		var ch := clean.unicode_at(i)
		var ok := (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 45 or ch == 95
		if not ok:
			return PackedByteArray()
	var mapped: String = str({
		"weapons": "attacks", "cantrips": "cat-cantrips", "spells": "spells", "other": "actions",
		"explore": "cat-explore", "shove": "shove-action", "talk": "message", "torch": "light",
		"prone": "feign-death", "short-rest": "catnap", "end-concentration": "dispel-magic"
	}.get(clean, clean))
	var candidates: Array[String] = []
	var cat_icons: Dictionary = CombatCatalogue.load_data().get("icons", {})
	var cat_path := str(cat_icons.get(clean, cat_icons.get(mapped, "")))
	if not cat_path.is_empty():
		candidates.append(cat_path)
	candidates.append("res://combat/icons/%s.svg" % mapped)
	candidates.append("res://inventory/icons/%s.svg" % mapped)
	candidates.append("res://dm_style/icons/%s.svg" % mapped)
	candidates.append("res://combat/icons/actions.svg")
	for p in candidates:
		if FileAccess.file_exists(p):
			var svg := FileAccess.get_file_as_string(p)
			if _icon_regex == null:
				_icon_regex = RegEx.new()
				_icon_regex.compile("<path[^>]*\\bd=\"M[^\"]*\\b25[vV]2\"[^>]*/>")
			svg = _icon_regex.sub(svg, "", true)
			svg = svg.replace("viewBox=\"0 0 24 28\"", "viewBox=\"0 0 24 24\"")
			svg = svg.replace("stroke-width=\"1.55\"", "stroke-width=\"1.85\"")
			if not svg.contains("width="):
				svg = svg.replace("<svg ", "<svg width=\"28\" height=\"28\" ")
			return svg.to_utf8_buffer()
	return PackedByteArray()

func _actor_dict(ui: Node, actor_id: String) -> Dictionary:
	if not is_instance_valid(ui):
		return {}
	for a in ui.actors:
		if str(a.get("id", "")) == actor_id:
			return a
	return {}

func _actor_token(ui: Node, actor_id: String) -> Node3D:
	var a := _actor_dict(ui, actor_id)
	if not a.is_empty():
		return ui.tokens_by_node.get(a.get("node_name", ""), null) as Node3D
	for e in ui.enemies:
		if str(e.get("id", "")) == actor_id:
			return ui.tokens_by_node.get(e.get("node_name", ""), null) as Node3D
	return null

func vision_profile(table: Node, actor_id: String, token: Node3D) -> Dictionary:
	var ui: Node = table.get("ui")
	var darkvision_m := 18.0 if actor_id in ["mia", "mike"] else 0.0
	var phase := str(ui.call("get_env_time")) if (ui and ui.has_method("get_env_time")) else "day"
	var torch_lit := is_instance_valid(token) and bool(token.get("is_torch_lit"))
	var zone_id := ""
	if is_instance_valid(token):
		var cz = token.get("current_zone")
		if cz is Dictionary:
			zone_id = str(cz.get("id", ""))
		if zone_id.is_empty() and ui and ui.get("camera") and ui.camera.has_method("detect_wreck_zone"):
			zone_id = str(ui.camera.call("detect_wreck_zone", token.global_position))
	var dark_interior := zone_id in ["c8", "c9", "lower_c8_bilge", "lower_c9_hold", "c4", "c5", "c6", "c7"]
	var is_dark := (phase in ["night", "dusk"]) or dark_interior
	var mode := "day"
	var label := "☀ Visión diurna"
	var effective_m := 60.0
	if is_dark:
		if torch_lit and darkvision_m > 0.0:
			mode = "darkvision_torch"
			effective_m = maxf(darkvision_m, 12.0)
			label = "👁+🔥 Oscuridad %.0f m + Antorcha" % effective_m
		elif darkvision_m > 0.0:
			mode = "darkvision"
			effective_m = darkvision_m
			label = "👁 Visión en oscuridad · %.0f m" % darkvision_m
		elif torch_lit:
			mode = "torch"
			effective_m = 12.0
			label = "🔥 Antorcha activa · 12 m"
		else:
			mode = "dim_night"
			effective_m = 4.5
			label = "🌙 Oscuridad · Visión reducida"
	elif torch_lit:
		label = "☀ Día · 🔥 Antorcha encendida"
	return {
		"mode": mode,
		"is_dark": is_dark,
		"darkvision_m": darkvision_m,
		"torch_lit": torch_lit,
		"effective_m": effective_m,
		"phase": phase,
		"label": label,
	}

func request_pov(table: Node, actor_id: String, zoom: float) -> PackedByteArray:
	if not is_instance_valid(table) or not is_instance_valid(table.get("ui")):
		return PackedByteArray()
	var z := clampf(zoom, 9.0, 26.0)
	_pov_pending[actor_id] = {"zoom": z, "last_req": Time.get_ticks_msec()}
	var cached: Dictionary = _pov_cache.get(actor_id, {})
	return cached.get("bytes", PackedByteArray())

func tick_pov(table: Node) -> void:
	if _pov_pending.is_empty() or not is_instance_valid(table) or not is_instance_valid(table.get("ui")):
		return
	var now := Time.get_ticks_msec()
	for id in _pov_pending.keys():
		if now - int(_pov_pending[id].last_req) > 2500:
			_pov_pending.erase(id)
	if _pov_pending.is_empty():
		return
	# Capture completed render from previous frame first
	if not _pov_render_actor.is_empty() and is_instance_valid(_pov_vp):
		var tex := _pov_vp.get_texture()
		if tex:
			var img := tex.get_image()
			if img and not img.is_empty():
				_pov_cache[_pov_render_actor] = {
					"at": now,
					"bytes": img.save_jpg_to_buffer(0.82),
				}
		_pov_render_actor = ""
	# Pick stalest requesting actor past interval
	var pick := ""
	var oldest_at := now + 1
	for id in _pov_pending.keys():
		var cached_at := int(_pov_cache.get(id, {}).get("at", 0))
		if now - cached_at >= POV_MIN_INTERVAL_MS and cached_at < oldest_at:
			oldest_at = cached_at
			pick = id
	if pick.is_empty():
		return
	var tok := _actor_token(table.ui, pick)
	if not is_instance_valid(tok):
		return
	_ensure_pov_viewport(table)
	var zoom := float(_pov_pending[pick].zoom)
	var vp := vision_profile(table, pick, tok)
	_position_pov_camera(table.ui, tok, zoom, vp)
	_pov_render_actor = pick
	_pov_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _ensure_pov_viewport(table: Node) -> void:
	if is_instance_valid(_pov_vp):
		return
	_pov_vp = SubViewport.new()
	_pov_vp.name = "MobilePovViewport"
	_pov_vp.size = Vector2i(POV_W, POV_H)
	_pov_vp.world_3d = table.get_viewport().find_world_3d()
	_pov_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_pov_vp.msaa_3d = Viewport.MSAA_DISABLED
	_pov_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_pov_vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_pov_vp.scaling_3d_scale = 1.0
	_pov_vp.texture_mipmap_bias = -0.35
	_pov_vp.use_occlusion_culling = true
	table.add_child(_pov_vp)

	_pov_cam = Camera3D.new()
	_pov_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_pov_cam.near = 0.05
	_pov_cam.far = 350.0
	_pov_vp.add_child(_pov_cam)
	_pov_cam.make_current()

	_pov_env_dv = Environment.new()
	_pov_env_dv.background_mode = Environment.BG_COLOR
	_pov_env_dv.background_color = Color(0.03, 0.05, 0.09)
	_pov_env_dv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_pov_env_dv.ambient_light_color = Color(0.68, 0.78, 0.94)
	_pov_env_dv.ambient_light_energy = 1.25
	_pov_env_dv.tonemap_exposure = 1.42
	_pov_env_dv.adjustment_enabled = true
	_pov_env_dv.adjustment_saturation = 0.28
	_pov_env_dv.adjustment_brightness = 1.26
	_pov_env_dv.adjustment_contrast = 1.08

	_pov_env_night = Environment.new()
	_pov_env_night.background_mode = Environment.BG_COLOR
	_pov_env_night.background_color = Color(0.015, 0.025, 0.05)
	_pov_env_night.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_pov_env_night.ambient_light_color = Color(0.10, 0.14, 0.24)
	_pov_env_night.ambient_light_energy = 0.28
	_pov_env_night.tonemap_exposure = 0.82
	_pov_env_night.adjustment_enabled = true
	_pov_env_night.adjustment_brightness = 0.82

	var overlay := CanvasLayer.new()
	overlay.layer = 10
	_pov_vp.add_child(overlay)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float radius_uv = 0.65;
uniform float darkness = 0.0;
uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.06, 1.0);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.6, 1.0);
	float dist = length(d);
	float edge = smoothstep(radius_uv * 0.72, radius_uv, dist);
	COLOR = vec4(tint.rgb, edge * darkness);
}"""
	_pov_mask_mat = ShaderMaterial.new()
	_pov_mask_mat.shader = sh
	_pov_mask = ColorRect.new()
	_pov_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pov_mask.material = _pov_mask_mat
	overlay.add_child(_pov_mask)

func _position_pov_camera(ui: Node, tok: Node3D, zoom: float, vp: Dictionary) -> void:
	if _pov_last_ui != ui:
		_pov_last_ui = ui
		_pov_vp.world_3d = ui.get_viewport().find_world_3d()
	_pov_cam.size = zoom
	var yaw := 0.0
	var pitch := 25.0
	if ui.get("camera"):
		_pov_cam.cull_mask = int(ui.camera.cull_mask)
		yaw = float(ui.camera.get("current_yaw"))
		pitch = clampf(float(ui.camera.get("current_pitch")), 14.0, 28.0)
	var focus := tok.global_position + Vector3(0.0, 0.95, 0.0)
	var offset := Basis.from_euler(Vector3(deg_to_rad(-pitch), deg_to_rad(yaw), 0.0)) * Vector3(0.0, 0.0, 24.0)
	_pov_cam.global_position = focus + offset
	_pov_cam.look_at(focus, Vector3.UP)

	var mode := str(vp.get("mode", "day"))
	if mode == "darkvision":
		_pov_cam.environment = _pov_env_dv
		_pov_mask_mat.set_shader_parameter("radius_uv", clampf(float(vp.effective_m) / maxf(zoom, 1.0) * 0.88, 0.35, 1.1))
		_pov_mask_mat.set_shader_parameter("darkness", 0.86)
	elif mode == "darkvision_torch":
		_pov_cam.environment = null
		_pov_mask_mat.set_shader_parameter("radius_uv", clampf(float(vp.effective_m) / maxf(zoom, 1.0) * 0.95, 0.45, 1.15))
		_pov_mask_mat.set_shader_parameter("darkness", 0.65)
	elif mode == "dim_night":
		_pov_cam.environment = _pov_env_night
		_pov_mask_mat.set_shader_parameter("radius_uv", clampf(4.8 / maxf(zoom, 1.0), 0.18, 0.55))
		_pov_mask_mat.set_shader_parameter("darkness", 0.92)
	elif mode == "torch":
		_pov_cam.environment = null
		_pov_mask_mat.set_shader_parameter("radius_uv", clampf(12.0 / maxf(zoom, 1.0) * 0.9, 0.35, 1.05))
		_pov_mask_mat.set_shader_parameter("darkness", 0.72)
	else:
		_pov_cam.environment = null
		_pov_mask_mat.set_shader_parameter("darkness", 0.0)

func _nearby_for_token(ui: Node, tok: Node3D) -> Dictionary:
	if not is_instance_valid(ui) or not is_instance_valid(tok):
		return {"kind": "none", "prompt": "", "can_interact": false, "can_dive": false, "wants_dive": false, "submerged": false, "talk_target": ""}
	var aq = tok.get("aquatic")
	var can_dive := aq != null and bool(aq.get("surface_available"))
	var wants_dive := aq != null and bool(aq.get("wants_dive"))
	var submerged := aq != null and bool(aq.get("submerged"))
	if tok.has_method("is_resting_on_prop") and bool(tok.call("is_resting_on_prop")):
		var is_bed := not str(tok.get("resting_on")).is_empty()
		return {"kind": "stand", "prompt": "Levantarse de la cama" if is_bed else "Levantarse del asiento", "can_interact": true, "can_dive": can_dive, "wants_dive": wants_dive, "submerged": submerged, "talk_target": ""}
	var best: Node3D = null
	var best_d := 1e9
	var talk_name := ""
	var tree := ui.get_tree()
	if tree:
		for grp in ["interactive_doors", "interactive_props", "map_exits", "retreat_residents"]:
			for n in tree.get_nodes_in_group(grp):
				if not (n is Node3D) or not is_instance_valid(n):
					continue
				var n3 := n as Node3D
				var d := Vector2(tok.global_position.x - n3.global_position.x, tok.global_position.z - n3.global_position.z).length()
				var limit := 2.75 if grp == "retreat_residents" else 2.5
				if absf(tok.global_position.y - n3.global_position.y) <= 1.6 and d <= limit and d < best_d:
					best_d = d
					best = n3
					if grp == "retreat_residents":
						talk_name = str(n3.get("token_name"))
	if best != null:
		var prompt := "Interactuar"
		if not talk_name.is_empty():
			prompt = "Hablar con %s" % talk_name
		elif best.has_method("get_interaction_prompt"):
			prompt = str(best.call("get_interaction_prompt")).replace("[T] ", "")
		elif best.has_method("get_prompt_text"):
			prompt = str(best.call("get_prompt_text")).replace("[T] ", "")
		return {"kind": "node", "prompt": prompt, "can_interact": true, "can_dive": can_dive, "wants_dive": wants_dive, "submerged": submerged, "talk_target": talk_name}
	return {"kind": "none", "prompt": "", "can_interact": false, "can_dive": can_dive, "wants_dive": wants_dive, "submerged": submerged, "talk_target": ""}

func _active_states(ui: Node, actor_id: String, sheet: Dictionary, tok: Node3D, vision: Dictionary) -> Array:
	var out: Array = []
	var cc = ui.get("combat_controller")
	if cc and cc.get("rules") and bool(cc.rules.active):
		var my_turn := str(cc.rules.current_id()) == actor_id
		out.append({"id": "turn" if my_turn else "combat", "label": "¡Tu turno! (R%d)" % int(cc.rules.round_number) if my_turn else "Combate R%d" % int(cc.rules.round_number), "tone": "gold" if my_turn else "info"})
	out.append({"id": "vision", "label": str(vision.label), "tone": "vision" if float(vision.darkvision_m) > 0.0 and bool(vision.is_dark) else ("warn" if str(vision.mode) == "dim_night" else "muted")})
	if is_instance_valid(tok):
		if bool(tok.get("is_stealth")): out.append({"id": "stealth", "label": "Sigilo", "tone": "teal"})
		if bool(tok.get("is_sitting")): out.append({"id": "sit", "label": "Sentado", "tone": "muted"})
		if bool(tok.get("is_prone")): out.append({"id": "prone", "label": "Derribado / Tumbado", "tone": "warn"})
		if bool(tok.get("is_torch_lit")): out.append({"id": "torch", "label": "Antorcha viva", "tone": "gold"})
		var aq = tok.get("aquatic")
		if aq:
			if bool(aq.get("submerged")):
				var secs := maxi(0, ceili(float(aq.get("air_remaining"))))
				var air_txt := "Respirando" if aq.can_breathe() else "Aire %d:%02d" % [floori(secs / 60.0), secs % 60]
				out.append({"id": "submerged", "label": "Sumergido · " + air_txt, "tone": "info"})
			elif float(aq.get("wetness")) > 0.2:
				out.append({"id": "wet", "label": "Empapado" if float(aq.get("wetness")) > 0.7 else "Mojado", "tone": "info"})
	var conc := str(sheet.get("concentration", ""))
	if not conc.is_empty():
		out.append({"id": "conc", "label": "Concentración: " + conc, "tone": "info"})
	for cond in sheet.get("conditions", []):
		var cid := str(cond)
		out.append({"id": cid, "label": str(SheetModel.CONDITION_NAMES.get(cid, cid.capitalize())), "tone": "danger"})
	return out

func _action_cat(action: Dictionary) -> String:
	if str(action.get("resource", {}).get("id", "")).begins_with("spell-slot") or str(action.get("kind", "")) == "spell":
		return "spells"
	if str(action.get("kind", "")) == "cantrip" or str(action.get("id", "")) in ["fire-bolt", "ray-of-frost", "sacred-flame"]:
		return "cantrips"
	if str(action.get("id", "")) == "detect-magic" or str(action.get("id", "")).ends_with("-exploration"):
		return "explore"
	if str(action.get("resolution", "")) == "guided":
		return "other"
	return "weapons"

func _wheel_payload(ui: Node, actor_id: String, sheet: Dictionary) -> Dictionary:
	var cc = ui.get("combat_controller")
	var rules = cc.rules if cc else null
	var rules_actor: Dictionary = rules.actors.get(actor_id, {}) if rules else {}
	var actions_list: Array = rules_actor.get("actions", CombatCatalogue.actions(actor_id))
	var active := bool(rules and rules.active)
	var by_cat := {"weapons": [], "cantrips": [], "spells": [], "other": [], "explore": []}
	for action in actions_list:
		var cat := _action_cat(action)
		var aid := str(action.get("id", ""))
		var issue := str(rules.availability(actor_id, action)) if rules else ""
		var detail := str(action.get("detail", action.get("guidance", Targeting.label(action))))
		if detail.is_empty():
			detail = Targeting.label(action)
		by_cat[cat].append({
			"id": aid,
			"label": str(action.get("label", aid)),
			"short": str(action.get("label", aid)).split("·")[0].strip_edges(),
			"icon": "/assets/icon/%s.svg" % aid,
			"detail": detail,
			"disabled": not issue.is_empty(),
			"issue": issue,
			"target_mode": Targeting.mode(action),
			"cost": str(action.get("actionCost", "action")),
			"kind": "action",
		})
	var tactical_basic := ["dash", "disengage", "dodge", "help", "hide", "grapple", "shove", "drink-potion", "stabilize", "short-rest", "ready", "influence", "improvise"]
	for key in tactical_basic:
		if not CombatCatalogue.BASIC.has(key):
			continue
		var item_dict := {"id": key, "label": CombatCatalogue.BASIC[key], "basic": true}
		var issue := str(rules.availability(actor_id, item_dict)) if rules else ""
		by_cat["other"].append({
			"id": key,
			"label": CombatCatalogue.BASIC[key],
			"short": CombatCatalogue.BASIC[key],
			"icon": "/assets/icon/%s.svg" % key,
			"detail": CombatCatalogue.BASIC[key],
			"disabled": not issue.is_empty(),
			"issue": issue,
			"target_mode": Targeting.mode(item_dict),
			"kind": "basic",
		})
	if active:
		var is_my_turn := str(rules.current_id()) == actor_id
		by_cat["other"].append({"id": "end-turn", "label": "Terminar turno", "short": "Fin turno", "icon": "/assets/icon/end-turn.svg", "detail": "Pasar al siguiente combatiente", "disabled": not is_my_turn, "target_mode": "none", "kind": "basic"})
		by_cat["other"].append({"id": "withdraw", "label": "Huir", "short": "Huir", "icon": "/assets/icon/withdraw.svg", "detail": "Solicitar retirada del combate", "disabled": false, "target_mode": "none", "kind": "basic"})
	if not str(sheet.get("concentration", "")).is_empty():
		by_cat["other"].append({"id": "end-concentration", "label": "Terminar concentración", "short": "Sin conc.", "icon": "/assets/icon/end-concentration.svg", "detail": "Finalizar conjuro activo", "disabled": false, "target_mode": "none", "kind": "basic"})
	for ex in CombatCatalogue.EXPLORE:
		var eid := str(ex.id)
		by_cat["explore"].append({"id": eid, "label": str(ex.label), "short": str(ex.label).split("/")[0].strip_edges(), "icon": "/assets/icon/%s.svg" % eid, "detail": str(ex.get("detail", "")), "disabled": false, "target_mode": "none", "kind": "explore" if ex.get("explore", false) else "basic"})
	for key in ["search", "study", "use-object"]:
		if CombatCatalogue.BASIC.has(key):
			by_cat["explore"].append({"id": key, "label": CombatCatalogue.BASIC[key], "short": CombatCatalogue.BASIC[key], "icon": "/assets/icon/%s.svg" % key, "detail": CombatCatalogue.BASIC[key], "disabled": false, "target_mode": "none", "kind": "basic"})
	return {
		"categories": [
			{"id": "weapons", "label": "Ataques", "icon": "/assets/icon/weapons.svg", "count": by_cat["weapons"].size()},
			{"id": "cantrips", "label": "Trucos", "icon": "/assets/icon/cantrips.svg", "count": by_cat["cantrips"].size()},
			{"id": "spells", "label": "Conjuros", "icon": "/assets/icon/spells.svg", "count": by_cat["spells"].size()},
			{"id": "other", "label": "Tácticas", "icon": "/assets/icon/other.svg", "count": by_cat["other"].size()},
			{"id": "explore", "label": "Exploración", "icon": "/assets/icon/explore.svg", "count": by_cat["explore"].size()},
		],
		"items": by_cat,
	}

static func _capitalize_label(raw: String, fallback: String = "") -> String:
	var clean := raw.strip_edges()
	if clean.is_empty():
		return fallback
	return clean.left(1).to_upper() + clean.substr(1)

func _inventory_payload(ui: Node, actor_id: String) -> Dictionary:
	var bridge = ui.get("inventory_bridge")
	if not bridge:
		return {"items": [], "gold": 0, "held_key": "", "held_name": ""}
	var stock: Dictionary = bridge.items_for_actor(actor_id)
	var held_key := str(bridge.held.get(actor_id, ""))
	var held_raw := str(stock.get(held_key, {}).get("name", "")) if not held_key.is_empty() else ""
	var held_name := _capitalize_label(held_raw) if not held_raw.is_empty() else ""
	var items_out: Array = []
	for k in stock.keys():
		var item: Dictionary = stock[k]
		var count := int(item.get("count", 0))
		if count <= 0:
			continue
		var icon_id := str(ItemCatalogue.item_icon_id(k, item))
		var is_torch := icon_id == "torch"
		var tok := _actor_token(ui, actor_id)
		var is_held: bool = bool(tok.get("is_torch_lit")) if (is_torch and is_instance_valid(tok)) else (held_key == k)
		var disp_name := _capitalize_label(str(item.get("name", k)), str(k))
		items_out.append({
			"key": k,
			"name": disp_name,
			"count": count,
			"category": str(ItemCatalogue.category(k, item)),
			"desc": str(item.get("desc", "")),
			"held": is_held,
			"is_torch": is_torch,
			"healing_range": item.get("healing_range", []),
			"icon": "/assets/icon/%s.svg" % icon_id,
		})
	items_out.sort_custom(func(a, b): return str(a.name) < str(b.name))
	return {
		"items": items_out,
		"gold": int(stock.get("gold", {}).get("count", 0)),
		"held_key": held_key,
		"held_name": held_name,
	}

func _dialogue_payload(ui: Node) -> Dictionary:
	var life = ui.get("retreat_life")
	if not is_instance_valid(life) or not life.has_method("has_open_dialogue") or not bool(life.call("has_open_dialogue")):
		return {"open": false}
	var dlg = life.get("dialogue")
	if not is_instance_valid(dlg):
		return {"open": false}
	var choices_out: Array = []
	if is_instance_valid(dlg.choices):
		for child in dlg.choices.get_children():
			if child is Button:
				choices_out.append(str(child.text))
	var history_out: Array = []
	if is_instance_valid(dlg.transcript):
		for child in dlg.transcript.get_children():
			var labels: Array = child.find_children("*", "Label", true, false)
			if labels.size() >= 2:
				history_out.append({"speaker": str(labels[0].text), "text": str(labels[1].text)})
	return {
		"open": true,
		"party_mode": bool(dlg.party_mode),
		"title": str(dlg.header.text) if is_instance_valid(dlg.header) else "Conversación",
		"subtitle": str(dlg.subtitle.text) if is_instance_valid(dlg.subtitle) else "",
		"speech": str(dlg._full_speech) if "_full_speech" in dlg else "",
		"choices": choices_out,
		"history": history_out.slice(maxi(0, history_out.size() - 16)),
	}

func _combat_payload(ui: Node, actor_id: String, tok: Node3D) -> Dictionary:
	var cc = ui.get("combat_controller")
	if not cc or not cc.get("rules"):
		return {"active": false, "order": [], "targets": []}
	var rules = cc.rules
	var cur_id := str(rules.current_id())
	var cur_name := str(rules.actors.get(cur_id, {}).get("name", "—"))
	var me: Dictionary = rules.actors.get(actor_id, {})
	var order_out: Array = []
	for e in ui.combat_order:
		order_out.append({"id": str(e.get("id", "")), "name": str(e.get("name", "")), "init": int(e.get("init", 0)), "active": str(e.get("id", "")) == cur_id})
	var targets_out: Array = []
	for en in ui.enemies:
		if not bool(en.get("revealed", true)):
			continue
		var en_id := str(en.get("id", ""))
		var r_en: Dictionary = rules.actors.get(en_id, en)
		if bool(r_en.get("dead", false)) or int(r_en.get("hp", 1)) <= 0:
			continue
		var en_tok := ui.tokens_by_node.get(en.get("node_name", ""), null) as Node3D
		var dist := tok.global_position.distance_to(en_tok.global_position) if (is_instance_valid(tok) and is_instance_valid(en_tok)) else 9.0
		targets_out.append({"id": en_id, "name": str(r_en.get("name", en_id)), "hp": int(r_en.get("hp", 0)), "hp_max": int(r_en.get("hp_max", 1)), "ac": int(r_en.get("ac", 10)), "enemy": true, "dist": snappedf(dist, 0.5)})
	for al in ui.actors:
		var al_id := str(al.get("id", ""))
		var r_al: Dictionary = rules.actors.get(al_id, al)
		var al_tok := _actor_token(ui, al_id)
		var dist := tok.global_position.distance_to(al_tok.global_position) if (is_instance_valid(tok) and is_instance_valid(al_tok)) else 0.0
		targets_out.append({"id": al_id, "name": str(r_al.get("name", al_id)), "hp": int(r_al.get("hp", 0)), "hp_max": int(r_al.get("hp_max", 1)), "ac": int(r_al.get("ac", 10)), "enemy": false, "dist": snappedf(dist, 0.5)})
	return {
		"active": bool(rules.active),
		"round": int(rules.round_number),
		"turn_id": cur_id,
		"turn_name": cur_name,
		"is_my_turn": bool(rules.active) and cur_id == actor_id,
		"movement_left": snappedf(float(me.get("movement", me.get("speed", 7.5))), 0.5),
		"movement_max": snappedf(float(me.get("speed", 7.5)), 0.5),
		"action_used": bool(me.get("action_used", false)),
		"bonus_used": bool(me.get("bonus_used", false)),
		"reaction_used": bool(me.get("reaction_used", false)),
		"order": order_out,
		"targets": targets_out,
	}

func actor_full_state(table: Node, actor_id: String, recent_rolls: Array) -> Dictionary:
	var map_name: String = table.MAPS.get(table.scene_id, ["Stormwreck"])[0]
	var ui: Node = table.get("ui")
	if not is_instance_valid(ui):
		if table.scene_id == "travel" and is_instance_valid(table.active_map) and table.active_map.has_method("export_snapshot"):
			return _travel_actor_state(table, actor_id, recent_rolls)
		return {"actor": actor_id, "label": table.ACTORS.get(actor_id, actor_id), "map": map_name, "epoch": table.epoch, "ready": false, "rolls": recent_rolls}
	var tok := _actor_token(ui, actor_id)
	var sheet: Dictionary = SheetModel.snapshot_for(ui, actor_id)
	var vision := vision_profile(table, actor_id, tok)
	var inv := _inventory_payload(ui, actor_id)
	var clock_info := CampaignData.format_clock_day_time(int(ui.clock_seconds))
	var time_id := str(ui.call("get_env_time")) if ui.has_method("get_env_time") else "day"
	var weather_id := str(ui.call("get_env_weather")) if ui.has_method("get_env_weather") else "clear"
	return {
		"actor": actor_id,
		"label": table.ACTORS.get(actor_id, sheet.get("name", actor_id)),
		"map": map_name,
		"zone": str(ui.call("get_current_zone_display")) if ui.has_method("get_current_zone_display") else "",
		"epoch": table.epoch,
		"ready": true,
		"mode": "map_25d",
		"clock": {
			"day_label": str(clock_info.get("day_label", "")),
			"time_id": time_id,
			"time_label": CampaignData.get_time_label_es(time_id),
			"weather_label": CampaignData.get_weather_label_es(weather_id),
		},
		"profile": {
			"id": actor_id,
			"name": str(sheet.get("name", table.ACTORS.get(actor_id, actor_id))),
			"short_desc": str(sheet.get("short_desc", "")),
			"identity": str(sheet.get("identity", "")),
			"hp": int(sheet.get("hp", 0)),
			"hp_max": int(sheet.get("hp_max", 1)),
			"temp_hp": int(sheet.get("temp_hp", 0)),
			"ac": int(sheet.get("ac", 10)),
			"speed": float(sheet.get("speed", 7.5)),
			"initiative_bonus": int(sheet.get("initiative_bonus", 0)),
			"proficiency_bonus": int(sheet.get("proficiency_bonus", 2)),
			"gold": int(inv.gold),
			"color": "#" + (sheet.get("color", Color("#d5a34b")) as Color).to_html(false),
			"avatar_url": "/assets/portrait/%s.png" % actor_id,
		},
		"states": _active_states(ui, actor_id, sheet, tok, vision),
		"vision": vision,
		"jump": Targeting.jump_metrics(_actor_dict(ui, actor_id)),
		"nearby": _nearby_for_token(ui, tok),
		"wheel": _wheel_payload(ui, actor_id, sheet),
		"combat": _combat_payload(ui, actor_id, tok),
		"sheet": {
			"abilities": sheet.get("abilities", {}),
			"skills": sheet.get("skills", {}),
			"features": sheet.get("features", []),
			"attacks": sheet.get("attacks", []),
			"spells": sheet.get("spells", []),
			"casting": sheet.get("casting", {}),
			"notes": str(sheet.get("notes", "")),
			"resources": sheet.get("resources", {}),
			"concentration": str(sheet.get("concentration", "")),
			"conditions": sheet.get("conditions", []),
		},
		"inventory": inv,
		"dialogue": _dialogue_payload(ui),
		"rolls": recent_rolls,
	}

func _travel_actor_state(table: Node, actor_id: String, recent_rolls: Array) -> Dictionary:
	var ctrl: Node = table.active_map
	var raw_snap: Dictionary = ctrl.call("export_snapshot") if ctrl.has_method("export_snapshot") else {}
	var safe_travel: Dictionary = table.lan.call("_sanitize_travel_snapshot", raw_snap) if (is_instance_valid(table.lan) and table.lan.has_method("_sanitize_travel_snapshot")) else raw_snap.duplicate(true)
	var cid := actor_id.strip_edges().to_lower()
	var alias_map := {"mia": "cleric", "mike": "wizard", "maria": "rogue"}
	var canon_id := String(alias_map.get(cid, cid))
	var order: Array = safe_travel.get("rules", {}).get("marching_order", [])
	var member: Dictionary = {}
	for m in order:
		if typeof(m) == TYPE_DICTIONARY and (String(m.get("id", "")) == canon_id or String(m.get("table_actor_id", "")) == actor_id):
			member = m
			break
	var a_states: Dictionary = safe_travel.get("actor_states", {})
	var my_st: Dictionary = a_states.get(canon_id, {})
	var party_saved: Dictionary = table.party.get(actor_id, {})
	var hp := int(member.get("hp", party_saved.get("hp", 10)))
	var hp_max := int(member.get("max_hp", party_saved.get("hp_max", 10)))
	var items_dict: Dictionary = party_saved.get("items", {})
	var inv_items: Array = []
	for k in items_dict.keys():
		var it: Variant = items_dict[k]
		if typeof(it) == TYPE_DICTIONARY:
			inv_items.append({"key": str(k), "name": str(it.get("name", k)), "count": int(it.get("count", 1)), "equipped": bool(it.get("equipped", false)), "desc": str(it.get("desc", ""))})
	var weather_es_map := {"clear": "Despejado", "breeze": "Brisa marina", "overcast": "Nublado", "mist": "Niebla", "rain": "Lluvia", "storm": "Tormenta"}
	var w_key := String(safe_travel.get("weather", {}).get("weather_str", "clear"))
	var w_es := String(weather_es_map.get(w_key, "Despejado"))
	var is_dark := String(safe_travel.get("env_time", "day")) in ["night", "dusk"]
	var dv_m := float(member.get("darkvision_m", 18.0 if actor_id in ["mia", "mike"] else 0.0))
	var torch_lit := int(safe_travel.get("rules", {}).get("active_torches", 0)) > 0
	var vis_lbl := "☀ Día · %s" % w_es
	if is_dark:
		vis_lbl = "👁+🔥 Oscuridad %.0f m + Antorcha" % maxf(dv_m, 12.0) if (dv_m > 0.0 and torch_lit) else ("👁 Visión oscuridad %.0f m" % dv_m if dv_m > 0.0 else ("🔥 Antorcha · 12 m" if torch_lit else "🌙 Oscuridad · Visión reducida"))
	var nearby_tr: Array = ctrl.call("get_nearby_interactables", canon_id) if ctrl.has_method("get_nearby_interactables") else []
	return {
		"actor": actor_id,
		"label": table.ACTORS.get(actor_id, String(member.get("name", actor_id))),
		"map": String(safe_travel.get("route_name", "Viaje 2D")),
		"zone": String(safe_travel.get("segment_name", "")),
		"epoch": table.epoch,
		"ready": true,
		"mode": "travel",
		"clock": {
			"day_label": "Día %d · %s" % [int(safe_travel.get("clock", {}).get("day_count", 1)), String(safe_travel.get("clock_hhmm", "08:00"))],
			"time_id": String(safe_travel.get("env_time", "day")),
			"time_label": String(safe_travel.get("day_phase", "Día")),
			"weather_label": w_es,
		},
		"profile": {
			"id": actor_id,
			"name": String(member.get("name", table.ACTORS.get(actor_id, actor_id))),
			"short_desc": String(member.get("role", "Aventurero")),
			"identity": String(member.get("role", "Aventurero")),
			"hp": hp,
			"hp_max": maxi(1, hp_max),
			"temp_hp": 0,
			"ac": int(member.get("ac", 14)),
			"speed": 7.5 if actor_id in ["mia", "maria"] else 9.0,
			"initiative_bonus": int(floori(float(int(member.get("abilities", {}).get("DES", 10)) - 10) / 2.0)),
			"proficiency_bonus": int(member.get("proficiency_bonus", 2)),
			"gold": 0,
			"color": "#c8a254",
			"avatar_url": "/assets/portrait/%s.png" % actor_id,
		},
		"states": [
			{"id": "travel_slot", "label": String(my_st.get("slot_label", member.get("slot_label", "Grupo"))), "tone": "gold"},
			{"id": "travel_motion", "label": "Navegando" if String(safe_travel.get("transport", "")) == "boat" else ("Auto" if bool(my_st.get("auto_march", false)) else ("Manual" if bool(my_st.get("moving", false)) else "Detenido")), "tone": "neutral"},
		],
		"vision": {"mode": "night" if is_dark else "day", "is_dark": is_dark, "darkvision_m": dv_m, "torch_lit": torch_lit, "label": vis_lbl},
		"jump": {},
		"nearby": {"can_dive": false, "talk_target": String(nearby_tr[0].get("label", "")) if not nearby_tr.is_empty() else ""},
		"wheel": {"categories": []},
		"combat": {"active": bool(safe_travel.get("encounter", {}).get("combat_pending", false))},
		"sheet": {
			"abilities": member.get("abilities", {}),
			"skills": member.get("computed_skills", {}),
			"features": member.get("features", []),
			"attacks": [],
			"spells": [],
			"casting": {},
			"notes": "",
			"resources": {},
			"concentration": "",
			"conditions": member.get("conditions", []),
		},
		"inventory": {"gold": 0, "items": inv_items},
		"dialogue": {"open": false},
		"rolls": recent_rolls,
		"travel": {
			"active": true,
			"canonical_id": canon_id,
			"route_id": String(safe_travel.get("route_id", "")),
			"route_name": String(safe_travel.get("route_name", "")),
			"segment_name": String(safe_travel.get("segment_name", "")),
			"direction": String(safe_travel.get("direction", "outbound")),
			"transport": String(safe_travel.get("transport", "foot")),
			"traveled_km": float(safe_travel.get("traveled_km", 0.0)),
			"total_km": float(safe_travel.get("total_km", 1.0)),
			"progress_ratio": float(safe_travel.get("progress_ratio", 0.0)),
			"weather_es": w_es,
			"formation": safe_travel.get("formation", {}),
			"my_state": my_st,
			"boat_auto_sail": bool(safe_travel.get("boat_auto_sail", false)),
			"separation": safe_travel.get("separation", {}),
			"nearby_interactables": nearby_tr,
			"active_event": safe_travel.get("active_event", {}),
			"tide": safe_travel.get("tide", {}),
			"last_interaction_notice": String(safe_travel.get("last_interaction_notice", "")),
			"split_exit_warning": String(safe_travel.get("split_exit_warning", "")),
		},
	}

func execute_command(table: Node, actor_id: String, event: String, payload: Dictionary) -> String:
	var ui: Node = table.get("ui")
	if not is_instance_valid(ui):
		return "El escenario está cambiando"
	var tok := _actor_token(ui, actor_id)
	var cc = ui.get("combat_controller")
	match event:
		"stance":
			var kind := str(payload.get("stance", ""))
			if not is_instance_valid(tok):
				return "Ficha no disponible"
			if kind == "jump":
				if tok.has_method("_start_jump"): tok._start_jump()
				elif tok.has_method("play_action_animation"): tok.play_action_animation("jump")
			elif kind == "stand":
				if tok.has_method("stand_from_bed"): tok.stand_from_bed()
				elif tok.has_method("play_action_animation"): tok.play_action_animation("idle")
			elif kind in ["sit", "prone", "stealth"] and tok.has_method("set_stance"):
				tok.set_stance(kind)
			else:
				return "Postura desconocida"
			ui.refresh_all()
			return ""
		"jump_to":
			if not is_instance_valid(tok) or not (tok is CharacterBody3D):
				return "Ficha no disponible"
			var cb := tok as CharacterBody3D
			var jm := Targeting.jump_metrics(_actor_dict(ui, actor_id))
			var target_world := tok.global_position
			if payload.has("tap_u") and payload.has("tap_v"):
				var zoom := float(payload.get("zoom", 14.5))
				var vp := vision_profile(table, actor_id, tok)
				_ensure_pov_viewport(table)
				_position_pov_camera(ui, tok, clampf(zoom, 9.0, 26.0), vp)
				var sp := Vector2(clampf(float(payload.tap_u), 0.0, 1.0) * float(POV_W), clampf(float(payload.tap_v), 0.0, 1.0) * float(POV_H))
				var r_from := _pov_cam.project_ray_origin(sp)
				var r_dir := _pov_cam.project_ray_normal(sp)
				var q := PhysicsRayQueryParameters3D.create(r_from, r_from + r_dir * 220.0, 1, [cb.get_rid()])
				var hit := cb.get_world_3d().direct_space_state.intersect_ray(q)
				if hit.is_empty():
					return "No hay suelo en ese punto de la vista"
				target_world = hit.position as Vector3
			else:
				var dx := clampf(float(payload.get("dx", 0.0)), -1.0, 1.0)
				var dy := clampf(float(payload.get("dy", -1.0)), -1.0, 1.0)
				var dist := maxf(0.4, float(payload.get("distance", jm.standing_m)))
				var dir_xz := Vector3(dx, 0.0, dy)
				if tok.has_method("_camera_relative_dir") and Vector2(dx, dy).length_squared() > 0.001:
					dir_xz = tok.call("_camera_relative_dir", Vector2(dx, dy).normalized())
				elif dir_xz.length_squared() > 0.001:
					dir_xz = dir_xz.normalized()
				else:
					dir_xz = Vector3.FORWARD
				target_world = tok.global_position + dir_xz * dist
			var err := Targeting.start_jump_to(cb, target_world, jm, cc, actor_id)
			if not err.is_empty():
				return err
			var dist_real := Vector2(target_world.x - tok.global_position.x, target_world.z - tok.global_position.z).length()
			ui.notify_mesa("%s salta (%.1f m%s)" % [table.ACTORS.get(actor_id, actor_id), dist_real, " · carrerilla automática" if dist_real > float(jm.standing_m) + 0.08 else " · en parado"])
			ui.refresh_all()
			return ""
		"torch":
			if not is_instance_valid(tok):
				return "Ficha no disponible"
			var bridge = ui.get("inventory_bridge")
			if bridge and bridge.has_method("items_for_actor"):
				var stock: Dictionary = bridge.items_for_actor(actor_id)
				var has_torch := false
				for k in stock:
					if ItemCatalogue.item_icon_id(k, stock[k]) == "torch" and int(stock[k].get("count", 0)) > 0:
						has_torch = true; break
				if not has_torch and not bool(tok.get("is_torch_lit")):
					return "No hay antorchas en la mochila"
			if tok.has_method("set_torch_mode"):
				tok.set_torch_mode(not bool(tok.get("is_torch_lit")), true)
			ui.refresh_all()
			return ""
		"dive":
			if not is_instance_valid(tok) or not tok.has_method("toggle_dive") or not tok.toggle_dive():
				return "No puedes bucear aquí"
			ui.refresh_all()
			return ""
		"hp_delta":
			var delta := clampi(int(payload.get("delta", 0)), -50, 50)
			if delta != 0 and ui.has_method("apply_hp_delta"):
				ui.apply_hp_delta(actor_id, delta)
			return ""
		"inv_action":
			var kind := str(payload.get("kind", ""))
			var key := str(payload.get("key", ""))
			var bridge = ui.get("inventory_bridge")
			if not bridge:
				return "Mochila no disponible"
			if kind == "torch":
				return execute_command(table, actor_id, "torch", {})
			elif kind in ["take", "store"]:
				bridge.session.begin(actor_id)
				bridge.prepare(key, kind)
				bridge.finish()
				return ""
			elif kind == "use_potion":
				var stock: Dictionary = bridge.items_for_actor(actor_id)
				var item: Dictionary = stock.get(key, {})
				var hr: Array = item.get("healing_range", [])
				if hr.size() == 2 and int(item.get("count", 0)) > 0:
					var rolled := randi_range(int(hr[0]), int(hr[1]))
					item["count"] = int(item.get("count", 0)) - 1
					if int(item["count"]) <= 0:
						item["equipped"] = false
						if str(bridge.held.get(actor_id, "")) == key: bridge.held.erase(actor_id)
					if is_instance_valid(tok) and tok.has_method("play_action_animation"):
						tok.play_action_animation("interact", 0.68)
					ui.apply_hp_delta(actor_id, rolled)
					ui.notify_mesa("%s bebe %s (+%d PG)" % [table.ACTORS.get(actor_id, actor_id), str(item.get("name", "poción")), rolled])
					return ""
				return "No se puede usar ese objeto"
			return "Acción de mochila desconocida"
		"dialogue_npc":
			var life = ui.get("retreat_life")
			if not is_instance_valid(life) or not is_instance_valid(tok):
				return "Sin diálogos en esta escena"
			var nearest = null
			var best_d := 1e9
			for res in life.residents.values():
				if is_instance_valid(res) and res is Node3D and res.can_be_heard_by(tok, 2.75):
					var d: float = tok.global_position.distance_squared_to((res as Node3D).global_position)
					if d < best_d:
						best_d = d; nearest = res
			if nearest == null:
				return "Acércate a un residente para hablar"
			life.begin_conversation(nearest, tok)
			return ""
		"dialogue_party":
			var life = ui.get("retreat_life")
			if not is_instance_valid(life) or not is_instance_valid(tok):
				return "El grupo solo puede conversar en el Retiro"
			life.open_party_dialogue(tok)
			return ""
		"dialogue_choice":
			var life = ui.get("retreat_life")
			if not is_instance_valid(life) or not bool(life.call("has_open_dialogue")):
				return "No hay conversación activa"
			life.choose_topic(int(payload.get("index", -1)))
			return ""
		"dialogue_say":
			var life = ui.get("retreat_life")
			var msg := str(payload.get("text", "")).strip_edges()
			if not is_instance_valid(life) or not bool(life.call("has_open_dialogue")):
				return "No hay conversación activa"
			if msg.is_empty():
				return "Mensaje vacío"
			life._send_party_line(msg.left(180))
			return ""
		"dialogue_close":
			var life = ui.get("retreat_life")
			if is_instance_valid(life) and life.has_method("close_conversation"):
				life.close_conversation()
			return ""
		"combat_end_turn":
			if cc and cc.get("rules") and bool(cc.rules.active) and str(cc.rules.current_id()) == actor_id:
				cc.rules.next_turn(actor_id, false)
				ui.refresh_all()
				return ""
			return "No es tu turno"
		"wheel_action":
			var aid := str(payload.get("id", ""))
			var target_id := str(payload.get("target", ""))
			if aid.is_empty():
				return "Acción no especificada"
			if aid in ["jump", "stealth", "sit", "prone"]:
				return execute_command(table, actor_id, "stance", {"stance": aid})
			if aid == "torch":
				return execute_command(table, actor_id, "torch", {})
			if aid == "talk":
				var err := execute_command(table, actor_id, "dialogue_npc", {})
				if not err.is_empty():
					return execute_command(table, actor_id, "dialogue_party", {})
				return ""
			if aid == "end-turn":
				return execute_command(table, actor_id, "combat_end_turn", {})
			if aid == "end-concentration" and cc and cc.get("rules"):
				cc.rules.end_concentration(actor_id); ui.refresh_all(); return ""
			if aid == "withdraw" and cc and cc.get("rules"):
				cc.rules.request_withdraw(actor_id); ui.refresh_all(); return ""
			if aid in ["dash", "dodge", "disengage"] and cc and cc.get("rules"):
				if bool(cc.rules.active):
					if not cc.rules.basic(actor_id, aid): return str(cc.rules.last_error)
				if is_instance_valid(tok) and tok.has_method("play_action_animation"):
					tok.play_action_animation("stealth" if aid == "dodge" else "run", 0.65)
				ui.notify_mesa("%s usa %s" % [table.ACTORS.get(actor_id, actor_id), str(CombatCatalogue.BASIC.get(aid, aid))])
				ui.refresh_all()
				return ""
			# Any basic explore / tactical or character action
			if is_instance_valid(tok) and tok.has_method("play_action_animation"):
				var anim := "interact"
				var act_def: Dictionary = cc.rules.action_for(actor_id, aid) if (cc and cc.get("rules")) else {}
				var atype := str(act_def.get("animationType", ""))
				if atype in ["magicalProjectile", "fireProjectile", "spell"] or bool(act_def.get("magical", false)):
					anim = "spell"
				elif atype == "thrownWeapon":
					anim = "attack_throw"
				elif atype == "melee" or (not act_def.is_empty() and str(act_def.get("range", {}).get("kind", "")) == "melee"):
					anim = "attack"
				elif not act_def.is_empty():
					anim = "attack_arrow" if actor_id == "maria" else "attack"
				tok.play_action_animation(anim, 0.70)
			if cc and cc.get("rules"):
				var rules = cc.rules
				var act_def: Dictionary = rules.action_for(actor_id, aid)
				if not act_def.is_empty() and bool(rules.active):
					var tid := target_id if not target_id.is_empty() else actor_id
					var tgt_tok := _actor_token(ui, tid)
					var pt := tgt_tok.global_position if is_instance_valid(tgt_tok) else (tok.global_position if is_instance_valid(tok) else Vector3.ZERO)
					if not rules.declare(actor_id, aid, tid, {"point": pt}):
						return str(rules.last_error)
					ui.refresh_all()
					return ""
				var label_txt := str(act_def.get("label", CombatCatalogue.BASIC.get(aid, aid)))
				if not act_def.is_empty() or CombatCatalogue.BASIC.has(aid):
					var zone_lbl := str(ui.call("get_current_zone_display")) if ui.has_method("get_current_zone_display") else ""
					ui.dm_requests.insert(0, {
						"id": "mob_" + str(Time.get_ticks_usec()),
						"actor": table.ACTORS.get(actor_id, actor_id),
						"action": label_txt.split("·")[0].strip_edges(),
						"skill": "Móvil · " + (str(Targeting.label(act_def)) if not act_def.is_empty() else label_txt),
						"zone": zone_lbl,
					})
					ui.notify_mesa("%s: %s" % [table.ACTORS.get(actor_id, actor_id), label_txt.split("·")[0].strip_edges()])
					ui.refresh_all()
					return ""
			return "Acción desconocida"
	return "Evento desconocido"
