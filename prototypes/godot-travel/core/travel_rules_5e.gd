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

func _init() -> void:
	rng.seed = rng_seed
	reset_default_party()

func reset_default_party() -> void:
	marching_order = [
		{
			"id": "cleric",
			"name": "Mia",
			"role": "Clériga (Enana)",
			"slot": "vanguard",
			"activity": TravelTypes.PartyActivity.WATCH,
			"con_mod": 2,
			"passive_perception": 13,
			"stealth_mod": -1,
			"nature_mod": 0,
			"athletics_mod": 2,
			"survival_mod": 3,
			"darkvision_m": 18,
			"is_elf": false,
			"exhaustion": 0,
			"hp": 11,
			"max_hp": 11,
			"hit_dice": 1,
		},
		{
			"id": "wizard",
			"name": "Mike",
			"role": "Mago (Alto Elfo)",
			"slot": "center",
			"activity": TravelTypes.PartyActivity.NAVIGATE,
			"con_mod": 1,
			"passive_perception": 13,
			"stealth_mod": 2,
			"nature_mod": 4,
			"athletics_mod": -1,
			"survival_mod": 1,
			"darkvision_m": 18,
			"is_elf": true,
			"exhaustion": 0,
			"hp": 8,
			"max_hp": 8,
			"hit_dice": 1,
		},
		{
			"id": "rogue",
			"name": "Trinity",
			"role": "Pícara (Mediana)",
			"slot": "rearguard",
			"activity": TravelTypes.PartyActivity.STEALTH,
			"con_mod": 1,
			"passive_perception": 12,
			"stealth_mod": 7,
			"nature_mod": 1,
			"athletics_mod": 1,
			"survival_mod": 2,
			"darkvision_m": 0,
			"is_elf": false,
			"exhaustion": 0,
			"hp": 9,
			"max_hp": 9,
			"hit_dice": 1,
		},
	]

func set_seed(new_seed: int) -> void:
	rng_seed = new_seed
	rng.seed = new_seed

func sync_from_table_actors(actors: Array) -> void:
	if actors.is_empty():
		return
	var synced: Array[Dictionary] = []
	for a in actors:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = a
		var aid := String(d.get("id", d.get("token_id", ""))).to_lower()
		var existing := _find_member(aid)
		if existing.is_empty():
			existing = {
				"id": aid,
				"name": String(d.get("name", aid.capitalize())),
				"role": String(d.get("role", "Aventurero")),
				"slot": String(d.get("slot", "center")),
				"activity": int(d.get("activity", TravelTypes.PartyActivity.WATCH)),
				"con_mod": int(d.get("con_mod", 1)),
				"passive_perception": int(d.get("passive_perception", 12)),
				"stealth_mod": int(d.get("stealth_mod", 2)),
				"nature_mod": int(d.get("nature_mod", 1)),
				"athletics_mod": int(d.get("athletics_mod", 1)),
				"survival_mod": int(d.get("survival_mod", 1)),
				"darkvision_m": int(d.get("darkvision_m", 18 if aid in ["cleric", "wizard", "mia", "mike"] else 0)),
				"is_elf": bool(d.get("is_elf", aid in ["wizard", "mike"])),
				"exhaustion": int(d.get("exhaustion", 0)),
				"hp": int(d.get("hp", d.get("max_hp", 10))),
				"max_hp": int(d.get("max_hp", 10)),
				"hit_dice": int(d.get("hit_dice", 1)),
			}
		else:
			existing["name"] = String(d.get("name", existing["name"]))
			existing["hp"] = int(d.get("hp", existing["hp"]))
			existing["max_hp"] = int(d.get("max_hp", existing["max_hp"]))
		synced.append(existing)
	if not synced.is_empty():
		marching_order = synced

func _find_member(aid: String) -> Dictionary:
	for m in marching_order:
		if String(m.get("id", "")) == aid:
			return m.duplicate(true)
	return {}

func set_member_activity(member_id: String, activity: int) -> void:
	for m in marching_order:
		if m["id"] == member_id:
			m["activity"] = activity
			return

func move_member_slot(member_id: String, target_index: int) -> void:
	var idx := -1
	for i in range(marching_order.size()):
		if marching_order[i]["id"] == member_id:
			idx = i
			break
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
		# Boat speed adjusts mildly by number of rowers + pace intent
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

func get_effective_passive_perception(member_id: String, light_level: int) -> int:
	for m in marching_order:
		if m["id"] == member_id:
			var pp := int(m.get("passive_perception", 12)) + TravelTypes.pace_passive_perception_modifier(pace)
			if light_level == TravelTypes.LightLevel.DIM and int(m.get("darkvision_m", 0)) <= 0:
				pp -= 5
			elif light_level == TravelTypes.LightLevel.DARK and int(m.get("darkvision_m", 0)) <= 0:
				pp -= 5
			return pp
	return 10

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

func roll_d20(modifier: int = 0, label: String = "Chequeo", dc: int = 0, physical_override: int = -1) -> Dictionary:
	var raw := 0
	var used_source := "digital"
	if physical_override >= 1 and physical_override <= 20:
		raw = physical_override
		used_source = "physical_manual"
	elif dice_mode == TravelTypes.DiceMode.PHYSICAL_MANUAL and not manual_dice_queue.is_empty():
		raw = manual_dice_queue.pop_front()
		used_source = "physical_manual"
	else:
		raw = rng.randi_range(1, 20)
	var total := raw + modifier
	var entry := {
		"label": label,
		"raw": raw,
		"modifier": modifier,
		"total": total,
		"dc": dc,
		"success": (total >= dc) if dc > 0 else true,
		"crit": raw == 20,
		"fumble": raw == 1,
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
			var roll := roll_d20(int(m.get("con_mod", 0)), "Marcha forzada (%s, +%dh)" % [m["name"], forced_march_hours_checked], dc)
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
	var healed: Array[Dictionary] = []
	for m in marching_order:
		var hd := int(m.get("hit_dice", 0))
		var before := int(m.get("hp", 0))
		var mx := int(m.get("max_hp", 10))
		if hd > 0 and before < mx:
			var die := rng.randi_range(1, 8) + int(m.get("con_mod", 0))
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

func apply_hot_springs_bath(actor_id: String = "") -> Dictionary:
	var affected: Array[Dictionary] = []
	for m in marching_order:
		if not actor_id.is_empty() and m["id"] != actor_id:
			continue
		var die := rng.randi_range(1, 8) + int(m.get("con_mod", 0))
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
	}

func apply_dict(data: Dictionary) -> void:
	pace = int(data.get("pace", pace))
	dice_mode = int(data.get("dice_mode", dice_mode))
	rng_seed = int(data.get("rng_seed", rng_seed))
	rng.seed = rng_seed
	if data.has("rng_state"):
		rng.state = int(data["rng_state"])
	if data.has("marching_order") and typeof(data["marching_order"]) == TYPE_ARRAY:
		marching_order.clear()
		for m in data["marching_order"]:
			if typeof(m) == TYPE_DICTIONARY:
				marching_order.append((m as Dictionary).duplicate(true))
	daily_march_minutes = float(data.get("daily_march_minutes", 0.0))
	forced_march_hours_checked = int(data.get("forced_march_hours_checked", 0))
	difficult_terrain_active = bool(data.get("difficult_terrain_active", false))
	active_torches = int(data.get("active_torches", 0))
	torch_minutes_remaining = float(data.get("torch_minutes_remaining", 0.0))
	wind_spores_count = int(data.get("wind_spores_count", 0))
