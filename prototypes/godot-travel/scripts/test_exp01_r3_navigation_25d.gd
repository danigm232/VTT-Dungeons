extends SceneTree
## EXP01-R3 Automated Verification Suite:
## Verifies verified 3D metrics, pure-2D runtime (0 Node3D), 100% opaque Stormwreck mountains,
## relocated Campamento Playa (zero auto-enter), 6-stage 0->22.5->45->67.5->90 degree turn,
## instant mid-turn stop, cancel/reverse, monumental Pecio 2.5D optical scaling with pixel-locked B4-05,
## 3D-derived multi-angle boat textures & directional crew, and reusable P3/O3 architecture.

const MaritimePerspective25DScript = preload("res://core/maritime_perspective_25d.gd")

var _pass_count := 0
var _fail_count := 0

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_pass_count += 1
		print("[PASS] %s" % label)
	else:
		_fail_count += 1
		printerr("[FAIL] %s%s" % [label, (" -> " + detail) if not detail.is_empty() else ""])

func _count_node3d(n: Node) -> int:
	var c := 1 if (n is Node3D) else 0
	for ch in n.get_children():
		c += _count_node3d(ch)
	return c

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	print("=== TEST EXP01-R3 2.5D MARITIME NAVIGATION & CONTINUITY ===")

	# ------------------------------------------------------------------
	# R3-01: Verified 3D metric ratios
	# ------------------------------------------------------------------
	var m: Dictionary = MaritimePerspective25DScript.METRICS_3D
	var ratio_pecio_boat := float(m["pecio_hull_length_m"]) / float(m["rowboat_length_m"])
	_check(is_equal_approx(float(m["rowboat_length_m"]), 4.60), "R3-01a Rowboat real 3D length == 4.60m")
	_check(is_equal_approx(float(m["pecio_hull_length_m"]), 61.50), "R3-01b Pecio hull real 3D length == 61.50m")
	_check(ratio_pecio_boat > 13.0 and ratio_pecio_boat < 14.0, "R3-01c Pecio/Rowboat real length ratio ~13.37:1", "got=%.2f" % ratio_pecio_boat)
	_check(float(m["dragon_skull_span_m"]) > 10.0, "R3-01d Dragon skull 3D span > 10m", "got=%.2f" % float(m["dragon_skull_span_m"]))
	_check(MaritimePerspective25DScript.build_destinations_for_route("P3").size() >= 2, "R3-01e Reusable P3 maritime destinations configured")
	_check(MaritimePerspective25DScript.build_destinations_for_route("O3").size() >= 1, "R3-01f Reusable O3 maritime destinations configured")

	# ------------------------------------------------------------------
	# Instantiate real TravelStage scene on R1 (Retiro <-> Pecio)
	# ------------------------------------------------------------------
	var packed := load("res://scenes/travel_stage.tscn") as PackedScene
	var ctrl: Node2D = packed.instantiate()
	root.add_child(ctrl)
	current_scene = ctrl
	for _i in range(3):
		await process_frame
	ctrl.call("setup_session", {
		"route_id": "R1",
		"direction": "outbound",
		"role": "dm",
		"expedition_manual": true,
	})
	await process_frame
	await process_frame

	var env: Node2D = ctrl.environment
	var veh: Node2D = ctrl.vehicle_node
	var nav = ctrl.maritime_nav

	# ------------------------------------------------------------------
	# R3-02: Zero Node3D in 2D runtime
	# ------------------------------------------------------------------
	var n3d := _count_node3d(ctrl)
	_check(n3d == 0, "R3-02 Travel 2D runtime contains ZERO Node3D nodes", "found=%d" % n3d)

	# ------------------------------------------------------------------
	# R3-03: 100% Opaque mountains & strict cloud-behind-mountain Z-order
	# ------------------------------------------------------------------
	_check(is_equal_approx(env.far_islands_container.modulate.a, 1.0), "R3-03a far_islands_container modulate.a == 1.0", "a=%.3f" % env.far_islands_container.modulate.a)
	_check(is_equal_approx(env.mid_landscape_container.modulate.a, 1.0), "R3-03b mid_landscape_container modulate.a == 1.0", "a=%.3f" % env.mid_landscape_container.modulate.a)
	var far_all_opaque := true
	var far_no_cloud_mat := true
	for ch in env.far_islands_container.get_children():
		if ch is Sprite2D:
			var sp := ch as Sprite2D
			if not is_equal_approx(sp.modulate.a, 1.0):
				far_all_opaque = false
			if sp.material != null:
				far_no_cloud_mat = false
	_check(far_all_opaque, "R3-03c Every distant island sprite has alpha == 1.0")
	_check(far_no_cloud_mat, "R3-03d No distant island sprite uses transparent cloud_mat")

	var coastal_strip: Node = env.trail_backdrop_container.get_node_or_null("StormwreckContinuousCoastalStrip")
	var west_massif: Sprite2D = env.mid_landscape_container.get_node_or_null("StormwreckMainIslandWest")
	var islet_1: Sprite2D = env.mid_landscape_container.get_node_or_null("StormwreckIsletChain_01")
	var islet_2: Sprite2D = env.trail_backdrop_container.get_node_or_null("StormwreckIsletChain_02")
	var false_wall_behind_retiro: Node = env.mid_landscape_container.get_node_or_null("StormwreckIslandHinterlandMain")
	var misplaced_reef_found := false
	var all_mid_opaque := true
	for ch in env.mid_landscape_container.get_children():
		if ch is Sprite2D:
			var sp := ch as Sprite2D
			if not is_equal_approx(sp.modulate.a, 1.0):
				all_mid_opaque = false
			if String(sp.get_meta("env_tex_name", "")) == "v4_pecio_reefs.png":
				misplaced_reef_found = true
	_check(
		coastal_strip != null and west_massif != null and islet_1 != null and islet_2 != null and false_wall_behind_retiro == null and all_mid_opaque,
		"R3-03e Continuous 100% opaque coastal strip + West massif + NW volcanic islet chain + open sea behind Retiro"
	)
	_check(not misplaced_reef_found, "R3-03f Misplaced dark reef block removed from mid_landscape_container")
	_check(
		env.layer_clouds_low.z_index < env.layer_far_islands.z_index
		and env.layer_far_islands.z_index < env.layer_ocean_far.z_index
		and env.layer_ocean_far.z_index < env.layer_mid_landscape.z_index,
		"R3-03g Strict Z-layer order: clouds < far_islands < ocean < mid_landscape"
	)

	# ------------------------------------------------------------------
	# R3-04: Relocated Campamento Playa, left-going R1 geography (d254b5ee) & NO auto-enter on lateral pass
	# ------------------------------------------------------------------
	var retiro_sp: Sprite2D = env.trail_backdrop_container.get_node_or_null("RetiroMaritimeSanctuary")
	var pier_sp: Sprite2D = env.props_container.get_node_or_null("RetiroPierOrigin")
	var playa_sp: Sprite2D = env.trail_backdrop_container.get_node_or_null("R1PlayaCoveLandmark")
	var playa_foam: Sprite2D = env.trail_backdrop_container.get_node_or_null("R1PlayaCoveShoreFoam")
	var playa_refl: Sprite2D = env.trail_backdrop_container.get_node_or_null("R1PlayaCoveReflection")
	var wreck_chk: Sprite2D = env.props_container.get_node_or_null("CompassRoseWreckSprite")
	_check(retiro_sp != null and pier_sp != null and retiro_sp.get_parent() != pier_sp.get_parent(), "R3-04a Retiro & Pier present on distinct containers (B4-04)")
	_check(playa_sp != null and playa_foam != null and playa_refl != null, "R3-04b Campamento Playa + shore foam + water reflection present")
	var sep_px := absf(playa_sp.position.x - retiro_sp.position.x) if (playa_sp and retiro_sp) else 0.0
	_check(sep_px >= 2400.0, "R3-04c Campamento Playa cleanly separated from Retiro (>= 2400px continuous coast)", "sep=%.1fpx" % sep_px)
	_check(
		ctrl.route.outbound_screen_dir == -1
		and retiro_sp != null and playa_sp != null and wreck_chk != null
		and retiro_sp.position.x > playa_sp.position.x and playa_sp.position.x > wreck_chk.position.x
		and ctrl.boat_facing == TravelTypes.Direction.RETURN,
		"R3-04c2 R1 outbound sails LEFT (Retiro right > Playa mid > Pecio left, boat initially facing left)",
		"ret=%.1f playa=%.1f pecio=%.1f facing=%d" % [retiro_sp.position.x if retiro_sp else -1.0, playa_sp.position.x if playa_sp else -1.0, wreck_chk.position.x if wreck_chk else -1.0, ctrl.boat_facing]
	)

	# Sail laterally right across km 2.04 (Campamento Playa) -> MUST NOT enter 3D automatically!
	var camp_signals := [0]
	ctrl.camp_detour_requested.connect(func(_p): camp_signals[0] += 1)
	ctrl.progress.jump_to_outbound_km(1.90)
	ctrl._r1_departed_origin = true
	for _i in range(25):
		var sr: Dictionary = nav.step_navigation(0.05, 2.04, Vector2(1.0, 0.0), 1.0, true)
		_check(String(sr.get("mooring_dest_id", "")).is_empty(), "R3-04d_step", "") if _i == 24 else null
	_check(nav.heading_deg < 0.1 and nav.depth_m < 0.1 and camp_signals[0] == 0, "R3-04d Lateral pass past Campamento Playa does NOT auto-turn or auto-enter 3D", "deg=%.1f depth=%.1f sigs=%d" % [nav.heading_deg, nav.depth_m, camp_signals[0]])

	# ------------------------------------------------------------------
	# R3-05: 6-stage 0->22.5->45->67.5->90 turn, instant mid-turn stop, reverse & mooring at Camp Playa
	# ------------------------------------------------------------------
	var playa_scale_far := playa_sp.scale.x
	var buckets_seen: Dictionary = {}
	# Step W/UP until ~45 deg
	for _i in range(20):
		nav.step_navigation(0.04, 2.04, Vector2(0.0, -1.0), 1.0, true)
		buckets_seen[nav.get_angle_bucket_deg()] = true
		if nav.heading_deg >= 44.0:
			break
	var mid_turn_deg: float = float(nav.heading_deg)
	_check(mid_turn_deg >= 40.0 and mid_turn_deg <= 55.0 and nav.stage == MaritimePerspective25DScript.ApproachStage.TURNING, "R3-05a Boat turns smoothly through intermediate 45 deg", "deg=%.1f" % mid_turn_deg)

	# Release input -> instant stop at mid-turn!
	for _i in range(10):
		nav.step_navigation(0.05, 2.04, Vector2.ZERO, 1.0, true)
	_check(is_equal_approx(nav.heading_deg, mid_turn_deg), "R3-05b Releasing input stops IMMEDIATELY mid-turn with zero drift", "before=%.2f after=%.2f" % [mid_turn_deg, nav.heading_deg])

	# Reverse/cancel with S/DOWN -> returns cleanly to 0 deg lateral!
	for _i in range(40):
		nav.step_navigation(0.05, 2.04, Vector2(0.0, 1.0), 1.0, true)
	_check(nav.heading_deg < 0.5 and nav.depth_m < 0.1, "R3-05c Reverse/cancel returns smoothly to 0 deg offshore lateral lane", "deg=%.2f depth=%.2f" % [nav.heading_deg, nav.depth_m])

	# Complete full turn + depth approach to Campamento Playa mooring!
	var ppk: float = float(ctrl.get_route_px_per_km())
	var playa_wx: float = ctrl.route.km_to_world_x(2.04, ppk)
	var playa_fixed_ok := true
	var playa_boat_y0 := float(nav.compute_boat_projection(playa_wx, 0.25)["keel_world_y"])
	var moored_playa := ""
	for _i in range(140):
		var sr2: Dictionary = nav.step_navigation(0.05, 2.04, Vector2(0.0, -1.0), 1.0, true)
		buckets_seen[nav.get_angle_bucket_deg()] = true
		env.update_maritime_25d_projections(nav, playa_wx)
		if nav.get_depth_ratio() <= MaritimePerspective25DScript.CAMERA_FOLLOW_START_RATIO:
			if not is_equal_approx(playa_sp.scale.x, playa_scale_far):
				playa_fixed_ok = false
		if not String(sr2.get("mooring_dest_id", "")).is_empty():
			moored_playa = String(sr2["mooring_dest_id"])
			break
	env.update_maritime_25d_projections(nav, playa_wx)
	var playa_bproj_near: Dictionary = nav.compute_boat_projection(playa_wx, 0.25)
	var playa_scale_near := playa_sp.scale.x
	_check(buckets_seen.has(22.5) and buckets_seen.has(45.0) and buckets_seen.has(67.5) and buckets_seen.has(90.0), "R3-05d Turn traverses all canonical angle buckets (22.5/45/67.5/90)", "seen=%s" % str(buckets_seen.keys()))
	_check(moored_playa == "camp_playa", "R3-05e Depth approach reaches MOORING at camp_playa", "got=%s" % moored_playa)
	_check(playa_fixed_ok and is_equal_approx(playa_scale_near, playa_scale_far), "R3-05f Campamento Playa keeps strict calibrated scale (ZERO artificial sprite blowup)", "far=%.3f near=%.3f" % [playa_scale_far, playa_scale_near])
	_check(float(playa_bproj_near["scale"]) <= 0.42 and (playa_boat_y0 - float(playa_bproj_near["keel_world_y"])) >= 130.0, "R3-05f2 Boat rises >=130px into Campamento Playa cove & shrinks to ~0.38x", "sc=%.3f dy=%.1f" % [float(playa_bproj_near["scale"]), playa_boat_y0 - float(playa_bproj_near["keel_world_y"])])
	_check(is_equal_approx(playa_sp.modulate.a, 1.0), "R3-05g Campamento Playa stays 100% opaque during projection")

	# ------------------------------------------------------------------
	# R3-06: CORRECCIÓN 01 — Pecio fixed-camera pinhole depth, lateral stability, coherent Phase-2 dolly & B4-05 pixel-lock
	# ------------------------------------------------------------------
	var cam: Camera2D = ctrl.main_camera
	var pecio_wx: float = ctrl.route.km_to_world_x(3.74, ppk)
	ctrl.progress.jump_to_outbound_km(3.50)
	ctrl._sync_actor_world_positions()
	nav.set_explicit_pose("", 0.0, 0.0)
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	ctrl.presentation.update_camera_for_group(cam, 1.0, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	env.update_maritime_25d_projections(nav, ctrl.route.km_to_world_x(3.50, ppk))
	var wreck_sp: Sprite2D = env.props_container.get_node_or_null("CompassRoseWreckSprite")
	var bones_sp: Sprite2D = env.props_container.get_node_or_null("PecioDragonBonesSprite")
	var reefs_sp: Sprite2D = env.props_container.get_node_or_null("PecioReefsSprite")
	var bones_back_sp: Sprite2D = env.props_container.get_node_or_null("PecioDragonBonesBackSprite")
	var pfoam_sp: Sprite2D = env.props_container.get_node_or_null("PecioWaterFoamSprite")
	var pecio_lat_sc1: float = wreck_sp.scale.x if wreck_sp else 0.0
	var cam_lat_zoom1: float = cam.zoom.x

	# Sail laterally to km 3.74 -> camera zoom & Pecio scale MUST remain 100% invariant!
	ctrl.progress.jump_to_outbound_km(3.74)
	ctrl._sync_actor_world_positions()
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	ctrl.presentation.update_camera_for_group(cam, 1.0, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	env.update_maritime_25d_projections(nav, pecio_wx)
	var pecio_lat_sc2: float = wreck_sp.scale.x if wreck_sp else 0.0
	var cam_lat_zoom2: float = cam.zoom.x
	_check(is_equal_approx(pecio_lat_sc1, 0.88) and is_equal_approx(pecio_lat_sc2, pecio_lat_sc1) and is_equal_approx(cam_lat_zoom1, cam_lat_zoom2), "R3-06a Lateral sailing keeps Pecio scale (0.88) & camera zoom (0.96) strictly invariant", "sc1=%.4f sc2=%.4f z1=%.4f z2=%.4f" % [pecio_lat_sc1, pecio_lat_sc2, cam_lat_zoom1, cam_lat_zoom2])

	# Phase 1 Fixed-Camera approach (depth_ratio = 0.0 -> 0.70): camera & Pecio stay 100% FIXED while boat advances up & shrinks!
	var bproj_start: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
	nav.set_explicit_pose("pecio_south", 90.0, 0.05)
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	ctrl.presentation.update_camera_for_group(cam, 0.05, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	var cam_fixed_pos: Vector2 = cam.position
	var cam_fixed_zoom: float = cam.zoom.x

	nav.set_explicit_pose("pecio_south", 90.0, 0.70)
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	ctrl.presentation.update_camera_for_group(cam, 0.05, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	env.update_maritime_25d_projections(nav, pecio_wx)
	var bproj_mid: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
	_check(
		cam.position.distance_to(cam_fixed_pos) < 0.01
		and is_equal_approx(cam.zoom.x, cam_fixed_zoom)
		and is_equal_approx(wreck_sp.scale.x, pecio_lat_sc1),
		"R3-06b Phase 1 (d=0.70): Camera & Pecio remain 100% FIXED (zero artificial zoom/growth)",
		"cam_d=%.3f zoom=%.4f lm_sc=%.4f" % [cam.position.distance_to(cam_fixed_pos), cam.zoom.x, wreck_sp.scale.x]
	)
	_check(
		float(bproj_mid["scale"]) <= 0.40 and (float(bproj_start["keel_world_y"]) - float(bproj_mid["keel_world_y"])) >= 180.0,
		"R3-06b2 Phase 1 (d=0.70): Rowboat rises >=180px into background & shrinks naturally <=0.40x",
		"sc=%.3f dy=%.1f" % [float(bproj_mid["scale"]), float(bproj_start["keel_world_y"]) - float(bproj_mid["keel_world_y"])]
	)

	# Phase 2 Coherent Camera Accompaniment (depth_ratio = 0.98 near mooring C1)
	nav.set_explicit_pose("pecio_south", 90.0, 0.98)
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	for _cs in range(20):
		ctrl.presentation.update_camera_for_group(cam, 0.05, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	env.update_maritime_25d_projections(nav, pecio_wx)
	var bproj: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
	veh.update_vessel(Vector2(pecio_wx, 708.0), 0, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.05, {}, 0.0, bproj)
	var b4_aligned := (
		wreck_sp != null and bones_sp != null and reefs_sp != null and bones_back_sp != null and pfoam_sp != null
		and wreck_sp.position.distance_to(bones_sp.position) < 0.01
		and wreck_sp.position.distance_to(reefs_sp.position) < 0.01
		and wreck_sp.scale.distance_to(bones_sp.scale) < 0.001
		and wreck_sp.scale.distance_to(reefs_sp.scale) < 0.001
		and wreck_sp.offset.distance_to(bones_sp.offset) < 0.01
	)
	_check(b4_aligned and is_equal_approx(wreck_sp.scale.x, pecio_lat_sc1), "R3-06c Pecio Z-stacked layers stay pixel-locked & fixed at base_scale (zero sticker blowup)")
	_check(cam.zoom.x > cam_fixed_zoom + 0.05 and cam.zoom.x <= cam_fixed_zoom + 0.20, "R3-06c2 Phase 2 applies restrained coherent Camera2D accompaniment (+5%..+20%)", "z0=%.4f z2=%.4f" % [cam_fixed_zoom, cam.zoom.x])
	_check(float(bproj["scale"]) <= 0.32 and veh.scale.x <= 0.32, "R3-06d Rowboat reaches 3D-calibrated ~0.28x scale alongside 61.5m Pecio hull", "boat_sc=%.3f" % veh.scale.x)
	_check(is_equal_approx(float(veh.current_angle_bucket), 90.0), "R3-06e TravelVehicle switched to canonical 3D-derived 90-degree angle sprite", "bucket=%.1f" % float(veh.current_angle_bucket))

	# Verify return/cancel to 0 deg restores full-scale classic lateral boat profile & stable lateral camera zoom!
	nav.set_explicit_pose("pecio_south", 0.0, 0.0)
	ctrl.presentation.maritime_depth_mods = nav.compute_camera_depth_modifiers()
	for _cs2 in range(30):
		ctrl.presentation.update_camera_for_group(cam, 0.08, ctrl.actor_states, env, 1, false, true, 0.0, "R1.4", env.world_length_px, -1.0, true, 16.0)
	var bproj0: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
	veh.update_vessel(Vector2(pecio_wx, 708.0), 0, ctrl.weather, ctrl.clock, ctrl.tide, false, 0.05, {}, 0.0, bproj0)
	_check(is_equal_approx(float(veh.current_angle_bucket), 0.0) and is_equal_approx(veh.scale.x, 1.0) and absf(cam.zoom.x - cam_fixed_zoom) < 0.01, "R3-06f Cancelling to 0 deg restores full-scale lateral boat & stable base camera zoom", "sc=%.3f z=%.4f" % [veh.scale.x, cam.zoom.x])

	# ------------------------------------------------------------------
	# R3-07: Return docking to Retiro Pier (Z1) via shared system (ZERO artificial landmark growth!)
	# ------------------------------------------------------------------
	var ret_wx: float = ctrl.route.km_to_world_x(0.22, ppk)
	nav.set_explicit_pose("retiro_pier", 0.0, 0.0)
	env.update_maritime_25d_projections(nav, ret_wx)
	var ret_far_sc := retiro_sp.scale.x
	var ret_boat_y0 := float(nav.compute_boat_projection(ret_wx, 0.25)["keel_world_y"])
	var moored_retiro := ""
	for _i in range(140):
		var sr3: Dictionary = nav.step_navigation(0.05, 0.22, Vector2(0.0, -1.0), 1.0, true)
		if not String(sr3.get("mooring_dest_id", "")).is_empty():
			moored_retiro = String(sr3["mooring_dest_id"])
			break
	env.update_maritime_25d_projections(nav, ret_wx)
	var ret_bproj_near: Dictionary = nav.compute_boat_projection(ret_wx, 0.25)
	_check(moored_retiro == "retiro_pier", "R3-07a Return approach moors cleanly at retiro_pier", "got=%s" % moored_retiro)
	_check(is_equal_approx(retiro_sp.scale.x, ret_far_sc) and retiro_sp.scale.distance_to(pier_sp.scale) < 0.001, "R3-07b Retiro sanctuary & 3D pier remain strictly locked at base_scale (zero distortion)", "far=%.3f near=%.3f" % [ret_far_sc, retiro_sp.scale.x])
	_check(float(ret_bproj_near["scale"]) <= 0.40 and (ret_boat_y0 - float(ret_bproj_near["keel_world_y"])) >= 150.0, "R3-07c Boat rises >=150px toward Z1 pier & shrinks naturally to ~0.36x", "sc=%.3f dy=%.1f" % [float(ret_bproj_near["scale"]), ret_boat_y0 - float(ret_bproj_near["keel_world_y"])])

	# ------------------------------------------------------------------
	# R3-08: Persistence round-trip of MaritimePerspective25D state
	# ------------------------------------------------------------------
	nav.set_explicit_pose("pecio_south", 67.5, 0.42)
	var saved_d: Dictionary = nav.to_dict()
	var nav2 = MaritimePerspective25DScript.new()
	nav2.configure_for_route("R1", ctrl.PX_PER_KM, 1)
	nav2.apply_dict(saved_d)
	_check(
		nav2.active_dest_id == "pecio_south"
		and is_equal_approx(nav2.heading_deg, 67.5)
		and absf(nav2.get_depth_ratio() - 0.42) < 0.02,
		"R3-08 MaritimePerspective25D to_dict/apply_dict persistence round-trip exact"
	)

	# ------------------------------------------------------------------
	# R3-09: CORRECCIÓN 02 — 9 progressive 3D->2D boat angles (11.25 deg),
	# real 8-dir seated/rowing crew, seat invariance across rowers, dual-hand
	# oar sync, strict hull/crew/oar/lantern occlusions, and bidirectional
	# arrival & departure maneuvers without flat-image rotation or mid-turn flip.
	# ------------------------------------------------------------------
	var all_9_buckets: Dictionary = {}
	nav.set_explicit_pose("pecio_south", 0.0, 0.0, TravelTypes.Direction.OUTBOUND)
	for _s9 in range(100):
		nav.step_navigation(0.02, 3.74, Vector2(0.0, -1.0), 1.0, true)
		all_9_buckets[nav.get_angle_bucket_deg()] = true
		if nav.heading_deg >= 89.9:
			break
	var expected_9 := [0.0, 11.25, 22.5, 33.75, 45.0, 56.25, 67.5, 78.75, 90.0]
	var has_all_9 := true
	for eb in expected_9:
		if not all_9_buckets.has(eb):
			has_all_9 = false
	_check(has_all_9 and veh._angle_textures.size() == 8 and is_equal_approx(veh.hull_sprite.rotation, 0.0), "R3-09a 9 progressive 11.25-deg orientations (0..90) loaded from 3D model with ZERO flat-image rotation", "buckets=%s textures=%d" % [str(all_9_buckets.keys()), veh._angle_textures.size()])

	# R3-09b: Real 8-direction seated & rowing animations (ZERO walking fallback / ZERO blind character mirroring)
	var anim_check_ok := true
	var no_flip_ok := true
	var occl_ok := true
	var oar_hand_ok := true
	var lantern_ok := true
	for check_dir in [TravelTypes.Direction.OUTBOUND, TravelTypes.Direction.RETURN]:
		for check_deg in [0.0, 22.5, 45.0, 67.5, 90.0]:
			nav.set_explicit_pose("pecio_south", check_deg, 0.0, check_dir)
			var bp_c: Dictionary = nav.compute_boat_projection(pecio_wx, 0.25)
			veh.row_phase = TAU * 0.28
			veh.row_strength = 1.0
			veh.update_vessel(Vector2(pecio_wx, 708.0), check_dir, ctrl.weather, ctrl.clock, ctrl.tide, true, 0.0, {}, 0.25, bp_c)
			var seen_z := {}
			for e in veh.seated_nodes:
				var sp: AnimatedSprite2D = e["sprite"]
				var an := String(sp.animation)
				if sp.flip_h:
					no_flip_ok = false
				if not (an.begins_with("seat_") or an.begins_with("row_")):
					anim_check_ok = false
				if check_deg >= 11.25:
					if sp.z_index <= veh.hull_sprite.z_index or sp.z_index >= veh.hull_front.z_index:
						occl_ok = false
					if seen_z.has(sp.z_index):
						occl_ok = false
					seen_z[sp.z_index] = true
			if check_deg >= 11.25:
				if veh.bow_lantern._draw_post or veh.bow_lantern.hinge.position != Vector2.ZERO:
					lantern_ok = false
				if check_deg >= 67.5 and veh.bow_lantern.z_index >= 2:
					lantern_ok = false
				var r_entry: Dictionary = {}
				for e in veh.seated_nodes:
					if bool(e["is_rower"]):
						r_entry = e
						break
				var r_dir := String(r_entry.get("heading", "s"))
				var gpair: Array[Vector2] = veh._painted_dual_grips(r_entry, r_dir)
				if gpair.size() != 2 or not veh.working_handle.visible or not veh.far_working_handle.visible:
					oar_hand_ok = false
				elif veh.far_working_handle.position.distance_to(gpair[0]) > 1.0 or veh.working_handle.position.distance_to(gpair[1]) > 1.0:
					oar_hand_ok = false
				if check_deg <= 56.25:
					var far_behind: bool = (veh.far_oar_outboard.z_index < veh.hull_sprite.z_index) or (veh.oar_sprites[1].z_index < veh.hull_sprite.z_index)
					var near_front: bool = (veh.far_oar_outboard.z_index > veh.hull_front.z_index) or (veh.oar_sprites[1].z_index > veh.hull_front.z_index)
					if not (far_behind and near_front):
						occl_ok = false
			else:
				if not veh.bow_lantern._draw_post:
					lantern_ok = false
	_check(anim_check_ok and no_flip_ok, "R3-09b Authentic 8-dir seated/rowing crew sprites across OUTBOUND & RETURN (ZERO walk fallback, ZERO flip_h)")
	_check(occl_ok, "R3-09c Strict back-to-front occlusions: hull_sprite < crew (distinct Z) < hull_front < near oar, far oar behind hull")
	_check(oar_hand_ok, "R3-09d Both inboard oars anchored directly onto painted left & right rower fists across 22.5..90 deg")
	_check(lantern_ok, "R3-09e Single bow lantern mounted on 3D davit hook (no duplicate post) & depth-ordered behind crew at 67.5..90 deg")

	# R3-09f: Seat invariance across ALL 3 rowers + scale restoration returning from 90 deg -> 0 deg (zero giant crew!)
	var seat_inv_ok := true
	var scale_restore_ok := true
	for rower_id in ["wizard", "rogue", "cleric"]:
		var custom_crew: Array[Dictionary] = []
		for hid in ["cleric", "wizard", "rogue"]:
			custom_crew.append({"id": hid, "activity": TravelTypes.PartyActivity.ROW if hid == rower_id else TravelTypes.PartyActivity.WATCH})
		veh.configure_for_route(ctrl.route, TravelTypes.Direction.OUTBOUND, custom_crew, ctrl.clock)
		var base_scales := {}
		var base_slots := {}
		for e in veh.seated_nodes:
			base_scales[e["id"]] = (e["sprite"] as AnimatedSprite2D).scale.x
			base_slots[e["id"]] = int(e.get("model_seat_idx", -1))
			if e["id"] == rower_id and int(e.get("model_seat_idx", -1)) != 0:
				seat_inv_ok = false
		nav.set_explicit_pose("pecio_south", 90.0, 0.0, TravelTypes.Direction.OUTBOUND)
		veh.update_vessel(Vector2(pecio_wx, 708.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, false, 0.0, {}, 0.25, nav.compute_boat_projection(pecio_wx, 0.25))
		for e in veh.seated_nodes:
			if int(e.get("model_seat_idx", -1)) != int(base_slots[e["id"]]):
				seat_inv_ok = false
		# Stopped mid-turn must hide floating exterior oars
		if veh.oar_sprites[1].visible or veh.far_oar_outboard.visible:
			occl_ok = false
		# Return back to 0 deg and confirm exact scale restoration!
		nav.set_explicit_pose("pecio_south", 0.0, 0.0, TravelTypes.Direction.OUTBOUND)
		veh.update_vessel(Vector2(pecio_wx, 708.0), TravelTypes.Direction.OUTBOUND, ctrl.weather, ctrl.clock, ctrl.tide, false, 0.0, {}, 0.25, nav.compute_boat_projection(pecio_wx, 0.25))
		for e in veh.seated_nodes:
			var sc_now := (e["sprite"] as AnimatedSprite2D).scale.x
			if absf(sc_now - float(base_scales[e["id"]])) > 0.002:
				scale_restore_ok = false
	_check(seat_inv_ok and scale_restore_ok and occl_ok, "R3-09f Seat slot invariance across all 3 rowers + exact 90->0 deg scale restore + zero floating oars when stopped")

	# R3-09g: Bidirectional arrival (RETURN) + anti-flip mid-turn cancel + departure choice (OUTBOUND & RETURN)
	nav.set_explicit_pose("pecio_south", 0.0, 0.0, TravelTypes.Direction.RETURN)
	for _i in range(30):
		nav.step_navigation(0.04, 3.74, Vector2(0.0, -1.0), 1.0, true)
		if nav.heading_deg >= 45.0:
			break
	var ret_turn_ok: bool = (nav.heading_deg >= 44.0 and nav.turn_facing == TravelTypes.Direction.RETURN)
	# Press opposite lateral key (D / +1) while mid-turn at 45 deg RETURN -> MUST unwind smoothly toward 0 deg without instant diagonal flip!
	nav.step_navigation(0.05, 3.74, Vector2(1.0, 0.0), 1.0, true)
	var anti_flip_ok: bool = (nav.heading_deg < 45.0 and nav.turn_facing == TravelTypes.Direction.RETURN)
	# Departure from 90 deg moored depth toward OUTBOUND (S + D) and toward RETURN (S + A)
	nav.set_explicit_pose("pecio_south", 90.0, 0.55, TravelTypes.Direction.OUTBOUND)
	for _j in range(100):
		nav.step_navigation(0.05, 3.74, Vector2(-1.0, 1.0), 1.0, true)
		if nav.heading_deg <= 0.1 and nav.depth_m <= 0.05:
			break
	var depart_to_return_ok: bool = (nav.heading_deg <= 0.1 and nav.depth_m <= 0.05 and nav.turn_facing == TravelTypes.Direction.RETURN)
	nav.set_explicit_pose("pecio_south", 90.0, 0.55, TravelTypes.Direction.RETURN)
	for _k in range(100):
		nav.step_navigation(0.05, 3.74, Vector2(1.0, 1.0), 1.0, true)
		if nav.heading_deg <= 0.1 and nav.depth_m <= 0.05:
			break
	var depart_to_outbound_ok: bool = (nav.heading_deg <= 0.1 and nav.depth_m <= 0.05 and nav.turn_facing == TravelTypes.Direction.OUTBOUND)
	_check(ret_turn_ok and anti_flip_ok and depart_to_return_ok and depart_to_outbound_ok, "R3-09g Bidirectional arrival/departure (OUTBOUND & RETURN) + anti-flip mid-turn unwind verified", "ret=%s antiflip=%s depRet=%s depOut=%s" % [str(ret_turn_ok), str(anti_flip_ok), str(depart_to_return_ok), str(depart_to_outbound_ok)])

	# --------------------------------------------------------------------------
	# R3-10. CORRECCIÓN 03 — 6-PLANE SPATIAL DEPTH & 2.5D Z-RELIEF FOR RETIRO MARITIME
	# --------------------------------------------------------------------------
	var d1_n := env.trail_backdrop_container.get_node_or_null("RetiroInteriorMountains") as Sprite2D
	var d2_n := env.trail_backdrop_container.get_node_or_null("RetiroBackForest") as Sprite2D
	var d3_n := env.trail_backdrop_container.get_node_or_null("RetiroMidSlopes") as Sprite2D
	var d4_n := env.trail_backdrop_container.get_node_or_null("RetiroMaritimeSanctuary") as Sprite2D
	var d5_n := env.props_container.get_node_or_null("RetiroPierOrigin") as Sprite2D
	var d6_n := env.props_container.get_node_or_null("RetiroNearCoastalRocks") as Sprite2D
	var all_6_ok: bool = (d1_n != null and d2_n != null and d3_n != null and d4_n != null and d5_n != null and d6_n != null)
	var z_order_ok: bool = all_6_ok and (d1_n.z_index < d2_n.z_index and d2_n.z_index < d3_n.z_index and d3_n.z_index < d4_n.z_index and d5_n.z_index < d6_n.z_index and d6_n.z_index < 18)
	_check(all_6_ok and z_order_ok, "R3-10a All 6 Retiro maritime depth planes (D1..D6) spawned in strict back-to-front Z order behind boat")

	# R3-10b: Exact center registration (0.00px) & monotonic spatial parallax order on West/East lateral pan
	var ret_ax: float = ctrl.route.km_to_world_x(0.22, float(env.active_px_per_km))
	env.update_visuals(0.016, Vector2(ret_ax, 450.0), ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var center_reg_ok: bool = all_6_ok and (
		absf(d1_n.position.x - ret_ax) < 0.05 and absf(d2_n.position.x - ret_ax) < 0.05
		and absf(d3_n.position.x - ret_ax) < 0.05 and absf(d4_n.position.x - ret_ax) < 0.05
		and absf(d5_n.position.x - ret_ax) < 0.05 and absf(d6_n.position.x - ret_ax) < 0.05
	)
	env.update_visuals(0.016, Vector2(ret_ax + 480.0, 450.0), ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var east_order_ok: bool = all_6_ok and (
		d1_n.position.x > d2_n.position.x + 25.0 and d2_n.position.x > d3_n.position.x + 25.0
		and d3_n.position.x > d4_n.position.x + 10.0 and d4_n.position.x > d5_n.position.x + 8.0
		and d5_n.position.x > d6_n.position.x + 25.0
	)
	var east_uv := float(env._retiro_depth_mat.get_shader_parameter("cam_parallax_uv")) if env._retiro_depth_mat != null else 0.0
	env.update_visuals(0.016, Vector2(ret_ax - 420.0, 450.0), ctrl.progress.current_segment, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var west_order_ok: bool = all_6_ok and (
		d1_n.position.x < d2_n.position.x - 20.0 and d2_n.position.x < d3_n.position.x - 20.0
		and d3_n.position.x < d4_n.position.x - 8.0 and d4_n.position.x < d5_n.position.x - 6.0
		and d5_n.position.x < d6_n.position.x - 20.0
	)
	var west_uv := float(env._retiro_depth_mat.get_shader_parameter("cam_parallax_uv")) if env._retiro_depth_mat != null else 0.0
	_check(center_reg_ok and east_order_ok and west_order_ok and east_uv > 0.003 and west_uv < -0.003,
		"R3-10b Exact 0px center registration & monotonic D1..D6 spatial parallax + 3D Z-shader relief in West/East pan")

	# R3-10c: Pixel-locked nocturnal EmissiveOverlay twin shader + 100% opaque landforms + invariant scale
	var em_n := d4_n.get_node_or_null("EmissiveOverlay") as Sprite2D if d4_n != null else null
	var em_mat_ok: bool = (env._retiro_depth_mat != null and env._retiro_emissive_depth_mat != null and em_n != null and em_n.material == env._retiro_emissive_depth_mat)
	var em_sync_ok: bool = em_mat_ok and absf(float(env._retiro_depth_mat.get_shader_parameter("cam_parallax_uv")) - float(env._retiro_emissive_depth_mat.get_shader_parameter("cam_parallax_uv"))) < 0.0001
	var opaque_scale_ok: bool = all_6_ok
	for sp_chk in [d1_n, d2_n, d3_n, d4_n, d5_n, d6_n]:
		if sp_chk == null or sp_chk.modulate.a < 0.99 or absf(sp_chk.scale.x - 0.82) > 0.002:
			opaque_scale_ok = false
	_check(em_mat_ok and em_sync_ok and opaque_scale_ok,
		"R3-10c EmissiveOverlay pixel-locked via twin Z-depth shader, 100% opaque D1..D6 landforms & invariant 0.82x scale")

	# --------------------------------------------------------------------------
	# R3-11. AAA 500M AUDIT — CONTINUOUS ATMOSPHERE, WATERLINE REFLECTIONS, HUD & PECIO FOAM
	# --------------------------------------------------------------------------
	# R3-11a: Continuous atmosphere across R1.1->R1.2 segment boundary (km 0.74 -> 0.76, ZERO 1-frame sky/cloud snap!)
	ctrl.clock.set_clock((12 * 60 + 20) * 60)
	ctrl.weather.set_weather(TravelTypes.WeatherKind.CLEAR, true)
	var seg_r11: TravelSegment = ctrl.route.get_segment_by_id("R1.1")
	var seg_r12: TravelSegment = ctrl.route.get_segment_by_id("R1.2")
	var v74: Dictionary = env.update_visuals(0.016, Vector2(ctrl.route.km_to_world_x(0.74, ppk), 450.0), seg_r11, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var hor74: Color = v74["horizon_color"]
	var cloud74_a: float = float((env._cloud_items[0]["node"] as Sprite2D).modulate.a) if not env._cloud_items.is_empty() else 1.0
	var v76: Dictionary = env.update_visuals(0.016, Vector2(ctrl.route.km_to_world_x(0.76, ppk), 450.0), seg_r12, ctrl.clock, ctrl.weather, ctrl.tide, ctrl.presentation, false)
	var hor76: Color = v76["horizon_color"]
	var cloud76_a: float = float((env._cloud_items[0]["node"] as Sprite2D).modulate.a) if not env._cloud_items.is_empty() else 1.0
	var hor_delta: float = absf(hor76.r - hor74.r) + absf(hor76.g - hor74.g) + absf(hor76.b - hor74.b)
	var cloud_delta: float = absf(cloud76_a - cloud74_a)
	_check(hor_delta < 0.05 and cloud_delta < 0.05,
		"R3-11a Continuous R1 atmosphere across km 0.74->0.76 (zero sky/cloud snap)",
		"hor_d=%.4f cloud_d=%.4f" % [hor_delta, cloud_delta])

	# R3-11b: Positive-scale.y waterline-anchored reflections on Campamento Playa, R1.3 islets & Pecio (zero double-flip!)
	var islet2_refl := env.trail_backdrop_container.get_node_or_null("StormwreckIsletChain_02_Refl") as Sprite2D
	var wreck_refl := env.props_container.get_node_or_null("CompassRoseWreckReflection") as Sprite2D
	var refl_pos_ok: bool = (
		playa_refl != null and playa_refl.scale.y > 0.0
		and islet2_refl != null and islet2_refl.scale.y > 0.0
		and wreck_refl != null and wreck_refl.scale.y > 0.0
	)
	_check(refl_pos_ok,
		"R3-11b Waterline-anchored reflections use positive scale.y (zero double-flip detached blobs)",
		"playa=%.3f islet=%.3f wreck=%.3f" % [
			playa_refl.scale.y if playa_refl else -1.0,
			islet2_refl.scale.y if islet2_refl else -1.0,
			wreck_refl.scale.y if wreck_refl else -1.0,
		])

	# R3-11c: Non-truncated Campamento Playa HUD interaction prompt
	ctrl.progress.jump_to_outbound_km(2.04)
	nav.set_explicit_pose("camp_playa", 90.0, 0.96, TravelTypes.Direction.OUTBOUND)
	await process_frame
	await process_frame
	ctrl.call("emit_snapshot")
	var hud_btn_txt: String = ctrl.ui_node.interact_btn.text if (ctrl.ui_node != null and ctrl.ui_node.interact_btn != null) else ""
	_check(hud_btn_txt.contains("Campamento Playa") and not hud_btn_txt.contains("..."),
		"R3-11c Campamento Playa HUD prompt shows full clean destination label without mid-word truncation",
		"txt='%s'" % hud_btn_txt)

	# R3-11d: PecioFrontWaterlineFoam pixel-locked to CompassRoseWreckSprite at z=8 + PecioReefMistLow + breaking waves FX!
	var pecio_ff := env.props_container.get_node_or_null("PecioFrontWaterlineFoam") as Sprite2D
	var pecio_mist := env.props_container.get_node_or_null("PecioReefMistLow") as ColorRect
	var stern_waves := env.props_container.get_node_or_null("PecioSternReefBreakingWaves") as ColorRect
	var islet2_waves := env.trail_backdrop_container.get_node_or_null("Islet02BreakingWaves") as ColorRect
	var ff_locked: bool = (
		pecio_ff != null and wreck_sp != null and pecio_mist != null and stern_waves != null and islet2_waves != null
		and pecio_ff.z_index == 8
		and pecio_ff.position.distance_to(wreck_sp.position) < 0.01
		and absf(pecio_ff.scale.x - wreck_sp.scale.x) < 0.001
	)
	_check(ff_locked, "R3-11d PecioFrontWaterlineFoam (z=8) pixel-locked + PecioReefMistLow + breaking waves FX on Pecio & R1.3 islets")

	# R3-11e: Pressing LEFT (A/-1) advances R1 outbound_km & moves boat LEFT; HUD shows '← Ida'!
	ctrl.progress.jump_to_outbound_km(1.00)
	ctrl._sync_actor_world_positions()
	var km_before_left: float = ctrl.progress.outbound_km
	var x_before_left: float = float((ctrl.actor_states.values()[0] as Dictionary)["world_x"])
	nav.set_explicit_pose("", 0.0, 0.0, TravelTypes.Direction.RETURN)
	ctrl.set_actor_manual_input("cleric", Vector2(-1.0, 0.0), true, "")
	ctrl.step_individual_gameplay(0.20)
	var km_after_left: float = ctrl.progress.outbound_km
	var x_after_left: float = float((ctrl.actor_states.values()[0] as Dictionary)["world_x"])
	ctrl.call("emit_snapshot")
	var route_hdr_txt: String = ctrl.ui_node.route_lbl.text if (ctrl.ui_node != null and ctrl.ui_node.route_lbl != null) else ""
	_check(
		km_after_left > km_before_left and x_after_left < x_before_left and route_hdr_txt.contains("← Ida"),
		"R3-11e Pressing LEFT advances R1 outbound_km (%.3f->%.3f), moves boat left (%.1f->%.1f) & HUD displays '← Ida'" % [km_before_left, km_after_left, x_before_left, x_after_left],
		"hdr='%s'" % route_hdr_txt
	)

	ctrl.queue_free()
	await process_frame
	print("=== EXP01-R3 SUMMARY: %d PASS, %d FAIL ===" % [_pass_count, _fail_count])
	quit(0 if _fail_count == 0 else 1)
