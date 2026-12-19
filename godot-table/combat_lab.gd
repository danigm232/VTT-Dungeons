extends CanvasLayer
const Kit = preload("res://scripts/vtt_ui_theme.gd")
const Session = preload("res://table/tactical_encounter.gd")
const Grid = preload("res://table/tactical_grid.gd")
const Roster = preload("res://table/retreat_encounter.gd")
const Board = preload("res://table/tactical_board.gd")
const Performance3D = preload("res://table/tactical_performance.gd")
const CONDITIONS := ["derribada","paralizada","apresada","envenenada","asustada","invisible","aturdida","inconsciente"]
var e := Session.new()
var board := Board.new()
var stage := SubViewport.new()
var view := SubViewportContainer.new()
var actors: Performance3D
var table
var projection: Window
var projected: Label
var heading: Label
var info: Label
var status: Label
var tools := VBoxContainer.new()
var actions := VBoxContainer.new()
var count := 3
var party := false
var elapsed := 0.0
var muted := false
var focus_id := ""
var tab := 0
var viewer_state := {}
var dice_input: SpinBox

func label(parent: Node,s: String,size:=19,col:=Kit.COL_INK) -> Label:
	var l := Kit.make_label(s,size,col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func button(parent: Node,s: String,cb: Callable,primary:=false) -> Button:
	var b := Button.new()
	b.text = s
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.style_button(b,"primary" if primary else "secondary",7,11,7)
	b.add_theme_font_size_override("font_size",17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func row(parent: Node) -> HBoxContainer:
	var box := HBoxContainer.new()
	parent.add_child(box)
	return box

func panel(parent: Node) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",Kit.make_panel_style(Kit.COL_PANEL,Kit.COL_BORDER,9,16,12))
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	card.add_child(v)
	return v

func number(parent: Node,value: float,lo: float,hi: float,step: float=1.0) -> SpinBox:
	var field := SpinBox.new()
	field.min_value = lo
	field.max_value = hi
	field.step = step
	field.value = value
	field.custom_minimum_size.x = 94
	parent.add_child(field)
	return field

func setup(owner_table: Node) -> void:
	table = owner_table
	layer = 245
	var bg := ColorRect.new()
	bg.color = Color("071115")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := HBoxContainer.new()
	bg.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation",8)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(left)
	var header := panel(left)
	var top := row(header)
	label(top,"D U N G E O N S   /   GREYBOX",17,Kit.COL_GOLD)
	button(top,"Proyector",project)
	button(top,"Volver  ·  Esc",table.close_lab)
	heading = label(header,"",23,Kit.COL_HEADING)
	view.stretch = true
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(view)
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_DISABLED
	view.add_child(stage)
	stage.add_child(board)
	e.grid.greybox()
	board.setup(e.grid)
	view.gui_input.connect(pick)
	var foot := panel(left)
	info = label(foot,"",19,Kit.COL_GOLD_BRIGHT)
	foot.add_child(actions)
	status = label(foot,"",18,Kit.COL_MUTED)
	var lane := PanelContainer.new()
	lane.custom_minimum_size.x = 385
	lane.add_theme_stylebox_override("panel",Kit.make_panel_style(Kit.COL_PANEL_DEEP,Kit.COL_BORDER,10,14,16))
	layout.add_child(lane)
	var column := VBoxContainer.new()
	lane.add_child(column)
	label(column,"Dirección de juego",24,Kit.COL_HEADING)
	var tabs := row(column)
	for i in 4:
		button(tabs,["Encuentro","Fichas","Áreas","Gestos"][i],change_tab.bind(i))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_theme_constant_override("separation",11)
	scroll.add_child(tools)
	var camera_box := panel(column)
	for entry in [["Giro",-30,30,"yaw"],["Altura",5,25,"pitch"],["Zoom",.8,2,"zoom"]]:
		var bar := row(camera_box)
		var title := label(bar,"",16)
		var slider := HSlider.new()
		slider.custom_minimum_size.x = 182
		slider.min_value = entry[1]
		slider.max_value = entry[2]
		slider.step = .05
		slider.value = board.get(entry[3])
		bar.add_child(slider)
		var on_slide := func(v):
			board.set(entry[3],v)
			board.orbit()
			title.text = "%s  %.1f%s"%[entry[0],v,"°" if entry[3]!="zoom" else "×"]
		slider.value_changed.connect(on_slide)
		on_slide.call(slider.value)
	label(column,"Móvil · "+table.lan.url(),17,Kit.COL_MUTED)
	restart()

func change_tab(i: int) -> void:
	tab = i
	draw_tools()

func restart() -> void:
	e.setup(Roster.roster(count,party),e.grid)
	focus_id = e.player
	rebuild()
	actors.sound("res://combat/audio/spell.ogg",1.24)
	refresh()

func rebuild() -> void:
	if is_instance_valid(actors):
		e.cue.disconnect(actors.receive)
		board.remove_child(actors)
		actors.queue_free()
	actors = Performance3D.new()
	board.add_child(actors)
	actors.muted = muted
	actors.setup(e,table.audio_director)

func pick(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		var factor := board.camera.size/view.size.x
		board.center -= board.camera.basis.x*event.relative.x*factor
		board.center -= Vector3(board.camera.basis.z.x,0,board.camera.basis.z.z)*event.relative.y*factor/sin(deg_to_rad(board.pitch))
		board.center = board.center.clamp(Vector3(0,.65,0),Vector3(18,.65,12))
		board.orbit()
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var c := board.pick(event.position)
		for id in actors.cast:
			var item: Dictionary = actors.cast[id]
			var screen := board.camera.unproject_position(item.sprite.position)
			var radius := maxf(14,view.size.x*.47/board.camera.size)
			if screen.distance_to(event.position)<radius:
				c = e.grid.cell(e.rules.actors[id].position)
				break
		if e.grid.cells.has(c): issue("aim",c)

func project() -> void:
	if is_instance_valid(projection):
		projection.show()
		return
	projection = Window.new()
	projection.size = Vector2i(1280,720)
	projection.title = "Dungeons · Mesa táctica"
	add_child(projection)
	var screen := TextureRect.new()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.texture = stage.get_texture()
	projection.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	projected = Kit.make_label(public_title(),22,Kit.COL_HEADING)
	projected.add_theme_stylebox_override("normal",Kit.make_panel_style(Kit.COL_PANEL,Kit.COL_GOLD,6,14,8))
	projection.add_child(projected)
	projected.position = Vector2(16,14)
	projection.close_requested.connect(projection.hide)
	projection.window_input.connect(func(event):
		if event is InputEventKey and event.pressed and event.keycode==KEY_F11:
			projection.mode = Window.MODE_WINDOWED if projection.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN)

func public_title() -> String:
	if e.result!="": return e.result
	var names := PackedStringArray()
	for id in e.rules.order:
		var a: Dictionary = e.rules.actors[id]
		if a.dead: continue
		names.append(("› " if e.rules.current_id()==id else "")+a.name+("  %d"%a.init if a.init!=null else ""))
	return ("Iniciativa" if e.rules.initiative_pending else "Ronda %d"%e.rules.round_number)+"     ·     "+"     ".join(names)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		table.close_lab()

func _process(delta: float) -> void:
	if not is_instance_valid(actors) or actors.busy>0: return
	elapsed += delta
	if elapsed<.7: return
	elapsed = 0
	if e.automatic(): refresh()

func issue(op: String,arg: Variant=null,seat: String="") -> bool:
	if actors.busy>0 and op not in ["undo","ai","select","aim"]:
		status.text = "Espera al final de la animación."
		return false
	if not e.command(op,arg,seat):
		status.text = e.rules.last_error if e.rules.last_error!="" else "Orden no disponible."
		return false
	if op=="undo": rebuild()
	if op=="all": actors.sound("sfx-dice-roll")
	refresh()
	return true

func clear_box(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func refresh() -> void:
	elapsed = 0
	heading.text = public_title()
	if is_instance_valid(projected): projected.text = heading.text
	board.update_overlay(e)
	var a := e.current()
	var v := e.preview(e.aim)
	info.text = e.details(v) if not a.is_empty() else "Playa del Retiro  ·  casillas de 1,5 m  ·  clic para elegir, botón derecho para desplazar"
	status.text = e.message+"   "+e.last_die
	clear_box(actions)
	var bar := row(actions)
	if e.result!="":
		button(bar,"Nuevo encuentro",restart,true)
	elif e.rules.initiative_pending:
		label(bar,"Iniciativa física en Fichas o automática para los participantes restantes.",18)
		button(bar,"Tirar iniciativas",issue.bind("all"),true)
	elif not e.rules.pending.is_empty():
		var p := e.rules.pending
		label(bar,e.rules.actors[p.owner].name+" · "+p.label,18)
		if p.kind in ["guided","withdraw","basic"]:
			button(bar,"Aprobar",issue.bind("roll",1),true)
		else:
			dice_input = number(bar,1,1,120)
			button(bar,"Registrar",func(): issue("roll",int(dice_input.value)))
			button(bar,"Tirar",issue.bind("roll",0),true)
		if not p.get("committed",false): button(bar,"Cancelar",issue.bind("cancel"))
	elif not e.threats.is_empty():
		label(bar,"Oportunidad · "+e.rules.actors[e.owner()].name)
		button(bar,"Reaccionar",issue.bind("react"),true)
		button(bar,"Dejar pasar",issue.bind("pass"))
	else:
		var items := e.actions(a)
		for key in items:
			if bar.get_child_count()==3 and items.size()>4: bar = row(actions)
			button(bar,items[key],issue.bind("select",key),key==e.selection)
		button(bar,"Confirmar",issue.bind("confirm"),true).disabled = not v.get("ok",false)
		if e.selection!="move" and not Grid.AREAS.has(e.selection):
			var targets := row(actions)
			var healing: bool = e.weapon(a,e.selection).get("healing",false)
			for other in e.rules.actors.values():
				if other.dead or (other.kind==a.kind)!=healing or (other.defeated and not healing): continue
				var cell := e.grid.cell(other.position)
				var target := button(targets,other.name,issue.bind("aim",cell),cell==e.aim)
				target.tooltip_text = e.details(e.preview(cell))
		var basics := row(actions)
		for key in Session.BASIC:
			button(basics,Session.BASIC[key],issue.bind(key)).disabled = a.action_used
		if a.kind=="player": button(basics,"Retirada",issue.bind("withdraw"))
		button(basics,"Fin de turno",issue.bind("end"),true)
	draw_tools()

func draw_tools() -> void:
	clear_box(tools)
	var a := e.current()
	if not a.is_empty():
		label(tools,"%s    ·    %d / %d PG    ·    CA %d"%[a.name,a.hp,a.hp_max,a.ac],21,Kit.COL_GOLD_BRIGHT)
		label(tools,"%.1f m   ·   Acción %s   ·   Adicional %s   ·   Reacción %s"%[a.movement,"–" if a.action_used else "✓","–" if a.bonus_used else "✓","–" if a.reaction_used else "✓"],17)
		if a.resources.has("spell-slot-1"): label(tools,"Espacios de nivel 1 · %d / 2"%a.resources["spell-slot-1"].current,17,Kit.COL_MUTED)
		if a.get("ammunition",{}).has("arrow"): label(tools,"%d flechas   ·   %d dagas   ·   Furtivo 1d6"%[a.ammunition.arrow,a.ammunition.dagger],17,Kit.COL_MUTED)
	var toggles := row(tools)
	button(toggles,"IA activa" if e.ai else "Control DM",issue.bind("ai"),e.ai)
	button(toggles,"Deshacer",issue.bind("undo")).disabled = e.history.is_empty()
	if tab==3:
		gestures()
	elif tab==0:
		var bar := row(tools)
		label(bar,"Marineros",18)
		var n := number(bar,count,1,8)
		n.value_changed.connect(func(value): count = int(value))
		button(bar,"Reiniciar",restart)
		button(tools,("Solo Trinity" if party else "Añadir a Mike y Mía")+(" · reiniciar" if not e.rules.initiative_pending else ""),func():
			party = not party
			restart())
		button(tools,"IA · "+("perseguir y correr" if e.aggressive else "avance normal"),func():
			e.aggressive = not e.aggressive
			draw_tools())
		button(tools,"Dados enemigos · "+("automáticos" if e.auto_dice else "manuales"),func():
			e.auto_dice = not e.auto_dice
			draw_tools())
		button(tools,"Sonido · "+("silenciado" if muted else "activo"),func():
			muted = not muted
			actors.muted = muted
			draw_tools())
		label(tools,"Siguiente ataque · criterio del DM",17,Kit.COL_GOLD)
		var modes := row(tools)
		for m in [-1,0,1]:
			button(modes,["Desventaja","Normal","Ventaja"][m+1],set_mode.bind(m),e.override_mode==m)
		label(tools,"Movimiento",18,Board.MOVE)
		label(tools,"Alcance normal",18,Board.NORMAL)
		label(tools,"Alcance largo · desventaja",18,Board.LONG)
		label(tools,"Bloqueo, peligro o área de efecto",18,Board.INVALID)
		label(tools,"Clic para elegir · confirma abajo. Arrastra con el botón derecho para desplazar.",16,Kit.COL_MUTED)
	elif tab==1:
		for id in e.rules.actors:
			var t: Dictionary = e.rules.actors[id]
			button(tools,"%s   ·   %d PG   ·   CA %d"%[t.name,t.hp,t.ac],focus_actor.bind(id),focus_id==id)
		var t: Dictionary = e.rules.actors[focus_id]
		for key in ["init","hp","ac","speed","movement"]:
			var bar := row(tools)
			label(bar,{"init":"Iniciativa","hp":"PG","ac":"CA","speed":"Velocidad","movement":"Metros"}[key],17)
			var field := number(bar,0 if t[key]==null else t[key],-20 if key=="init" else 0,100,.5 if key in ["speed","movement"] else 1)
			button(bar,"Aplicar",edit_value.bind(key,field))
		var list := GridContainer.new()
		list.columns = 2
		tools.add_child(list)
		for c in CONDITIONS: button(list,c.capitalize(),issue.bind("edit",{"id":focus_id,"key":"condition","value":c}),c in t.conditions)
	else:
		label(tools,"Pruebas del DM · DES CD 13, 2d6 fuego, mitad al salvar. Incluye aliados.",17,Kit.COL_GOLD)
		var list := GridContainer.new()
		list.columns = 2
		tools.add_child(list)
		for key in Grid.AREAS: button(list,Grid.AREAS[key],issue.bind("select",key),e.selection==key)
		for pair in [["cast","Lanzamiento"],["radius","Radio / longitud"],["height","Altura"]]:
			var bar := row(tools)
			label(bar,pair[1]+" (m)",17)
			var field := number(bar,e.get(pair[0]),1.5,30,1.5)
			field.value_changed.connect(adjust.bind(pair[0]))
		if e.selection=="mask":
			label(tools,"Plantilla · modifica las casillas",16,Kit.COL_MUTED)
			var mask := GridContainer.new()
			mask.columns = 5
			tools.add_child(mask)
			for y in range(-2,3):
				for x in range(-2,3):
					var offset := Vector2i(x,y)
					button(mask,"+" if offset==Vector2i.ZERO else "·",toggle_offset.bind(offset),offset in e.template)

func toggle_offset(offset: Vector2i) -> void:
	if offset in e.template: e.template.erase(offset)
	else: e.template.append(offset)
	e._touch()
	refresh()

func set_mode(m: int) -> void:
	e.override_mode = m
	e._touch()
	refresh()

func adjust(v: float,key: String) -> void:
	e.set(key,v)
	e._touch()
	info.text = e.details(e.preview(e.aim))
	board.update_overlay(e)

func focus_actor(id: String) -> void:
	focus_id = id
	draw_tools()

func edit_value(key: String,field: SpinBox) -> void:
	issue("edit",{"id":focus_id,"key":key,"value":field.value})

func gestures() -> void:
	var hero: Dictionary = e.current() if e.is_hero(e.rules.current_id()) else e.rules.actors[e.player]
	var free: bool = e.rules.active and not e.rules.initiative_pending and e.rules.pending.is_empty() and e.threats.is_empty()
	var turn: bool = free and e.rules.current_id()==hero.id and e.can_act(hero)
	for source in e.rules.actors.values():
		if not free or source.kind!="player" or source.stance!="ready" or source.reaction_used: continue
		label(tools,"Disparador confirmado por el DM",17,Kit.COL_GOLD)
		for target in e.rules.actors.values():
			if target.kind!=hero.kind and not target.defeated:
				button(tools,source.name+" → "+target.name,issue.bind("trigger",{"actor":source.id,"target":target.id}))
	button(tools,"Levantarse · media velocidad" if "derribada" in hero.conditions else "Tumbarse",issue.bind("posture")).disabled = not turn
	label(tools,"Maniobras de "+hero.name,18,Kit.COL_GOLD)
	label(tools,"Elige un arma para preparar o señala una casilla o criatura. El DM confirma y aplica el efecto.",16,Kit.COL_MUTED)
	var list := GridContainer.new()
	list.columns = 2
	tools.add_child(list)
	for key in Session.GUIDED:
		button(list,Session.GUIDED[key],issue.bind("maneuver",key)).disabled = not turn or hero.action_used
	label(tools,"Visor del grupo · privado" if party else "Visor de Trinity · privado",18,Kit.COL_GOLD)
	var viewer = preload("res://table/combat_sprite_viewer.gd").new()
	tools.add_child(viewer)
	viewer.setup(actors.cast[e.player].profile,viewer_state,actors.cast if party else {})
