extends Node2D
const Surface = preload("res://core/diorama/surface.gd")
static func camp_texture(file: String) -> String:
	var folder := "res:" + "//campamentos/assets/textures/" if TravelResourceResolver.is_unified_table() else "res://../godot-campamentos/assets/textures/"
	return ProjectSettings.globalize_path(folder + file)

const Air = preload("res://core/woodland/forest_air.gd")
var air := Air.new()
var projected := ShaderMaterial.new()
var contacts: Array[Rect2] = []
var left := PackedVector2Array()
var right := PackedVector2Array()
var surface: Surface
var ground: ShaderMaterial
var occluders: Array[Dictionary] = []
var cutaway := ShaderMaterial.new()
var hero_heights := PackedFloat32Array()
const Inland = preload("res://campaigns/stormwreck/p1/inland.gd")
var backdrop := CanvasLayer.new()
var horizon: Node2D
var ocean: ColorRect
var inland := Inland.new()
var markers: Node2D
var art_root: String
var rng := RandomNumberGenerator.new()
var debug := false
var focused: Array[Vector2] = []
var selected := 0
var goal := Vector2.INF

func tex(id: String) -> Texture2D:
	var file := "v3/v3_"+id
	if id.begins_with("v4_"): file = "v4_3d2d/"+id
	return TravelResourceResolver.load_image_texture_safe(art_root+file+".png")

func sprite(parent: Node, id: String, anchor: Vector2, height: float, z: int, tint := Color.WHITE) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex(id)
	if id == "pine_cluster":
		sp.region_enabled = true
		sp.region_rect = Rect2(40, 0, sp.texture.get_width()-40, sp.texture.get_height())
	sp.scale = Vector2.ONE*height/sp.texture.get_height()
	sp.offset.y = -sp.texture.get_height()*0.49
	if id == "fallen_log":
		sp.region_enabled = true
		sp.region_rect = Rect2(0,40,sp.texture.get_width(),sp.texture.get_height()-40)
		sp.offset.y += 20.0
	sp.position = anchor
	sp.z_as_relative = false
	sp.z_index = z
	sp.modulate = tint
	sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(sp)
	return sp

func build(s: Surface, assets: String) -> void:
	z_index = -1400
	surface = s
	art_root = assets
	rng.seed = 131226
	add_child(air)
	air.build(false)
	projected.shader = preload("res://core/woodland/shade.gdshader")
	cutaway.shader = preload("res://core/diorama/obstacle.gdshader")
	backdrop.layer = -2
	add_child(backdrop)
	for sky in [true,false]:
		var rect := ColorRect.new()
		rect.position = Vector2(-1200,-300 if sky else 230)
		rect.size = Vector2(4000,532 if sky else 1200)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/travel_sky.gdshader") if sky else preload("res://shaders/travel_ocean_2d.gdshader")
		rect.material = mat
		rect.z_index = -2 if sky else 0
		backdrop.add_child(rect)
		if not sky:
			ocean = rect
	horizon = Node2D.new()
	backdrop.add_child(horizon)
	for i in range(-2,10):
		sprite(horizon,"cloud_cumulus_wide" if i%2 else "cloud_strato_long",Vector2(i*680,155+rng.randf_range(-35,20)),182,-1,Color(1,1,1,.85))
	backdrop.add_child(inland)
	inland.build(s.end * Surface.SCALE.x / 10.5)
	# La parte baja de la panorámica (puerto) queda fuera del camino alto.
	var retreat := sprite(self,"v4_retiro_terrestrial",s.project(Vector2(-4,-2.8)),300,-1450,Color(.81,.88,.86))
	retreat.region_enabled = true
	retreat.region_rect = Rect2(0,0,retreat.texture.get_width(),retreat.texture.get_height()*0.72)
	retreat.offset.y = -retreat.region_rect.size.y*0.49
	sprite(self,"pine_ancient",s.project(Vector2(-9,-1.55)),427,-1060,Color(.63,.78,.70))
	var pleamar := preload("res://campaigns/stormwreck/pleamar/exterior.gd").new()
	pleamar.mount(self,s.project(Vector2(s.end,0)),-200)
	# El frente sostiene el rellano y se sumerge detrás de la espuma.
	var ledge := s.project(s.point(s.paths[0][-9]))
	var basalt := sprite(self,"cliff_buttress",ledge + Vector2(-131,327),278,-1494,Color("858987"))
	basalt.flip_h = true
	sprite(self,"cliff_buttress",ledge + Vector2(-91,299),222,-1493,Color("a7a69a"))
	_build_mesh()
	_populate()
	markers = Node2D.new()
	markers.z_as_relative = false
	markers.z_index = 1800
	markers.draw.connect(_draw_marks)
	add_child(markers)

func _build_mesh() -> void:
	var rect := surface.grid.region
	var size := Vector2(rect.size)*Surface.STEP
	var start := Vector2(rect.position)*Surface.STEP
	var img := Image.create_from_data(rect.size.x,rect.size.y,false,Image.FORMAT_RF,surface.field.to_byte_array())
	ground = ShaderMaterial.new()
	ground.shader = preload("res://core/diorama/ground.gdshader")
	ground.set_shader_parameter("distance_map",ImageTexture.create_from_image(img))
	ground.set_shader_parameter("field_size",size)
	ground.set_shader_parameter("field_origin",start-Vector2.ONE*Surface.STEP/2)
	ground.set_shader_parameter("edge",surface.end)
	var grain := FastNoiseLite.new()
	grain.seed = 7134
	grain.noise_type = FastNoiseLite.TYPE_VALUE
	grain.fractal_type = FastNoiseLite.FRACTAL_NONE
	grain.frequency = 1.
	ground.set_shader_parameter("graining",ImageTexture.create_from_image(grain.get_image(256,256)))
	ground.set_shader_parameter("wall_art",tex("terrain_basalt"))
	for id in ["dirt","rock","roots","loam"]:
		var file: String = {"loam":"earth.webp","dirt":"path.jpg","rock":"basalt-coastal-albedo-v1.webp","roots":"moss.jpg"}[id]
		var src := camp_texture(file)
		ground.set_shader_parameter(id,TravelResourceResolver.load_image_texture_safe(src))
	# Tiras de malla estáticas. Solo se dibujan las visibles.
	for block in range(-12,int(surface.end)+12,12):
		var mesh := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector2Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i in 25:
			for z in [minf(-72.,start.y),maxf(72.,start.y+size.y)]:
				var p := Vector2(block+i*0.5,z)
				verts.append(surface.project(p))
				uv.append(p)
			if i>0:
				var a := i*2
				idx.append_array(PackedInt32Array([a-2,a-1,a,a,a-1,a+1]))
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		var tile := MeshInstance2D.new()
		tile.mesh = mesh
		tile.material = ground
		tile.z_as_relative = false
		tile.z_index = -1500
		add_child(tile)

func _populate() -> void:
	var trees := ["pine_ancient","pine_double","pine_windbent","pine_sweeping","pine_young_snag"]
	var plants := ["flora_fern","flora_heather","flora_seagrass","flora_wildflowers","flora_boulders"]
	var last_tree := 0
	# El hueco sobre el tablero y sus dos accesos se conserva desde ambas orillas.
	var crossing := surface.project(surface.from_local(surface.bridge))
	for x in range(7,int(surface.end)-12,2):
		var woods := smoothstep(9,53,x)*(1-smoothstep(151,212,x))
		var low := INF
		var high := -INF
		for z in range(-32,27):
			if surface.clearance(Vector2(x,z)) > 0:
				low = minf(low,z)
				high = maxf(high,z)
		if low == INF: continue
		var p := Vector2(x+rng.randf_range(-.74,.74),low-rng.randf_range(1.1,3.8))
		if not surface.in_water(surface.local(p),1.75) and surface.clearance(p)<.12:
			if rng.randf()<0.20+woods*.67:
				last_tree = (last_tree+1+rng.randi()%(trees.size()-1))%trees.size()
				var id: String = trees[last_tree]
				var tone := Color("87aaa0").lerp(Color("d2cfa0"),rng.randf())
				_grow(id,p,rng.randf_range(237,476),tone)
			elif rng.randf()<.32:
				_grow("flora_boulders",p,rng.randf_range(77,139),Color(.83,.88,.93))
		for y in [low,high]:
			var sign_y := signf(y-(high+low)*.5)
			for i in (5 if x<191 else 3):
				var v := Vector2(x+rng.randf_range(-1.6,1.6),y+sign_y*rng.randf_range(.66,3.9))
				if surface.in_water(surface.local(v),0.38) or surface.clearance(v)>.25: continue
				var plant: String = plants[rng.randi()%plants.size()]
				if x>230 and rng.randf()<.46: plant = "flora_boulders"
				_grow(plant,v,rng.randf_range(27,87),Color(.85,.89,.73))
			if x<191:
				for i in 3:
					var v := Vector2(x+rng.randf_range(-1.5,1.5),y+sign_y*rng.randf_range(-1.1,.94))
					var d := surface.clearance(v)
					if d>.61 or d<-.92 or surface.in_water(surface.local(v),.32): continue
					var tuft := "flora_fern" if rng.randf()<.67 else "flora_seagrass"
					_grow(tuft,v,rng.randf_range(19,38),Color(1.17,1.14,.86))
				if x%6==1:
					var nest := Vector2(x,y)
					if not surface.in_water(surface.local(nest),1.2):
						air.habitat.append(surface.project(nest))
		if x%8==7 and rng.randf()<.29+woods*.56:
			var front := Vector2(x,high+rng.randf_range(2.4,5.9))
			var diff := surface.project(front)-crossing
			if not surface.in_water(surface.local(front),.78) and (absf(diff.x)>245 or diff.y>475 or diff.y< -166):
				_occluder(trees[rng.randi()%4],front,rng.randf_range(250,401),Color(.50,.64,.59))
	# Entre los extremos de las ramas también hay taludes.
	for i in 1140:
		var v := Vector2(rng.randf_range(-7,192),rng.randf_range(-25,25))
		var clearance := surface.clearance(v)
		if clearance>-.85 or surface.in_water(surface.local(v),.45): continue
		if clearance< -3.1 and v.x<23 and v.y<0.: continue
		var species: String = plants[rng.randi()%plants.size()]
		_grow(species,v,rng.randf_range(26,86),Color("8da98c").lerp(Color("c8c883"),rng.randf()))
	for i in 26:
		var p := Vector2(rng.randf_range(-9,6),rng.randf_range(-3.86,-2.52))
		_grow(plants[rng.randi()%plants.size()],p,rng.randf_range(38,84),Color(.79,.89,.74))
	# Dos trozos del muro del santuario abren paso a la vereda.
	for x in [-5.,-2.45]:
		_grow("stone_wall",Vector2(x,-2.71),97.,Color("b1b5a0"))
	_grow("trail_lantern",Vector2(-1.3,-2.57),143.,Color.WHITE)
	_grow("pine_double",Vector2(-7.3,9.),443.,Color("6b8876"))
	_grow("pine_ancient",Vector2(-1.8,14.),505.,Color("67856b"))
	_grow("pine_ancient",Vector2(9.2,-4.),339.,Color("a3bd9e"))
	for v in [Vector2(7.5,-4.),Vector2(10.3,-7.),Vector2(12.,-10.7),Vector2(14.,-16.),Vector2(16.6,-21.)]:
		_grow("pine_double" if v.x<9 or v.x>13 else "pine_ancient",v,365.+v.x*5.,Color("82a18c"))
		_grow("flora_boulders",v+Vector2(.6,.64),98.,Color("a9b88c"))
	for i in 44:
		var v := Vector2(rng.randf_range(-10,6),rng.randf_range(3.,11.))
		if surface.clearance(v)<-.25:
			_grow(plants[rng.randi()%plants.size()],v,rng.randf_range(45,99),Color("abbb8f"))
	for ob in surface.props:
		var variant: String = {"pine":"pine_ancient","log":"fallen_log","rock":"flora_boulders","tent":"camp_pleamar","cairn":"bahamut_cairn","fire":"trail_lantern"}[ob.kind]
		var height: float = {"pine":332,"log":102,"rock":120,"tent":153,"cairn":93,"fire":85}[ob.kind]
		if ob.kind=="pine":
			var offset_px := surface.project(ob.p)-crossing
			var near_bridge := absf(offset_px.x)<224 and offset_px.y> -92 and offset_px.y<415
			variant = "pine_young_snag" if near_bridge else trees[rng.randi()%4]
			height = 146. if near_bridge else rng.randf_range(265.,370.)
		if ob.kind=="tent": air.fire = surface.project(ob.p)+Vector2(44,-37)
		if ob.kind=="fire": air.lantern = surface.project(ob.p)+Vector2(-10,-39)
		_occluder(variant,ob.p,height,Color.WHITE)
	_build_stream()
	# Las últimas copas enmarcan la abertura del collado, por detrás de la ruta.
	for j in 9:
		var x := 171.+j*1.93
		var p := Vector2(x,-8.-j*.51-rng.randf_range(0.,2.2))
		var tree: String = ["pine_double","pine_ancient","pine_young_snag","pine_windbent"][j%4]
		var tint := Color("709890").lerp(Color("bec799"),rng.randf())
		_grow(tree,p,rng.randf_range(302.,458.),tint)
		var lower := p+Vector2(.6,1.58)
		_grow("flora_boulders",lower,rng.randf_range(107.,138.),tint)
	# El sotobosque se solapa con el pie de la panorámica del Retiro.
	for k in 6:
		var v := Vector2(-1.18+k*.56,-2.36+sin(2.2*k)*.24)
		_grow("flora_heather" if k%3==0 else "flora_fern",v,37.+fmod(13.*k,28.),Color("b8bf91"))
	_bake_contacts()
	var descent := Node2D.new()
	descent.draw.connect(_descent.bind(descent))
	add_child(descent)
	queue_redraw()

func _bake_contacts() -> void:
	# Los apoyos son estáticos. Una sola malla en lugar de miles de óvalos.
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.mesh = QuadMesh.new()
	batch.instance_count = contacts.size()
	for i in contacts.size():
		var box := contacts[i]
		batch.set_instance_transform_2d(i,Transform2D(Vector2(box.size.x,0),Vector2(0,box.size.y),box.get_center()))
	var shadows := MultiMeshInstance2D.new()
	shadows.multimesh = batch
	shadows.texture = Air.soft()
	shadows.modulate = Color(.02,.04,.027,.79)
	shadows.z_index = -1
	add_child(shadows)
	contacts.clear()

func _contact(foot: Vector2, width: float, depth: float) -> void:
	var size := Vector2(width,depth)
	contacts.append(Rect2(foot-size,size*2.))

func _grow(id: String,p: Vector2,h: float,tint: Color) -> Sprite2D:
	# El borde del barranco desciende entre los dos últimos grupos de pinos.
	var visual := p
	if id.begins_with("flora") and p.x<21.:
		var lip := -3.64-33.*smoothstep(5.,21.,p.x)
		visual.y = maxf(visual.y,lip)
	var flip := rng.randf()<.5 and (id.begins_with("pine") or id.begins_with("flora"))
	if p.x>169. and id.begins_with("flora") and surface.clearance(p)< -2.95 and h<100.:
		return null
	var sp := sprite(self,id,surface.project(visual),h,roundi(visual.y*24),tint)
	sp.flip_h = flip
	if id=="pine_windbent" and p.distance_to(surface.origin)<7.:
		sp.flip_h = p.x<surface.origin.x
	# Pies medidos en los originales V3, en coordenadas de la textura.
	var roots := {"pine_ancient":166., "pine_double":160., "pine_windbent":63., "pine_sweeping":239.}
	if roots.has(id):
		sp.offset.x = (sp.texture.get_width()*.5-float(roots[id]))*(-1. if sp.flip_h else 1.)
		sp.set_instance_shader_parameter("wind_cut",id=="pine_sweeping")
	sp.material = cutaway
	sp.set_instance_shader_parameter("anchor_z",p.y)
	if id.begins_with("pine"):
		sp.set_instance_shader_parameter("flex",1.)
	elif id.begins_with("flora") and id!="flora_boulders":
		sp.set_instance_shader_parameter("flex",3.9 if h<34 else 2.4)
	if h>103. and p.x<197. and id!="camp_pleamar":
		var shade := Sprite2D.new()
		shade.texture = sp.texture
		shade.region_enabled = sp.region_enabled
		shade.region_rect = sp.region_rect
		shade.offset = sp.offset
		shade.position = sp.position
		shade.scale = sp.scale
		shade.flip_h = sp.flip_h
		shade.z_as_relative = false
		shade.z_index = -1420
		shade.material = projected
		shade.set_instance_shader_parameter("object_height",float(sp.texture.get_height()))
		add_child(shade)
	if id=="camp_pleamar":
		_contact(sp.position+Vector2(-47,-51),82,25)
		_contact(sp.position+Vector2(49,-22),69,20)
		_contact(sp.position+Vector2(-18,-5),54,15)
		_contact(sp.position+Vector2(88,-39),41,18)
	elif id=="fallen_log":
		_contact(sp.position+Vector2(0,-6),84,18)
	else:
		_contact(sp.position,minf(h*.59,sp.texture.get_width()*sp.scale.x*.51),minf(h*.22,29.))
	return sp

func _occluder(id: String,p: Vector2,h: float,tint: Color) -> void:
	var sp := _grow(id,p,h,tint)
	occluders.append({"pos":p,"node":sp,"width":sp.texture.get_width()*sp.scale.x,"height":h})

func _build_stream() -> void:
	var brook := Node2D.new()
	brook.z_as_relative = false
	brook.z_index = -1460
	var water := ShaderMaterial.new()
	water.shader = preload("res://core/woodland/brook.gdshader")
	water.set_shader_parameter("clouds",Air.noise_texture())
	water.set_shader_parameter("bed",TravelResourceResolver.load_image_texture_safe(camp_texture("stream.jpg")))
	brook.material = water
	add_child(brook)
	for sample in surface.river:
		var v := Vector2(sample[0],sample[1])
		left.append(surface.project(surface.from_local(v-Vector2(sample[2],0))))
		right.append(surface.project(surface.from_local(v+Vector2(sample[2],0))))
		if absf(v.y-surface.bridge.y)<1.9: continue
		for direction in [-1,1]:
			var pos := surface.from_local(v+Vector2(direction*(sample[2]+rng.randf_range(-.14,.36)),0.))
			var id := "flora_boulders" if rng.randf()<.64 else "flora_fern"
			_grow(id,pos,rng.randf_range(22,61),Color(.71,.85,.78))
	brook.draw.connect(_current.bind(brook))

func _current(brook: Node2D) -> void:
	for i in range(1,left.size()):
		var band := PackedVector2Array([left[i-1],left[i],right[i],right[i-1]])
		var a := (i-1)/5.0
		var b := i/5.0
		brook.draw_colored_polygon(band,Color.WHITE,PackedVector2Array([Vector2(0,a),Vector2(0,b),Vector2(1,b),Vector2(1,a)]))

func _draw() -> void:
	if not surface: return
	for edge in [left,right]:
		draw_polyline(edge,Color(.06,.12,.08,.52),5,true)
	var wood := TravelResourceResolver.load_image_texture_safe(camp_texture("wood.webp"))
	var deck_center := surface.project(surface.from_local(surface.bridge))
	draw_texture_rect(Air.soft(),Rect2(deck_center-Vector2(134,58),Vector2(290,162)),false,Color(.04,.05,.06,.84))
	var length := surface.deck.x+.95
	for i in 13:
		var plank := PackedVector2Array()
		for c in [Vector2(0,-1),Vector2(1,-1),Vector2(1,1),Vector2(0,1)]:
			var pos := surface.bridge+Vector2(((i+c.x)/13.0-.5)*length,c.y*surface.deck.z/2)
			plank.append(surface.project(surface.from_local(pos)))
		var u := i*.127
		var boards := PackedVector2Array([Vector2(0,u),Vector2(0,u+.12),Vector2(1,u+.12),Vector2(1,u)])
		draw_colored_polygon(plank,Color(1.38,1.15,.88),boards,wood)
		draw_line(plank[0],plank[3],Color(.97,.74,.46,.74),3,true)
		for j in [.13,.87]:
			draw_circle(plank[0].lerp(plank[3],j)+Vector2(3,2),1.9,Color("3c2824"))
		plank.append(plank[0])
		draw_polyline(plank,Color("493329"),2,true)
	for sign_z in [-1,1]:
		var rail := PackedVector2Array()
		for i in 4:
			var at := surface.project(surface.from_local(surface.bridge+Vector2((i/3.0-.5)*length,sign_z*.86)))
			draw_line(at,at-Vector2(0,26),Color("523728"),7)
			draw_line(at-Vector2(2,0),at-Vector2(2,26),Color("b38b5d"),2)
			var top := at-Vector2(0,21)
			if i>0: rail.append(rail[-1].lerp(top,.5)+Vector2(0,6))
			rail.append(top)
		draw_polyline(rail,Color("d3b280"),3,true)

func _descent(tile: Node2D) -> void:
	_landing(tile)
	for i in range(1,surface.paths[0].size()):
		var a := surface.point(surface.paths[0][i-1])
		var b := surface.point(surface.paths[0][i])
		if a.x<300 or b.x>406: continue
		var side := (b-a).normalized().orthogonal()*1.6
		for j in range(0,int(a.distance_to(b))):
			var at := a.lerp(b,j/a.distance_to(b))
			var line := surface.project(at-side)
			var to := surface.project(at+side)
			tile.draw_line(line,to,Color(.12,.10,.08,.56),5,true)
			tile.draw_line(line-Vector2(3,0),to-Vector2(3,0),Color(.98,.89,.75,.49),2,true)


# Peñas del borde inferior. La superficie del rellano sigue la misma curva
# de nivel que los pies y continúa hasta la primera huella de la escalera.
func _landing(tile: Node2D) -> void:
	var start := surface.project(surface.point(surface.paths[0][-9]))
	var cool := Color("a6b1b2")
	tile.draw_texture_rect(tex("cliff_stepped"),Rect2(start+Vector2(-146,38), Vector2(162,87)),false,cool)
	var moss := tex("flora_boulders")
	for v in [Vector3(-265,50,113),Vector3(-208,32,89),Vector3(-151,42,70),Vector3(-120,33,90),
			Vector3(-55,47,51),Vector3(10,38,53),Vector3(-118,-112,96),Vector3(-63,-100,73)]:
		tile.draw_texture_rect(moss,Rect2(start+Vector2(v.x,v.y), Vector2(v.z,v.z*0.68)),false,cool)
	tile.draw_texture_rect(tex("flora_fern"),Rect2(start+Vector2(-137,5),Vector2(88,76)),false,Color("c9c4a4"))

func _ellipse(node: Node2D, pos: Vector2, radii: Vector2, tint: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(pos+Vector2.from_angle(i*TAU/24)*radii)
	node.draw_colored_polygon(pts,tint)

func _process(_dt: float) -> void:
	# La malla opaca oculta el valle al entrar bajo las copas. Un encuadre
	# amplio que alcance cualquiera de las cornisas sí necesita el fondo.
	var view := get_canvas_transform().affine_inverse()*get_viewport_rect()
	backdrop.visible = not Rect2(26*Surface.SCALE.x,-1910,142*Surface.SCALE.x,3320).encloses(view)

func update_view(camera: Vector2, actors: Array[Vector2], focus: int, dt: float) -> void:
	var center := get_viewport_rect().size.x * 0.5
	horizon.position.x = center - camera.x * .10
	ocean.visible = camera.x >= Inland.PASS_START * inland.px_km
	inland.follow(camera.x, Vector2(center, ocean.position.y))
	focused = actors
	selected = focus
	var masks := PackedVector4Array()
	masks.resize(3)
	for i in mini(actors.size(), masks.size()):
		var foot := surface.project(actors[i])
		masks[i] = Vector4(foot.x, foot.y, hero_heights[i], actors[i].y)
	cutaway.set_shader_parameter("travellers", masks)
	var km := camera.x/inland.px_km
	var damp := 1.-smoothstep(100.,720.,absf(camera.x-surface.project(surface.from_local(surface.bridge)).x))
	air.follow(km,masks,1.,damp)
	for item in occluders:
		var sp: Sprite2D = item.node
		var cover := false
		for mask in masks:
			var gap := sp.position + Vector2(sp.offset.x*sp.scale.x,0.) - Vector2(mask.x,mask.y)
			if mask.z > 0 and mask.w < item.pos.y and absf(gap.x)<item.width*.5+56 and gap.y<item.height and gap.y> -mask.z:
				cover = true
				break
		sp.modulate.a = move_toward(sp.modulate.a,.14 if cover else 1.,dt*6)
	markers.queue_redraw()

func _draw_marks() -> void:
	if debug:
		var deck := PackedVector2Array()
		for c in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1)]:
			deck.append(surface.project(surface.from_local(surface.bridge+c*Vector2(surface.deck.x*.5+.4,surface.deck.z*.5-Surface.RADIUS))))
		markers.draw_colored_polygon(deck,Color(.1,.98,.69,.45))
		for ob in surface.props:
			_ellipse(markers,surface.project(ob.p),Surface.SCALE*(ob.r+Surface.RADIUS),Color(1,.17,.1,.56))
	if goal.is_finite():
		markers.draw_arc(surface.project(goal),20,0,TAU,32,Color("ffdb87"),3,true)
	for i in focused.size():
		var c := surface.project(focused[i])
		if debug: _ellipse(markers,c,Surface.SCALE*Surface.RADIUS,Color(.8,1,.4,.7))
		if i==selected:
			markers.draw_polyline(PackedVector2Array([c+Vector2(-7,22),c+Vector2(0,27),c+Vector2(7,22)]),Color("ffe2a1"),3,true)
