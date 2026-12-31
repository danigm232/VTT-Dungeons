extends Node3D

## Núcleo reutilizable de Entorno Táctico Interactivo estilo Baldur's Gate 3 / D&D 5e
## Compartido entre todos los mapas 3D de Dungeons (Cuevas de Pleamar, Pecio de la Rosa de los Vientos,
## El Retiro del Dragón, Campamentos y futuras campañas) sin acoplamiento a ninguna escena concreta.
##
## Capacidades universales (optimizadas para GPU GeForce MX350 · 2 GB VRAM, cero RigidBody3D pesados):
## 1. Props apuntables y destructibles por estados discretos (`intact` -> `damaged` -> `destroyed` / `frozen` / `felled` / `burning` / `purified` / `anchored`).
## 2. Matriz sistémica `Tipo de Daño × Etiqueta de Material` (madera de casco/cubierta, roca fracturada,
##    flora bioluminiscente sana/marchita/hostil, sacos/peligros colgantes, compost/velamen, cristales, barriles).
## 3. Química de superficies tácticas en rejilla de 1,5 m (`oil`, `fire`, `embers`, `ice`, `steam`,
##    `rubble`, `wood_debris`, `ball_bearings`, `spore_cloud`, `blight_spores`, `web_slime`, `darkness_patch`).
## 4. Lanzamiento parabólico determinista de objetos pesados o consumibles (rocas, maderos, barriles, aceite, bolas de metal).
## 5. Empujón táctico (`shove` / barrido) con detección real de caídas por desnivel/borda, inmersión en agua y choque contra props.
## 6. Rastreador de actitud ecológica/social por facción (`FactionAttitude`) y detección de daño colateral sobre PNJs protegidos.

signal prop_state_changed(prop_id: String, old_state: String, new_state: String, context: Dictionary)
signal surface_created(surface_id: String, kind: String, world_pos: Vector3, radius_m: float)
signal surface_removed(surface_id: String, kind: String)
signal projectile_landed(proj_def: Dictionary, impact_pos: Vector3)
signal shove_resolved(result: Dictionary)
signal faction_attitude_changed(faction_id: String, score: int, tier: String, reason: String)
signal vip_collateral_hit(vip_id: String, damage_type: String, source_actor: String)

const GRID_CELL_M: float = 1.5

# Callbacks inyectables por cada mapa (Pleamar, Pecio, Retiro, Campamentos)
var floor_height_fn: Callable = Callable()
var is_water_at_fn: Callable = Callable()
var water_level_fn: Callable = Callable()
var flammable_gas_fn: Callable = Callable()
var notify_fn: Callable = Callable()
var token_lookup_fn: Callable = Callable()

# Registros vivos del escenario
var props: Dictionary = {}              # prop_id -> Dictionary
var surfaces: Dictionary = {}           # surface_id -> Dictionary
var factions: Dictionary = {}           # faction_id -> { "score": int, "tier": String, "label": String }
var protected_vips: Dictionary = {}     # vip_id -> { "node": Node3D, "faction_id": String, "label": String, "radius": float }
var active_projectiles: Array[Dictionary] = []
var active_shoves: Array[Dictionary] = []
var active_falling_props: Array[Dictionary] = []

var _surfaces_root: Node3D
var _projectiles_root: Node3D
var _debris_root: Node3D
var _serial: int = 0
var _explore_tick_accum: float = 0.0
var _disc_mesh_cache: Dictionary = {}
var _surface_mat_cache: Dictionary = {}
var _rock_mesh: ArrayMesh
var _plank_mesh: BoxMesh
var _orb_tex: GradientTexture2D

func _ready() -> void:
	_surfaces_root = Node3D.new()
	_surfaces_root.name = "TacticalSurfacesRoot"
	add_child(_surfaces_root)

	_projectiles_root = Node3D.new()
	_projectiles_root.name = "TacticalProjectilesRoot"
	add_child(_projectiles_root)

	_debris_root = Node3D.new()
	_debris_root.name = "TacticalDebrisRoot"
	add_child(_debris_root)

	_init_shared_meshes()

func configure_callbacks(cfg: Dictionary) -> void:
	if cfg.has("floor_height_fn") and cfg["floor_height_fn"] is Callable:
		floor_height_fn = cfg["floor_height_fn"]
	if cfg.has("is_water_at_fn") and cfg["is_water_at_fn"] is Callable:
		is_water_at_fn = cfg["is_water_at_fn"]
	if cfg.has("water_level_fn") and cfg["water_level_fn"] is Callable:
		water_level_fn = cfg["water_level_fn"]
	if cfg.has("flammable_gas_fn") and cfg["flammable_gas_fn"] is Callable:
		flammable_gas_fn = cfg["flammable_gas_fn"]
	if cfg.has("notify_fn") and cfg["notify_fn"] is Callable:
		notify_fn = cfg["notify_fn"]
	if cfg.has("token_lookup_fn") and cfg["token_lookup_fn"] is Callable:
		token_lookup_fn = cfg["token_lookup_fn"]

# ==============================================================================
# 1. NORMALIZACIÓN UNIVERSAL DE TIPOS DE DAÑO Y ACCIONES D&D 5E
# ==============================================================================

static func normalize_damage_type(raw_type: String, action_id: String = "") -> String:
	var t := raw_type.strip_edges().to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"]]:
		t = t.replace(pair[0], pair[1])
	var aid := action_id.strip_edges().to_lower()

	if t in ["fuego", "fire"] or aid in ["burning-hands", "fire-bolt", "torch", "light-torch", "alchemist-fire"]:
		return "fire"
	if t in ["frio", "cold", "hielo", "ice"] or aid in ["ray-of-frost", "cone-of-cold", "frost"]:
		return "cold"
	if t in ["radiante", "radiant"] or aid in ["sacred-flame", "guiding-bolt", "radiant-arrows"]:
		return "radiant"
	if t in ["fuerza", "force"] or aid in ["magic-missile", "eldritch-blast"]:
		return "force"
	if t in ["rayo", "relampago", "lightning"] or aid in ["shocking-grasp", "witch-bolt", "lightning-bolt"]:
		return "lightning"
	if t in ["trueno", "thunder", "sonico"] or aid in ["thunderwave", "shatter"]:
		return "thunder"
	if t in ["acido", "acid"] or aid in ["acid-splash"]:
		return "acid"
	if t in ["veneno", "poison"]:
		return "poison"
	if t in ["cortante", "slashing"] or aid in ["handaxe", "thrown-handaxe", "longsword", "greatsword", "scimitar", "harpy-claws"]:
		return "slashing"
	if t in ["perforante", "piercing"] or aid in ["dagger", "thrown-dagger", "shortbow", "longbow", "shortsword", "rapier"]:
		return "piercing"
	if t in ["contundente", "bludgeoning"] or aid in ["mace", "unarmed", "club", "quarterstaff", "warhammer", "shove", "rock", "boulder"]:
		return "bludgeoning"
	if aid in ["healing-word", "channel-life", "lesser-restoration", "cure-wounds"]:
		return "healing"
	return "bludgeoning" if t.is_empty() else t

# ==============================================================================
# 2. REGISTRO Y MATRIZ DE PROPS DESTRUCTIBLES / INTERACTUABLES
# ==============================================================================

func register_prop(def: Dictionary) -> String:
	var pid := str(def.get("id", ""))
	if pid.is_empty():
		_serial += 1
		pid = "prop_%d" % _serial
	var entry := def.duplicate(true)
	entry["id"] = pid
	entry["title"] = str(def.get("title", pid))
	entry["material_tag"] = str(def.get("material_tag", "wood_plank"))
	entry["max_hp"] = maxi(1, int(def.get("max_hp", 10)))
	entry["hp"] = clampi(int(def.get("hp", entry["max_hp"])), 0, entry["max_hp"])
	entry["ac"] = int(def.get("ac", 11))
	entry["state"] = str(def.get("state", "intact"))
	entry["pos"] = def.get("pos", Vector3.ZERO) as Vector3
	entry["radius"] = maxf(0.45, float(def.get("radius", 1.1)))
	entry["room_id"] = str(def.get("room_id", ""))
	entry["faction_owner"] = str(def.get("faction_owner", ""))
	entry["verb"] = str(def.get("verb", _default_verb_for_material(entry["material_tag"])))
	entry["targetable"] = bool(def.get("targetable", true))
	entry["light_node"] = def.get("light_node", null)
	entry["visual_node"] = def.get("visual_node", null)
	props[pid] = entry
	return pid

static func _default_verb_for_material(mat_tag: String) -> String:
	match mat_tag:
		"fungus_healthy", "fungus_blighted":
			return "Cortar"
		"rope_rigging":
			return "Cortar"
		"chitin_sac", "hanging_hazard", "volcanic_crystal", "fractured_rock", "wood_hull", "wood_plank":
			return "Romper"
		"compost_organic", "oil_container", "explosive_barrel":
			return "Quemar"
	return "Usar"

func get_prop(prop_id: String) -> Dictionary:
	return props.get(prop_id, {})

func is_prop_active_target(prop_id: String) -> bool:
	if not props.has(prop_id):
		return false
	var p: Dictionary = props[prop_id]
	if not bool(p.get("targetable", true)):
		return false
	return str(p.get("state", "intact")) not in ["destroyed", "felled", "purified", "fallen"]

func find_nearest_prop(world_pos: Vector3, max_dist: float = 2.4, only_targetable: bool = true) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for pid in props:
		if only_targetable and not is_prop_active_target(pid):
			continue
		var p: Dictionary = props[pid]
		var pp: Vector3 = p["pos"]
		if absf(pp.y - world_pos.y) > 3.8:
			continue
		var d := Vector2(pp.x - world_pos.x, pp.z - world_pos.z).length() - float(p.get("radius", 0.8)) * 0.35
		if d < best_d:
			best_d = d
			best = p
	return best

func pick_prop_at_screen(cam: Camera3D, screen_pos: Vector2, max_px: float = 52.0) -> Dictionary:
	if not is_instance_valid(cam):
		return {}
	var best: Dictionary = {}
	var best_px := max_px
	for pid in props:
		if not is_prop_active_target(pid):
			continue
		var p: Dictionary = props[pid]
		var wp: Vector3 = (p["pos"] as Vector3) + Vector3(0.0, float(p.get("aim_height", 0.85)), 0.0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var d_px := sp.distance_to(screen_pos)
		if d_px < best_px:
			best_px = d_px
			best = p
	return best

## Resuelve el impacto de un ataque, conjuro o acción ambiental sobre un prop concreto.
func apply_damage_to_prop(prop_id: String, raw_damage_type: String, amount: int = 6, source_actor: String = "", action_id: String = "") -> Dictionary:
	if not props.has(prop_id):
		return {"ok": false, "reason": "unknown_prop"}
	var p: Dictionary = props[prop_id]
	var old_state := str(p.get("state", "intact"))
	if old_state in ["destroyed", "felled", "purified", "fallen"]:
		return {"ok": false, "reason": "already_resolved", "state": old_state}

	var dtype := normalize_damage_type(raw_damage_type, action_id)
	var mat := str(p.get("material_tag", "wood_plank"))
	var pos: Vector3 = p["pos"]
	var rad := float(p.get("radius", 1.2))
	var eff_dmg := maxi(1, amount)
	var outcome := {
		"ok": true,
		"prop_id": prop_id,
		"damage_type": dtype,
		"material_tag": mat,
		"old_state": old_state,
		"new_state": old_state,
		"surface": "",
		"message": "",
	}

	# --- REGLAS ESPECÍFICAS POR MATERIAL (REUTILIZABLES EN CUALQUIER MAPA) ---
	match mat:
		"fungus_healthy":
			if dtype == "cold":
				_set_prop_state(p, "frozen", source_actor, dtype)
				_tint_prop_visual(p, Color(0.56, 0.92, 1.0, 1.0))
				outcome["new_state"] = "frozen"
				outcome["message"] = "%s queda cristalizada por el frío (si se rompe, no soltará esporas)." % p["title"]
				_notify(outcome["message"])
				return outcome
			elif dtype == "radiant":
				spawn_surface("radiant_flash", pos, 1.65, 1, {"source": source_actor})
				outcome["surface"] = "radiant_flash"
				outcome["message"] = "%s sobrecarga su bioluminiscencia y emite un destello deslumbrante (1,5 m)." % p["title"]
				_notify(outcome["message"])
				return outcome
			elif old_state == "frozen":
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, true)
				spawn_surface("ice", pos, maxf(1.2, rad), 2, {"source": source_actor})
				outcome["new_state"] = "destroyed"
				outcome["surface"] = "ice"
				outcome["message"] = "%s congelada se hace añicos limpiamente sin liberar esporas." % p["title"]
				_penalize_owner_faction(p, -1, "destruir flora sana de la colonia", source_actor)
				_notify(outcome["message"])
				return outcome
			elif dtype in ["slashing", "piercing"]:
				_set_prop_state(p, "felled", source_actor, dtype)
				_fell_mushroom_for_cover(p)
				spawn_surface("darkness_patch", pos, maxf(1.8, rad * 1.4), 3, {"cover_ac": 2, "source": source_actor})
				outcome["new_state"] = "felled"
				outcome["surface"] = "darkness_patch"
				outcome["message"] = "%s talada limpiamente: el sombrero ofrece cobertura media (+2 CA) y crea penumbra para Sigilo." % p["title"]
				_penalize_owner_faction(p, -1, "talar setas luminosas sanas", source_actor)
				_notify(outcome["message"])
				return outcome
			elif dtype == "fire":
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, false)
				spawn_surface("embers", pos, maxf(1.5, rad * 1.2), 2, {"damage_dice": "1d4", "source": source_actor})
				outcome["new_state"] = "destroyed"
				outcome["surface"] = "embers"
				outcome["message"] = "¡%s arde y deja brasas incandescentes (1d4 fuego)!" % p["title"]
				_penalize_owner_faction(p, -2, "incendiar setas sanas de la granja", source_actor)
				_notify(outcome["message"])
				return outcome
			else: # bludgeoning / force / thunder -> reventón de esporas
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, true)
				spawn_surface("spore_cloud", pos, 3.0, 2, {"save_dc": 12, "save_ability": "CON", "source": source_actor})
				outcome["new_state"] = "destroyed"
				outcome["surface"] = "spore_cloud"
				outcome["message"] = "¡%s revienta liberando una nube densa de esporas (3 m · oculta visión · Salv. CON CD 12)!" % p["title"]
				_penalize_owner_faction(p, -1, "reventar setas sanas", source_actor)
				_notify(outcome["message"])
				return outcome

		"fungus_blighted":
			if dtype == "cold":
				_set_prop_state(p, "purified", source_actor, dtype)
				_tint_prop_visual(p, Color(0.52, 0.86, 0.96, 0.65))
				_collapse_prop_visual(p, true)
				outcome["new_state"] = "purified"
				outcome["message"] = "%s congelada y neutralizada sin esparcir la plaga." % p["title"]
				_reward_owner_faction(p, 1, "neutralizar focos de plaga limpiamente", source_actor)
				_notify(outcome["message"])
				return outcome
			elif dtype in ["radiant", "healing"]:
				_set_prop_state(p, "purified", source_actor, dtype)
				_collapse_prop_visual(p, true)
				outcome["new_state"] = "purified"
				outcome["message"] = "La energía sagrada purifica %s sin detonar esporas corruptas." % p["title"]
				_reward_owner_faction(p, 1, "purificar hongos corruptos", source_actor)
				_notify(outcome["message"])
				return outcome
			elif dtype == "fire":
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, true)
				spawn_surface("gas_explosion", pos, 2.5, 1, {"damage_dice": "1d6", "source": source_actor})
				spawn_surface("embers", pos, 1.5, 2, {"damage_dice": "1d4", "source": source_actor})
				outcome["new_state"] = "destroyed"
				outcome["surface"] = "gas_explosion"
				outcome["message"] = "¡%s estalla en una deflagración fétida al arder (2,5 m · Salv. DES CD 12 · 1d6 fuego/veneno), eliminando el foco!" % p["title"]
				_reward_owner_faction(p, 1, "incinerar un foco marchito de plaga", source_actor)
				_notify(outcome["message"])
				return outcome
			else:
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, true)
				spawn_surface("blight_spores", pos, 2.5, 2, {"save_dc": 12, "save_ability": "CON", "source": source_actor})
				outcome["new_state"] = "destroyed"
				outcome["surface"] = "blight_spores"
				outcome["message"] = "¡%s revienta en una nube de esporas negras tóxicas (2,5 m · Salv. CON CD 12)!" % p["title"]
				_notify(outcome["message"])
				return outcome

		"fungus_hostile":
			if dtype == "cold":
				_set_prop_state(p, "frozen", source_actor, dtype)
				_tint_prop_visual(p, Color(0.55, 0.90, 1.0, 1.0))
				outcome["new_state"] = "frozen"
				outcome["message"] = "%s queda escarchado y ralentizado (sin nube tóxica al ser abatido)." % p["title"]
				_notify(outcome["message"])
				return outcome
			elif dtype == "fire":
				spawn_surface("embers", pos, 1.5, 2, {"damage_dice": "1d4", "source": source_actor})
				outcome["surface"] = "embers"

		"chitin_sac", "hanging_hazard":
			_set_prop_state(p, "fallen", source_actor, dtype)
			var drop_y := _query_floor_y(pos, pos.y - 3.0)
			var land_pos := Vector3(pos.x, drop_y, pos.z)
			_animate_falling_hazard(p, land_pos)
			var surf_kind := "web_slime" if mat == "chitin_sac" else "rubble"
			spawn_surface(surf_kind, land_pos, 1.65, 3, {"damage_dice": "1d6", "source": source_actor})
			outcome["new_state"] = "fallen"
			outcome["surface"] = surf_kind
			outcome["impact_pos"] = land_pos
			outcome["message"] = "¡%s se desprende y se estrella abajo (1,5 m · Salv. DES CD 12 · 1d6 daño + terreno viscoso/escombros)!" % p["title"]
			_reward_owner_faction(p, 1, "eliminar amenazas colgantes", source_actor)
			_notify(outcome["message"])
			return outcome

		"compost_organic", "flammable_bedding":
			if dtype == "fire":
				_set_prop_state(p, "burning", source_actor, dtype)
				spawn_surface("fire", pos, maxf(1.6, rad), 3, {"damage_dice": "1d4", "source": source_actor})
				outcome["new_state"] = "burning"
				outcome["surface"] = "fire"
				outcome["message"] = "¡%s prende en llamas densas y brasas durante 3 rondas!" % p["title"]
				_notify(outcome["message"])
				return outcome
			elif dtype == "cold" and old_state == "burning":
				_set_prop_state(p, "intact", source_actor, dtype)
				spawn_surface("steam", pos, 2.2, 2, {"source": source_actor})
				outcome["new_state"] = "intact"
				outcome["surface"] = "steam"
				outcome["message"] = "El frío apaga %s levantando una cortina de vapor." % p["title"]
				_notify(outcome["message"])
				return outcome

		"explosive_barrel", "oil_container":
			if dtype in ["fire", "force", "bludgeoning", "piercing", "slashing", "lightning"]:
				_set_prop_state(p, "destroyed", source_actor, dtype)
				_collapse_prop_visual(p, true)
				if dtype in ["fire", "lightning"] or mat == "explosive_barrel":
					spawn_surface("gas_explosion", pos, 3.0, 1, {"damage_dice": "2d6", "source": source_actor})
					spawn_surface("fire", pos, 2.4, 2, {"damage_dice": "1d4", "source": source_actor})
					outcome["surface"] = "fire"
					outcome["message"] = "¡%s explota en una bola de fuego (3 m · Salv. DES CD 13 · 2d6 fuego)!" % p["title"]
				else:
					spawn_surface("oil", pos, 2.4, 4, {"source": source_actor})
					outcome["surface"] = "oil"
					outcome["message"] = "%s se rompe derramando un charco de aceite inflamable (2,4 m)." % p["title"]
				_notify(outcome["message"])
				return outcome

		"fractured_rock":
			if dtype in ["piercing", "poison", "slashing"] and amount < 12:
				outcome["message"] = "%s resiste el impacto superficial (requiere golpe contundente pesado, Fuerza o explosión)." % p["title"]
				_notify(outcome["message"])
				return outcome
			if dtype in ["bludgeoning", "force", "thunder", "acid"]:
				eff_dmg = int(ceil(float(eff_dmg) * 1.35))

		"wood_hull", "wood_plank":
			if dtype == "piercing":
				eff_dmg = maxi(1, int(floor(float(eff_dmg) * 0.5)))
			elif dtype in ["bludgeoning", "fire", "force", "thunder", "slashing"]:
				eff_dmg = int(ceil(float(eff_dmg) * 1.25))

	# --- PROGRESIÓN DE PG UNIVERSAL (`intact` -> `damaged` -> `destroyed`) ---
	var new_hp := maxi(0, int(p["hp"]) - eff_dmg)
	p["hp"] = new_hp
	var max_hp := int(p["max_hp"])
	var next_state := old_state
	if new_hp <= 0:
		next_state = "destroyed"
	elif new_hp <= int(ceil(float(max_hp) * 0.55)) and old_state == "intact":
		next_state = "damaged"

	if next_state != old_state:
		_set_prop_state(p, next_state, source_actor, dtype)
		if next_state == "damaged":
			_damage_prop_visual(p)
			outcome["message"] = "¡%s sufre daños estructurales graves (%d/%d PG)!" % [p["title"], new_hp, max_hp]
		elif next_state == "destroyed":
			_collapse_prop_visual(p, true)
			var deb_kind := "wood_debris" if mat in ["wood_hull", "wood_plank"] else "rubble"
			spawn_surface(deb_kind, pos, maxf(1.5, rad), 0, {"cover_ac": 2, "source": source_actor, "custom_wreck": p.get("custom_wreck",false)})
			outcome["surface"] = deb_kind
			outcome["message"] = "¡%s queda destrozado, dejando %s!" % [p["title"], "maderos flotantes" if deb_kind == "wood_debris" else "escombros y cobertura parcial"]
		_notify(outcome["message"])
	else:
		outcome["message"] = "%s recibe impacto (%d/%d PG)." % [p["title"], new_hp, max_hp]
		_notify(outcome["message"])

	outcome["new_state"] = next_state
	_check_vip_collateral(pos, rad, dtype, source_actor)
	return outcome

## Aplica un conjuro de área o impacto elemental sobre un punto del escenario (ej. Manos ardientes, Rayo de escarcha al agua, bola de fuego).
func apply_element_at_point(world_pos: Vector3, raw_damage_type: String, radius_m: float = 1.6, amount: int = 6, source_actor: String = "", action_id: String = "") -> Dictionary:
	var dtype := normalize_damage_type(raw_damage_type, action_id)
	var affected_props: Array[String] = []
	var created_surfaces: Array[String] = []

	# 1. ¿Ignición de gas volcánico / bodega inflamable?
	if dtype == "fire" and flammable_gas_fn.is_valid() and float(flammable_gas_fn.call(world_pos)) > 0.0:
		var sid_gas := spawn_surface("gas_explosion", world_pos, maxf(3.6, radius_m + 1.2), 1, {"damage_dice": "2d6", "save_dc": 13, "source": source_actor})
		created_surfaces.append(sid_gas)
		_notify("¡DEFLAGRACIÓN DE GAS INFLAMABLE! Las llamas prenden los vapores (radio 3,8 m · Salv. DES CD 13 · 2d6 fuego; elementales de fuego/humo resisten).")
		_check_vip_collateral(world_pos, 3.8, "fire", source_actor)

	# 2. Reacción con agua / estanques / mar (`Rayo de escarcha` -> placa de hielo; `Fuego` -> cortina de vapor)
	var over_water := is_water_at_fn.is_valid() and bool(is_water_at_fn.call(world_pos))
	if over_water:
		var wy := float(water_level_fn.call(world_pos)) if water_level_fn.is_valid() else world_pos.y
		var wpos := Vector3(world_pos.x, wy + 0.04, world_pos.z)
		if dtype == "cold":
			var sid_ice := spawn_surface("ice", wpos, maxf(1.65, radius_m), 3, {"save_dc": 12, "walkable_ice": true, "source": source_actor})
			created_surfaces.append(sid_ice)
			_notify("¡El frío mágico congela la superficie del agua creando una placa de hielo resbaladiza (Salv. DES CD 12 al cruzar rápido)!")
		elif dtype == "fire":
			var sid_stm := spawn_surface("steam", wpos, maxf(2.2, radius_m), 2, {"source": source_actor})
			created_surfaces.append(sid_stm)
			_notify("El fuego evapora el agua levantando una densa cortina de vapor que oculta la visión.")

	# 3. Química con superficies existentes (`Fuego` + `oil` -> `fire`; `Fuego` + `ice` -> `steam`; `Frío` + `fire` -> `steam`)
	var existing_ids := surfaces.keys()
	for sid in existing_ids:
		if not surfaces.has(sid):
			continue
		var s: Dictionary = surfaces[sid]
		var sp: Vector3 = s["pos"]
		var dist := Vector2(sp.x - world_pos.x, sp.z - world_pos.z).length()
		if dist > radius_m + float(s["radius"]):
			continue
		var sk := str(s["kind"])
		if dtype == "fire" and sk == "oil":
			var r_oil := float(s["radius"])
			remove_surface(sid)
			var sid_f := spawn_surface("fire", sp, r_oil, 2, {"damage_dice": "2d4", "source": source_actor})
			created_surfaces.append(sid_f)
			_notify("¡El charco de aceite prende en una llamarada intensa (2d4 fuego · 2 rondas)!")
		elif dtype == "fire" and sk == "ice":
			var r_ice := float(s["radius"])
			remove_surface(sid)
			created_surfaces.append(spawn_surface("steam", sp, r_ice, 2, {"source": source_actor}))
			_notify("El fuego derrite la placa de hielo levantando vapor denso.")
		elif dtype == "cold" and sk in ["fire", "embers"]:
			var r_f := float(s["radius"])
			remove_surface(sid)
			created_surfaces.append(spawn_surface("steam", sp, r_f, 2, {"source": source_actor}))
			_notify("El rayo helado extingue las llamas en una nube de vapor.")

	# 4. Impactar todos los props destructibles dentro del radio
	for pid in props.keys():
		if not is_prop_active_target(pid):
			continue
		var p: Dictionary = props[pid]
		var pp: Vector3 = p["pos"]
		var d := Vector2(pp.x - world_pos.x, pp.z - world_pos.z).length()
		if d <= radius_m + float(p.get("radius", 0.9)) * 0.65 and absf(pp.y - world_pos.y) <= 4.2:
			apply_damage_to_prop(pid, dtype, amount, source_actor, action_id)
			affected_props.append(pid)

	_check_vip_collateral(world_pos, radius_m, dtype, source_actor)
	return {
		"damage_type": dtype,
		"affected_props": affected_props,
		"created_surfaces": created_surfaces,
		"over_water": over_water,
	}

# ==============================================================================
# 3. SUPERFICIES TÁCTICAS HD-2D LIGERAS (MX350 · 2 GB VRAM)
# ==============================================================================

func spawn_surface(kind: String, world_pos: Vector3, radius_m: float = 1.5, duration_rounds: int = 2, meta: Dictionary = {}) -> String:
	_serial += 1
	var sid := "surf_%s_%d" % [kind, _serial]
	var snap_y := world_pos.y
	if not bool(meta.get("walkable_ice", false)) and floor_height_fn.is_valid():
		snap_y = float(floor_height_fn.call(world_pos, world_pos.y))
	var ground_y := snap_y
	if kind == "wood_debris" and water_level_fn.is_valid():
		snap_y = maxf(snap_y, float(water_level_fn.call(world_pos)))

	var root_n := Node3D.new()
	root_n.name = "Surface_" + sid
	root_n.position = Vector3(world_pos.x, snap_y + 0.045, world_pos.z)
	_surfaces_root.add_child(root_n)

	var disc := MeshInstance3D.new()
	disc.name = "SurfaceDisc"
	disc.mesh = _get_unit_disc_mesh()
	disc.scale = Vector3(radius_m, 1.0, radius_m)
	disc.material_override = _get_surface_material(kind)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(disc)

	if not meta.get("custom_wreck",false):
		_populate_surface_3d_details(root_n, kind, radius_m)
	else:
		disc.hide()

	var entry := {
		"id": sid,
		"kind": kind,
		"pos": root_n.position,
		"ground_y": ground_y,
		"radius": radius_m,
		"rounds_left": duration_rounds, # 0 = permanente en la escena
		"age_sec": 0.0,
		"node": root_n,
		"difficult": kind in ["rubble", "wood_debris", "ice", "web_slime", "ball_bearings"],
		"blocks_vision": kind in ["spore_cloud", "blight_spores", "steam"],
		"cover_ac": int(meta.get("cover_ac", 2 if kind in ["rubble", "wood_debris"] else 0)),
		"meta": meta.duplicate(true),
	}
	surfaces[sid] = entry
	surface_created.emit(sid, kind, root_n.position, radius_m)
	return sid

func remove_surface(surface_id: String) -> void:
	if not surfaces.has(surface_id):
		return
	var s: Dictionary = surfaces[surface_id]
	var kind := str(s.get("kind", ""))
	var n := s.get("node", null) as Node3D
	if is_instance_valid(n):
		n.queue_free()
	surfaces.erase(surface_id)
	surface_removed.emit(surface_id, kind)

func advance_round(rounds: int = 1) -> void:
	var to_remove: Array[String] = []
	for sid in surfaces:
		var s: Dictionary = surfaces[sid]
		var rl := int(s.get("rounds_left", 0))
		if rl > 0:
			rl -= rounds
			s["rounds_left"] = rl
			if rl <= 0:
				to_remove.append(sid)
	for sid in to_remove:
		remove_surface(sid)

func get_surfaces_at(world_pos: Vector3) -> Array[Dictionary]:
	return find_surfaces_near(world_pos, 0.0)

func find_surfaces_near(world_pos: Vector3, extra_radius: float = 0.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in surfaces:
		var s: Dictionary = surfaces[sid]
		var sp: Vector3 = s["pos"]
		if absf(sp.y - world_pos.y) <= 2.2 and Vector2(sp.x - world_pos.x, sp.z - world_pos.z).length() <= float(s["radius"]) + extra_radius:
			out.append(s)
	return out

func is_difficult_terrain_at(world_pos: Vector3) -> bool:
	for s in get_surfaces_at(world_pos):
		if bool(s.get("difficult", false)):
			return true
	return false

func get_cover_bonus_at(world_pos: Vector3) -> int:
	var best := 0
	for s in get_surfaces_at(world_pos):
		best = maxi(best, int(s.get("cover_ac", 0)))
	for pid in props:
		var p: Dictionary = props[pid]
		if str(p.get("state", "")) == "felled":
			var pp: Vector3 = p["pos"]
			if Vector2(pp.x - world_pos.x, pp.z - world_pos.z).length() <= float(p.get("radius", 1.2)) + 0.9:
				best = maxi(best, 2)
	return best

# ==============================================================================
# 4. LANZAMIENTO PARABÓLICO UNIVERSAL (ROCAS DEL PULPO, MADEROS, ACEITE, BOLAS)
# ==============================================================================

func launch_projectile(def: Dictionary) -> Dictionary:
	var start_pos: Vector3 = def.get("from", Vector3.ZERO)
	var end_pos: Vector3 = def.get("to", Vector3.ZERO)
	var kind := str(def.get("kind", "boulder")) # boulder | boat_timber | oil_flask | ball_bearings | barrel
	var dur := clampf(float(def.get("duration", 0.52)), 0.18, 1.4)
	var arc_h := maxf(1.2, float(def.get("arc_height", 2.4)))

	var pnode := _create_projectile_visual(kind)
	pnode.position = start_pos
	_projectiles_root.add_child(pnode)

	var entry := {
		"kind": kind,
		"from": start_pos,
		"to": end_pos,
		"t": 0.0,
		"duration": dur,
		"arc_height": arc_h,
		"node": pnode,
		"source_actor": str(def.get("source_actor", "")),
		"label": str(def.get("label", kind)),
		"instant": bool(def.get("instant", false)),
		"on_land_surface": str(def.get("surface", "")),
		"radius": float(def.get("radius", 1.5)),
	}
	if bool(entry["instant"]):
		_finalize_projectile_impact(entry)
	else:
		active_projectiles.append(entry)
	return entry

func _finalize_projectile_impact(entry: Dictionary) -> void:
	var pnode := entry.get("node", null) as Node3D
	if is_instance_valid(pnode):
		pnode.queue_free()
	var pos: Vector3 = entry["to"]
	var kind := str(entry["kind"])
	var src := str(entry["source_actor"])
	var rad := float(entry.get("radius", 1.5))

	match kind:
		"boulder":
			spawn_surface("rubble", pos, rad, 0, {"cover_ac": 2, "spawn_boulder_obstacle": true, "source": src})
			apply_element_at_point(pos, "bludgeoning", rad * 0.85, 10, src, "boulder")
			_notify("¡Peñasco estrellado en la zona! (Impacto contundente · Salv. DES CD 13 o 2d6+3 · deja roca de cobertura +2 CA y escombros).")
		"boat_timber":
			spawn_surface("wood_debris", pos, rad, 0, {"cover_ac": 2, "source": src})
			apply_element_at_point(pos, "bludgeoning", rad * 0.75, 8, src, "boulder")
			_notify("¡Madero pesado del bote lanzado contra el suelo! (Salv. DES CD 12 o 2d4+3 contundente · deja restos de madera).")
		"oil_flask":
			spawn_surface("oil", pos, maxf(1.65, rad), 4, {"save_dc": 11, "source": src})
			_notify("¡Frasco de aceite estrellado! Charco inflamable y resbaladizo (radio %.1f m · prende en 2d4 fuego al contacto con llamas)." % maxf(1.65, rad))
		"ball_bearings":
			spawn_surface("ball_bearings", pos, 1.5, 0, {"save_dc": 10, "source": src})
			_notify("¡1.000 bolas de metal esparcidas en casilla de 1,5 m! (Salv. DES CD 10 al cruzar a paso normal o cae Derribado).")
		"barrel":
			spawn_surface("oil", pos, 2.2, 4, {"source": src})
			_notify("¡Barril destrozado al impactar!")

	projectile_landed.emit(entry, pos)

# ==============================================================================
# 5. EMPUJÓN TÁCTICO CON DESNIVELES, CAÍDA AL AGUA Y CHOQUE AMBIENTAL
# ==============================================================================

func execute_tactical_shove(attacker: Node3D, target: Node3D, push_meters: float = 1.65, knock_prone: bool = false, instant: bool = false) -> Dictionary:
	if not is_instance_valid(target):
		return {"ok": false, "reason": "invalid_target"}
	var start_p := target.global_position
	var orig_p := attacker.global_position if is_instance_valid(attacker) else (start_p - Vector3(0.0, 0.0, 1.0))
	var dir := Vector3(start_p.x - orig_p.x, 0.0, start_p.z - orig_p.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	dir = dir.normalized()

	var dest_xz := start_p + dir * push_meters
	var hit_prop: Dictionary = {}
	# Comprobar choque intermedio contra un prop del escenario (setas gigantes, cristales tóxicos, brasas)
	for step_t in [0.5, 1.0]:
		var probe := start_p.lerp(dest_xz, step_t)
		var near_p := find_nearest_prop(probe, 1.05, true)
		if not near_p.is_empty():
			hit_prop = near_p
			dest_xz = start_p + dir * maxf(0.45, push_meters * step_t - 0.45)
			break

	var land_y := _query_floor_y(dest_xz, start_p.y)
	var fell_in_water := false
	if is_water_at_fn.is_valid() and bool(is_water_at_fn.call(Vector3(dest_xz.x, land_y, dest_xz.z))):
		var wy := float(water_level_fn.call(dest_xz)) if water_level_fn.is_valid() else 0.0
		if land_y <= wy + 0.12:
			fell_in_water = true
			land_y = wy - 0.15

	var drop_m := maxf(0.0, start_p.y - land_y)
	var fall_dice := int(floor(drop_m / 3.0))
	var final_prone := knock_prone or (drop_m >= 1.4 and not fell_in_water)
	var end_p := Vector3(dest_xz.x, land_y + (0.0 if fell_in_water else 0.06), dest_xz.z)

	var target_name := _token_label(target)
	var prop_outcome: Dictionary = {}
	if not hit_prop.is_empty():
		var src_id := _token_label(attacker)
		prop_outcome = apply_damage_to_prop(str(hit_prop["id"]), "bludgeoning", 6, src_id, "shove")

	if instant:
		_apply_shove_landing(target, end_p, final_prone, fell_in_water)
	else:
		active_shoves.append({
			"target": target,
			"start": start_p,
			"end": end_p,
			"t": 0.0,
			"duration": 0.34 if drop_m < 1.3 else 0.48,
			"peak": maxf(start_p.y, end_p.y) + (0.42 if drop_m >= 1.3 else 0.18),
			"prone": final_prone,
			"water": fell_in_water,
		})

	var msg_parts: Array[String] = ["%s es empujado %.1f m" % [target_name, push_meters]]
	if not hit_prop.is_empty():
		msg_parts.append("chocando contra %s" % str(hit_prop["title"]))
	if fell_in_water:
		msg_parts.append("¡y cae al agua!")
	elif drop_m >= 1.4:
		msg_parts.append("¡cayendo %.1f m de desnivel%s!" % [drop_m, (" · %dd6 daño de caída + Derribado" % fall_dice) if fall_dice > 0 else " + Derribado"])
	elif final_prone:
		msg_parts.append("y queda Derribado")
	var summary := " ".join(msg_parts) + "."
	_notify(summary)

	var result := {
		"ok": true,
		"target_name": target_name,
		"start_pos": start_p,
		"end_pos": end_p,
		"drop_meters": drop_m,
		"fall_d6": fall_dice,
		"fell_in_water": fell_in_water,
		"knocked_prone": final_prone,
		"collided_prop": str(hit_prop.get("id", "")),
		"prop_outcome": prop_outcome,
		"summary": summary,
	}
	shove_resolved.emit(result)
	return result

func _apply_shove_landing(target: Node3D, end_p: Vector3, make_prone: bool, in_water: bool) -> void:
	if not is_instance_valid(target):
		return
	target.global_position = end_p
	if make_prone:
		if target.has_method("set_stance"):
			target.call("set_stance", "prone")
		elif "is_prone" in target:
			target.set("is_prone", true)
		target.set_meta("tactical_prone", true)
	if in_water:
		target.set_meta("tactical_wet", true)

# ==============================================================================
# 6. ACTITUD DE FACCIONES PNJ Y DAÑO COLATERAL A PNJS PROTEGIDOS
# ==============================================================================

func register_faction(faction_id: String, label: String, initial_score: int = 0) -> void:
	factions[faction_id] = {
		"id": faction_id,
		"label": label,
		"score": clampi(initial_score, -3, 3),
		"tier": _tier_for_score(initial_score),
	}

func register_protected_vip(vip_id: String, node: Node3D, faction_id: String, label: String, radius_m: float = 1.8) -> void:
	protected_vips[vip_id] = {
		"id": vip_id,
		"node": node,
		"faction_id": faction_id,
		"label": label,
		"radius": radius_m,
	}

func adjust_faction_attitude(faction_id: String, delta: int, reason: String = "") -> Dictionary:
	if not factions.has(faction_id):
		register_faction(faction_id, faction_id, 0)
	var f: Dictionary = factions[faction_id]
	var old_score := int(f["score"])
	var new_score := clampi(old_score + delta, -3, 3)
	var new_tier := _tier_for_score(new_score)
	f["score"] = new_score
	f["tier"] = new_tier
	if new_score != old_score:
		faction_attitude_changed.emit(faction_id, new_score, new_tier, reason)
		var dir_word := "mejora" if delta > 0 else "empeora"
		_notify("Actitud de %s %s a [%s] (%+d · %s)." % [str(f["label"]), dir_word, _tier_label_es(new_tier), new_score, reason])
	return f

func get_faction_attitude(faction_id: String) -> int:
	return int(factions.get(faction_id, {}).get("score", 0))

func get_faction_tier(faction_id: String) -> String:
	return str(factions.get(faction_id, {}).get("tier", "neutral"))

static func _tier_for_score(sc: int) -> String:
	if sc <= -2:
		return "hostile"
	if sc == -1:
		return "wary"
	if sc == 0:
		return "neutral"
	if sc == 1:
		return "friendly"
	return "allied"

static func _tier_label_es(tier: String) -> String:
	match tier:
		"hostile": return "Hostil"
		"wary": return "Desconfiada / En Alerta"
		"friendly": return "Amistosa"
		"allied": return "Aliada"
	return "Neutral"

func _penalize_owner_faction(p: Dictionary, delta: int, reason: String, _src: String) -> void:
	var fid := str(p.get("faction_owner", ""))
	if not fid.is_empty():
		adjust_faction_attitude(fid, delta, reason)

func _reward_owner_faction(p: Dictionary, delta: int, reason: String, _src: String) -> void:
	var fid := str(p.get("faction_owner", ""))
	if not fid.is_empty():
		adjust_faction_attitude(fid, delta, reason)

func _check_vip_collateral(world_pos: Vector3, radius_m: float, dtype: String, source_actor: String) -> void:
	if dtype == "healing":
		return
	for vid in protected_vips:
		var v: Dictionary = protected_vips[vid]
		var vn := v.get("node", null) as Node3D
		if not is_instance_valid(vn) or not vn.is_visible_in_tree():
			continue
		var d := Vector2(vn.global_position.x - world_pos.x, vn.global_position.z - world_pos.z).length()
		if d <= radius_m + float(v.get("radius", 1.5)) * 0.5:
			vip_collateral_hit.emit(vid, dtype, source_actor)
			var fid := str(v.get("faction_id", ""))
			if not fid.is_empty():
				adjust_faction_attitude(fid, -3, "¡daño colateral sobre %s!" % str(v["label"]))

# ==============================================================================
# BUCLE DE ANIMACIÓN LIGERA (PROYECTILES, EMPUJONES Y CAÍDAS DE PROPS)
# ==============================================================================

func _process(delta: float) -> void:
	# 1. Proyectiles parabólicos
	for i in range(active_projectiles.size() - 1, -1, -1):
		var pr: Dictionary = active_projectiles[i]
		pr["t"] = float(pr["t"]) + delta / maxf(0.1, float(pr["duration"]))
		var u := clampf(float(pr["t"]), 0.0, 1.0)
		var pnode := pr.get("node", null) as Node3D
		if is_instance_valid(pnode):
			var base_p := (pr["from"] as Vector3).lerp(pr["to"] as Vector3, u)
			base_p.y += sin(u * PI) * float(pr["arc_height"])
			pnode.position = base_p
			pnode.rotate_x(delta * 5.2)
			pnode.rotate_z(delta * 3.4)
		if u >= 1.0:
			active_projectiles.remove_at(i)
			_finalize_projectile_impact(pr)

	# 2. Empujones y caídas por desnivel
	for j in range(active_shoves.size() - 1, -1, -1):
		var sh: Dictionary = active_shoves[j]
		var tok := sh.get("target", null) as Node3D
		if not is_instance_valid(tok):
			active_shoves.remove_at(j)
			continue
		sh["t"] = float(sh["t"]) + delta / maxf(0.1, float(sh["duration"]))
		var u2 := clampf(float(sh["t"]), 0.0, 1.0)
		var sp: Vector3 = sh["start"]
		var ep: Vector3 = sh["end"]
		var cur := sp.lerp(ep, u2)
		var lin_y := lerpf(sp.y, ep.y, u2)
		cur.y = lin_y + sin(u2 * PI) * maxf(0.12, float(sh["peak"]) - maxf(sp.y, ep.y))
		tok.global_position = cur
		if u2 >= 1.0:
			active_shoves.remove_at(j)
			_apply_shove_landing(tok, ep, bool(sh["prone"]), bool(sh["water"]))

	# 3. Peligros que se desprenden del techo (sacos, estalactitas, lámparas)
	for k in range(active_falling_props.size() - 1, -1, -1):
		var fp: Dictionary = active_falling_props[k]
		fp["t"] = float(fp["t"]) + delta / 0.28
		var u3 := clampf(float(fp["t"]), 0.0, 1.0)
		var vnode := fp.get("node", null) as Node3D
		if is_instance_valid(vnode):
			var ease_in := u3 * u3
			vnode.global_position = (fp["from"] as Vector3).lerp(fp["to"] as Vector3, ease_in)
			vnode.scale = (fp["orig_scale"] as Vector3) * lerpf(1.0, 0.55, ease_in)
		if u3 >= 1.0:
			if is_instance_valid(vnode):
				vnode.visible = false
			active_falling_props.remove_at(k)

	# 4. Expiración suave fuera de combate para destellos instantáneos (`gas_explosion`, `radiant_flash`)
	_explore_tick_accum += delta
	if _explore_tick_accum >= 2.2:
		_explore_tick_accum = 0.0
		var quick_expire: Array[String] = []
		for sid in surfaces:
			var s: Dictionary = surfaces[sid]
			if str(s["kind"]) in ["gas_explosion", "radiant_flash"]:
				quick_expire.append(sid)
		for qid in quick_expire:
			remove_surface(qid)

# ==============================================================================
# UTILIDADES VISUALES Y GEOMÉTRICAS PROCEDURALES (CERO COSTE DE TEXTURAS EXTRA)
# ==============================================================================

func _set_prop_state(p: Dictionary, new_state: String, source_actor: String, dtype: String) -> void:
	var old_s := str(p.get("state", "intact"))
	p["state"] = new_state
	prop_state_changed.emit(str(p["id"]), old_s, new_state, {"source_actor": source_actor, "damage_type": dtype})

func _tint_prop_visual(p: Dictionary, col: Color) -> void:
	var vn := p.get("visual_node", null) as Node3D
	if not is_instance_valid(vn):
		return
	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = col
	frost_mat.roughness = 0.22
	frost_mat.emission_enabled = true
	frost_mat.emission = Color(col.r * 0.45, col.g * 0.65, col.b * 0.85)
	frost_mat.emission_energy_multiplier = 0.65
	for ch in vn.find_children("*", "GeometryInstance3D", true, false):
		(ch as GeometryInstance3D).material_override = frost_mat
	if vn is GeometryInstance3D:
		(vn as GeometryInstance3D).material_override = frost_mat

func _damage_prop_visual(p: Dictionary) -> void:
	if p.get("custom_wreck",false): return
	var vn := p.get("visual_node", null) as Node3D
	if is_instance_valid(vn):
		vn.rotation.z += deg_to_rad(14.0)
		vn.position.y -= 0.08

func _fell_mushroom_for_cover(p: Dictionary) -> void:
	var vn := p.get("visual_node", null) as Node3D
	if is_instance_valid(vn):
		vn.rotation.z = deg_to_rad(74.0)
		vn.position.y -= 0.12
	var ln := p.get("light_node", null) as Light3D
	if is_instance_valid(ln):
		ln.light_energy *= 0.15
		ln.visible = false

func _collapse_prop_visual(p: Dictionary, hide_completely: bool) -> void:
	var vn := p.get("visual_node", null) as Node3D
	if is_instance_valid(vn):
		if hide_completely:
			vn.visible = false
		else:
			vn.scale = Vector3(vn.scale.x * 0.9, vn.scale.y * 0.22, vn.scale.z * 0.9)
	var ln := p.get("light_node", null) as Light3D
	if is_instance_valid(ln):
		ln.visible = false

func _animate_falling_hazard(p: Dictionary, land_pos: Vector3) -> void:
	var vn := p.get("visual_node", null) as Node3D
	if not is_instance_valid(vn):
		var proxy := MeshInstance3D.new()
		proxy.mesh = _rock_mesh
		proxy.scale = Vector3(0.45, 0.65, 0.45)
		proxy.global_position = p["pos"]
		_debris_root.add_child(proxy)
		vn = proxy
	active_falling_props.append({
		"node": vn,
		"from": vn.global_position,
		"to": land_pos,
		"orig_scale": vn.scale,
		"t": 0.0,
	})

func _query_floor_y(pos: Vector3, fallback_y: float) -> float:
	if floor_height_fn.is_valid():
		return float(floor_height_fn.call(pos, fallback_y))
	if is_inside_tree() and get_world_3d():
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fallback_y + 3.0, pos.z), Vector3(pos.x, fallback_y - 12.0, pos.z))
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return float(hit.position.y)
	return fallback_y

func _notify(msg: String) -> void:
	if msg.is_empty():
		return
	if notify_fn.is_valid():
		notify_fn.call(msg)

static func _token_label(tok: Node3D) -> String:
	if not is_instance_valid(tok):
		return "Criatura"
	if tok.has_meta("display_name"):
		return str(tok.get_meta("display_name")).split("(")[0].strip_edges()
	if "token_name" in tok and not str(tok.get("token_name")).is_empty():
		return str(tok.get("token_name"))
	return str(tok.name)

func _init_shared_meshes() -> void:
	# Roca irregular low-poly reutilizable (12 caras)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sm := SphereMesh.new()
	sm.radial_segments = 7
	sm.rings = 4
	sm.radius = 0.48
	sm.height = 0.78
	st.append_from(sm, 0, Transform3D.IDENTITY)
	st.generate_normals()
	_rock_mesh = st.commit()

	_plank_mesh = BoxMesh.new()
	_plank_mesh.size = Vector3(1.15, 0.11, 0.26)

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	_orb_tex = GradientTexture2D.new()
	_orb_tex.gradient = g
	_orb_tex.fill = GradientTexture2D.FILL_RADIAL
	_orb_tex.fill_from = Vector2(0.5, 0.5)
	_orb_tex.fill_to = Vector2(0.96, 0.5)
	_orb_tex.width = 48
	_orb_tex.height = 48

func _get_unit_disc_mesh() -> ArrayMesh:
	if _disc_mesh_cache.has("unit"):
		return _disc_mesh_cache["unit"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)); st.add_vertex(Vector3(cos(a0), 0.0, sin(a0)))
		st.set_uv(Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)); st.add_vertex(Vector3(cos(a1), 0.0, sin(a1)))
	var m := st.commit()
	_disc_mesh_cache["unit"] = m
	return m

func _get_surface_material(kind: String) -> ShaderMaterial:
	if _surface_mat_cache.has(kind):
		return _surface_mat_cache[kind]
	var cfg: Dictionary = {
		"oil":          {"c1": Color(0.08, 0.07, 0.10), "c2": Color(0.18, 0.14, 0.22), "em": 0.06, "alpha": 0.76, "rough": 0.08},
		"fire":         {"c1": Color(0.98, 0.38, 0.06), "c2": Color(1.00, 0.76, 0.18), "em": 1.65, "alpha": 0.82, "rough": 0.65},
		"embers":       {"c1": Color(0.32, 0.10, 0.04), "c2": Color(0.96, 0.34, 0.06), "em": 1.05, "alpha": 0.78, "rough": 0.88},
		"ice":          {"c1": Color(0.46, 0.84, 0.98), "c2": Color(0.82, 0.96, 1.00), "em": 0.25, "alpha": 0.74, "rough": 0.10},
		"steam":        {"c1": Color(0.74, 0.84, 0.90), "c2": Color(0.92, 0.97, 1.00), "em": 0.18, "alpha": 0.42, "rough": 0.95},
		"spore_cloud":  {"c1": Color(0.16, 0.88, 0.78), "c2": Color(0.74, 0.34, 0.96), "em": 0.95, "alpha": 0.48, "rough": 0.92},
		"blight_spores":{"c1": Color(0.20, 0.12, 0.26), "c2": Color(0.46, 0.56, 0.22), "em": 0.52, "alpha": 0.56, "rough": 0.94},
		"rubble":       {"c1": Color(0.20, 0.24, 0.29), "c2": Color(0.34, 0.39, 0.45), "em": 0.0,  "alpha": 0.66, "rough": 0.94},
		"wood_debris":  {"c1": Color(0.32, 0.22, 0.13), "c2": Color(0.48, 0.35, 0.22), "em": 0.0,  "alpha": 0.68, "rough": 0.88},
		"ball_bearings":{"c1": Color(0.36, 0.40, 0.46), "c2": Color(0.68, 0.74, 0.80), "em": 0.08, "alpha": 0.55, "rough": 0.26},
		"web_slime":    {"c1": Color(0.42, 0.46, 0.24), "c2": Color(0.68, 0.70, 0.38), "em": 0.22, "alpha": 0.62, "rough": 0.22},
		"darkness_patch":{"c1": Color(0.01, 0.02, 0.04),"c2": Color(0.03, 0.05, 0.08), "em": 0.0,  "alpha": 0.58, "rough": 0.98},
		"gas_explosion":{"c1": Color(1.00, 0.45, 0.08), "c2": Color(1.00, 0.88, 0.32), "em": 2.35, "alpha": 0.76, "rough": 0.60},
		"radiant_flash":{"c1": Color(1.00, 0.94, 0.62), "c2": Color(0.62, 0.98, 0.92), "em": 2.10, "alpha": 0.68, "rough": 0.50},
	}.get(kind, {"c1": Color(0.3, 0.35, 0.4), "c2": Color(0.5, 0.55, 0.6), "em": 0.1, "alpha": 0.5, "rough": 0.8})

	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform vec4 col_a : source_color = vec4(0.2, 0.3, 0.4, 1.0);
uniform vec4 col_b : source_color = vec4(0.5, 0.6, 0.7, 1.0);
uniform float emission_mul = 0.2;
uniform float base_alpha = 0.6;
uniform float rough_val = 0.8;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float n = vn(UV * 7.5 + vec2(TIME * 0.18, -TIME * 0.14)) * 0.65 + vn(UV * 15.0 - vec2(TIME * 0.25)) * 0.35;
	float edge = 1.0 - smoothstep(0.56 + (n - 0.5) * 0.28, 0.98, r);
	if (edge <= 0.02) {
		discard;
	}
	vec3 col = mix(col_a.rgb, col_b.rgb, smoothstep(0.25, 0.82, n));
	ALBEDO = col;
	EMISSION = col * emission_mul;
	ROUGHNESS = rough_val;
	ALPHA = clamp(edge * base_alpha, 0.0, 0.95);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("col_a", cfg["c1"])
	sm.set_shader_parameter("col_b", cfg["c2"])
	sm.set_shader_parameter("emission_mul", float(cfg["em"]))
	sm.set_shader_parameter("base_alpha", float(cfg["alpha"]))
	sm.set_shader_parameter("rough_val", float(cfg["rough"]))
	_surface_mat_cache[kind] = sm
	return sm

func _populate_surface_3d_details(root_n: Node3D, kind: String, radius_m: float) -> void:
	if kind == "rubble":
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.27, 0.32, 0.38)
		rmat.roughness = 0.90
		for i in range(5):
			var mi := MeshInstance3D.new()
			mi.mesh = _rock_mesh
			mi.material_override = rmat
			var a := float(i) * 1.256 + 0.3
			var rr := (0.15 if i == 0 else 0.52) * radius_m
			var sc := (0.72 if i == 0 else 0.38) * clampf(radius_m / 1.5, 0.75, 1.45)
			mi.position = Vector3(cos(a) * rr, sc * 0.22, sin(a) * rr)
			mi.rotation = Vector3(0.2 * float(i), a, -0.15 * float(i))
			mi.scale = Vector3(sc * 1.15, sc * 0.75, sc)
			root_n.add_child(mi)
	elif kind == "wood_debris":
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.42, 0.30, 0.19)
		wmat.roughness = 0.86
		for i in range(4):
			var mi := MeshInstance3D.new()
			mi.mesh = _plank_mesh
			mi.material_override = wmat
			var a := float(i) * 1.57 + 0.4
			var rr := 0.36 * radius_m
			mi.position = Vector3(cos(a) * rr, 0.04, sin(a) * rr)
			mi.rotation = Vector3(0.08 * sin(float(i)), a + 0.5, 0.10 * cos(float(i)))
			root_n.add_child(mi)
	elif kind == "ball_bearings":
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.72, 0.77, 0.84)
		bmat.metallic = 0.82
		bmat.roughness = 0.22
		var sph := SphereMesh.new()
		sph.radius = 0.045
		sph.height = 0.09
		sph.radial_segments = 6
		sph.rings = 3
		for i in range(14):
			var mi := MeshInstance3D.new()
			mi.mesh = sph
			mi.material_override = bmat
			var a := float(i) * 2.39996
			var rr := sqrt(float(i + 1) / 14.0) * radius_m * 0.78
			mi.position = Vector3(cos(a) * rr, 0.02, sin(a) * rr)
			root_n.add_child(mi)
	elif kind in ["fire", "gas_explosion"]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.54, 0.16)
		l.light_energy = 2.1 if kind == "fire" else 3.8
		l.omni_range = radius_m * 2.6
		l.position = Vector3(0.0, 0.65, 0.0)
		root_n.add_child(l)
	elif kind in ["spore_cloud", "blight_spores", "steam"]:
		var cp := CPUParticles3D.new()
		cp.amount = 18
		cp.lifetime = 2.2
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		cp.emission_sphere_radius = radius_m * 0.75
		cp.gravity = Vector3(0.0, 0.28, 0.0)
		cp.initial_velocity_min = 0.05
		cp.initial_velocity_max = 0.22
		cp.position = Vector3(0.0, 0.45, 0.0)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 0.55)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_texture = _orb_tex
		pm.albedo_color = Color(0.32, 0.96, 0.86, 0.42) if kind == "spore_cloud" else (Color(0.38, 0.46, 0.20, 0.46) if kind == "blight_spores" else Color(0.86, 0.94, 0.98, 0.36))
		pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qm.material = pm
		cp.mesh = qm
		root_n.add_child(cp)

func _create_projectile_visual(kind: String) -> Node3D:
	var mi := MeshInstance3D.new()
	match kind:
		"boat_timber":
			mi.mesh = _plank_mesh
			mi.scale = Vector3(1.25, 1.35, 1.25)
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.46, 0.33, 0.20)
			wm.roughness = 0.84
			mi.material_override = wm
		"oil_flask":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.07
			cyl.bottom_radius = 0.13
			cyl.height = 0.30
			mi.mesh = cyl
			var om := StandardMaterial3D.new()
			om.albedo_color = Color(0.76, 0.52, 0.16, 0.9)
			om.roughness = 0.18
			mi.material_override = om
		"ball_bearings":
			var sm := SphereMesh.new()
			sm.radius = 0.14
			sm.height = 0.26
			mi.mesh = sm
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.52, 0.44, 0.32)
			mi.material_override = bm
		_:
			mi.mesh = _rock_mesh
			mi.scale = Vector3(1.15, 0.95, 1.05)
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(0.30, 0.36, 0.42)
			rm.roughness = 0.88
			mi.material_override = rm
	return mi
