extends Control
const Targeting=preload("res://combat/action_targeting.gd")
var controller: Node
var _forecast_key: Array=[]
var _forecast_data: Dictionary={}
var _next_check:=0

func _forecast(actor_id: String, action: Dictionary) -> Dictionary:
	if not controller.rules.active or action.get("basic",false) or controller.ui.current_role=="projector": return {}
	var tid: String=controller.preview_target
	var known: bool=controller._is_known(tid)
	var options: Dictionary=controller.action_options.duplicate()
	options.trigger=controller.trigger
	var key: Array=[actor_id,tid,action.id,options,known,controller.ui.current_role,controller.rules.turn_serial]
	var now:=Time.get_ticks_msec()
	if key!=_forecast_key or now>=_next_check:
		_forecast_key=key
		_next_check=now+120
		_forecast_data=controller.rules.forecast(actor_id,action.id,tid,options,known)
	return _forecast_data

func _draw_forecast(anchor: Vector2, info: Dictionary, accent: Color) -> void:
	var font:=ThemeDB.fallback_font
	var width:=minf(336.0,size.x-24.0)
	if width<160.0: return
	var pos:=anchor+Vector2(42,-132)
	if pos.x+width>size.x-12: pos.x=anchor.x-width-42
	pos.x=clampf(pos.x,12,size.x-width-12)
	pos.y=clampf(pos.y,12,maxf(12,size.y-100))
	draw_rect(Rect2(pos,Vector2(width,86)),Color("0c151df5"))
	draw_rect(Rect2(pos,Vector2(width,86)),Color("8f805f"),1.0)
	draw_rect(Rect2(pos,Vector2(4,86)),accent)
	var lines: Array=["%s   ·   %.1f / %.1f m" % [info.cost,info.meters,info.limit],str(info.note),"Movimiento restante  %.1f m"%info.movement]
	if info.has("damage"): lines[2]="%s    ·    Movimiento %.1f m"%[info.damage,info.movement]
	for i in 3:
		var px:=17 if i==1 else 14
		while px>11 and font.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width-26: px-=1
		draw_string(font,pos+Vector2(14,21+25*i),lines[i],HORIZONTAL_ALIGNMENT_LEFT,width-24,px,accent if i==1 else Color("f5e6c6"))
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_clear_hidden_range)

func _clear_hidden_range() -> void:
	if not is_visible_in_tree() and is_instance_valid(controller) and is_instance_valid(controller.ui):
		var grid=controller.ui.grid_node
		if is_instance_valid(grid) and grid.has_method("set_attack_range"):
			grid.set_attack_range(Vector3.ZERO,Vector2.ZERO)

func _process(_delta: float) -> void:
	visible=controller!=null and controller.ui.current_role!="projector" and not controller.dialog.visible and not controller.ui.player_hud.modal_backdrop.visible and (not controller.armed.is_empty() or controller.rules.pending.get("kind","")=="guided")
	if not visible: return
	if is_instance_valid(controller.ui.grid_node) and controller.ui.grid_node.has_method("set_attack_range"):
		var action: Dictionary=controller.armed
		var caster: Node3D=controller.token(controller.acting_id()) if not action.is_empty() else null
		var distances:=Vector2.ZERO
		if caster and caster.is_visible_in_tree() and Targeting.geometry(action).get("placement","") not in ["direction","self"]:
			var ranges: Dictionary=action.get("range",{})
			distances.x=float(ranges.get("normalMeters",0))
			distances.y=float(ranges.get("longMeters",distances.x))
		controller.ui.grid_node.set_attack_range(caster.global_position if caster else Vector3.ZERO,distances)
	queue_redraw()
func _draw() -> void:
	if controller==null or not is_instance_valid(controller.ui.camera): return
	var pending: Dictionary = controller.rules.pending
	var selecting: bool = not controller.armed.is_empty()
	var action: Dictionary = controller.armed if selecting else pending.get("action", {})
	var actor_id: String = controller.acting_id() if selecting else str(pending.get("actor", ""))
	var origin: Node3D = controller.token(actor_id)
	if not is_instance_valid(origin) or not origin.is_visible_in_tree() or action.is_empty(): return
	var camera: Camera3D=controller.ui.camera
	var frame: Node3D=origin.get_parent()
	var local_origin: Vector3=frame.to_local(origin.global_position)
	var ranges: Dictionary=action.get("range",{})
	var geometry:=Targeting.geometry(action)
	var direction_only: bool=geometry.get("placement","")=="direction"
	var radius: float=float(ranges.get("normalMeters",0))
	if radius>0 and not (controller.ui.grid_node and controller.ui.grid_node.has_method("set_attack_range")) and not direction_only and geometry.get("placement","")!="self":
		var long_range := float(ranges.get("longMeters", radius))
		if long_range > radius: _draw_bound(camera, frame, local_origin, long_range, Color(.98,.63,.29,.67), true)
		_draw_bound(camera, frame, local_origin, radius, Color(.55,.85,.70,.70), false)
	var point: Vector3 = controller.preview_point if selecting else pending.get("point", Vector3.ZERO)
	var has_point: bool = (controller.preview_valid if selecting else not pending.is_empty()) or geometry.get("placement","")=="self"
	if not geometry.is_empty() and has_point:
		var footprint:=Targeting.footprint(action,local_origin,frame.to_local(point))
		var polygon:=PackedVector2Array()
		for vertex in footprint:
			var world := frame.to_global(vertex + Vector3.UP * .07)
			if camera.is_position_behind(world):
				polygon.clear()
				break
			polygon.append(camera.unproject_position(world))
		if polygon.size()>=3:
			draw_colored_polygon(polygon,Color(.45,.83,.76,.12)); polygon.append(polygon[0]); draw_polyline(polygon,Color(.55,.9,.8,.75),1.7,true)
	if controller.preview_target.is_empty() and has_point and not controller.rules.active and Targeting.allows_free_cast(action) and not camera.is_position_behind(point):
		var aim:=camera.unproject_position(point)
		draw_arc(aim,9,0,TAU,32,Color("152727"),4,true)
		draw_arc(aim,9,0,TAU,32,Color("9bf5dd"),2,true)
	if controller.preview_target.is_empty() or controller.armed.is_empty(): return
	var target: Node3D=controller.token(controller.preview_target)
	if not is_instance_valid(target) or not target.is_visible_in_tree() or camera.is_position_behind(target.global_position): return
	var color:=Color("8de1b3") if controller.preview_valid else Color("ef8d7b")
	var bounds: Dictionary = action.get("range", {})
	var normal := float(bounds.get("normalMeters", 0))
	if controller.preview_valid and normal > 0 and float(bounds.get("longMeters", normal)) > normal:
		if controller.rules.distance(actor_id, str(controller.preview_target)) > normal + .15: color = Color("f4b96c")
	var line:=PackedVector2Array()
	var basis: Basis = target.get_parent().global_basis
	for i in range(33): line.append(camera.unproject_position(target.global_position+basis*Vector3(cos(TAU*i/32.0)*.65,.08,sin(TAU*i/32.0)*.65)))
	var info:=_forecast(actor_id,action)
	if not info.is_empty():
		if not info.valid or info.get("warning",false): color=Color("ff9886")
		_draw_forecast(camera.unproject_position(target.global_position),info,color)
	draw_polyline(line,color,2,true)

func _draw_bound(camera: Camera3D, frame: Node3D, origin: Vector3, radius: float, color: Color, dashed: bool) -> void:
	var corners := PackedVector2Array()
	for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var point := frame.to_global(origin + Vector3(corner.x * radius, .06, corner.y * radius))
		if camera.is_position_behind(point): return
		corners.append(camera.unproject_position(point))
	for index in range(4):
		var from := corners[index]
		var to := corners[(index + 1) % 4]
		if dashed: draw_dashed_line(from, to, color, 1.3, 8.0, false, true)
		else: draw_line(from, to, color, 1.5, true)
