extends SceneTree
var table
var token := ""
var serial := 0
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",reason)

func post(data: Dictionary,expected:=200) -> Dictionary:
	var request := HTTPRequest.new()
	root.add_child(request)
	request.timeout = 12
	request.request("http://127.0.0.1:%d/control"%table.lan.port,["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(data))
	var reply: Array = await request.request_completed
	request.queue_free()
	if reply[1]==0: print("Transport ",reply[0]," port ",table.lan.port," active ",table.lan.is_processing())
	check(reply[1]==expected,str(data.get("op",data.event))+" HTTP "+str(reply[1]))
	if not reply[3].size(): return {}
	return JSON.parse_string(reply[3].get_string_from_utf8())

func packet(op: String,arg: Variant=null) -> Dictionary:
	serial += 1
	return {"event":"tactical","op":op,"arg":arg,"epoch":table.epoch,"token":token,
		"revision":table.lab.e.revision,"command_id":str(serial)}

func run() -> void:
	table = root.get_node("StormwreckTable")
	if not table.lan.available:
		printerr("Use -- --table-test --table-test-lan --table-test-port=48965")
		quit(1)
		return
	table.show_start_screen()
	table.open_lab()
	await process_frame
	var lab = table.lab
	await create_timer(.5).timeout
	var join := await post({"event":"join","actor":lab.e.player})
	if not join.has("token"):
		quit(1)
		return
	token = join.token
	check(join.state.lab.initiative,"player initiative")
	var other := await post({"event":"join","actor":"mia"})
	check(not other.state.lab.has("hp"),"spectator")
	var fake := packet("initiative",20)
	fake.token = other.token
	await post(fake,409)
	await post(packet("initiative",25))
	lab.issue("all")
	await post(packet("edit",{}),409)
	await post(packet("maneuver","invalid"),409)
	var gesture := await post(packet("maneuver","drink-potion"))
	check(gesture.state.lab.pending=="basic","guided gesture")
	await post(packet("roll",1),409)
	await post(packet("cancel"))
	check(not lab.e.current().action_used,"cancel without spending")
	await post(packet("select","cone"),409)
	var stale := packet("end")
	await post(packet("select","shortbow"))
	await post(stale,409)
	var target := packet("aim")
	target.merge({"x":8,"z":5})
	var preview := await post(target)
	check(preview.state.lab.can_confirm,"preview")
	var shot := await post(packet("confirm"))
	var wire := JSON.stringify(shot.state)
	check(not ("contra CA" in wire or "armorClass" in wire or "dm_token" in wire or "maxHp" in wire or "profile" in wire),"private defenses")
	var attack := packet("roll",20)
	await post(attack)
	await post(attack)
	check(lab.e.rules.pending.kind=="damage","retry idempotent")
	await post(packet("roll",9))
	check(lab.e.rules.actors.zombie.hp==10 and lab.e.current().ammunition.arrow==19,"resolved exactly once")
	await create_timer(1.6).timeout
	await post(packet("end"))
	await post(packet("end"),409)
	lab.party = true
	lab.restart()
	await process_frame
	await create_timer(.5).timeout
	var mage := await post({"event":"join","actor":"mike"})
	if not mage.has("token"):
		quit(1)
		return
	token = mage.token
	check(mage.state.lab.name=="Mike" and mage.state.lab.slots==2 and mage.state.lab.ammo.is_empty(),"wizard seat")
	await post(packet("initiative",30))
	token = other.token
	var cleric := await post(packet("initiative",29))
	check(cleric.state.lab.name=="Mía" and cleric.state.lab.hp==lab.e.rules.actors.mia.hp,"cleric seat")
	lab.issue("all")
	await post(packet("select","healing-word"),409)
	token = mage.token
	await post(packet("select","ray-of-frost"))
	check(lab.e.selection=="ray-of-frost","active caster")
	table.close_lab()
	await process_frame
	print("LAN checks=",checks," failures=",failures)
	quit(int(failures>0))
