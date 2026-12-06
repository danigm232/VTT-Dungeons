extends RefCounted

const Model = preload("res://scripts/rowboat_model.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
const POSE_META := "rowboat_pose"
const LAND_SECONDS := 0.85
const WATER_SECONDS := 1.22
const DRAWN_STROKE_MINIMUM := 0.15

static func make_boarding(boat: Node3D, actor: Node3D, seat: Vector3, from_water: bool) -> Dictionary:
	var start := boat.to_local(actor.global_position)
	var side := -1.0 if start.z < 0.0 else 1.0
	var rail := Vector3(clampf(start.x, -1.40, 1.35), Model.RAIL_HEIGHT, Model.HALF_BEAM * side)
	# Approach on the original surface. Then clear the rail before lowering to the bench.
	var approach := Vector3(rail.x, start.y, rail.z + side * 0.34)
	if from_water:
		approach.y = minf(start.y, Model.RAIL_HEIGHT - 0.36)
	var over := Vector3(rail.x, rail.y + 0.18, rail.z - side * 0.24)
	return {
		"start": actor.global_position, "approach": approach, "over": over,
		"seat": seat, "water": from_water, "duration": WATER_SECONDS if from_water else LAND_SECONDS,
	}

static func boarding_pose(boat: Node3D, plan: Dictionary, fraction: float) -> Dictionary:
	if plan.get("reseat", false):
		var from: Vector3 = plan.start
		var to: Vector3 = plan.seat
		var step := from.lerp(to, smoothstep(0.0, 1.0, fraction))
		if fraction >= 0.84:
			return seated_pose(boat, step)
		return {"position": boat.to_global(step), "heading": boat.global_basis * (to - from), "state": "walk", "phase": fraction}
	var start: Vector3 = plan.start
	var approach := boat.to_global(plan.approach)
	var over := boat.to_global(plan.over)
	var seat := boat.to_global(plan.seat)
	var from_water: bool = plan.water
	var approach_end := 0.38 if from_water else 0.31
	var cross_end := 0.76
	var state := "swim" if from_water else "walk"
	var phase: float
	var pos: Vector3
	var heading := over - approach
	if fraction < approach_end:
		phase = fraction / approach_end
		pos = start.lerp(approach, smoothstep(0.0, 1.0, phase))
		if Vector2(approach.x - start.x, approach.z - start.z).length() > 0.2:
			heading = approach - start
	elif fraction < cross_end:
		phase = (fraction - approach_end) / (cross_end - approach_end)
		state = "open_chest" if from_water else "jump"
		pos = approach.lerp(over, smoothstep(0.0, 1.0, phase))
		pos.y += sin(phase * PI) * (0.25 if from_water else 0.30)
	else:
		phase = clampf((fraction - cross_end) / (1.0 - cross_end), 0.0, 1.0)
		pos = over.lerp(seat, smoothstep(0.0, 1.0, phase))
		# Keep the landing pose down to the interior floor before switching to the seat.
		state = "sit_on_prop" if phase >= 0.64 else "open_chest"
		if state == "sit_on_prop":
			heading = -boat.global_basis.x
	return {"position": pos, "heading": heading, "state": state, "phase": phase}

static func seated_pose(boat: Node3D, seat: Vector3, phase: float = 0.0, stroke: float = 0.0) -> Dictionary:
	return {
		"position": boat.to_global(seat), "heading": -boat.global_basis.x,
		"state": "sit_on_prop", "phase": 0.0, "row_phase": phase, "row_strength": stroke,
	}

static func present(actor: Node3D, seconds: float) -> void:
	var pose: Dictionary = actor.get_meta(POSE_META)
	var heading: Vector3 = pose.heading
	actor.set("facing_dir", Facing.world_octant(heading))
	var state: String = pose.state
	var facing_dir: String = actor.get("facing_dir")
	var strength := float(pose.get("row_strength", 0.0))
	var drawn_stroke := false
	var frame_phase := float(pose.phase)
	if state == "sit_on_prop" and strength >= DRAWN_STROKE_MINIMUM:
		var view := Facing.view_direction(actor, facing_dir)
		var stroke: Dictionary = actor.call("_pick_clip_from_profile", "row", view)
		drawn_stroke = str(stroke.get("modular_definition", "")).ends_with("-row-" + view) and stroke.get("frames", []).size() >= 6
		if drawn_stroke:
			# The oar sweep peaks at phase zero, the authored reach of frame one.
			frame_phase = fposmod(float(pose.row_phase), TAU) / TAU
	actor.call("_resolve_and_apply_clip", "row" if drawn_stroke else state, facing_dir, false)
	var frames: Array = actor.get("active_clip_frames")
	if not frames.is_empty():
		actor.set("anim_frame_idx", mini(frames.size() - 1, int(frame_phase * frames.size())))
		actor.call("update_sprite_frame")
	actor.call("_apply_procedural_motion", seconds, Vector2.ZERO, state)

	var sprite := actor.get("sprite") as Sprite3D
	var camera := actor.get_viewport().get_camera_3d()
	if not drawn_stroke and strength > 0.0 and camera and sprite:
		var phase := float(pose.row_phase)
		var right := camera.global_basis.x
		var side := heading.normalized().dot(Vector3(right.x, 0.0, right.z).normalized())
		var reach := cos(phase) * strength
		# Project the reach along the boat, so turning the camera never reverses the action.
		sprite.rotation.z += -0.19 * side * reach
		sprite.scale.y *= 1.0 - 0.07 * (0.5 + 0.5 * reach) * strength
		sprite.position.y -= 0.06 * (0.5 + 0.5 * sin(phase)) * strength

static func apply_oar_stroke(oar: Node3D, rest: Vector3, side: float, phase: float, strength: float) -> void:
	if oar:
		oar.rotation = rest + Vector3((0.10 + sin(phase) * 0.29) * strength, side * cos(phase) * 0.41 * strength, 0.0)
