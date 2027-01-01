extends Node3D
const Cues = preload("res://combat/combat_cues.gd")
const ActionSfx = preload("res://combat/action_sfx.gd")
const Anchors = preload("res://characters/anchors.gd")
const NpcRuntime = preload("res://sprites/npc_runtime.gd")
const Conditions = preload("res://sprites/npc_condition_visuals.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
var controller: Node
var pools: Dictionary = {}
var clouds: Dictionary = {}
var soft: GradientTexture2D
var sound: AudioStreamPlayer
var sfx: Node
var action_events: Array[Dictionary] = []
var active_event: Dictionary = {}
var action_wait := 0.0
var audio_cache: Dictionary = {}
var cues: Node3D
var fallen: Dictionary = {}

func _ready() -> void:
	soft = GradientTexture2D.new()
	soft.width = 128
	soft.height = 128
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.55))
	gradient.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = gradient
	sound = AudioStreamPlayer.new()
	sound.volume_db = -12
	add_child(sound)
	sfx = ActionSfx.new()
	sfx.name = "CombatActionSfx"
	add_child(sfx)
	cues = Cues.new()
	cues.name = "CombatCues"
	cues.soft = soft
	add_child(cues)

func _reduced_motion() -> bool:
	var ui: Node = controller.ui
	if "preferences" in ui and is_instance_valid(ui.preferences) and ui.preferences.values.get("reducedMotion", false): return true
	if "ship_env" in ui and is_instance_valid(ui.ship_env): return bool(ui.ship_env.get("reduced_effects"))
	return "_fallback_reduced" in ui and ui._fallback_reduced

func _is_muted() -> bool:
	return controller == null or controller.ui == null or bool(controller.ui.get("audio_muted"))

func play_explore_cue(action_id: String, origin: Vector3, target_point := Vector3.INF, extra_color := Color(-1, -1, -1)) -> void:
	if is_instance_valid(cues):
		cues.explore_cue(action_id, origin, target_point, _reduced_motion(), extra_color)
	if is_instance_valid(sfx):
		sfx.play_basic_or_explore(action_id, _is_muted())

func play_basic_sfx(action_id: String) -> void:
	if is_instance_valid(sfx):
		sfx.play_basic_or_explore(action_id, _is_muted())

func _process(delta: float) -> void:
	if controller == null: return
	_advance_actions(delta)
	var reduced := _reduced_motion()
	for id in pools.keys():
		if not is_instance_valid(controller.token(id)):
			pools[id].queue_free()
			pools.erase(id)
			fallen.erase(id)
	for id in controller.rules.actors:
		var actor: Dictionary = controller.rules.actors[id]
		var body: Node3D = controller.token(id)
		if body == null or body.get_meta("pleamar_npc", false): continue
		Conditions.sync(body, actor, {"reduced_motion": reduced})
		var waiting: bool = (controller.rules.pending.get("kind", "") == "fortitude" and controller.rules.pending.get("owner", "") == id) or controller.rules.followups.any(func(followup): return followup.get("kind", "") == "fortitude" and followup.get("owner", "") == id)
		if waiting and body.char_profile.get("npc_species", "") == "zombie": body.set_meta("npc_fortitude_seen", true)
		if has_pending_visual(str(id)): continue
		if not waiting and body.has_meta("npc_fortitude_seen"):
			body.remove_meta("npc_fortitude_seen")
			if not actor.defeated and not body.has_meta("npc_collapsing"): body.play_action_animation("fortitude", 0.8)
		if waiting:
			if body.char_profile.has("npc_species"): NpcRuntime.collapse(body, delta)
			continue
		if not actor.defeated and body.has_meta("npc_collapsing"):
			NpcRuntime.recover(body)
		if not controller.rules.sequence.is_empty() and controller.rules.visual_queue.any(func(event): return event.get("target", "") == id): continue
		if actor.defeated:
			if body.char_profile.has("npc_species"):
				NpcRuntime.collapse(body, delta)
			else:
				if not fallen.has(id):
					var fall_duration := 0.0
					if _has_pose(body, "fall") and not reduced and body.is_visible_in_tree():
						body.play_action_animation("fall", 0.45)
						fall_duration = body.action_lock_timer
					else: body.play_action_animation("defeated")
					fallen[id] = {"body": body, "physics": body.is_physics_processing(), "collision": body.collision.disabled if body.collision else false, "fall_remaining": fall_duration}
					body.is_defeated = true
					body.set_physics_process(false)
					if body.collision: body.collision.set_deferred("disabled", true)
				var fall: Dictionary = fallen[id]
				if fall.fall_remaining > 0.0:
					if body.has_method("process_frame_animation"): body.process_frame_animation(delta)
					else: body._process_frame_animation(delta)
					fall.fall_remaining = maxf(0.0, float(fall.fall_remaining) - delta)
					if fall.fall_remaining == 0.0: body.play_action_animation("defeated")
				body._apply_procedural_motion(0, Vector2.ZERO, "fall" if fall.fall_remaining > 0.0 else "defeated")
			if not pools.has(id):
				var mesh := MeshInstance3D.new()
				var plane := PlaneMesh.new()
				plane.size = Vector2(2.2, 1.5) if body.target_height > 1.8 else Vector2(1.6, 1.1)
				mesh.mesh = plane
				var material := StandardMaterial3D.new()
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_texture = soft
				material.albedo_color = Color("8b242e") if actor.get("defeat_style", "") == "blood" else Color("7ba5cc")
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mesh.material_override = material
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mesh)
				pools[id] = mesh
			pools[id].material_override.albedo_color = Color("8b242e") if actor.get("defeat_style", "") == "blood" else Color("7ba5cc")
			var ground_basis: Basis = body.get_parent().global_basis
			pools[id].global_transform = Transform3D(ground_basis, body.global_position + ground_basis.y.normalized() * 0.025)
			pools[id].visible = body.is_visible_in_tree()
		elif pools.has(id):
			pools[id].queue_free()
			pools.erase(id)
			if fallen.has(id):
				var previous: Dictionary = fallen[id]
				fallen.erase(id)
				if previous.body != body: continue
				body.play_action_animation("idle")
				body._apply_procedural_motion(0.0, Vector2.ZERO, "idle")
				body.set_physics_process(body.is_visible_in_tree() and previous.physics)
				if body.collision: body.collision.set_deferred("disabled", previous.collision or not body.is_visible_in_tree())
				if body.is_physics_processing() and not reduced and _has_pose(body, "stand"): body.play_action_animation("stand", 0.45)
	var ids: Array = []
	for effect in controller.rules.effects:
		if effect.kind != "fog": continue
		var id: String = effect.actor
		ids.append(id)
		if not clouds.has(id):
			var root := Node3D.new()
			root.name = "FogVolume_" + id
			add_child(root)
			for i in range(18):
				var puff := Sprite3D.new()
				puff.texture = soft
				puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				var low_layer := i < 6
				puff.modulate = Color(0.36, 0.44, 0.50, 0.28) if low_layer else Color(0.62, 0.72, 0.78, 0.36)
				puff.no_depth_test = false
				var angle := i * 2.39996323
				var spread := sqrt((i + 0.5) / 18.0) * 4.4
				puff.pixel_size = (1.85 if low_layer else 1.65) * (5.6 - spread) / 128.0
				puff.position = Vector3(cos(angle) * spread, (0.28 if low_layer else 0.58) + 0.78 * (1.0 - spread / 5.6), sin(angle) * spread)
				root.add_child(puff)
			clouds[id] = root
		clouds[id].global_position = effect.point
		for puff in clouds[id].get_children():
			var phase: float = puff.get_index() * 2.39996323
			var breath := 1.0 if reduced else 1.0 + 0.07 * sin(Time.get_ticks_msec() * 0.0008 + phase)
			puff.scale = Vector3(1.0, 0.62 * breath, 1.0)
	for id in clouds.keys():
		if id not in ids:
			clouds[id].queue_free()
			clouds.erase(id)

func play(event: Dictionary) -> void:
	if event.get("type", "") != "action": return
	var snapshot := event.duplicate(true)
	snapshot["outcome"] = preload("res://combat/combat_rules.gd").presentation_result(event)
	snapshot["target_dead"] = controller.rules.actors.get(str(event.get("target","")),{}).get("dead",false)
	snapshot["target_defeated"] = event.get("target_defeated",controller.rules.actors.get(str(event.get("target","")),{}).get("defeated",false))
	action_events.append(snapshot)
	if active_event.is_empty(): _advance_actions(0.0)

func _advance_actions(delta: float) -> void:
	action_wait = maxf(0.0, action_wait - delta)
	if action_wait > 0.0: return
	active_event = {}
	while not action_events.is_empty():
		var event: Dictionary = action_events.pop_front()
		var duration := _play_now(event)
		if duration <= 0.0: continue
		active_event = event
		action_wait = duration + 0.06
		break

func has_pending_visual(id: String) -> bool:
	if not active_event.is_empty() and id in [str(active_event.get("actor", "")), str(active_event.get("target", ""))]: return true
	return action_events.any(func(event): return id in [str(event.get("actor", "")), str(event.get("target", ""))])

func _slash_style_for(action: Dictionary, event: Dictionary) -> String:
	if event.get("options", {}).get("sneak", false):
		return "sneak"
	var id := str(action.get("id", "")).to_lower()
	var dmg := str(action.get("damageType", "")).to_lower()
	if "claw" in id or id == "harpy-multiattack":
		return "claw"
	if dmg == "perforante" or id in ["dagger", "shortsword", "aoife-dagger", "zombie-bite", "ghoul-bite", "thorn-bite"]:
		return "pierce"
	if dmg == "contundente" or id in ["mace", "harpy-club", "unarmed", "zombie-slam", "zombie-grapple"] or id.begins_with("villager-unarmed"):
		return "blunt"
	return "slash"

func _play_now(event: Dictionary) -> float:
	if event.get("type", "") != "action": return 0.0
	var actor: Node3D = controller.token(str(event.actor))
	var target: Node3D = controller.token(str(event.target))
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return 0.0
	if target and not target.is_visible_in_tree(): target = null
	if actor.get_meta("pleamar_npc", false):
		if event.action.id in ["myconid-hallucination","myconid-pacify","myconid-rapport"]:
			if _reduced_motion() or not target: return 0.0
			var source := actor.global_position+Vector3.UP*float(actor.get_meta("height_meters",1.5))*0.72
			var end := target.global_position+Vector3.UP*float(target.get_meta("height_meters",1.5))*0.65
			var tint := Color("bd83ff") if event.action.id=="myconid-hallucination" else (Color("90ead1") if event.action.id=="myconid-pacify" else Color("fbd995"))
			var burst := create_tween()
			for i in 5:
				var point := source.lerp(end,i/4.0)
				burst.tween_callback(func(): cues.sparks(point,tint,0.28,4,false))
				burst.tween_interval(0.10)
			if event.hit and target!=actor:
				burst.tween_callback(func():
					if not is_instance_valid(target): return
					var motion := actor.get_node_or_null("FaunaActions") if is_instance_valid(actor) else null
					if motion: motion.react_spores(target)
				)
			return 0.95
		if not target or target == actor: return 0.0
		var arm := actor.get_node_or_null("OctopusActions")
		var quiet := _reduced_motion()
		if arm and event.action.get("presentation","") == "tentacle" and not quiet and event.outcome in ["hit","critical","miss"] and not event.target_defeated and target is PlayerToken:
			if arm.present_result(target,event.hit,event.outcome=="critical"):
				return 2.26
		if is_instance_valid(sfx):
			sfx.play_release(event.action, "attack", _is_muted())
		var fauna := actor.get_node_or_null("FaunaActions")
		if fauna and not quiet:
			var seconds: float = fauna.strike(target,event)
			if seconds > 0.0:
				var impact := create_tween()
				impact.tween_interval(0.5)
				impact.tween_callback(func():
					if is_instance_valid(actor) and is_instance_valid(target):
						_contact(event,actor,target,"attack",false)
				)
				return seconds
		_contact(event, actor, target, "attack", quiet)
		return 0.45
	if target and target != actor:
		var direction: Vector3 = target.global_position - actor.global_position
		if Vector2(direction.x, direction.z).length_squared() > 0.0001:
			actor.facing_dir = actor._dir_from_vector(Vector2(direction.x, direction.z))
	elif event.has("point") and str(event.get("target", "")).is_empty():
		var direction: Vector3 = event.point - actor.global_position
		if Vector2(direction.x, direction.z).length_squared() > 0.0001:
			actor.facing_dir = actor._dir_from_vector(Vector2(direction.x, direction.z))
	var action: Dictionary = event.action
	var animation: String = action.get("animationType", "melee")
	var view_dir: String = Facing.view_direction(actor, actor.facing_dir)
	var pose := pose_for(actor, action, view_dir)
	var clip: Dictionary = actor._pick_clip_from_profile(pose, view_dir)
	var duration := clampf(clip.get("frames", []).size() / maxf(1, float(clip.get("fps", 8))), 0.65, 2.0)
	actor.play_action_animation(pose, duration)
	duration = maxf(duration, float(actor.action_lock_timer))
	var reduced := _reduced_motion()
	var free_cast: bool = event.get("options", {}).has("free_cast")
	var projectile: bool = (free_cast or (is_instance_valid(target) and target != actor)) and cues.has_projectile(animation) and action.id not in ["burning-hands", "sacred-flame"]
	var release := clampf(duration * 0.38, 0.12, 0.62)
	if actor.char_profile.get("combat_gestures", false) and pose in ["attack_throw", "attack_arrow", "attack_unarmed", "attack"]:
		release = duration * 0.5
	if pose == "spell" and actor.char_profile.get("idle_hd", false):
		release = duration * 0.5
	if clip.has("release_frame"):
		release = float(clip.release_frame) / maxf(1.0, actor.active_clip_fps)
	var flight := 0.0
	if projectile and not reduced:
		var proj_speed := 12.5 if animation == "thrownWeapon" else (17.0 if action.id == "magic-missile" else 21.0)
		flight = clampf(actor.global_position.distance_to(event.point if free_cast else target.global_position) / proj_speed, 0.20, 0.44)
	if (projectile or animation in ["spell", "fireProjectile", "magicalProjectile", "radiantArrow"]) and actor.action_vfx_sprite:
		actor.vfx_timer = 0.0
		actor.action_vfx_sprite.hide()
	var is_melee: bool = not projectile and animation == "melee" and not bool(action.get("magical", false)) and not bool(action.get("healing", false))
	var sequence_tween := create_tween()
	sequence_tween.tween_interval(release)
	sequence_tween.tween_callback(func():
		if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
		if is_instance_valid(sfx):
			sfx.play_release(action, pose, _is_muted())
		cues.area(action, actor, event.get("point", actor.global_position), reduced)
		var contact := func():
			if free_cast:
				cues.spell_impact(action, event.point, event.point, reduced)
				if is_instance_valid(sfx) and not str(action.get("id", "")) in ["burning-hands", "detect-magic", "harpy-song"]:
					sfx.play_contact(action, "hit", _is_muted(), false)
			else:
				_contact(event, actor, target, pose, reduced)
		if projectile and (free_cast or (is_instance_valid(target) and target.is_visible_in_tree())):
			var start := _body_center(actor)
			var finish: Vector3 = event.point if free_cast else _body_center(target)
			if animation in ["arrow", "thrownWeapon"]:
				var aim := finish - start
				start += aim.normalized() * minf(aim.length() * 0.27, 0.54 if animation == "arrow" else 0.38)
				start.y += actor.target_height * (0.16 if animation == "thrownWeapon" else 0.11)
			if not event.get("hit", false) and event.get("kind", "") != "blocked" and not free_cast:
				var side := (finish - start).cross(Vector3.UP).normalized()
				finish += side * 0.48 + Vector3.UP * 0.12
			var launch_action := action
			if event.get("options", {}).get("sneak", false):
				launch_action = action.duplicate(false)
				launch_action["_sneak"] = true
			cues.launch(launch_action, start, finish, flight, reduced, contact)
		else:
			if is_melee and is_instance_valid(target) and target != actor:
				var slash_col: Color = cues.color_for(action)
				var dip := str(actor.get_meta("dipped_element", ""))
				if dip == "fire": slash_col = Color("ff7a2b")
				elif dip == "poison": slash_col = Color("76e84a")
				cues.slash(_body_center(actor), _body_center(target), slash_col, bool(event.get("hit", false)), reduced, _slash_style_for(action, event))
			contact.call()
	)
	return maxf(duration, release + flight + 0.34)

func pose_for(actor: Node3D, action: Dictionary, view: String) -> String:
	var animation := str(action.get("animationType", "melee"))
	var pose := "attack"
	if animation in ["arrow", "radiantArrow"]: pose = "attack_arrow"
	elif animation == "thrownWeapon": pose = "attack_throw"
	elif action.get("magical", false) or animation in ["spell", "fireProjectile", "magicalProjectile"]: pose = "spell"
	if str(action.id).ends_with("unarmed") and _has_pose(actor, "attack_unarmed"): pose = "attack_unarmed"
	if str(action.id).begins_with("fog-cloud"): pose = "spell_fog"
	if action.id == "feather-fall": pose = "spell_feather"
	var npc_pose: String = preload("res://sprites/npc_sprite_library.gd").action_pose(action)
	if actor.char_profile.get("npc_species", "") == "ghoul":
		if action.id == "ghoul-claws": return _fallback_pose(actor, "claw", view)
		if action.id == "ghoul-bite": return _fallback_pose(actor, "bite", view)
	if not npc_pose.is_empty() and actor.char_profile.has("npc_species"): pose = npc_pose
	if (pose == "attack_throw" and actor.char_key == "cleric") or (pose == "attack_arrow" and actor.char_key == "rogue"):
		return pose
	return _fallback_pose(actor, pose, view)

func _has_pose(actor: Node3D, pose: String) -> bool:
	var authored: Dictionary = actor.char_profile.get("clips", {}).get(pose, {})
	var directional: Dictionary = actor.char_profile.get("dir_states", {}).get(pose, {})
	return not authored.get("frames", []).is_empty() or not directional.is_empty()

func _fallback_pose(actor: Node3D, pose: String, view: String) -> String:
	if _has_pose(actor, pose): return pose
	if pose.begins_with("attack"):
		if actor.char_profile.get("dir_attack", {}).has(view): return "attack"
		return "attack" if _has_pose(actor, "attack") else "interact"
	if pose.begins_with("spell"): return "spell" if _has_pose(actor, "spell") else "interact"
	if pose.begins_with("hit"): return "hit"
	return pose

func _body_center(body: Node3D) -> Vector3:
	if body.get_meta("pleamar_npc", false):
		return body.global_position + Vector3.UP * float(body.get_meta("height_meters", 1.5)) * 0.35
	return body.global_position + Vector3.UP * body.target_height * 0.6

func _contact(event: Dictionary, actor: Node3D, target: Node3D, pose: String, reduced: bool) -> void:
	if not is_instance_valid(target) or not target.is_visible_in_tree(): return
	var action: Dictionary = event.action
	var metrics: Dictionary = Anchors.body_metrics(target)
	var center: Vector3 = metrics.center
	var color: Color = cues.color_for(action)
	var muted := _is_muted()
	var critical := bool(event.get("critical", false))
	var result: String = event.get("outcome",preload("res://combat/combat_rules.gd").presentation_result(event))
	if result in ["blocked","absorbed"] or action.id in ["shield","shield-of-faith"]:
		var dome_r := maxf(float(metrics.half_width) * 1.38, float(metrics.height) * 0.46)
		var dome_h := maxf(float(metrics.height) * 1.24, dome_r * 1.65)
		cues.ward_dome(center, Color("88c8ff") if result=="blocked" else color, dome_r, reduced, dome_h)
		cues.flash(center, color, maxf(1.0, dome_r * 1.45), reduced, "CombatWard")
		if is_instance_valid(sfx): sfx.play_contact(action, "blocked", muted, false)
		return
	if result == "heal":
		cues.spell_impact(action, target.global_position, center, reduced, metrics)
		cues.flash(center, color, maxf(1.15, float(metrics.height) * 0.92), reduced, "CombatHealing")
		if not reduced:
			var cv_h := target.get_node_or_null("CharacterVisual")
			if is_instance_valid(cv_h) and cv_h.has_method("set_effect") and not cv_h.extra_effects.has("blessed"):
				cv_h.set_effect("blessed", 0.80)
				var htw := create_tween()
				htw.tween_interval(0.28)
				htw.tween_method(func(v: float):
					if is_instance_valid(cv_h): cv_h.set_effect("blessed", v)
				, 0.80, 0.0, 0.62)
		if is_instance_valid(sfx): sfx.play_contact(action, "heal", muted, false)
		return
	if target.get_meta("pleamar_npc", false):
		if event.get("hit", false) and int(event.get("amount", 0)) > 0:
			cues.spell_impact(action, target.global_position, center, reduced, metrics)
			cues.flash(center, color, 1.05 if critical else 0.95, reduced, "CombatImpact")
			if not reduced:
				cues.sparks(center, color, 0.90 if critical else 0.66, 9 if critical else 6, false)
			if is_instance_valid(sfx):
				sfx.play_contact(action, "hit", muted, critical)
			var fauna := target.get_node_or_null("FaunaActions")
			if fauna: fauna.wound(event.get("target_defeated",false), reduced)
			var arm := target.get_node_or_null("OctopusActions")
			if arm:
				if arm.has_method("wound_contact"):
					arm.call("wound_contact",event,actor.global_position if is_instance_valid(actor) else center,reduced)
				if event.get("target_defeated",false):
					arm.retire_defeated(reduced)
				elif not reduced:
					arm.command("recoil")
		elif result in ["miss","saved"] and is_instance_valid(sfx):
			sfx.play_contact(action, "miss", muted, false)
		return
	if not event.get("hit", false):
		if is_instance_valid(sfx):
			sfx.play_contact(action, "miss", muted, false)
		if not reduced and target != actor and not target.is_defeated and target.char_profile.get("combat_gestures", false) and (result=="miss" or action.get("save",{}).get("ability","")=="dex"):
			target.play_action_animation("dodge", 0.57)
		return
	if result in ["hit","critical"] and action.get("damageType", "") not in controller.rules.actors.get(str(event.target), {}).get("immunities", []):
		cues.spell_impact(action, target.global_position, center, reduced, metrics)
		cues.flash(center, color, 1.35 if critical else 0.95, reduced, "CombatImpact")
		if not reduced:
			var aid_c := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
			var anim_c := str(action.get("animationType", ""))
			if anim_c in ["thrownWeapon", "arrow"] and is_instance_valid(actor):
				var imp_style := "sneak" if event.get("options", {}).get("sneak", false) else ("slash" if "axe" in aid_c else "pierce")
				cues.slash(_body_center(actor), center, color, true, false, imp_style)
			cues.sparks(center, color, 0.92 if critical else 0.68, 12 if critical else 8, false)
			if critical:
				cues.ripple(target.global_position, color, maxf(1.15, float(metrics.half_width) * 2.8), 0.42, false, 1.0)
		if is_instance_valid(sfx):
			sfx.play_contact(action, "hit", muted, critical)
		if not reduced:
			var aid_fx := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
			var dmg_fx := str(action.get("damageType", "")).to_lower()
			var cv := target.get_node_or_null("CharacterVisual")
			if is_instance_valid(cv) and cv.has_method("set_effect"):
				if (aid_fx == "ray-of-frost" or dmg_fx in ["frío", "frio", "cold"]) and not cv.extra_effects.has("frosted"):
					cv.set_effect("frosted", 0.90)
					var ftw := create_tween()
					ftw.tween_interval(0.32)
					ftw.tween_method(func(v: float):
						if is_instance_valid(cv): cv.set_effect("frosted", v)
					, 0.90, 0.0, 0.65)
				elif (aid_fx == "sacred-flame" or dmg_fx == "radiante") and not cv.extra_effects.has("blessed"):
					cv.set_effect("blessed", 0.92)
					var rtw := create_tween()
					rtw.tween_interval(0.24)
					rtw.tween_method(func(v: float):
						if is_instance_valid(cv): cv.set_effect("blessed", v)
					, 0.92, 0.0, 0.56)
		if target != actor and not target.is_defeated:
			var fauna := actor.get_node_or_null("FaunaActions") if is_instance_valid(actor) else null
			if fauna and not reduced and not event.get("target_defeated",false) and fauna.react(target):
				return
			var hit_pose := "hit_fire" if action.get("damageType", "") == "fuego" else "hit_arcane" if action.get("magical", false) or pose.begins_with("spell") else "hit_physical"
			target.play_action_animation(_fallback_pose(target, hit_pose, target.facing_dir), 0.45)
			if not target.is_npc and is_instance_valid(actor):
				var push: Vector3 = target.global_position - actor.global_position
				target.hit_direction = Vector3.ZERO if reduced else Vector3(push.x, 0, push.z)
	elif action.id in ["bless", "feather-fall", "entangle", "steady-aim", "arcane-recovery"]:
		cues.spell_impact(action, target.global_position, center, reduced, metrics)
		cues.flash(center, color, maxf(1.0, float(metrics.height) * 0.72), reduced, "CombatBoon")
		if not reduced and action.id == "bless":
			var cv_b := target.get_node_or_null("CharacterVisual")
			if is_instance_valid(cv_b) and cv_b.has_method("set_effect") and not cv_b.extra_effects.has("blessed"):
				cv_b.set_effect("blessed", 0.82)
				var btw := create_tween()
				btw.tween_interval(0.28)
				btw.tween_method(func(v: float):
					if is_instance_valid(cv_b): cv_b.set_effect("blessed", v)
				, 0.82, 0.0, 0.62)
		if is_instance_valid(sfx):
			sfx.play_contact(action, "boon", muted, false)
