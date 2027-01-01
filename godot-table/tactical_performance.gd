extends Node3D
const Sprites = preload("res://scripts/character_sprite_catalog.gd")
const Facing = preload("res://sprites/sprite_facing.gd")
const NPC = preload("res://sprites/npc_sprite_library.gd")
const Cues = preload("res://combat/combat_cues.gd")
const Catalog = preload("res://combat/combat_catalogue.gd")
const Library = preload("res://sprites/sprite_library.gd")
const ActionSfx = preload("res://combat/action_sfx.gd")
const STEP_SECONDS := .26
const Party = preload("res://table/party_motion.gd")
const Motion = preload("res://table/combat_motion.gd")
var cues := Cues.new()
var sfx := ActionSfx.new()
var cast := {}
var encounter
var audio
var busy := 0.0
var muted := false
var sounds := {}
var queue := []
var slash_mat := StandardMaterial3D.new()

func setup(e,director) -> void:
	encounter = e
	audio = director
	add_child(cues)
	add_child(sfx)
	slash_mat.vertex_color_use_as_albedo = true
	slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for a in e.rules.actors.values():
		var sprite := Sprite3D.new()
		sprite.name = a.id
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sprite.shaded = false
		add_child(sprite)
		var profile := motion_profile(a.skin,a.get("ground_scale",{}))
		var badge := Label3D.new()
		badge.text = a.name
		badge.font_size = 34
		badge.outline_size = 9
		badge.pixel_size = .008
		badge.modulate = Color("ffe4ac") if a.kind=="player" else Color("f6c6b7")
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(badge)
		cast[a.id] = {"sprite":sprite,"badge":badge,"profile":profile,"feet":a.position,
			"rest_time":fposmod(cast.size()*.813,3.8),"pose":"","elapsed":0.0,"duration":0.0,"dir":"e" if a.kind=="player" else "w"}
	e.cue.connect(receive)
	_process(0)

static func motion_profile(skin: String,ground_scale: Dictionary) -> Dictionary:
	# Keep the cached map profiles untouched, sharing textures but not clip aliases.
	var profile: Dictionary
	if skin in ["cleric","wizard"]:
		profile = Party.caster(skin)
	elif NPC.supports(skin):
		profile = Sprites.get_character_clips(skin).duplicate(true)
		var clips: Dictionary = profile.clips
		if clips.has("fortitude"):
			# Duck below the blow and return to guard. No impact or idle loop.
			var down: Array = clips.fall.frames
			var up: Array = clips.fortitude.frames
			clips.dodge = {"fps":14.0,"loop":false,"frames":[down[0],down[1],down[2],up[2],up[3],up[4],up[5],up[7]]}
			clips.fortitude = clips.fortitude.duplicate()
			clips.fortitude.frames = clips.stand.frames.slice(0,4)+up
	else:
		var states := ["combat-idle","attack-arrow","hit","stand","fall"]
		for dir in Library.DIRECTIONS:
			states.append("moving-"+dir)
		profile = Catalog.sprite_profile(skin,states)
		for index in Library.DIRECTIONS.size():
			var attack := Library._row(skin+"-attack",index,10,false)
			if not attack.is_empty(): profile.dir_attack[Library.DIRECTIONS[index]] = attack
		Motion.install(profile,skin)
		for key in ["prone","defeated"]:
			var frames: Array = Catalog.load_data().frames[skin].get(key,{}).get("frames",[])
			if frames.is_empty(): continue
			var ground: Dictionary = Sprites._load_trimmed_single(frames[0].url,ground_scale.get(key,1.0))
			if not ground.is_empty(): profile.clips[key] = {"frames":[ground],"fps":1,"loop":false}
	preload("res://table/idle_motion.gd").install(profile,skin)
	if skin=="rogue" and profile.get("idle_hd",false): Party.rogue(profile)
	if profile.clips.has("fall"):
		profile.clips.death = {"frames":[profile.clips.fall.frames[-1]],"fps":1,"loop":false}
	profile.hero_skin = skin
	return profile

static func action_pose(action: Dictionary) -> String:
	if action.get("magical",false) or action.get("healing",false) or action.get("animationType","")=="magicalProjectile": return "spell"
	var npc := NPC.action_pose(action)
	if npc!="": return npc
	if action.id=="unarmed": return "attack_unarmed"
	if action.id=="offhand": return "attack_offhand" if action.get("dual",true) else "attack_second"
	return {"arrow":"attack_arrow","thrownWeapon":"attack_throw"}.get(action.animationType,"attack")

static func strike_pose(event: Dictionary) -> String:
	var weapon := action_pose(event.action)
	return "sneak_"+weapon if event.get("options",{}).get("sneak",false) else weapon

func sound(path: String,pitch:=1.0,db:=-10.0) -> void:
	if muted: return
	if path.begins_with("sfx-"):
		audio.play_sfx(path,null,.5)
		return
	if not sounds.has(path): sounds[path] = load(path)
	var voice := AudioStreamPlayer.new()
	voice.stream = sounds[path]
	voice.volume_db = db
	voice.pitch_scale = pitch
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func pose(id: String,key: String,seconds: float) -> void:
	var item: Dictionary = cast[id]
	item.pose = key
	item.stride = 0.0
	item.duration = seconds
	item.elapsed = 0.0

func clip_for(item: Dictionary,key: String) -> Dictionary:
	var profile: Dictionary = item.profile
	var dir := Facing.view_direction(item.sprite,item.dir)
	var authored := preload("res://sprites/hero_combat.gd").clip(profile.get("hero_skin", ""), dir, key)
	if not authored.is_empty(): return authored
	if key in ["attack","walk","run"] and profile.get("dir_"+key,{}).has(dir): return profile["dir_"+key][dir]
	if profile.get("dir_states",{}).get(key,{}).has(dir): return profile.dir_states[key][dir]
	return profile.clips.get(key,profile.clips.get("combat_idle",{}))

func _process(delta: float) -> void:
	busy = maxf(0,busy-delta)
	if busy==0 and not queue.is_empty(): play(queue.pop_front())
	for id in cast:
		var a: Dictionary = encounter.rules.actors[id]
		var item: Dictionary = cast[id]
		item.elapsed += delta
		# Continue independent breathing through turn changes and attacks.
		item.rest_time += delta
		var active: bool = item.elapsed<item.duration
		var pending: Dictionary = encounter.rules.pending
		var preparing: bool = not active and pending.get("actor","")==id and pending.kind in ["attack","damage"]
		var key: String = "combat_idle"
		if active: key = item.pose
		elif preparing:
			item.dir = Facing.world_octant(encounter.rules.actors[pending.target].position-a.position)
			key = strike_pose(pending)
		elif not item.get("waiting",false):
			if a.dead: key = "death"
			elif a.defeated or "inconsciente" in a.conditions: key = "defeated"
			elif "derribada" in a.conditions: key = "prone"
			elif a.get("hidden",false): key = "stealth"
			elif a.stance=="ready" and a.readied_action!="":
				key = action_pose(encounter.rules.action_for(id,a.readied_action))
				preparing = true
		var clip := clip_for(item,key)
		if clip.is_empty(): continue
		var count: int = clip.frames.size()
		var index := floori(item.elapsed*clip.fps)
		if key=="combat_idle" and not active: index = floori(item.rest_time*clip.fps)
		elif preparing: index = 0
		elif active and item.get("stride",0.0)>0: index = floori(count*item.elapsed/(2*item.stride))
		elif active: index = floori(count*item.elapsed/item.duration)
		var f: Dictionary = clip.frames[index%count if clip.loop else mini(count-1,index)]
		var sprite: Sprite3D = item.sprite
		sprite.texture = f.tex
		sprite.flip_h = f.get("flip_h",false) or clip.get("flip_h",false)
		if (key == "hit" and a.kind != "player" or key in ["attack_arrow","attack_throw","attack_unarmed","dodge","stealth","stand","fortitude","fall","prone","defeated","death"]) and not clip.has("hero_sheet") and not item.profile.get("dir_states",{}).has(key) and Facing.view_direction(sprite,item.dir) in ["w","nw","sw"]:
			sprite.flip_h = not sprite.flip_h
		var h: float = a.height*f.height_scale
		sprite.pixel_size = h/maxf(1,f.tex.get_height())
		sprite.position = item.feet+Vector3.UP*h*(.5+f.get("floor_offset",0))
		if key.begins_with("hit"):
			sprite.position += Facing.recoil(item.get("push", Vector3.ZERO), item.elapsed)
		item.badge.position = item.feet+Vector3.UP*(a.height+.38)
		item.badge.visible = not a.defeated or item.get("waiting",false)

func receive(event: Dictionary) -> void:
	if event.type=="dice":
		sound("sfx-dice-roll")
		return
	if busy>0 and event.type!="area": queue.append(event)
	else: play(event)

func play(event: Dictionary) -> void:
	match event.type:
		"move":
			var item: Dictionary = cast[event.actor]
			var gait: String = event.get("gait","walk")
			var seconds: float = {"run":.20,"crawl":.43,"stealth":.34}.get(gait,STEP_SECONDS)
			busy = seconds*(event.path.size()-1)
			pose(event.actor,gait,busy)
			item.stride = seconds
			var tween := create_tween()
			for i in range(1,event.path.size()):
				var step: Vector3 = event.path[i]
				var prev: Vector3 = event.path[i-1]
				tween.tween_callback(func():
					item.dir = Facing.world_octant(step-prev)
					if gait not in ["crawl","stealth"]:
						sound("res://pecio/assets/audio/pecio/deck-step-a.ogg",1.14,-17)
						sparks(prev,Color("d4c6a9"),.22))
				tween.tween_method(func(t): item.feet = prev.lerp(step,t),0.0,1.0,seconds)
		"fortitude":
			pose(event.actor,"fortitude",1.04)
			busy = 1.04
		"stand","fall":
			pose(event.actor,event.type,.72)
			busy = .72
		"basic":
			var item: Dictionary = cast[event.actor]
			var key: String = Motion.BASIC.get(event.action.id,"interact")
			var dest: Vector3 = event.get("point",item.feet)
			if cast.has(event.get("target","")): dest = cast[event.target].feet
			if dest.distance_squared_to(item.feet)>.01: item.dir = Facing.world_octant(dest-item.feet)
			var clip := clip_for(item,key)
			if not clip.is_empty():
				var duration := clampf(clip.frames.size()/float(clip.fps),.36,1.25)
				pose(event.actor,key,duration)
				if event.action.id not in ["dash","disengage","hide","dodge","improvise"]: busy = duration
			cues.explore_cue(str(event.action.id), item.feet, dest, false)
			sfx.play_basic_or_explore(str(event.action.id), muted)
		"end": sound("res://combat/audio/spell.ogg",.78)
		"area": contact(event)
		"action":
			var a: Dictionary = encounter.rules.actors[event.actor]
			var t: Dictionary = encounter.rules.actors[event.target]
			var item: Dictionary = cast[a.id]
			cast[t.id].waiting = true
			item.dir = Facing.world_octant(t.position-a.position)
			var key := strike_pose(event)
			var clip := clip_for(item,key)
			var length := clampf(clip.frames.size()/float(clip.fps),.42,1.1)
			# First frame showing the release, indexed from zero.
			var lead := 3 if key.begins_with("sneak_") else 0
			var impact: int = lead+int({"attack_arrow":3,"attack_throw":4}.get(key.trim_prefix("sneak_"),(clip.frames.size()-lead)>>1))
			impact = int(clip.get("release_frame", impact))
			var release: float = length*mini(impact,clip.frames.size()-1)/clip.frames.size()
			var start: Vector3 = a.position+Vector3.UP*a.eye
			var finish: Vector3 = t.position+Vector3.UP*t.eye
			if key=="spell":
				start.y -= a.eye*.29
				start += (finish-start).normalized()*.32
			if clip.has("release_frame"):
				var aim := finish - start
				start.y = a.position.y + a.height * (0.71 if key.ends_with("attack_arrow") else 0.76)
				start += aim.normalized() * minf(aim.length() * .27, .54 if key.ends_with("attack_arrow") else .38)
			elif key.ends_with("attack_throw"):
				start += (finish-start).normalized()*.41
			var flight := clampf(start.distance_to(finish)/(12.5 if key.ends_with("attack_throw") else 21.0),.20,.65) if event.action.id!="sacred-flame" and cues.has_projectile(event.action.animationType) else 0.0
			busy = maxf(length,release+flight+.62)
			pose(a.id,key,length)
			if a.get("voice","")=="undead": sound("res://pecio/assets/audio/pecio/zombie-moaning.ogg")
			if event.get("options",{}).get("sneak",false): sparks(start,Color("a692ed"),.8)
			var tween := create_tween()
			tween.tween_interval(release)
			tween.tween_callback(func():
				if key=="spell":
					halo(start,cues.color_for(event.action),1.0)
				sfx.play_release(event.action, key, muted)
				if flight:
					cues.launch(event.action,start,finish,flight,false,contact.bind(event))
				else:
					if key!="spell": slash(start,finish,event.hit)
					contact(event))

func slash(start: Vector3,finish: Vector3,hit: bool) -> void:
	var axis := (finish-start).normalized()
	var side := (axis.cross(Vector3.UP)+Vector3.UP*.43).normalized()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		for v in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
			var t: float = (i+v[0])/16.0
			var angle := (t-.5)*1.65
			var offset := cos(angle)*axis+sin(angle)*side
			var color := Color("ffe6aa") if hit else Color("94adbc")
			surface.set_color(Color(color,sin(t*PI)*(.85 if hit else .42)))
			surface.add_vertex(offset*(.92-v[1]*.135*sin(t*PI)))
	var arc := MeshInstance3D.new()
	arc.mesh = surface.commit()
	arc.position = finish-axis*.92
	arc.material_override = slash_mat.duplicate()
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arc)
	var tween := arc.create_tween()
	arc.rotate(axis,-.31)
	tween.set_parallel()
	tween.tween_property(arc,"quaternion",Quaternion(axis,.45),.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(arc.material_override,"albedo_color:a",0.0,.22)
	tween.chain()
	tween.tween_callback(arc.queue_free)

func halo(at: Vector3,tint: Color,diameter: float) -> void:
	if cues.soft==null:
		var texture := GradientTexture2D.new()
		texture.width = 96
		texture.height = 96
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5,.5)
		texture.fill_to = Vector2(1,.5)
		texture.gradient = Gradient.new()
		texture.gradient.offsets = PackedFloat32Array([0,.16,.42,1])
		texture.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.75),Color(1,1,1,.24),Color(1,1,1,0)])
		cues.soft = texture
	cues.flash(at,tint,diameter,false,"ImpactGlow")

func ripple(at: Vector3,tint: Color,healing: bool) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .49
	torus.outer_radius = .525
	torus.rings = 40
	torus.ring_segments = 5
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := cues._material(tint).duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material_override = material
	add_child(ring)
	ring.position = at
	ring.scale = Vector3.ONE*.28
	var tween := ring.create_tween().set_parallel()
	var seconds := .55 if healing else .27
	tween.tween_property(ring,"scale",Vector3.ONE*(1.25 if healing else 1.8),seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if healing: tween.tween_property(ring,"position:y",at.y+1.03,seconds)
	tween.tween_property(material,"albedo_color:a",0.0,seconds)
	tween.chain().tween_callback(ring.queue_free)

func sparks(point: Vector3,color: Color,scale_m: float,rising:=false) -> void:
	var dust := scale_m<.3
	var shard := PrismMesh.new()
	shard.size = Vector3(.076,.26,.055)*scale_m
	for i in (4 if dust else 10):
		var mote := MeshInstance3D.new()
		mote.mesh = shard
		mote.material_override = cues._material(color.lightened(.48) if i%3==0 else color)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		var theta := i*2.39996
		var radial := Vector3(cos(theta),0,sin(theta))
		var d := (radial*(.46 if rising else 1.1)+Vector3.UP*(.35+.3*(i%4)))*scale_m
		mote.position = point+radial*(.26 if rising else .03)
		mote.rotation = Vector3(.15,theta,0 if rising else -.88)
		var duration := (.54 if rising else .24)+.033*(i%4)
		var tween := mote.create_tween().set_parallel()
		tween.tween_property(mote,"position",mote.position+d,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(mote,"scale",Vector3.ZERO,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(mote.queue_free)

func contact(event: Dictionary) -> void:
	var a: Dictionary = encounter.rules.actors[event.target]
	var hit: bool = event.get("hit",true)
	var critical: bool = event.get("critical",false)
	cast[a.id].waiting = false
	var healing: bool = event.get("action",{}).get("healing",false)
	var reaction := "hit"
	if cast[a.id].profile.get("combat_gestures",false):
		var action: Dictionary = event.get("action",{})
		reaction = "hit_fire" if action.get("damageType","")=="fuego" or event.type=="area" else "hit_arcane" if action.get("magical",false) else "hit_physical"
	if a.defeated: reaction = "fall"
	elif not hit: reaction = "dodge"
	if not healing:
		var seconds := 0.58
		if reaction.begins_with("hit") and a.kind == "player":
			var clip := clip_for(cast[a.id], reaction)
			if not clip.is_empty(): seconds = clip.frames.size() / maxf(12.0, clip.fps)
			var source: Dictionary = encounter.rules.actors.get(event.get("actor", ""), a)
			var push: Vector3 = a.position - source.position
			cast[a.id].push = Vector3(push.x,0,push.z)
		pose(a.id,reaction,seconds)
	var label := Label3D.new()
	label.text = (("¡Crítico!  " if critical else "")+"−%d"%event.amount) if hit else "Fallo"
	label.modulate = Color("ffd579") if critical else Color("ffac8c") if hit else Color("b8deee")
	if healing:
		label.text = "+%d"%event.amount
		label.modulate = Color("7bf6bc")
	label.font_size = 60 if critical else 46
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .011
	add_child(label)
	label.position = a.position+Vector3.UP*(a.height+.75)
	if hit:
		var effect: Dictionary = event.get("action",{})
		var tint := Color("78ffce") if healing else Color("ff9f45") if event.type=="area" else cues.color_for(effect)
		var point: Vector3 = a.position+Vector3.UP*(a.eye*.74)
		cues.spell_impact(effect,a.position,point,false)
		halo(point,tint,1.10 if critical else 0.68)
		if effect.get("magical",false) or effect.get("animationType","")=="magicalProjectile" or critical or event.type=="area" or healing:
			ripple(a.position+Vector3.UP*.13,tint,healing)
		sparks(a.position+Vector3.UP*.25 if healing else point,tint,.95 if critical or healing else .66,healing)
		sfx.play_contact(effect, "heal" if healing else "hit", muted, critical)
	else:
		sfx.play_contact(event.get("action", {}), "miss", muted, false)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label,"position:y",label.position.y+.9,.85)
	tween.tween_property(label,"modulate:a",0.0,.44).set_delay(.43)
	tween.chain().tween_callback(label.queue_free)
