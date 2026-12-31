extends Node2D

signal exit_requested

const Surface = preload("res://core/diorama/surface.gd")
const Landscape = preload("res://core/diorama/landscape.gd")
const Walker = preload("res://core/diorama/walker.gd")
const DIR := "res://campaigns/stormwreck/p1/"
const SPEED := 4.65
const JUMPS := [[2,0],[13,3],[121.6,0],[190,-4],[263,0],[332,5],[420,0]]
var plan: Dictionary
var surface: Surface
var landscape := Landscape.new()
var progress := TravelProgress.new()
var formation := TravelFormation.new()
var walkers: Array[Walker] = []
var points: Array[Vector2] = []
var camera := Camera2D.new()
var ui := CanvasLayer.new()
var header := Label.new()
var footer := Label.new()
var detail := Label.new()
var focus := 0
var group := true
var zoom_factor := 1.0
var regroup_time := 0.0
var hint_time := 0.0
var scripted := false
var elapsed_load := 0

func _ready() -> void:
	var start := Time.get_ticks_msec()
	plan = JSON.parse_string(FileAccess.get_file_as_string(DIR+"plano.json"))
	plan.merge(JSON.parse_string(FileAccess.get_file_as_string(DIR+"features.json")))
	progress.start_route(StormwreckRoutes.build_all_routes().P1)
	surface = Surface.new(plan)
	landscape.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(landscape)
	landscape.build(surface,"res://assets/art/")
	var party: Array[Dictionary] = []
	party.assign(plan.party)
	formation.configure_from_party(party)
	for id in formation.get_ordered_active_ids():
		var w := Walker.new()
		w.setup(id)
		walkers.append(w)
		landscape.hero_heights.append(w.height_px)
		add_child(w)
	add_child(camera)
	camera.make_current()
	ui.layer = 3
	add_child(ui)
	_bar(header, 730, 52, 16, 22)
	_bar(footer, 960, 42, -62, 18)
	_bar(detail, 790, 43, -116, 19)
	detail.hide()
	spawn(Vector2(2,0))
	elapsed_load = Time.get_ticks_msec()-start
	print("P1_READY build_ms=",elapsed_load)

func _bar(label: Label,w: float,h: float,y: float,sz: int) -> void:
	ui.add_child(label)
	label.set_anchors_preset(Control.PRESET_CENTER_TOP if y>0 else Control.PRESET_CENTER_BOTTOM)
	label.offset_left = -w*.5
	label.offset_right = w*.5
	label.offset_top = y
	label.offset_bottom = y+h
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",sz)
	label.add_theme_color_override("font_color",Color("ffebc5"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101e21e9")
	style.border_color = Color("aa945f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	label.add_theme_stylebox_override("normal",style)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func spawn(p: Vector2) -> void:
	detail.hide()
	hint_time = 0
	points.clear()
	for i in walkers.size():
		var pos := p+Vector2(-1.5*i, (1 if i==1 else -1)*.86*i)
		if i==0: pos = p
		if p.x == surface.end and i > 0:
			# Cada acompañante se apoya en el centro de un peldaño anterior.
			pos = surface.point(plan.main[-3 if i==1 else -6])
		if not surface.valid(pos):
			for k in 32:
				pos = p + Vector2.from_angle(k*TAU/32+2*i)*(1.55*i+.2)
				if surface.valid(pos): break
		points.append(pos)
		walkers[i].follow(PackedVector2Array())
	focus = 0
	regroup_time = 0
	refresh(1.0,true)

func _unhandled_input(event: InputEvent) -> void:
	if scripted: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var p := surface.unproject(get_global_mouse_position())
			if surface.valid(p):
				walkers[focus].follow(surface.route(points[focus],p))
			else: notify("Terreno fuera de la senda")
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_factor = minf(1.42,zoom_factor+.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_factor = maxf(.64,zoom_factor-.1)
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.keycode:
		KEY_1,KEY_2,KEY_3:
			focus = event.keycode-KEY_1
			group = false
			for w in walkers: w.follow(PackedVector2Array())
		KEY_G:
			group = not group
			regroup_time = 0
			for w in walkers: w.follow(PackedVector2Array())
		KEY_E: interact()
		KEY_H: ui.visible = not ui.visible
		KEY_F3: set_debug(not landscape.debug)
		KEY_HOME: spawn(Vector2(2,0))
		KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10:
			spawn(surface.point(JUMPS[1+event.keycode-KEY_F5]))
		KEY_ESCAPE:
			if exit_requested.has_connections():
				get_viewport().set_input_as_handled()
				exit_requested.emit()
			else:
				get_tree().quit()

func set_debug(show: bool) -> void:
	landscape.debug = show
	landscape.ground.set_shader_parameter("inspect",show)
	refresh(0.0)

func notify(line: String) -> void:
	hint_time = 3
	detail.text = line
	detail.show()

func interact() -> void:
	var p := points[focus]
	if p.distance_to(surface.origin)<7.3:
		notify("Claro del bosque   ·   Descanso opcional en la mesa 3D   ·   Senda norte hacia Pleamar")
		return
	if p.x>surface.end-3:
		notify("Cuevas de Pleamar   ·   El oleaje alcanza los últimos peldaños y entra en la gruta.")
		return
	for ob in surface.props:
		if p.distance_to(ob.p)<ob.r+2.35:
			notify(ob.id+"   ·   "+("El viento sopla desde el mar" if ob.kind=="cairn" else "El camino continúa alrededor"))
			return
	notify("Acércate a un hito, al claro o al acceso de Pleamar")

func keys(up: Key,down: Key,left: Key,right: Key) -> Vector2:
	return Vector2(int(Input.is_key_pressed(right))-int(Input.is_key_pressed(left)),int(Input.is_key_pressed(down))-int(Input.is_key_pressed(up))).normalized()

func _physics_process(dt: float) -> void:
	if scripted: return
	var axes := [keys(KEY_W,KEY_S,KEY_A,KEY_D),keys(KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT),keys(KEY_I,KEY_K,KEY_J,KEY_L)]
	if axes[1]!=Vector2.ZERO or axes[2]!=Vector2.ZERO:
		if group:
			group = false
			for w in walkers: w.follow(PackedVector2Array())
	tick(axes,dt,1.58 if Input.is_key_pressed(KEY_SHIFT) else 1.0)

func tick(axes: Array,dt: float,pace := 1.0) -> void:
	regroup_time -= dt
	hint_time -= dt
	if hint_time<=0: detail.hide()
	for i in walkers.size():
		var k := (focus+i)%walkers.size()
		var w := walkers[k]
		var p := points[k]
		var step := SPEED*pace*dt
		var axis: Vector2 = axes[i]
		var delta: Vector2
		if group and i>0:
			var leader := points[(k+walkers.size()-1)%walkers.size()]
			if p.distance_to(leader)>1.65:
				if regroup_time<=0 or w.next>=w.path.size():
					w.follow(surface.route(p,leader))
				delta = w.target_delta(p,step*1.14)
		elif axis != Vector2.ZERO:
			w.follow(PackedVector2Array())
			delta = axis.limit_length(1.)*step
		else:
			delta = w.target_delta(p,step)
		points[k] = surface.move(p,delta)
		w.show_motion(points[k]-p)
	if regroup_time<=0: regroup_time=.22
	refresh(dt)

func refresh(dt: float,instant := false) -> void:
	var tracked := surface.project(points[focus])
	var bounds := Rect2(tracked,Vector2.ZERO)
	for i in walkers.size():
		var w := walkers[i]
		w.position = surface.project(points[i])
		w.z_index = roundi(points[i].y*24)
		if instant: w.show_motion(Vector2.ZERO)
		bounds = bounds.expand(w.position)
	var visible_group := bounds.size.x<2050 and bounds.size.y<1010
	var desired := bounds.get_center() if visible_group else tracked
	var z := zoom_factor
	if visible_group:
		z = minf(z,minf(1340/(bounds.size.x+130),650/(bounds.size.y+165)))
	var wgt := 1.0 if instant else 1.-exp(-dt*7.)
	var framing := desired - Vector2(0,92)
	var approach := smoothstep(surface.end-18.0, surface.end-1.0, desired.x / Surface.SCALE.x)
	if approach > 0.0:
		# La panorámica más abierta coincide con los límites de la cala.
		# Al separar el grupo prima mantener las figuras dentro de cámara.
		var step := surface.project(Vector2(surface.end,0))
		var margin := get_viewport_rect().size * 0.5
		var required := maxf(margin.x/1012.0, margin.y/566.0)
		var fit := 2.0 * margin / (bounds.size + Vector2(144,230))
		if visible_group:
			var ramp := smoothstep(surface.end-18.0,surface.end-9.0,desired.x/Surface.SCALE.x)
			z = maxf(z,lerpf(.64,minf(required,minf(fit.x,fit.y)),ramp))
		var room := margin / z
		var corner := step + Vector2(1227,211) - room
		var goal := (step + Vector2(210,-270)).min(corner)
		var target := bounds if visible_group else Rect2(tracked,Vector2.ZERO)
		var low := target.end - room + Vector2(64,44)
		var high := target.position + room - Vector2(64,164)
		framing = framing.lerp(goal,approach).clamp(low,high.max(low))
	camera.position = camera.position.lerp(framing,wgt)
	camera.zoom = camera.zoom.lerp(Vector2.ONE*z,wgt)
	var lead := walkers[focus]
	landscape.goal = lead.path[-1] if lead.next<lead.path.size() else Vector2.INF
	landscape.update_view(camera.position,points,focus,dt)
	var p := points[focus]
	progress.jump_to_outbound_km(p.x/plan.unitsPerKm)
	var index := progress.current_segment.index_in_route
	var km := progress.outbound_km
	var display_km := ("%.2f" % km).replace(".",",")
	var name_tag: String = plan.party[focus].name
	var mode := "Grupo" if group else name_tag
	header.text = "%s   ·   %s     |     %s / 10,5 km     |     %s" % [progress.current_segment.id,plan.sectors[index],display_km,mode]
	if landscape.debug:
		footer.text = "X %.2f     Z %.2f     Altura %.2f m     |     Verde · paso     Rojo · límite     F3 · volver" % [p.x,p.y,surface.altitude(p)]
	else:
		footer.text = "WASD o clic  ·  1–3 elegir  ·  G grupo  ·  Flechas / IJKL acompañantes  ·  E observar  ·  F3 suelo  ·  H interfaz"
	if hint_time<=0:
		if not visible_group: detail.text = "Grupo separado   ·   1–3 cambiar foco   ·   G reagrupar"
		elif p.x>surface.end-2: detail.text = "Llegada a Pleamar   ·   10,5 km  /  140 min de referencia   ·   E observar"
		elif p.distance_to(surface.origin)<7.3: detail.text = "Claro del bosque   ·   E observar   ·   Salida al fondo a la derecha"
		else:
			detail.hide()
			return
		detail.show()
