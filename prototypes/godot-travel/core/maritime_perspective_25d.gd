class_name MaritimePerspective25D
extends RefCounted
## Reusable 2.5D Maritime Scale, Optical Depth Projection & 90-Degree Approach Engine
## (EXP01-R3 Fases 2, 3 & 11).
##
## Works purely in 2D runtime (ZERO Node3D/MeshInstance3D) using verified real 3D
## dimensions measured from godot-retiro, godot-pecio and godot-campamentos.
## Reusable across Retiro del Dragon, Campamento Playa, Rosa de los Vientos,
## Cuevas de Pleamar, Observatorio, and any future Dungeons maritime campaign.

# ==============================================================================
# 1. VERIFIED 3D METRIC DIMENSIONS TABLE (MEASURED FROM REAL 3D SCENES)
# ==============================================================================
const METRICS_3D := {
	"hero_tall_m": 1.78,
	"hero_dwarf_m": 1.32,
	"hero_halfling_m": 0.96,
	"rowboat_length_m": 4.60,
	"rowboat_beam_m": 1.68,
	"rowboat_rail_height_m": 0.60,
	"pecio_hull_length_m": 61.50,
	"pecio_total_length_m": 71.54,
	"pecio_beam_m": 20.60,
	"pecio_main_freeboard_m": 3.05,
	"pecio_upper_freeboard_m": 6.05,
	"pecio_crow_height_m": 18.05,
	"pecio_mast_total_m": 26.51,
	"dragon_skull_span_m": 12.82,
	"dragon_skull_height_m": 10.79,
	"dragon_skeleton_span_m": 89.25,
	"retiro_cloister_width_m": 151.86,
	"retiro_temple_height_m": 40.02,
	"retiro_pier_length_m": 9.25,
	"retiro_hinterland_width_m": 535.29,
	"retiro_hinterland_height_m": 61.36,
	"camp_playa_cove_width_m": 129.50,
	"camp_playa_beach_width_m": 37.50,
	"camp_playa_cliff_height_m": 13.63,
	"coastal_pine_height_m": 9.60,
}

# ==============================================================================
# 2. 6-STAGE MARITIME APPROACH STATE MACHINE (FASE 3.2)
# ==============================================================================
enum ApproachStage {
	LATERAL = 0,        ## Etapa A: Navegacion lateral alejada de la costa (depth = 0, heading = 0)
	SIGHTING = 1,       ## Etapa B: Avistamiento a distancia del destino
	APPROACH_READY = 2, ## Etapa C: Zona de aproximacion (NO entra automatico al 3D)
	TURNING = 3,        ## Etapa D: Giro progresivo 0 -> 22.5 -> 45 -> 67.5 -> 90 grados
	DEPTH_APPROACH = 4, ## Etapa E: Navegacion en profundidad hacia el destino
	MOORING = 5,        ## Etapa F: Amarre y transicion 2D -> 3D
}

const STAGE_NAMES := {
	ApproachStage.LATERAL: "lateral",
	ApproachStage.SIGHTING: "sighting",
	ApproachStage.APPROACH_READY: "approach_ready",
	ApproachStage.TURNING: "turning",
	ApproachStage.DEPTH_APPROACH: "depth_approach",
	ApproachStage.MOORING: "mooring",
}

const STAGE_LABELS_ES := {
	ApproachStage.LATERAL: "Navegación lateral",
	ApproachStage.SIGHTING: "Avistamiento",
	ApproachStage.APPROACH_READY: "Zona de aproximación",
	ApproachStage.TURNING: "Giro hacia destino",
	ApproachStage.DEPTH_APPROACH: "Aproximación en profundidad",
	ApproachStage.MOORING: "Amarre",
}

# ==============================================================================
# 3. OPTICAL 2.5D CAMERA & HORIZON PROJECTION CONSTANTS (CORRECCIÓN 01)
# ==============================================================================
const MARITIME_BASE_ZOOM := 0.96        ## Stable camera zoom across ALL lateral maritime sailing
const BOAT_BASE_Y := 708.0              ## Offshore lane node Y (keel waterline = BOAT_BASE_Y + 44 = 752.0)
const BOAT_WATERLINE_LOCAL_Y := 44.0    ## Matches TravelVehicle.WATERLINE_Y (local px from node origin to keel)
const HORIZON_BASE_Y := 396.0           ## Measured visual ocean horizon in world Y
const CAMERA_FOLLOW_START_RATIO := 0.72 ## Phase 1 [0..0.72]: camera 100% FIXED; Phase 2 (0.72..1.0]: gentle coherent dolly
const TURN_RATE_DEG_PER_SEC := 58.0     ## Smooth controlled turn (~1.55s for 0->90 deg)
const DEPTH_SPEED_M_PER_SEC := 22.0     ## Controlled rowing speed into depth (~3.5-4.8s approach)
const BOAT_LANE_PX_PER_M := 73.9        ## Measured from v3_rowboat_hull.png (340px / 4.60m)

# ==============================================================================
# 4. REUSABLE DESTINATION CATALOG (3D-METRIC CALIBRATED — CORRECCIÓN 01)
# ==============================================================================
## Every destination keeps a FIXED calibrated baseline (base_scale, base_anchor_y)
## derived from its real 3D model & opaque PNG dimensions:
##  - ZERO lateral swelling/shrinking during sideways sailing.
##  - ZERO artificial landmark sprite blowup while the camera stays fixed.
##  - The rowboat advances into the background along true 1/Z pinhole perspective,
##    rising to `moor_waterline_y` and shrinking naturally to `moor_boat_scale`.
##  - Only in Phase 2 (depth_ratio > 0.72) does Camera2D gently accompany the boat
##    with a restrained whole-scene coherent dolly (`phase2_zoom_boost`).
static func build_destinations_for_route(route_id: String, px_per_km: float = 960.0, outbound_screen_dir: int = 0, total_km: float = -1.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var eff_dir := outbound_screen_dir if outbound_screen_dir != 0 else (-1 if route_id == "R1" else 1)
	var r1_total := total_km if total_km > 0.0 else 4.0
	var r1_wx := func(km: float) -> float: return ((r1_total - km) * px_per_km) if eff_dir < 0 else (km * px_per_km)
	match route_id:
		"R1":
			out = [
				{
					"id": "retiro_pier",
					"display_name": "Muelle del Retiro (Z1)",
					"route_id": "R1",
					"kind": "origin_harbor",
					"along_km": 0.22,
					"world_x": r1_wx.call(0.22),
					"offshore_lane_m": 88.0,
					"mooring_depth_m": 74.0,
					"sighting_radius_km": 0.85,
					"approach_half_km": 0.42,
					"real_width_m": METRICS_3D["retiro_cloister_width_m"],
					"real_height_m": METRICS_3D["retiro_temple_height_m"],
					"base_scale": 0.82,
					"base_anchor_y": 608.0,
					"moor_waterline_y": 594.0,     ## Measured Z1 pier piling waterline (clean mooring alongside pier!)
					"moor_world_x_offset": -176.0, ## Measured Z1 pier X inside v4_retiro_pier_3d.png
					"moor_boat_scale": 0.36,       ## 3D calibrated: 4.60m boat vs 9.25m pier & peninsula
					"phase2_zoom_boost": 0.14,     ## Coherent scene-wide Camera2D dolly only in Phase 2
					"phase2_look_y_shift": -12.0,
					"target_map_id": "retiro",
					"target_spawn_id": "from_retreat_boat",
					"entry_action_id": "dock_retiro_pier",
				},
				{
					"id": "camp_playa",
					"display_name": "Cala del Campamento Playa",
					"route_id": "R1",
					"kind": "lateral_camp",
					"along_km": 2.04,
					"world_x": r1_wx.call(2.04),
					"offshore_lane_m": 96.0,
					"mooring_depth_m": 80.0,
					"sighting_radius_km": 0.68,
					"approach_half_km": 0.42,
					"real_width_m": METRICS_3D["camp_playa_cove_width_m"],
					"real_height_m": METRICS_3D["camp_playa_cliff_height_m"],
					"base_scale": 0.56,
					"base_anchor_y": 646.0,
					"moor_waterline_y": 604.0,     ## Measured sheltered cove mouth between breakwater rocks
					"moor_world_x_offset": -12.0,
					"moor_boat_scale": 0.38,       ## 3D calibrated: 4.60m boat vs 37.50m beach / 129.50m cove
					"phase2_zoom_boost": 0.14,
					"phase2_look_y_shift": -8.0,
					"target_map_id": "camp-playa",
					"target_spawn_id": "camp_playa",
					"entry_action_id": "camp_detour",
				},
				{
					"id": "pecio_south",
					"display_name": "Pecio del Rosa de los Vientos (C1)",
					"route_id": "R1",
					"kind": "destination_wreck",
					"along_km": 3.74,
					"world_x": r1_wx.call(3.74),
					"offshore_lane_m": 132.0,
					"mooring_depth_m": 106.0,
					"sighting_radius_km": 1.15,
					"approach_half_km": 0.42,
					"real_width_m": METRICS_3D["pecio_total_length_m"],
					"real_height_m": METRICS_3D["pecio_mast_total_m"],
					"base_scale": 0.88,            ## Monumental Rosa de los Vientos scale (1440px*0.88, fixed lateral!)
					"base_anchor_y": 552.0,        ## Real hull waterline sits cleanly in open sea with imposing presence
					"moor_waterline_y": 534.0,     ## Seaward of starboard C1 hull -> preserves >200px depth climb!
					"moor_world_x_offset": 18.0,   ## Aligned cleanly with C1 midship starboard shrouds
					"moor_boat_scale": 0.28,       ## 3D calibrated: 4.60m boat vs 61.50m hull (8:1 visual ratio)
					"phase2_zoom_boost": 0.16,     ## Coherent scene-wide Camera2D dolly only after depth > 0.72
					"phase2_look_y_shift": -18.0,
					"target_map_id": "pecio",
					"target_spawn_id": "from_travel_c1",
					"alt_spawn_id": "from_travel_c9",
					"entry_action_id": "moor_pecio_c1",
				},
			]
		"P3":
			out = [
				{
					"id": "retiro_pier",
					"display_name": "Muelle del Retiro (Z1)",
					"route_id": "P3",
					"kind": "origin_harbor",
					"along_km": 0.22,
					"world_x": 0.22 * px_per_km,
					"offshore_lane_m": 88.0,
					"mooring_depth_m": 74.0,
					"sighting_radius_km": 0.90,
					"approach_half_km": 0.42,
					"real_width_m": METRICS_3D["retiro_cloister_width_m"],
					"real_height_m": METRICS_3D["retiro_temple_height_m"],
					"base_scale": 0.78,
					"base_anchor_y": 604.0,
					"moor_waterline_y": 584.0,
					"moor_world_x_offset": -180.0,
					"moor_boat_scale": 0.36,
					"phase2_zoom_boost": 0.14,
					"phase2_look_y_shift": -12.0,
					"target_map_id": "retiro",
					"target_spawn_id": "from_retreat_boat",
					"entry_action_id": "dock_retiro_pier",
				},
				{
					"id": "pleamar_b1",
					"display_name": "Cuevas de Pleamar (B1)",
					"route_id": "P3",
					"kind": "destination_cave",
					"along_km": 7.25,
					"world_x": 7.25 * px_per_km,
					"offshore_lane_m": 104.0,
					"mooring_depth_m": 84.0,
					"sighting_radius_km": 1.0,
					"approach_half_km": 0.45,
					"real_width_m": 46.0,
					"real_height_m": 22.0,
					"base_scale": 0.78,
					"base_anchor_y": 592.0,
					"moor_waterline_y": 540.0,
					"moor_world_x_offset": 378.0,
					"moor_boat_scale": 0.28,
					"phase2_zoom_boost": 0.14,
					"phase2_look_y_shift": -12.0,
					"target_map_id": "pleamar",
					"target_spawn_id": "from_pleamar_boat",
					"entry_action_id": "dock_pleamar_b1",
				},
			]
		"O3":
			out = [
				{
					"id": "observatory_pier",
					"display_name": "Espigón del Observatorio",
					"route_id": "O3",
					"kind": "destination_harbor",
					"along_km": 7.25,
					"world_x": 7.25 * px_per_km,
					"offshore_lane_m": 110.0,
					"mooring_depth_m": 86.0,
					"sighting_radius_km": 1.1,
					"approach_half_km": 0.45,
					"real_width_m": 72.0,
					"real_height_m": 34.0,
					"base_scale": 0.74,
					"base_anchor_y": 584.0,
					"moor_waterline_y": 566.0,
					"moor_world_x_offset": 0.0,
					"moor_boat_scale": 0.34,
					"phase2_zoom_boost": 0.14,
					"phase2_look_y_shift": -14.0,
					"target_map_id": "observatory",
					"target_spawn_id": "from_observatory_boat",
					"entry_action_id": "dock_observatory_pier",
				},
			]
	return out

# ==============================================================================
# 5. INSTANCE NAVIGATION STATE (ONE PER ACTIVE BOAT TRAVEL SESSION)
# ==============================================================================
var destinations: Array[Dictionary] = []
var active_dest_id: String = ""
var stage: int = ApproachStage.LATERAL
var heading_deg: float = 0.0        ## 0 = lateral profile, 22.5/45/67.5 -> 90 = bow straight into depth (North)
var depth_m: float = 0.0            ## 0 = offshore sailing lane, mooring_depth_m = at mooring point
var lateral_facing: int = TravelTypes.Direction.OUTBOUND
var turn_facing: int = TravelTypes.Direction.OUTBOUND
var is_reversing_depth: bool = false
var last_mooring_triggered_id: String = ""

func configure_for_route(route_id: String, px_per_km: float = 960.0, initial_facing: int = TravelTypes.Direction.OUTBOUND, outbound_screen_dir: int = 0, total_km: float = -1.0) -> void:
	destinations = build_destinations_for_route(route_id, px_per_km, outbound_screen_dir, total_km)
	active_dest_id = ""
	stage = ApproachStage.LATERAL
	heading_deg = 0.0
	depth_m = 0.0
	lateral_facing = initial_facing
	turn_facing = initial_facing
	is_reversing_depth = false
	last_mooring_triggered_id = ""

func get_destination_by_id(dest_id: String) -> Dictionary:
	for d in destinations:
		if String(d.get("id", "")) == dest_id:
			return d
	return {}

func get_active_destination() -> Dictionary:
	return get_destination_by_id(active_dest_id)

func get_depth_ratio() -> float:
	var d := get_active_destination()
	if d.is_empty():
		return 0.0
	var max_d := maxf(1.0, float(d.get("mooring_depth_m", 80.0)))
	return clampf(depth_m / max_d, 0.0, 1.0)

func find_nearest_destination(outbound_km: float) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for d in destinations:
		var dist := absf(outbound_km - float(d.get("along_km", 0.0)))
		if dist < best_dist:
			best_dist = dist
			best = d
	if best.is_empty():
		return {}
	var out := best.duplicate()
	out["dist_km"] = best_dist
	return out

func get_angle_bucket_deg() -> float:
	# Maps continuous heading_deg (0..90) onto the 9 canonical 11.25-deg visual orientation steps
	if heading_deg < 5.625:
		return 0.0
	elif heading_deg < 16.875:
		return 11.25
	elif heading_deg < 28.125:
		return 22.5
	elif heading_deg < 39.375:
		return 33.75
	elif heading_deg < 50.625:
		return 45.0
	elif heading_deg < 61.875:
		return 56.25
	elif heading_deg < 73.125:
		return 67.5
	elif heading_deg < 84.375:
		return 78.75
	return 90.0

# ==============================================================================
# 6. STEP MANUAL 2.5D NAVIGATION (0->90 TURN, DEPTH APPROACH, REVERSE & CANCEL)
# ==============================================================================
func step_navigation(dt: float, outbound_km: float, input_vec: Vector2, speed_mult: float = 1.0, departed_origin: bool = true) -> Dictionary:
	## input_vec.x: -1 = West (return), +1 = East (outbound)
	## input_vec.y: -1 = Up/North (turn toward 90 deg & row into depth), +1 = Down/South (reverse/cancel toward lateral lane)
	## Returns: {allow_lateral_x: bool, lateral_scale: float, is_rowing: bool, mooring_dest_id: String, stage: int}
	var res := {
		"allow_lateral_x": true,
		"lateral_scale": 1.0,
		"is_rowing": false,
		"mooring_dest_id": "",
		"stage": stage,
	}
	if destinations.is_empty():
		return res

	# Determine candidate destination when at offshore sailing lane; lock active_dest_id while turned or in depth!
	var active_d := get_active_destination()
	if depth_m <= 0.15 and heading_deg <= 1.0:
		var near := find_nearest_destination(outbound_km)
		active_dest_id = ""
		if not near.is_empty():
			var nid := String(near.get("id", ""))
			var dist_km := float(near.get("dist_km", 99.0))
			var sight_r := float(near.get("sighting_radius_km", 0.8))
			var app_r := float(near.get("approach_half_km", 0.42))
			# Only allow docking back at origin harbor once departed OR when returning!
			var origin_allowed := (nid != "retiro_pier") or departed_origin
			if origin_allowed and dist_km <= app_r:
				active_dest_id = nid
				stage = ApproachStage.APPROACH_READY
			elif dist_km <= sight_r:
				active_dest_id = nid
				stage = ApproachStage.SIGHTING
			else:
				stage = ApproachStage.LATERAL
		else:
			stage = ApproachStage.LATERAL
		active_d = get_active_destination()

	var max_depth := float(active_d.get("mooring_depth_m", 80.0)) if not active_d.is_empty() else 80.0
	var in_approach_zone := false
	if not active_d.is_empty():
		var dkm := absf(outbound_km - float(active_d.get("along_km", 0.0)))
		var app_r := float(active_d.get("approach_half_km", 0.42))
		var nid := String(active_d.get("id", ""))
		var origin_allowed := (nid != "retiro_pier") or departed_origin or depth_m > 0.15 or heading_deg > 1.0
		in_approach_zone = origin_allowed and (dkm <= app_r + 0.08 or depth_m > 0.15 or heading_deg > 1.0)

	var in_up := -input_vec.y  # > 0 when holding W / UP (toward destination)
	var in_x := input_vec.x
	is_reversing_depth = false
	if heading_deg <= 1.0 and depth_m <= 0.15:
		turn_facing = lateral_facing

	# Holding UP (toward destination) inside an approach zone -> Stage D (progressive 0->90 turn) -> Stage E (depth) -> Stage F (mooring)
	if in_up > 0.12 and in_approach_zone:
		res["is_rowing"] = true
		if heading_deg <= 1.0 and absf(in_x) > 0.12:
			lateral_facing = TravelTypes.Direction.RETURN if in_x < 0.0 else TravelTypes.Direction.OUTBOUND
			turn_facing = lateral_facing
		if heading_deg < 89.5:
			heading_deg = minf(90.0, heading_deg + TURN_RATE_DEG_PER_SEC * clampf(in_up, 0.25, 1.0) * dt * maxf(0.85, speed_mult))
			stage = ApproachStage.TURNING
			# Slight graceful forward arc during initial turn (0..45 deg) matching schematic curve!
			res["allow_lateral_x"] = (heading_deg < 48.0 and absf(in_x) > 0.1)
			res["lateral_scale"] = cos(deg_to_rad(heading_deg)) * 0.55
		if heading_deg >= 78.0:
			var depth_step := DEPTH_SPEED_M_PER_SEC * clampf(in_up, 0.25, 1.0) * dt * clampf(speed_mult, 0.65, 2.2)
			depth_m = minf(max_depth, depth_m + depth_step)
			res["allow_lateral_x"] = false
			if depth_m >= max_depth - 1.2:
				stage = ApproachStage.MOORING
				last_mooring_triggered_id = String(active_d.get("id", ""))
				res["mooring_dest_id"] = last_mooring_triggered_id
			else:
				stage = ApproachStage.DEPTH_APPROACH
		res["stage"] = stage
		res["turn_facing"] = turn_facing
		return res

	# Holding DOWN (away from destination / cancel approach / depart mooring) -> reverse out of depth & straighten back to 0 deg!
	if in_up < -0.12 and (depth_m > 0.05 or heading_deg > 0.5):
		res["is_rowing"] = true
		is_reversing_depth = true
		# Near symmetric 90-deg heading, holding A or D lets the crew choose cleanly which direction to depart!
		if absf(in_x) > 0.12 and heading_deg >= 73.125:
			var desired_exit := TravelTypes.Direction.RETURN if in_x < 0.0 else TravelTypes.Direction.OUTBOUND
			lateral_facing = desired_exit
			turn_facing = desired_exit
		if depth_m > 0.05:
			var back_step := DEPTH_SPEED_M_PER_SEC * clampf(-in_up, 0.25, 1.0) * dt * clampf(speed_mult, 0.65, 2.2)
			depth_m = maxf(0.0, depth_m - back_step)
			stage = ApproachStage.DEPTH_APPROACH if depth_m > 0.2 else ApproachStage.TURNING
			res["allow_lateral_x"] = false
		else:
			heading_deg = maxf(0.0, heading_deg - TURN_RATE_DEG_PER_SEC * clampf(-in_up, 0.25, 1.0) * dt * 1.15)
			if heading_deg <= 0.5:
				heading_deg = 0.0
				lateral_facing = turn_facing
			stage = ApproachStage.TURNING if heading_deg > 0.5 else (ApproachStage.APPROACH_READY if in_approach_zone else ApproachStage.LATERAL)
			res["allow_lateral_x"] = heading_deg < 28.0 and absf(in_x) > 0.12
			res["lateral_scale"] = cos(deg_to_rad(heading_deg))
		res["stage"] = stage
		res["turn_facing"] = turn_facing
		return res

	# Lateral steering while partially turned or backing out from a moored/deep position
	if absf(in_x) > 0.12:
		var desired_side := TravelTypes.Direction.RETURN if in_x < 0.0 else TravelTypes.Direction.OUTBOUND
		if depth_m > 0.5:
			# While deep in an approach channel, back out smoothly & pre-select exit turn side while symmetric near 90 deg
			if heading_deg >= 73.125:
				turn_facing = desired_side
				lateral_facing = desired_side
			is_reversing_depth = true
			res["allow_lateral_x"] = false
			res["lateral_scale"] = 0.0
			res["is_rowing"] = true
			depth_m = maxf(0.0, depth_m - DEPTH_SPEED_M_PER_SEC * 0.65 * dt)
			stage = ApproachStage.DEPTH_APPROACH
		elif heading_deg > 0.5:
			# Near symmetric 90 deg, allow choosing either outbound or return exit cleanly without any visual flip!
			if heading_deg >= 73.125:
				turn_facing = desired_side
				lateral_facing = desired_side
			# Otherwise unwind current turn smoothly back to 0 deg BEFORE flipping side (zero instant diagonal jump!)
			is_reversing_depth = (desired_side != turn_facing)
			heading_deg = maxf(0.0, heading_deg - TURN_RATE_DEG_PER_SEC * 1.15 * dt)
			if heading_deg <= 0.5:
				heading_deg = 0.0
				lateral_facing = desired_side
				turn_facing = desired_side
			res["allow_lateral_x"] = (desired_side == turn_facing) and (heading_deg < 33.75)
			res["lateral_scale"] = maxf(0.25, cos(deg_to_rad(heading_deg)))
			res["is_rowing"] = true
			stage = ApproachStage.TURNING if heading_deg > 0.5 else (ApproachStage.APPROACH_READY if in_approach_zone else ApproachStage.LATERAL)
		else:
			lateral_facing = desired_side
			turn_facing = desired_side
			res["allow_lateral_x"] = true
			res["lateral_scale"] = 1.0
	else:
		# Zero input -> stop IMMEDIATELY wherever we are (including mid-turn at 33.75/45/67.5 deg or mid-depth!)
		res["allow_lateral_x"] = false
		if depth_m > 0.25:
			stage = ApproachStage.DEPTH_APPROACH
		elif heading_deg > 0.5:
			stage = ApproachStage.TURNING
	res["stage"] = stage
	res["turn_facing"] = turn_facing
	return res

func set_explicit_pose(dest_id: String, p_heading_deg: float, p_depth_ratio: float, p_facing: int = -1) -> void:
	## Deterministic helper for tests, persistence restore, departure maneuvers, and turn-sequence captures
	var d := get_destination_by_id(dest_id)
	if not d.is_empty():
		active_dest_id = dest_id
		var max_d := float(d.get("mooring_depth_m", 80.0))
		depth_m = clampf(p_depth_ratio, 0.0, 1.0) * max_d
	else:
		depth_m = 0.0
	heading_deg = clampf(p_heading_deg, 0.0, 90.0)
	if p_facing == TravelTypes.Direction.OUTBOUND or p_facing == TravelTypes.Direction.RETURN:
		lateral_facing = p_facing
		turn_facing = p_facing
	if depth_m >= float(d.get("mooring_depth_m", 80.0)) - 1.5 and not d.is_empty():
		stage = ApproachStage.MOORING
	elif depth_m > 0.25:
		stage = ApproachStage.DEPTH_APPROACH
	elif heading_deg > 0.5:
		stage = ApproachStage.TURNING
	elif not d.is_empty():
		stage = ApproachStage.APPROACH_READY
	else:
		stage = ApproachStage.LATERAL

# ==============================================================================
# 7. TRUE PINHOLE 2.5D PROJECTION — FIXED CAMERA FIRST, COHERENT DOLLY SECOND
# ==============================================================================
func get_camera_phase() -> String:
	var d_ratio := get_depth_ratio()
	if d_ratio > CAMERA_FOLLOW_START_RATIO:
		return "coherent_follow"
	if depth_m > 0.15 or heading_deg > 1.0:
		return "fixed_approach"
	return "lateral"

func compute_boat_projection(anchor_x: float, tide_water_norm: float = 0.25) -> Dictionary:
	## True 1/Z pinhole perspective along the sea plane:
	## - At depth = 0: boat sits in foreground lane (scale = 1.0, keel_y = BOAT_BASE_Y + 44 + tide).
	## - As boat advances into depth: apparent scale shrinks hyperbolically Z0 / (Z0 + d)
	##   down to the destination's 3D-calibrated `moor_boat_scale`, while its keel waterline
	##   rises synchronously along the sea plane toward the destination's real waterline!
	var d_ratio := get_depth_ratio()
	var active_d := get_active_destination()
	var max_d := float(active_d.get("mooring_depth_m", 80.0)) if not active_d.is_empty() else 80.0
	var moor_scale := clampf(float(active_d.get("moor_boat_scale", 0.36)) if not active_d.is_empty() else 0.36, 0.22, 0.72)
	var moor_waterline_y := float(active_d.get("moor_waterline_y", 586.0)) if not active_d.is_empty() else 586.0

	# Exact pinhole camera distance Z0 such that Z0 / (Z0 + max_d) == moor_scale!
	var z0 := (moor_scale / maxf(0.05, 1.0 - moor_scale)) * max_d
	var eff_d := clampf(depth_m, 0.0, max_d)
	var persp_scale := clampf(z0 / maxf(0.1, z0 + eff_d), moor_scale, 1.0)
	# Coupled pinhole water-plane progress t_pinhole in [0..1] (exact projective 1/Z rise!)
	var t_pinhole := clampf((1.0 - persp_scale) / maxf(0.001, 1.0 - moor_scale), 0.0, 1.0)

	var tide_off_y := (1.0 - tide_water_norm) * 14.0
	var lane_keel_y := BOAT_BASE_Y + BOAT_WATERLINE_LOCAL_Y + tide_off_y
	var target_keel_y := moor_waterline_y + tide_off_y * 0.25
	var keel_y := lerpf(lane_keel_y, target_keel_y, t_pinhole)
	# Place TravelVehicle node Y so its scaled keel (WATERLINE_Y * scale) touches exact keel_y!
	var node_y := keel_y - BOAT_WATERLINE_LOCAL_Y * persp_scale

	# Perspective horizontal convergence toward the destination's true mooring corridor (C1 / Z1 / cove mouth)
	var proj_x := anchor_x
	if not active_d.is_empty() and t_pinhole > 0.001:
		var moor_x := float(active_d.get("world_x", anchor_x)) + float(active_d.get("moor_world_x_offset", 0.0))
		var converge_w := smoothstep(0.06, 0.94, t_pinhole) * 0.78
		proj_x = lerpf(anchor_x, moor_x, converge_w)

	return {
		"world_x": proj_x,
		"waterline_y": node_y,
		"keel_world_y": keel_y,
		"scale": persp_scale,
		"pinhole_t": t_pinhole,
		"heading_deg": heading_deg,
		"angle_bucket_deg": get_angle_bucket_deg(),
		"depth_m": eff_d,
		"depth_ratio": d_ratio,
		"camera_phase": get_camera_phase(),
		"turn_facing": turn_facing,
		"lateral_facing": lateral_facing,
		"is_reversing_depth": is_reversing_depth,
		"stage": stage,
		"stage_name": STAGE_NAMES.get(stage, "lateral"),
		"stage_label_es": STAGE_LABELS_ES.get(stage, "Navegación lateral"),
		"active_dest_id": active_dest_id,
	}

func compute_landmark_projection(dest_id: String, boat_world_x: float) -> Dictionary:
	## CORRECCIÓN 01 — STRICT GEOMETRIC STABILITY:
	## Landmarks remain anchored at their 3D-calibrated `base_scale` and `base_anchor_y`
	## during lateral sailing AND during fixed-camera/coherent-dolly approach!
	## ZERO lateral pulsing/swelling and ZERO isolated sprite zoom/inflation.
	var d := get_destination_by_id(dest_id)
	if d.is_empty():
		return {"scale": 1.0, "anchor_y": 608.0, "distance_m": 120.0, "depth_remaining_m": 120.0, "optic_t": 0.0, "mist_factor": 0.0, "world_x": 0.0}
	var offshore_m := float(d.get("offshore_lane_m", 100.0))
	var base_sc := float(d.get("base_scale", 0.76))
	var base_y := float(d.get("base_anchor_y", 590.0))
	var eff_depth := depth_m if active_dest_id == dest_id else 0.0
	var rem_depth := maxf(8.0, offshore_m - eff_depth)
	var dx_px := absf(boat_world_x - float(d.get("world_x", boat_world_x)))
	var lateral_dist_m := dx_px * 0.14
	var total_dist_m := sqrt(rem_depth * rem_depth + lateral_dist_m * lateral_dist_m)
	# Subtle opaque atmospheric clarity cue only (alpha stays STRICTLY 1.0!)
	var approach_t := clampf(eff_depth / maxf(1.0, float(d.get("mooring_depth_m", 80.0))), 0.0, 1.0)
	var mist_factor := clampf((rem_depth - 48.0) / 210.0, 0.0, 0.45) * (1.0 - approach_t * 0.65)
	return {
		"scale": base_sc,
		"anchor_y": base_y,
		"distance_m": snappedf(total_dist_m, 0.5),
		"depth_remaining_m": snappedf(rem_depth, 0.5),
		"optic_t": approach_t,
		"mist_factor": mist_factor,
		"world_x": float(d.get("world_x", 0.0)),
	}

func compute_camera_depth_modifiers() -> Dictionary:
	## Two-phase coherent maritime camera contract (CORRECCIÓN 01):
	##  - Phase 0 ("lateral"): stable base zoom, normal lateral follow.
	##  - Phase 1 ("fixed_approach", 0 < heading or 0 < depth_ratio <= 0.72):
	##      CAMERA STAYS 100% FIXED (zoom_delta = 0, look_y_delta = 0, lock_camera = true)
	##      so the viewer clearly perceives the boat advancing away into depth!
	##  - Phase 2 ("coherent_follow", depth_ratio > 0.72):
	##      Gentle scene-wide Camera2D dolly (`phase2_zoom_boost` <= 0.16) centered coherently
	##      toward the mooring corridor so the entire scene projects together without sticker zoom.
	var d_ratio := get_depth_ratio()
	var cam_phase := get_camera_phase()
	var active_d := get_active_destination()
	if cam_phase == "lateral" or active_d.is_empty():
		return {
			"camera_phase": "lateral",
			"lock_camera": false,
			"dolly_t": 0.0,
			"zoom_delta": 0.0,
			"look_y_delta": 0.0,
			"focus_world_x": -99999.0,
			"focus_weight": 0.0,
			"depth_ratio": 0.0,
		}
	var moor_x := float(active_d.get("world_x", 0.0)) + float(active_d.get("moor_world_x_offset", 0.0))
	if cam_phase == "fixed_approach":
		return {
			"camera_phase": "fixed_approach",
			"lock_camera": true,
			"dolly_t": 0.0,
			"zoom_delta": 0.0,
			"look_y_delta": 0.0,
			"focus_world_x": moor_x,
			"focus_weight": 0.0,
			"depth_ratio": d_ratio,
		}
	# Phase 2: smooth coherent whole-scene Camera2D accompaniment ONLY after depth_ratio > CAMERA_FOLLOW_START_RATIO
	var dolly_t := smoothstep(CAMERA_FOLLOW_START_RATIO, 1.0, d_ratio)
	var max_zoom_boost := clampf(float(active_d.get("phase2_zoom_boost", 0.14)), 0.0, 0.18)
	var max_ly_shift := float(active_d.get("phase2_look_y_shift", -12.0))
	return {
		"camera_phase": "coherent_follow",
		"lock_camera": true,
		"dolly_t": dolly_t,
		"zoom_delta": max_zoom_boost * dolly_t,
		"look_y_delta": max_ly_shift * dolly_t,
		"focus_world_x": moor_x,
		"focus_weight": dolly_t * 0.52,
		"depth_ratio": d_ratio,
	}

func to_dict() -> Dictionary:
	return {
		"active_dest_id": active_dest_id,
		"stage": stage,
		"stage_name": STAGE_NAMES.get(stage, "lateral"),
		"stage_label_es": STAGE_LABELS_ES.get(stage, "Navegación lateral"),
		"heading_deg": snappedf(heading_deg, 0.5),
		"angle_bucket_deg": get_angle_bucket_deg(),
		"depth_m": snappedf(depth_m, 0.2),
		"depth_ratio": snappedf(get_depth_ratio(), 0.01),
		"lateral_facing": lateral_facing,
		"turn_facing": turn_facing,
		"is_reversing_depth": is_reversing_depth,
	}

func apply_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	active_dest_id = String(data.get("active_dest_id", ""))
	stage = int(data.get("stage", ApproachStage.LATERAL))
	heading_deg = clampf(float(data.get("heading_deg", 0.0)), 0.0, 90.0)
	depth_m = maxf(0.0, float(data.get("depth_m", 0.0)))
	lateral_facing = int(data.get("lateral_facing", TravelTypes.Direction.OUTBOUND))
	turn_facing = int(data.get("turn_facing", lateral_facing))
	is_reversing_depth = bool(data.get("is_reversing_depth", false))
