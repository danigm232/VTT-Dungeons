extends Node
## Pleamar. Animate the display sprite only. Grid positions and rules stay authoritative.
const Registry = preload("res://characters/registry.gd")
const Cave = preload("res://scripts/pleamar/pleamar_structure.gd")
const FACING := {"s":"front","se":"near","e":"side","ne":"far","n":"rear","nw":"far","w":"side","sw":"near"}
const FUNGUS := "sw-violet-fungus"
const Tendril = preload("res://scripts/pleamar/pleamar_violet_tendril.gd")
const ATTACK := {"sw-stirge":"stirge-drain","sw-fume-drake":"drake-bite","sw-fire-snake":"snake-bite",FUNGUS:"violet-touch","sw-myconid-adult":"myconid-fist","sw-myconid-sprout":"sprout-fist","sw-sinensa":"myconid-fist"}
const RESPONSE := {"sw-stirge":"drain","sw-fume-drake":"choke","sw-fire-snake":"scorch",FUNGUS:"wither","sw-myconid-adult":"toxin","sw-myconid-sprout":"toxin","sw-sinensa":"toxin"}
var role := ""
var colony := false

func set_role(next: String) -> void:
	if state == "death": return
	if next == "recovered" and role == "ill": _start("rise",1.6)
	elif next == "ill": _start("",0.0)
	role = next

var tendril: Tendril
var builder: Node
var e: Dictionary
var body: Node3D
var spr: Sprite3D
var kind: String
var previous: Vector3
var state := ""
var elapsed := 0.0
var rest := 0.0
var duration := 0.0
var victim: Node3D
var connected := false
var was_perched := false
var last_visible := false
var origin := Vector3.ZERO
var idle_time := 0.0
var walk_left := 0.0
var travel_time := 0.0
var step_offset := Vector3.ZERO
var step_left := 0.0
const STEP_TIME := 0.36
var direction := "se"
var aura_energy := -1.0

func setup(owner_node: Node, entry: Dictionary) -> void:
	builder = owner_node
	e = entry
	body = e.node
	spr = e.sprite
	kind = e.char_id
	colony = kind.begins_with("sw-myconid") or kind == "sw-sinensa"
	if colony: role = e.pose
	previous = body.global_position
	if role == "healer":
		var toward: Vector3 = builder.spawned_npcs["NPC_B5_Sinensa"].node.global_position-previous
		e.facing_yaw = atan2(toward.x,toward.z)
	rest = e.phase
	idle_time = fmod(rest, 7.0)
	was_perched = e.has("roost_mode")
	last_visible = body.visible

func _start(pose: String, seconds: float) -> void:
	if tendril: tendril.hide()
	step_left = 0.0
	walk_left = 0.0
	idle_time = 0.0
	state = pose
	elapsed = 0.0
	duration = seconds
	origin = spr.position

func reset_ambush() -> void:
	_start("",0.0)
	victim = null
	connected = false
	previous = body.global_position
	spr.position = Vector3.ZERO

func strike(target: Node3D, event: Dictionary) -> float:
	if kind == FUNGUS and not body.get_meta("combat_revealed",false): return 0.0
	if state == "death" or role == "ill": return 0.0
	if event.action.id != ATTACK[kind] and not (kind=="sw-sinensa" and event.action.id=="sinensa-multi"): return 0.0
	if role == "meld": role = "idle"
	victim = target
	connected = event.outcome in ["hit", "critical"] and int(event.get("amount",0)) > 0
	_start("strike", (2.1 if connected else 0.95) if kind == "sw-stirge" else 1.2)
	return duration

func wound(dead: bool, reduced: bool) -> void:
	if kind == FUNGUS and not body.get_meta("combat_revealed",false): return
	if state == "death": return
	victim = null
	if dead:
		_start("death",1.0)
		if reduced: elapsed = duration
		var embers := body.get_node_or_null("ElementalEmberTrail") as CPUParticles3D
		if embers: embers.emitting = false
	elif not reduced and role not in ["ill","meld"]:
		_start("hurt",0.6 if colony else 0.5)

func react(target: Node3D) -> bool:
	if not connected or target != victim or not target is PlayerToken: return false
	return react_spores(target)

func react_spores(target: Node3D) -> bool:
	if not target is PlayerToken: return false
	var hero: String = {"cleric":"mia","wizard":"mike","rogue":"maria"}.get(target.char_key,"")
	if target.is_npc or hero.is_empty(): return false
	var pose: String = RESPONSE[kind]
	var key := hero+"-pleamar-"+pose
	var action := "pleamar_"+pose
	if not builder._clips.has(key): return false
	if not target.char_profile.clips.has(action):
		var definition: Dictionary = builder._clips[key]
		var frames := Registry._animation_frames(definition)
		if frames.size() != definition.runtimeFrames.size(): return false
		target.char_profile.clips[action] = {"frames":frames,"fps":10.0,"loop":false,"drawn_motion":true}
	var clip: Dictionary = target.char_profile.clips[action]
	clip.flip_h = not spr.flip_h
	target.play_action_animation(action,clip.frames.size()/10.0)
	return true

func _show(pose: String, seconds: float, flip: bool) -> void:
	if e.pose != pose and not builder._switch_pose(e,pose): return
	spr.flip_h = flip and not (kind=="sw-sinensa" and pose.ends_with("w"))
	var idx := floori(seconds*e.fps)
	if pose.begins_with("fallen") or pose.begins_with("rise") or pose in ["death","hurt","land","launch","strike","release","guard"] or pose.begins_with("rush") or pose.begins_with("flinch"):
		idx = mini(idx,e.frames.size()-1)
	else:
		idx %= int(e.frames.size())
	var tex: Texture2D = builder.rest_frame(kind,pose,e.frames,idx)
	if spr.texture != tex: builder._set_frame(spr,tex)

func _bearing_pose(prefix: String, bearing: String, fallback: String) -> String:
	if kind=="sw-sinensa" and bearing in ["sw","w","nw"] and builder._clips.has(kind+"-pleamar-"+prefix+bearing):
		return prefix+bearing
	var key: String = prefix + FACING[bearing]
	return key if builder._clips.has(kind+"-pleamar-"+key) else fallback

func _attack(home: Vector3) -> void:
	if not is_instance_valid(victim) or not victim.is_visible_in_tree():
		if tendril: tendril.hide()
		state = ""
		spr.position = home
		return
	var cam := get_viewport().get_camera_3d()
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	var toward := victim.global_position-body.global_position
	if toward.x*toward.x+toward.z*toward.z > 0.0001:
		e.facing_yaw = atan2(toward.x,toward.z)
	direction = builder._pick_camera_relative_dir8(body.global_position,e.facing_yaw)
	var flip := direction in ["w","sw","nw"]
	var strike_pose := _bearing_pose("rush", direction, "strike")
	var lateral := clampf(toward.slide(Vector3.UP).normalized().dot(right),-1.0,1.0)
	var h := float(victim.target_height) if victim is PlayerToken else float(victim.get_meta("height_meters",1.5))
	var reach: Vector3 = toward + Vector3.UP*(h*0.62 - e.visual_height*0.48)
	reach -= right*lateral*float(e.visual_height)*0.51
	if cam: reach += cam.global_basis.z*0.12
	var pull := smoothstep(0.18,0.5,elapsed)*(1.0-smoothstep(duration-0.42,duration,elapsed))
	if not connected: pull *= 0.58
	if kind == FUNGUS:
		spr.position = Vector3.ZERO
		_show(strike_pose,elapsed,flip)
		if not tendril:
			tendril = Tendril.new()
			body.add_child(tendril)
		var start := body.global_position+Vector3.UP*float(e.visual_height)*0.55
		start += right*lateral*0.22
		if cam: start += cam.global_basis.z*0.055
		var end := victim.global_position+Vector3.UP*h*0.58
		if cam: end += cam.global_basis.z*0.06
		# Retract before the wind-up drawing returns to its neutral pose.
		var extension := smoothstep(0.20,0.50,elapsed)*(1.0-smoothstep(0.58,0.96,elapsed))
		tendril.trace(start,end,extension*(1.0 if connected else 0.58),elapsed,connected)
		return
	if colony:
		reach.y = 0.0
		reach = reach.limit_length(float(e.visual_height)*0.12)
	if kind == "sw-fire-snake":
		reach.y = 0.0
		reach = reach.limit_length(0.4)
	spr.position = origin.lerp(home,smoothstep(0.5,duration,elapsed)).lerp(reach,pull)
	if kind == "sw-stirge" and elapsed >= 0.5:
		if connected and elapsed < 1.5:
			_show(_bearing_pose("drink",direction,"feed"),elapsed-0.5,flip)
		else:
			var drop := elapsed-(1.5 if connected else 0.5)
			if strike_pose == "strike": _show("release",drop,flip)
			else: _show(strike_pose,0.6+drop,flip)
	elif not connected and elapsed>=0.5:
		# A miss retracts before the bite closes or the smoke is released.
		_show(strike_pose,maxf(0.0,0.49-(elapsed-0.5)),flip)
	else:
		_show(strike_pose,elapsed,flip)

func tick(delta: float) -> void:
	var displacement := body.global_position-previous
	var moved := displacement.slide(Vector3.UP)
	# A DM-directed move ends the staging pose. Meld is not a rules condition.
	if role=="meld" and moved.length_squared()>0.000001: role="idle"
	previous = body.global_position
	var perched: bool = body.get_meta("roost_state","") in ["hanging","wall_cling"]
	var bug := kind == "sw-stirge"
	var snake := kind == "sw-fire-snake"
	if not last_visible and snake and state.is_empty(): _start("guard",1.0)
	last_visible = true
	var launching := was_perched and not perched
	var returning := not was_perched and perched
	# The DM switches the tactical root between wall and swarm immediately.
	# Preserve the previous world position of the artwork through that change.
	if (launching or returning) and state not in ["death","strike","hurt"]:
		_start("return" if returning else "launch",0.8)
		origin -= displacement
	elif bug and state == "launch" and moved.length()>0.5:
		origin -= displacement
	was_perched = perched
	rest += delta
	elapsed += delta
	if elapsed >= duration and state != "death":
		if tendril and tendril.visible: tendril.hide()
		state = ""
		victim = null
	if state.is_empty() and perched:
		var hanging: bool = e.roost_mode == "hanging"
		_show("roost" if hanging else "feed",rest,spr.flip_h)
		spr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		spr.offset = Vector2.ZERO
		spr.rotation = e.roost_rot
		if hanging: spr.rotation.z -= PI
		spr.position = Vector3.UP*sin(rest*2.0)*0.012
		return
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.rotation = Vector3.ZERO
	var home: Vector3 = Vector3.UP*(float(e.hover_y)+sin(rest*e.bob_speed)*e.bob_amp)
	if bug and e.has("orbit_radius") and not perched:
		var ph: float = rest*e.orbit_speed
		var radius := float(e.orbit_radius)*(1.45 if builder.stirges_alerted else 0.85)
		home += Vector3(sin(ph),0,sin(ph*2.0)*0.55)*radius
		e.facing_yaw = atan2(cos(ph),1.1*cos(ph*2.0))
	if state == "death":
		if colony:
			direction = builder._pick_camera_relative_dir8(body.global_position,e.facing_yaw)
			_show(_bearing_pose("fallen",direction,"death"),elapsed,direction in ["w","sw","nw"])
		else: _show("death",elapsed,spr.flip_h)
		var floor_y := 0.0
		if bug:
			floor_y = float(builder._sea_level_y if e.room_id=="b1" else Cave.ELEV_CAVE_MAIN)-body.position.y
		spr.position = origin.lerp(Vector3.UP*floor_y,smoothstep(0.08,0.65,elapsed))
		var aura := body.get_node_or_null("ElementalAuraLight") as OmniLight3D
		if aura:
			if aura_energy < 0: aura_energy = aura.light_energy
			aura.light_energy = aura_energy*(1.0-smoothstep(0.12,0.85,elapsed))
		if kind == "sw-fume-drake": spr.modulate.a = 1.0-smoothstep(0.62,1.0,elapsed)
		return
	if state == "strike":
		_attack(home)
		return
	if state.is_empty() and moved.length_squared()>0.000001 and moved.length()<=Cave.TILE_METERS*sqrt(2.0)+0.01:
		e.facing_yaw = atan2(moved.x,moved.z)
		walk_left = 0.18
		if moved.length()>=Cave.TILE_METERS*0.5:
			# Interpolate just the display for a single snapped grid step.
			step_offset = -moved
			step_left = STEP_TIME
	elif moved.length_squared()>0.000001:
		step_left = 0.0
		walk_left = 0.0
	step_left = maxf(0.0,step_left-delta)
	walk_left = maxf(0.0,walk_left-delta)
	direction = builder._pick_camera_relative_dir8(body.global_position,e.facing_yaw)
	var flip := direction in ["w","sw","nw"]
	spr.position = home
	if role in ["ill","meld"] or state=="rise":
		var prefix := "rise" if state=="rise" else ("sick" if role=="ill" else str(e.get("dream","trance")))
		_show(_bearing_pose(prefix,direction,role),elapsed if state=="rise" else rest,flip)
		spr.position = Vector3.ZERO
		return
	if state == "hurt":
		_show(_bearing_pose("flinch",direction,"hurt"),elapsed,flip)
		return
	if state == "return":
		spr.position = origin.lerp(Vector3.ZERO,smoothstep(0.0,0.78,elapsed))
		_show("launch",maxf(0.0,0.79-elapsed),flip)
		return
	if state != "":
		if state == "launch":
			spr.position = origin.lerp(home,smoothstep(0.0,0.78,elapsed))
			spr.position.y -= 0.18*sin(PI*elapsed/0.8)
		_show(state,elapsed,flip)
		return
	if walk_left>0 or step_left>0 or (bug and e.has("orbit_radius")):
		idle_time = 0.0
		travel_time += delta
		if step_left>0: spr.position += step_offset*smoothstep(0.0,STEP_TIME,step_left)
		_show(_bearing_pose("move",direction,"crawl" if snake else FACING[direction]),travel_time,flip)
		return
	travel_time = 0.0
	if kind == "sw-fume-drake":
		idle_time = 0.0 if walk_left>0 else fmod(idle_time+delta,16.0)
		if idle_time>=14.0:
			var t := idle_time-14.0
			spr.position.y *= 1.0-smoothstep(0.0,0.72,t)+smoothstep(1.2,2.0,t)
			_show("land" if t<1.2 else "launch",t if t<1.2 else t-1.2,flip)
			return
	if role == "healer":
		_show(_bearing_pose("nurse",direction,role),rest,flip)
	elif role == "compost":
		var phase := fmod(rest,7.8)
		_show(_bearing_pose("gather" if phase<1.8 else "carry",direction,role),phase,flip)
	else: _show(_bearing_pose("",direction,FACING[direction]),rest,flip)
