extends SceneTree
const Mobile = preload("res://table/tactical_mobile.gd")
var lab
var effects := []
var errors := 0

func track(node: Node):
	if node.has_meta("spell"): effects.append(node.get_meta("spell"))

var checks := 0

func check(ok: bool, context: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ",context," ",lab.e.rules.last_error)

func _initialize():
	run.call_deferred()

func run():
	var table = root.get_node("StormwreckTable")
	table.show_start_screen()
	table.start_screen.find_child("CombatLab",true,false).pressed.emit()
	lab = table.lab
	lab.party = true
	lab.muted = true
	lab.restart()
	lab.actors.cues.child_entered_tree.connect(track)
	var e = lab.e
	e.ai = false
	check(e.rules.actors.size()==6 and e.player=="maria","team")
	for id in ["mia","mike","maria","zombie","zombie-2","zombie-3"]:
		var p: Dictionary = lab.actors.cast[id].profile
		for k in ["combat_idle","fall","hit","stand","dodge"]:
			check(p.clips[k].frames.size()>=8,id+" "+k)
		for dir in p.dir_attack: check(p.dir_attack[dir].frames.size()>=8,id+" "+dir)
		if id=="maria":
			for action in ["attack_arrow","attack_second","attack_throw","attack_unarmed","hit_physical","hit_fire","hit_arcane","guard","inspect","read_scroll","help","influence","interact","use_torch"]:
				check(p.clips[action].frames.size()>=8,action)
		if id in ["mia","mike"]:
			for action in ["idle","guard","combat_idle","hit","spell"]:
				var clip: Dictionary = p.clips[action]
				var looped: bool = action not in ["hit","spell"]
				check(clip.frames.size()==(48 if looped else 12) and clip.loop==looped,id+" "+action)
			check(p.clips.idle.frames[0].tex!=p.clips.combat_idle.frames[0].tex,id+" different stance")
		if e.is_hero(id): check(Mobile.state(lab,id).name==e.rules.actors[id].name,id+" own")
	check(not Mobile.state(lab,"zombie").has("hp"),"privacy")
	check(lab.issue("initiative",30,"mike"),"Mike")
	check(lab.issue("initiative",29,"mia"),"Mía")
	check(lab.issue("initiative",28,"maria"),"Trinity")
	check(lab.issue("all"),"initiative")
	lab.change_tab(3)
	await process_frame
	var viewer = lab.tools.find_child("SpriteViewer",true,false)
	check(viewer!=null and viewer.menu.item_count==54,"party viewer")
	for i in range(44,54):
		viewer.menu.select(i)
		viewer.reset(i)
		check(viewer.rail.max_value+1==[48,48,12,12,8][(i-44)%5],viewer.menu.get_item_text(i))
	lab.change_tab(0)
	check(not lab.issue("select","ray-of-frost","mia"),"seat")
	check(lab.issue("select","ray-of-frost","mike"),"select")
	check(lab.issue("aim",Vector2i(8,5),"mike"),"aim")
	check(lab.issue("confirm",null,"mike"),"confirm")
	check(lab.issue("roll",18,"mike"),"cast")
	check(lab.issue("roll",5,"mike"),"damage")
	check(e.rules.actors.zombie.hp==17 and lab.actors.cast.mike.pose=="spell","frost")
	await create_timer(.69).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://frost.png")
	await create_timer(.28).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://party.png")
	await create_timer(1.0).timeout
	check(lab.issue("end",null,"mike"),"pass turn")
	e.rules.actors.maria.hp = 2
	check(lab.issue("select","healing-word","mia"),"heal")
	check(lab.issue("aim",Vector2i(2,5),"mia"),"aim heal")
	check(lab.issue("confirm",null,"mia"),"confirm heal")
	check(lab.issue("roll",2,"mia"),"heal dice")
	check(e.rules.actors.maria.hp==7 and e.current().bonus_used and not e.current().action_used,"healing")
	check(Mobile.state(lab,"mia").slots==1,"slot")
	await create_timer(.62).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://healing.png")
	await create_timer(1.0).timeout
	check(lab.issue("select","sacred-flame","mia"),"flame")
	check(lab.issue("aim",Vector2i(8,5),"mia"),"aim flame")
	check(lab.issue("confirm",null,"mia"),"confirm flame")
	check(lab.issue("roll",2),"save")
	check(lab.issue("roll",4,"mia"),"flame damage")
	check(e.rules.actors.zombie.hp==13,"radiant")
	await create_timer(.61).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://flame.png")
	await create_timer(1.19).timeout
	for id in ["ray-of-frost","sacred-flame","healing-word"]:
		check(effects.has(id),id+" VFX")
	lab.restart()
	lab.actors.cues.child_entered_tree.connect(track)
	e.ai = false
	check(lab.issue("initiative",30,"mike") and lab.issue("all"),"second initiative")
	for i in 3:
		check(lab.issue("select","magic-missile","mike"),"dart")
		check(lab.issue("aim",Vector2i(8,5),"mike"),"dart aim")
		check(lab.issue("confirm",null,"mike"),"dart confirm")
		check(lab.issue("roll",2,"mike"),"dart roll")
	check(e.rules.actors.zombie.hp==13 and Mobile.state(lab,"mike").slots==1,"three darts one slot")
	check(lab.actors.cast.mike.pose=="spell","magic missile gesture")
	await create_timer(.68).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://missile.png")
	await create_timer(4.82).timeout
	check(effects.count("magic-missile")==6,"three trails and three impacts "+str(effects))
	var cues = lab.actors.cues
	check(cues.get_child_count()==0,"no lingering VFX")
	var calls := []
	var action := {"id":"ray-of-frost","animationType":"magicalProjectile"}
	cues.launch(action,Vector3.ZERO,Vector3.RIGHT,.1,true,func(): calls.append(1))
	cues.spell_impact(action,Vector3.ZERO,Vector3.UP,true)
	check(calls.size()==1 and cues.get_child_count()==0,"reduced motion")
	cues.launch(action,Vector3.ZERO,Vector3.RIGHT,.1,false,func(): calls.append(1))
	await create_timer(.38).timeout
	check(calls.size()==2 and cues.get_child_count()==0,"one contact per ray")
	check(lab.actors.queue.is_empty() and lab.actors.busy==0,"finished effects")
	print("PARTY checks=",checks," errors=",errors)
	table.close_lab()
	await process_frame
	await process_frame
	quit(0 if not errors else 1)
