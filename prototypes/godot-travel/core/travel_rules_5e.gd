class_name TravelRules5e
extends RefCounted
## D&D 5e 2014 travel rules engine:
## - Pace (Fast +33% / -5 PP, Normal 100%, Slow -33% + Stealth)
## - Difficult terrain (0.5x), boat speed scaling
## - Marching order & individual activities
## - Forced march (>8h/day -> CON save DC 10 + extra hours -> +1 exhaustion on fail)
## - Short rest (1h) and Long rest (8h, 4h elf trance for Mike)
## - Mechanical illumination (Bright/Dim/Dark, Darkvision 18m, torch/lantern timer) separate from visuals
## - Dual dice mode: reproducible seeded RNG OR physical tabletop manual input

signal dice_rolled(entry: Dictionary)
signal forced_march_checked(results: Array[Dictionary])
signal rest_completed(rest_kind: String, summary: Dictionary)

const SKILL_ABILITIES := {
	"Acrobacias": "DES",
	"Arcanos": "INT",
	"Atletismo": "FUE",
	"Engaño": "CAR",
	"Historia": "INT",
	"Interpretación": "CAR",
	"Intimidación": "CAR",
	"Investigación": "INT",
	"Juego de Manos": "DES",
	"Medicina": "SAB",
	"Naturaleza": "INT",
	"Percepción": "SAB",
	"Perspicacia": "SAB",
	"Persuasión": "CAR",
	"Religión": "INT",
	"Sigilo": "DES",
	"Supervivencia": "SAB",
	"Trato con animales": "SAB",
}

const ACTOR_ALIASES := {
	"cleric": "cleric",
	"mia": "cleric",
	"mía": "cleric",
	"wizard": "wizard",
	"mike": "wizard",
	"rogue": "rogue",
	"maria": "rogue",
	"maría": "rogue",
	"trinity": "rogue",
}

var pace: int = TravelTypes.TravelPace.NORMAL
var dice_mode: int = TravelTypes.DiceMode.DIGITAL_SEEDED
var rng_seed: int = 20261201
var rng := RandomNumberGenerator.new()
var manual_dice_queue: Array[int] = []

var marching_order: Array[Dictionary] = []
var daily_march_minutes: float = 0.0
var forced_march_hours_checked: int = 0
var difficult_terrain_active: bool = false
var active_torches: int = 0
var torch_minutes_remaining: float = 0.0
var wind_spores_count: int = 0
var active_effects: Array[Dictionary] = []

func _init() -> void:
	rng.seed = rng_seed
	reset_default_party()

static func canonical_actor_id(aid: String) -> String:
	var low := aid.strip_edges().to_lower()
	return String(ACTOR_ALIASES.get(low, low))

static func ability_modifier(score: int) -> int:
	return floori(float(score - 10) / 2.0)

func _build_canonical_sheet(cid: String) -> Dictionary:
	match cid:
		"cleric":
			# PDF oficial p. 49: Mia, Cleriga Enana de las colinas nv 1 (Soldado)
			return {
				"id": "cleric",
				"table_actor_id": "mia",
				"name": "Mía",
				"role": "Clériga (Enana)",
				"slot": "vanguard",
				"activity": TravelTypes.PartyActivity.WATCH,
				"level": 1,
				"proficiency_bonus": 2,
				"abilities": {"FUE": 14, "DES": 8, "CON": 15, "INT": 10, "SAB": 16, "CAR": 12},
				"skill_proficiencies": {"Atletismo": 1, "Intimidación": 1, "Medicina": 1, "Religión": 1},
				"save_proficiencies": {"SAB": true, "CAR": true},
				"skills": {},
				"features": [
					"Enana de las colinas (+1 PG/nivel, Visión en la oscuridad 18 m)",
					"Resistencia enana (ventaja en salvaciones contra veneno)",
					"Afinidad con la roca (doble competencia Historia sobre mampostería)",
				],
				"gear": ["Cota de malla", "Escudo", "Maza", "Hacha de mano", "Antorcha"],
				"conditions": [],
				"temp_modifiers": {},
				"heavy_armor_stealth_disadv": true,
				"elven_boots_stealth_adv": false,
				"dwarven_resilience": true,
				"stonecunning": true,
				"lucky": false,
				"brave": false,
				"fey_ancestry": false,
				"darkvision_m": 18,
				"is_elf": false,
				"exhaustion": 0,
				"hp": 11,
				"max_hp": 11,
				"ac": 18,
				"hit_dice": 1,
				"hit_die_sides": 8,
			}
		"wizard":
			# PDF oficial p. 53: Mike, Mago Alto Elfo nv 1 (Erudito)
			return {
				"id": "wizard",
				"table_actor_id": "mike",
				"name": "Mike",
				"role": "Mago (Alto Elfo)",
				"slot": "center",
				"activity": TravelTypes.PartyActivity.NAVIGATE,
				"level": 1,
				"proficiency_bonus": 2,
				"abilities": {"FUE": 10, "DES": 14, "CON": 15, "INT": 16, "SAB": 12, "CAR": 8},
				"skill_proficiencies": {"Arcanos": 1, "Historia": 1, "Investigación": 1, "Percepción": 1, "Religión": 1},
				"save_proficiencies": {"INT": true, "SAB": true},
				"skills": {},
				"features": [
					"Alto elfo (Trance 4 h, competencia Percepción, Visión en la oscuridad 18 m)",
					"Linaje feérico (ventaja contra hechizado)",
					"Recuperación arcana (1/día)",
				],
				"gear": ["Espada corta", "Libro de conjuros", "Saquito de componentes", "Antorcha"],
				"conditions": [],
				"temp_modifiers": {},
				"heavy_armor_stealth_disadv": false,
				"elven_boots_stealth_adv": false,
				"dwarven_resilience": false,
				"stonecunning": false,
				"lucky": false,
				"brave": false,
				"fey_ancestry": true,
				"darkvision_m": 18,
				"is_elf": true,
				"exhaustion": 0,
				"hp": 8,
				"max_hp": 8,
				"ac": 12,
				"hit_dice": 1,
				"hit_die_sides": 6,
			}
		"rogue":
			# PDF oficial p. 57 + catalogue.json maria/Trinity, Picara Mediana piesligeros nv 1 (Criminal)
			return {
				"id": "rogue",
				"table_actor_id": "maria",
				"name": "Trinity",
				"role": "Pícara (Mediana)",
				"slot": "rearguard",
				"activity": TravelTypes.PartyActivity.STEALTH,
				"level": 1,
				"proficiency_bonus": 2,
				"abilities": {"FUE": 8, "DES": 16, "CON": 12, "INT": 13, "SAB": 10, "CAR": 16},
				"skill_proficiencies": {"Acrobacias": 1, "Engaño": 1, "Investigación": 1, "Juego de Manos": 1, "Percepción": 1, "Sigilo": 2},
				"save_proficiencies": {"DES": true, "INT": true},
				"skills": {},
				"features": [
					"Mediana piesligeros (Afortunada: repite 1 natural en d20)",
					"Valiente (ventaja contra asustado)",
					"Pericia: Sigilo y Herramientas de ladrón",
				],
				"gear": ["Armadura de cuero", "Arco corto", "2 dagas", "Herramientas de ladrón", "Antorcha"],
				"conditions": [],
				"temp_modifiers": {},
				"heavy_armor_stealth_disadv": false,
				"elven_boots_stealth_adv": false,
				"dwarven_resilience": false,
				"stonecunning": false,
				"lucky": true,
				"brave": true,
				"fey_ancestry": false,
				"darkvision_m": 0,
				"is_elf": false,
				"exhaustion": 0,
				"hp": 9,
				"max_hp": 9,
				"ac": 14,
				"hit_dice": 1,
				"hit_die_sides": 8,
			}
		_:
			return {
				"id": cid,
				"table_actor_id": cid,
				"name": cid.capitalize(),
				"role": "Aventurero",
				"slot": "center",
				"activity": TravelTypes.PartyActivity.WATCH,
				"level": 1,
				"proficiency_bonus": 2,
				"abilities": {"FUE": 10, "DES": 10, "CON": 10, "INT": 10, "SAB": 10, "CAR": 10},
				"skill_proficiencies": {},
				"save_proficiencies": {},
				"skills": {},
				"features": [],
				"gear": [],
				"conditions": [],
				"temp_modifiers": {},
				"heavy_armor_stealth_disadv": false,
				"elven_boots_stealth_adv": false,
				"dwarven_resilience": false,
				"stonecunning": false,
				"lucky": false,
				"brave": false,
				"fey_ancestry": false,
				"darkvision_m": 0,
				"is_elf": false,
				"exhaustion": 0,
				"hp": 10,
				"max_hp": 10,
				"ac": 10,
				"hit_dice": 1,
				"hit_die_sides": 8,
			}

func _recompute_member_derived(m: Dictionary) -> void:
	var lvl := maxi(1, int(m.get("level", 1)))
	m["level"] = lvl
	var prof := int(m.get("proficiency_bonus", 2 + floori(float(lvl - 1) / 4.0)))
	m["proficiency_bonus"] = prof
	var ab: Dictionary = m.get("abilities", {})
	var sp: Dictionary = m.get("skill_proficiencies", {})
	var explicit_skills: Dictionary = m.get("skills", {})
	var computed: Dictionary = {}
	for sk in SKILL_ABILITIES.keys():
		var ab_key := String(SKILL_ABILITIES[sk])
		var base := ability_modifier(int(ab.get(ab_key, 10)))
		if explicit_skills.has(sk):
			var raw_val = explicit_skills[sk]
			if raw_val is Dictionary:
				computed[sk] = int(raw_val.get("bonus", base + clampi(int(raw_val.get("proficiency_rank", 0)), 0, 2) * prof))
			else:
				computed[sk] = int(raw_val)
		else:
			var rank := clampi(int(sp.get(sk, 0)), 0, 2)
			computed[sk] = base + rank * prof
	m["computed_skills"] = computed
	# Derive gear & feature flags without hardcoding against live overrides
	var joined_features := (" ".join(PackedStringArray(m.get("features", [])))).to_lower()
	var joined_gear := (" ".join(PackedStringArray(m.get("gear", [])))).to_lower()
	if joined_gear.contains("cota de malla") or joined_gear.contains("placas") or joined_gear.contains("escamas"):
		m["heavy_armor_stealth_disadv"] = true
	if joined_gear.contains("botas élficas") or joined_gear.contains("botas elficas"):
		m["elven_boots_stealth_adv"] = true
	if joined_features.contains("afortunad") or joined_features.contains("lucky"):
		m["lucky"] = true
	if joined_features.contains("valiente") or joined_features.contains("brave"):
		m["brave"] = true
	if joined_features.contains("feéric") or joined_features.contains("feerico"):
		m["fey_ancestry"] = true
	if joined_features.contains("resistencia enana"):
		m["dwarven_resilience"] = true
	if joined_features.contains("afinidad con la roca") or joined_features.contains("stonecunning"):
		m["stonecunning"] = true
	if joined_features.contains("trance"):
		m["is_elf"] = true
	if joined_features.contains("visión en la oscuridad") or joined_features.contains("vision en la oscuridad"):
		m["darkvision_m"] = maxi(18, int(m.get("darkvision_m", 18)))
	# Sync legacy convenience fields cleanly from real abilities/skills
	m["con_mod"] = ability_modifier(int(ab.get("CON", 10)))
	m["stealth_mod"] = int(computed.get("Sigilo", 0))
	m["nature_mod"] = int(computed.get("Naturaleza", 0))
	m["athletics_mod"] = int(computed.get("Atletismo", 0))
	m["survival_mod"] = int(computed.get("Supervivencia", 0))
	m["passive_perception"] = 10 + int(computed.get("Percepción", 0))

func reset_default_party() -> void:
	marching_order.clear()
	for cid in ["cleric", "wizard", "rogue"]:
		var m := _build_canonical_sheet(cid)
		_recompute_member_derived(m)
		marching_order.append(m)

func set_seed(new_seed: int) -> void:
	rng_seed = new_seed
	rng.seed = new_seed

func sync_from_table_actors(actors: Array) -> void:
	if actors.is_empty():
		return
	var seen_ids := {}
	var synced: Array[Dictionary] = []
	for a in actors:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = a
		var raw_id := String(d.get("id", d.get("token_id", ""))).to_lower()
		var cid := canonical_actor_id(raw_id)
		if cid.is_empty() or seen_ids.has(cid):
			continue
		seen_ids[cid] = true
		var existing := _find_member(cid)
		if existing.is_empty():
			existing = _build_canonical_sheet(cid)
		if not raw_id.is_empty():
			existing["table_actor_id"] = raw_id
		existing["name"] = String(d.get("name", existing["name"]))
		existing["hp"] = int(d.get("hp", existing["hp"]))
		existing["max_hp"] = int(d.get("hp_max", d.get("max_hp", existing["max_hp"])))
		if d.has("ac"):
			existing["ac"] = int(d["ac"])
		if d.has("level"):
			existing["level"] = int(d["level"])
		if d.has("proficiency_bonus"):
			existing["proficiency_bonus"] = int(d["proficiency_bonus"])
		if d.has("abilities") and typeof(d["abilities"]) == TYPE_DICTIONARY:
			var ab: Dictionary = existing.get("abilities", {}).duplicate()
			for k in (d["abilities"] as Dictionary).keys():
				ab[String(k)] = int(d["abilities"][k])
			existing["abilities"] = ab
		if d.has("skill_proficiencies") and typeof(d["skill_proficiencies"]) == TYPE_DICTIONARY:
			existing["skill_proficiencies"] = (d["skill_proficiencies"] as Dictionary).duplicate(true)
		if d.has("skills") and typeof(d["skills"]) == TYPE_DICTIONARY:
			existing["skills"] = (d["skills"] as Dictionary).duplicate(true)
		if d.has("features") and typeof(d["features"]) == TYPE_ARRAY:
			existing["features"] = (d["features"] as Array).duplicate(true)
		if d.has("gear") and typeof(d["gear"]) == TYPE_ARRAY:
			existing["gear"] = (d["gear"] as Array).duplicate(true)
		if d.has("conditions") and typeof(d["conditions"]) == TYPE_ARRAY:
			existing["conditions"] = (d["conditions"] as Array).duplicate(true)
		if d.has("exhaustion"):
			existing["exhaustion"] = clampi(int(d["exhaustion"]), 0, 6)
		if d.has("hit_dice"):
			existing["hit_dice"] = int(d["hit_dice"])
		_recompute_member_derived(existing)
		synced.append(existing)
	if not synced.is_empty():
		marching_order = synced

func sync_order_from_formation(formation: TravelFormation) -> void:
	if formation == null:
		return
	var active := formation.get_active_participants()
	if active.is_empty():
		return
	var next_order: Array[Dictionary] = []
	for p in active:
		var cid := canonical_actor_id(String(p.get("id", "")))
		var existing := _find_member(cid)
		if existing.is_empty():
			existing = _build_canonical_sheet(cid)
		existing["id"] = cid
		existing["table_actor_id"] = String(p.get("table_actor_id", existing.get("table_actor_id", cid)))
		existing["name"] = String(p.get("name", existing.get("name", cid.capitalize())))
		existing["role"] = String(p.get("role", existing.get("role", "Aventurero")))
		existing["control_kind"] = String(p.get("control_kind", existing.get("control_kind", "player")))
		existing["owner_seat_id"] = String(p.get("owner_seat_id", ""))
		existing["sprite_id"] = String(p.get("sprite_id", cid))
		existing["slot"] = String(p.get("slot_key", "center"))
		existing["slot_label"] = String(p.get("slot_label", "Centro"))
		existing["slot_index"] = int(p.get("slot_index", next_order.size()))
		existing["boat_seat"] = String(p.get("boat_seat", "lookout"))
		if p.has("activity"):
			existing["activity"] = int(p["activity"])
		_recompute_member_derived(existing)
		next_order.append(existing)
	marching_order = next_order

func get_member_speed_multiplier(actor_id: String, transport_mode: int, weather_kind: int, difficult_terrain: bool = false) -> float:
	var base := get_effective_speed_multiplier(transport_mode, weather_kind, difficult_terrain)
	var m := _find_member(actor_id)
	if m.is_empty():
		return base
	var exh := int(m.get("exhaustion", 0))
	if exh >= 5:
		return 0.0
	if exh >= 2:
		base *= 0.5
	var conds: Array = m.get("conditions", [])
	for raw_c in conds:
		var c := String(raw_c).to_lower()
		if c in ["restrained", "apresado", "grappled", "agarrado", "paralyzed", "paralizado", "unconscious", "inconsciente"]:
			return 0.0
		if c in ["prone", "tumbado"]:
			base *= 0.5
	return base

func compute_formation_tactical_context(actor_positions: Dictionary, direction: int, light_level: int) -> Dictionary:
	# Derives genuine D&D 5e situational roles from actual positions & marching order without inventing arbitrary bonuses.
	var sign_dir := -1.0 if direction == TravelTypes.Direction.RETURN else 1.0
	var front_id := ""
	var front_score := -INF
	var rear_id := ""
	var rear_score := INF
	var min_x := INF
	var max_x := -INF
	var best_pp := 0
	var best_pp_actor := ""
	for m in marching_order:
		var mid := String(m["id"])
		var wx := float(actor_positions.get(mid, 0.0))
		min_x = minf(min_x, wx)
		max_x = maxf(max_x, wx)
		var score := wx * sign_dir
		if score > front_score:
			front_score = score
			front_id = mid
		if score < rear_score:
			rear_score = score
			rear_id = mid
		var pp := get_effective_passive_perception(mid, light_level)
		if pp > best_pp:
			best_pp = pp
			best_pp_actor = mid
	var spread_px := 0.0 if (min_x == INF or max_x == -INF) else maxf(0.0, max_x - min_x)
	return {
		"vanguard_actual_id": front_id,
		"rearguard_actual_id": rear_id,
		"vanguard_planned_id": String(marching_order[0]["id"]) if not marching_order.is_empty() else "",
		"rearguard_planned_id": String(marching_order[marching_order.size() - 1]["id"]) if not marching_order.is_empty() else "",
		"spread_px": spread_px,
		"best_passive_perception": best_pp,
		"best_pp_actor_id": best_pp_actor,
		"vanguard_pp": get_effective_passive_perception(front_id, light_level) if not front_id.is_empty() else 10,
		"rearguard_pp": get_effective_passive_perception(rear_id, light_level) if not rear_id.is_empty() else 10,
	}

func _find_member(aid: String) -> Dictionary:
	var cid := canonical_actor_id(aid)
	for m in marching_order:
		if String(m.get("id", "")) == cid or String(m.get("table_actor_id", "")).to_lower() == aid.to_lower():
			return m.duplicate(true)
	return {}

func _member_index(aid: String) -> int:
	var cid := canonical_actor_id(aid)
	for i in range(marching_order.size()):
		var m := marching_order[i]
		if String(m.get("id", "")) == cid or String(m.get("table_actor_id", "")).to_lower() == aid.to_lower():
			return i
	return -1

func set_member_activity(member_id: String, activity: int) -> void:
	var idx := _member_index(member_id)
	if idx >= 0:
		marching_order[idx]["activity"] = activity

func move_member_slot(member_id: String, target_index: int) -> void:
	var idx := _member_index(member_id)
	if idx < 0:
		return
	var item := marching_order[idx]
	marching_order.remove_at(idx)
	var clamped_idx := clampi(target_index, 0, marching_order.size())
	marching_order.insert(clamped_idx, item)
	var slots := ["vanguard", "center", "rearguard"]
	for i in range(marching_order.size()):
		marching_order[i]["slot"] = slots[mini(i, slots.size() - 1)]

func get_effective_speed_multiplier(transport: int, weather: int, tide_difficult: bool = false) -> float:
	var mult := TravelTypes.weather_speed_multiplier(weather, transport)
	if transport == TravelTypes.TransportMode.FOOT:
		mult *= TravelTypes.pace_speed_multiplier(pace)
	else:
		var rowers := count_activity(TravelTypes.PartyActivity.ROW)
		if rowers >= 2:
			mult *= 1.1
		elif rowers == 0 and pace == TravelTypes.TravelPace.SLOW:
			mult *= 0.8
	if difficult_terrain_active or tide_difficult:
		mult *= 0.5
	if get_max_party_exhaustion() >= 2:
		mult *= 0.5
	if get_max_party_exhaustion() >= 5:
		mult = 0.05
	return clampf(mult, 0.05, 2.0)

func count_activity(activity: int) -> int:
	var count := 0
	for m in marching_order:
		if int(m.get("activity", -1)) == activity:
			count += 1
	return count

func get_max_party_exhaustion() -> int:
	var mx := 0
	for m in marching_order:
		mx = maxi(mx, int(m.get("exhaustion", 0)))
	return mx

func can_group_stealth() -> bool:
	return pace == TravelTypes.TravelPace.SLOW

func add_condition(member_id: String, cond: String) -> void:
	var idx := _member_index(member_id)
	if idx < 0:
		return
	var arr: Array = marching_order[idx].get("conditions", [])
	if cond not in arr:
		arr.append(cond)
		marching_order[idx]["conditions"] = arr

func remove_condition(member_id: String, cond: String) -> void:
	var idx := _member_index(member_id)
	if idx < 0:
		return
	var arr: Array = marching_order[idx].get("conditions", [])
	arr.erase(cond)
	marching_order[idx]["conditions"] = arr

func add_active_effect(effect: Dictionary) -> void:
	var e := effect.duplicate(true)
	if not e.has("duration_minutes"):
		e["duration_minutes"] = 60.0
	active_effects.append(e)

func can_see_in_light(member_id: String, light_level: int) -> bool:
	var m := _find_member(member_id)
	if m.is_empty():
		return light_level != TravelTypes.LightLevel.DARK
	if "blinded" in m.get("conditions", []):
		return false
	if light_level == TravelTypes.LightLevel.DARK and int(m.get("darkvision_m", 0)) <= 0:
		return false
	return true

func get_skill_bonus(member_id: String, skill_name: String, context: Dictionary = {}) -> int:
	var m := _find_member(member_id)
	if m.is_empty():
		return 0
	var computed: Dictionary = m.get("computed_skills", {})
	var bonus := int(computed.get(skill_name, 0))
	if skill_name == "Historia" and String(context.get("tag", "")) == "stone" and bool(m.get("stonecunning", false)):
		var int_mod := ability_modifier(int(m.get("abilities", {}).get("INT", 10)))
		var prof := int(m.get("proficiency_bonus", 2))
		bonus = maxi(bonus, int_mod + prof * 2)
	var tm: Dictionary = m.get("temp_modifiers", {})
	bonus += int(tm.get(skill_name, 0)) + int(tm.get("all_checks", 0))
	for eff in active_effects:
		var target := canonical_actor_id(String(eff.get("actor_id", "party")))
		if target == "party" or target == String(m.get("id", "")):
			bonus += int(eff.get("skill_bonus", 0))
			if String(eff.get("skill_name", "")) == skill_name:
				bonus += int(eff.get("specific_bonus", 0))
	return bonus

func get_effective_passive_perception(member_id: String, light_level: int) -> int:
	var m := _find_member(member_id)
	if m.is_empty():
		return 10
	var pp := 10 + get_skill_bonus(member_id, "Percepción")
	pp += TravelTypes.pace_passive_perception_modifier(pace)
	var dv := int(m.get("darkvision_m", 0))
	if light_level == TravelTypes.LightLevel.DIM:
		if dv <= 0:
			pp -= 5
	elif light_level == TravelTypes.LightLevel.DARK:
		# PHB p.185: Darkvision sees darkness within 18m as dim light (-5 PP sight); 0m darkvision is blinded for sight checks (-5 PP)
		pp -= 5
	if int(m.get("exhaustion", 0)) >= 1 or "poisoned" in m.get("conditions", []) or "frightened" in m.get("conditions", []) or "blinded" in m.get("conditions", []):
		pp -= 5
	pp += int(m.get("temp_modifiers", {}).get("passive_perception", 0))
	return pp

func get_mechanical_light_level(clock: TravelClock, seg: TravelSegment) -> int:
	if active_torches > 0 and torch_minutes_remaining > 0.0:
		return TravelTypes.LightLevel.BRIGHT
	if seg != null and seg.lighting_profile == "cave_dark" and clock.is_night_or_dusk():
		return TravelTypes.LightLevel.DARK
	var phase := clock.get_day_phase()
	if phase == TravelTypes.DayPhase.NIGHT:
		return TravelTypes.LightLevel.DARK
	if phase in [TravelTypes.DayPhase.DAWN, TravelTypes.DayPhase.DUSK]:
		return TravelTypes.LightLevel.DIM
	return TravelTypes.LightLevel.BRIGHT

func light_torch(count: int = 1, duration_min: float = 60.0) -> void:
	active_torches = maxi(1, count)
	torch_minutes_remaining = duration_min

func extinguish_torches() -> void:
	active_torches = 0
	torch_minutes_remaining = 0.0

func push_physical_die(value: int) -> void:
	manual_dice_queue.append(clampi(value, 1, 20))

func _draw_single_d20(physical_override: int = -1) -> Dictionary:
	if physical_override >= 1 and physical_override <= 20:
		return {"raw": physical_override, "source": "physical_manual"}
	if dice_mode == TravelTypes.DiceMode.PHYSICAL_MANUAL and not manual_dice_queue.is_empty():
		return {"raw": manual_dice_queue.pop_front(), "source": "physical_manual"}
	return {"raw": rng.randi_range(1, 20), "source": "digital"}

func roll_d20(modifier: int = 0, label: String = "Chequeo", dc: int = 0, physical_override: int = -1) -> Dictionary:
	var pick := _draw_single_d20(physical_override)
	var raw := int(pick["raw"])
	var total := raw + modifier
	var entry := {
		"actor_id": "",
		"actor_name": "",
		"label": label,
		"raw": raw,
		"raw_rolls": [raw],
		"lucky_rerolled": false,
		"adv_state": 0,
		"adv_reasons": [],
		"disadv_reasons": [],
		"modifier": modifier,
		"total": total,
		"dc": dc,
		"success": (total >= dc) if dc > 0 else true,
		"crit": raw == 20,
		"fumble": raw == 1,
		"source": String(pick["source"]),
	}
	dice_rolled.emit(entry)
	return entry

func roll_skill_check(member_id: String, skill_name: String, label: String = "", dc: int = 0, adv_mode: int = 0, physical_override: int = -1, context: Dictionary = {}) -> Dictionary:
	var m := _find_member(member_id)
	if m.is_empty():
		return roll_d20(0, label if not label.is_empty() else skill_name, dc, physical_override)
	var mod := get_skill_bonus(member_id, skill_name, context)
	var adv_reasons: Array[String] = []
	var disadv_reasons: Array[String] = []
	if adv_mode > 0:
		adv_reasons.append("Situacional / Ayuda")
	elif adv_mode < 0:
		disadv_reasons.append("Situacional")
	if skill_name == "Sigilo":
		if bool(m.get("heavy_armor_stealth_disadv", false)):
			disadv_reasons.append("Armadura pesada")
		if bool(m.get("elven_boots_stealth_adv", false)):
			adv_reasons.append("Botas élficas")
	var conds: Array = m.get("conditions", [])
	if int(m.get("exhaustion", 0)) >= 1:
		disadv_reasons.append("Agotamiento %d" % int(m.get("exhaustion", 0)))
	if "poisoned" in conds:
		disadv_reasons.append("Envenenado")
	if "frightened" in conds:
		disadv_reasons.append("Asustado")
	if skill_name == "Percepción" and ("blinded" in conds or (context.has("light_level") and not can_see_in_light(member_id, int(context["light_level"])))):
		disadv_reasons.append("Visión obstruida")
	for eff in active_effects:
		var target := canonical_actor_id(String(eff.get("actor_id", "party")))
		if target == "party" or target == String(m.get("id", "")):
			if bool(eff.get("advantage", false)):
				adv_reasons.append(String(eff.get("label", "Efecto")))
			if bool(eff.get("disadvantage", false)):
				disadv_reasons.append(String(eff.get("label", "Efecto")))
	return _execute_member_d20(m, label if not label.is_empty() else ("%s (%s)" % [m["name"], skill_name]), skill_name, mod, dc, adv_reasons, disadv_reasons, physical_override)

func roll_saving_throw(member_id: String, ability_key: String, label: String = "", dc: int = 0, adv_mode: int = 0, physical_override: int = -1, context: Dictionary = {}) -> Dictionary:
	var m := _find_member(member_id)
	if m.is_empty():
		return roll_d20(0, label if not label.is_empty() else ability_key, dc, physical_override)
	var ab := ability_modifier(int(m.get("abilities", {}).get(ability_key, 10)))
	var prof := int(m.get("proficiency_bonus", 2)) if bool(m.get("save_proficiencies", {}).get(ability_key, false)) else 0
	var mod := ab + prof + int(m.get("temp_modifiers", {}).get("save_" + ability_key, 0))
	var adv_reasons: Array[String] = []
	var disadv_reasons: Array[String] = []
	if adv_mode > 0:
		adv_reasons.append("Situacional")
	elif adv_mode < 0:
		disadv_reasons.append("Situacional")
	var save_kind := String(context.get("save_type", ""))
	if save_kind == "poison" and bool(m.get("dwarven_resilience", false)):
		adv_reasons.append("Resistencia enana")
	if save_kind == "frightened" and bool(m.get("brave", false)):
		adv_reasons.append("Valiente (Mediana)")
	if save_kind == "charmed" and bool(m.get("fey_ancestry", false)):
		adv_reasons.append("Linaje feérico")
	if int(m.get("exhaustion", 0)) >= 3:
		disadv_reasons.append("Agotamiento >=3")
	return _execute_member_d20(m, label if not label.is_empty() else ("%s Salv. %s" % [m["name"], ability_key]), "Salv. " + ability_key, mod, dc, adv_reasons, disadv_reasons, physical_override)

func _execute_member_d20(m: Dictionary, label: String, skill_label: String, mod: int, dc: int, adv_reasons: Array[String], disadv_reasons: Array[String], physical_override: int) -> Dictionary:
	var net_adv := 0
	if not adv_reasons.is_empty() and disadv_reasons.is_empty():
		net_adv = 1
	elif adv_reasons.is_empty() and not disadv_reasons.is_empty():
		net_adv = -1
	var p1 := _draw_single_d20(physical_override)
	var raw_rolls: Array[int] = [int(p1["raw"])]
	var used_source := String(p1["source"])
	if net_adv != 0:
		var p2 := _draw_single_d20(-1)
		raw_rolls.append(int(p2["raw"]))
	var lucky_rerolled := false
	if bool(m.get("lucky", false)):
		for ri in range(raw_rolls.size()):
			if raw_rolls[ri] == 1 and used_source != "physical_manual":
				raw_rolls[ri] = rng.randi_range(1, 20)
				lucky_rerolled = true
	var chosen: int = raw_rolls[0]
	if raw_rolls.size() > 1:
		chosen = maxi(raw_rolls[0], raw_rolls[1]) if net_adv > 0 else mini(raw_rolls[0], raw_rolls[1])
	var total: int = chosen + mod
	var entry := {
		"actor_id": String(m.get("id", "")),
		"actor_name": String(m.get("name", "")),
		"skill": skill_label,
		"label": label,
		"raw": chosen,
		"raw_rolls": raw_rolls,
		"lucky_rerolled": lucky_rerolled,
		"adv_state": net_adv,
		"adv_reasons": adv_reasons.duplicate(),
		"disadv_reasons": disadv_reasons.duplicate(),
		"modifier": mod,
		"total": total,
		"dc": dc,
		"success": (total >= dc) if dc > 0 else true,
		"crit": chosen == 20,
		"fumble": chosen == 1,
		"source": used_source,
	}
	dice_rolled.emit(entry)
	return entry

func tick_travel_minutes(minutes: float) -> Array[Dictionary]:
	if minutes <= 0.0:
		return []
	if active_torches > 0:
		torch_minutes_remaining = maxf(0.0, torch_minutes_remaining - minutes)
		if torch_minutes_remaining <= 0.0:
			active_torches = 0
	for i in range(active_effects.size() - 1, -1, -1):
		var rem := float(active_effects[i].get("duration_minutes", 0.0)) - minutes
		if rem <= 0.0:
			active_effects.remove_at(i)
		else:
			active_effects[i]["duration_minutes"] = rem
	daily_march_minutes += minutes
	var safe_mins := TravelTypes.FORCED_MARCH_SAFE_HOURS * 60.0
	if daily_march_minutes <= safe_mins:
		return []
	var extra_hours := int(floor((daily_march_minutes - safe_mins) / 60.0)) + 1
	var triggered_results: Array[Dictionary] = []
	while forced_march_hours_checked < extra_hours:
		forced_march_hours_checked += 1
		var dc := 10 + forced_march_hours_checked
		for m in marching_order:
			var roll := roll_saving_throw(String(m["id"]), "CON", "Marcha forzada (%s, +%dh)" % [m["name"], forced_march_hours_checked], dc)
			if not roll["success"]:
				m["exhaustion"] = mini(6, int(m.get("exhaustion", 0)) + 1)
			roll["member_id"] = m["id"]
			roll["member_name"] = m["name"]
			roll["exhaustion"] = m["exhaustion"]
			triggered_results.append(roll)
		forced_march_checked.emit(triggered_results)
	return triggered_results

func perform_short_rest(clock: TravelClock) -> Dictionary:
	clock.advance_game_minutes(TravelTypes.SHORT_REST_MINUTES)
	tick_passive_minutes(TravelTypes.SHORT_REST_MINUTES)
	var healed: Array[Dictionary] = []
	for m in marching_order:
		var hd := int(m.get("hit_dice", 0))
		var before := int(m.get("hp", 0))
		var mx := int(m.get("max_hp", 10))
		if hd > 0 and before < mx:
			var die_sides := int(m.get("hit_die_sides", 8))
			var die := rng.randi_range(1, die_sides) + int(m.get("con_mod", 0))
			var gain := maxi(1, die)
			m["hp"] = mini(mx, before + gain)
			m["hit_dice"] = hd - 1
			healed.append({"id": m["id"], "name": m["name"], "hp_after": m["hp"], "max_hp": mx})
	var summary := {
		"rest_kind": "short",
		"duration_minutes": TravelTypes.SHORT_REST_MINUTES,
		"healed": healed,
		"time": clock.get_time_hhmm(),
	}
	rest_completed.emit("short", summary)
	return summary

func perform_long_rest(clock: TravelClock) -> Dictionary:
	clock.advance_game_minutes(TravelTypes.LONG_REST_MINUTES)
	tick_passive_minutes(TravelTypes.LONG_REST_MINUTES)
	daily_march_minutes = 0.0
	forced_march_hours_checked = 0
	var rested: Array[Dictionary] = []
	for m in marching_order:
		m["hp"] = int(m.get("max_hp", 10))
		m["hit_dice"] = maxi(1, int(m.get("hit_dice", 1)))
		m["exhaustion"] = maxi(0, int(m.get("exhaustion", 0)) - 1)
		rested.append({
			"id": m["id"],
			"name": m["name"],
			"hp": m["hp"],
			"exhaustion": m["exhaustion"],
			"trance_hours": 4 if bool(m.get("is_elf", false)) else 8,
		})
	var summary := {
		"rest_kind": "long",
		"duration_minutes": TravelTypes.LONG_REST_MINUTES,
		"elf_trance_note": "Mike completa su Trance élfico en 4 h y puede cubrir guardia adicional.",
		"members": rested,
		"time": clock.get_time_hhmm(),
		"day_count": clock.day_count,
	}
	rest_completed.emit("long", summary)
	return summary

func tick_passive_minutes(minutes: float) -> void:
	if minutes <= 0.0:
		return
	if active_torches > 0:
		torch_minutes_remaining = maxf(0.0, torch_minutes_remaining - minutes)
		if torch_minutes_remaining <= 0.0:
			active_torches = 0
	for i in range(active_effects.size() - 1, -1, -1):
		var rem := float(active_effects[i].get("duration_minutes", 0.0)) - minutes
		if rem <= 0.0:
			active_effects.remove_at(i)
		else:
			active_effects[i]["duration_minutes"] = rem

func apply_hot_springs_bath(actor_id: String = "") -> Dictionary:
	var affected: Array[Dictionary] = []
	var cid := canonical_actor_id(actor_id) if not actor_id.is_empty() else ""
	for m in marching_order:
		if not cid.is_empty() and String(m["id"]) != cid:
			continue
		var die_sides := int(m.get("hit_die_sides", 8))
		var die := rng.randi_range(1, die_sides) + int(m.get("con_mod", 0))
		var gain := maxi(1, die)
		m["hp"] = mini(int(m.get("max_hp", 10)), int(m.get("hp", 0)) + gain)
		affected.append({"id": m["id"], "name": m["name"], "gain": gain, "hp": m["hp"], "max_hp": m["max_hp"]})
	return {"bath_healed": affected}

func to_dict() -> Dictionary:
	return {
		"pace": pace,
		"dice_mode": dice_mode,
		"rng_seed": rng_seed,
		"rng_state": rng.state,
		"marching_order": marching_order.duplicate(true),
		"daily_march_minutes": daily_march_minutes,
		"forced_march_hours_checked": forced_march_hours_checked,
		"difficult_terrain_active": difficult_terrain_active,
		"active_torches": active_torches,
		"torch_minutes_remaining": torch_minutes_remaining,
		"wind_spores_count": wind_spores_count,
		"active_effects": active_effects.duplicate(true),
		"manual_dice_queue": manual_dice_queue.duplicate(),
	}

func apply_dict(data: Dictionary) -> void:
	pace = int(data.get("pace", pace))
	dice_mode = int(data.get("dice_mode", dice_mode))
	rng_seed = int(data.get("rng_seed", rng_seed))
	rng.seed = rng_seed
	if data.has("rng_state"):
		rng.state = int(data["rng_state"])
	if data.has("marching_order") and typeof(data["marching_order"]) == TYPE_ARRAY:
		var seen := {}
		marching_order.clear()
		for m in data["marching_order"]:
			if typeof(m) == TYPE_DICTIONARY:
				var copy := (m as Dictionary).duplicate(true)
				var cid := canonical_actor_id(String(copy.get("id", "")))
				if not cid.is_empty() and not seen.has(cid):
					seen[cid] = true
					copy["id"] = cid
					_recompute_member_derived(copy)
					marching_order.append(copy)
	daily_march_minutes = float(data.get("daily_march_minutes", 0.0))
	forced_march_hours_checked = int(data.get("forced_march_hours_checked", 0))
	difficult_terrain_active = bool(data.get("difficult_terrain_active", false))
	active_torches = int(data.get("active_torches", 0))
	torch_minutes_remaining = float(data.get("torch_minutes_remaining", 0.0))
	wind_spores_count = int(data.get("wind_spores_count", 0))
	active_effects.clear()
	for eff in data.get("active_effects", []):
		if typeof(eff) == TYPE_DICTIONARY:
			active_effects.append((eff as Dictionary).duplicate(true))
	manual_dice_queue.clear()
	for d in data.get("manual_dice_queue", []):
		manual_dice_queue.append(clampi(int(d), 1, 20))
