extends Node2D
## P1 va hacia el interior. El relieve se expresa en píxeles desde el
## horizonte local, con la misma orientación en la ida y en la vuelta.
const AIR := preload("res://campaigns/stormwreck/p1/inland.gdshader")
const RATES: Array[float] = [0.085, 0.19, 0.34, 0.58]
const DISTANCE := [0.67, 0.51, 0.32, 0.14]
const PASS_START := 4.5
const OPEN := 5.85
const MARGIN := 1700.0

var planes: Array[Node2D] = []
var ridge: Texture2D
var firs: Texture2D
var crags: Texture2D
var rock_face: Texture2D
var px_km: float
var water: ColorRect
var stacks := Sprite2D.new()

func _art(path: String) -> Texture2D:
	var file := TravelResourceResolver.resolve_travel_asset("assets/art/" + path + ".png")
	return TravelResourceResolver.load_image_texture_safe(file, true, false)

func build(pixels_per_km: float) -> void:
	px_km = pixels_per_km
	# Agujas pequeñas sobre la línea del agua, visibles solo tras la cresta.
	stacks.texture = _art("v3/v3_far_seastacks")
	# Omitir las filas 178..188 de mar pintado que duplicarían el horizonte.
	stacks.region_enabled = true
	stacks.region_rect = Rect2(161, 0, 644, 177)
	stacks.region_filter_clip_enabled = true
	stacks.scale = Vector2(0.41, 0.31)
	stacks.offset.y = -stacks.region_rect.size.y*0.5
	stacks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(stacks)
	ridge = _art("v4_3d2d/v4_retiro_d1_mountains")
	firs = _art("v3/v3_pine_cluster")
	crags = _art("v3/v3_cliff_stepped")
	rock_face = _art("v3/v3_terrain_basalt")
	for i in RATES.size():
		var plane := Node2D.new()
		plane.name = ["Cordillera", "Loma", "Barranco", "Pinar"][i]
		plane.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# La cumbre se recorta contra el cielo. Repetirla arrastra la fila del
		# borde inferior a través de las nubes al coronar la loma.
		plane.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED if i == 0 else CanvasItem.TEXTURE_REPEAT_ENABLED
		var air := ShaderMaterial.new()
		air.shader = AIR
		air.set_shader_parameter("distance_haze", DISTANCE[i])
		plane.material = air
		plane.draw.connect(_draw_plane.bind(plane, i))
		add_child(plane)
		planes.append(plane)
	# La pasarela ya cruzada pertenece a la garganta del Retiro. La del
	# campamento se conserva en su ubicación real, más adelante.
	var gorge := Node2D.new()
	gorge.name = "BarrancoRetiro"
	gorge.position = Vector2(108, -66)
	planes[3].add_child(gorge)
	var recess := Sprite2D.new()
	recess.texture = crags
	recess.position = Vector2(0, 131)
	recess.scale = Vector2(267, 364) / crags.get_size()
	recess.material = planes[3].material
	recess.modulate = Color("6b8c91")
	gorge.add_child(recess)
	water = ColorRect.new()
	water.size = Vector2(87, 360)
	water.position = Vector2(-43, 0)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flow := ShaderMaterial.new()
	flow.shader = preload("res://campaigns/stormwreck/p1/cascade.gdshader")
	water.material = flow
	gorge.add_child(water)
	var banks := Node2D.new()
	banks.material = planes[3].material
	banks.draw.connect(_ravine.bind(banks))
	gorge.add_child(banks)

func _ravine(banks: Node2D) -> void:
	var bank := _art("v3/v3_cliff_buttress")
	var moss := _art("v3/v3_flora_boulders")
	var rail := _art("v3/v3_rail_weathered")
	var cool := Color("9bb9b8")
	banks.draw_texture_rect(bank, Rect2(-248,-31,225,370), false, cool)
	banks.draw_texture_rect(bank, Rect2(26,-15,-230,350), false, cool)
	banks.draw_texture_rect(crags, Rect2(-265,63,210,302), false, cool)
	banks.draw_texture_rect(crags, Rect2(64,57,-226,315), false, cool)
	for p in [Vector2(-69, 13), Vector2(65, 24), Vector2(-62, -6), Vector2(56, -5), Vector2(-85, 95), Vector2(82, 95)]:
		banks.draw_texture_rect(moss, Rect2(p - Vector2(38,23), Vector2(76,51)), false, cool)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		for j in 3:
			var h := 170 + j * (69 if i == 0 else 47)
			var x := side*(118 + 56*j) - 0.35*h
			banks.draw_texture_rect_region(firs, Rect2(x, 64 - h*0.87, side*h*0.70, h), Rect2(40,0,410,492), cool)
		var post := Vector2(side*67,122)
		banks.draw_line(post, Vector2(side*67,169), Color("36231d"), 8)
		banks.draw_line(post + Vector2(0,35), Vector2(side*26,119), Color("66503a"), 6)
	banks.draw_rect(Rect2(-97,113,194,12),Color("513a2a"))
	banks.draw_line(Vector2(-97,113),Vector2(97,113),Color("c89c68"),4.0)
	for j in 23:
		banks.draw_rect(Rect2(-92 + j*8,112,7,5),Color("b1875b") if j%3 else Color("896243"))
	for x in [-91, 0]:
		banks.draw_texture_rect(rail,Rect2(x,82,94,39),false,Color("d4b992"))
	for p in [Vector2(-131,140),Vector2(132,137)]:
		banks.draw_texture_rect(moss, Rect2(p - Vector2(64,43),Vector2(128,96)), false, cool)

# Tres perfiles independientes. La vaguada del claro queda entre las dos
# lomas y la última ladera se interrumpe al coronar la divisoria.
func _profile(x: float, i: int) -> float:
	var km := x / (px_km * RATES[i])
	var clearing := exp(-pow((km - 3.04) / 0.52, 2.0))
	var roll := sin(x * 0.005 + i * 2.3) * 55.0 + cos(x * 0.009 - i) * 22.0
	# El hombro occidental cae hacia la derecha. La pendiente se construye en
	# el terreno, por lo que las copas se desplazan enteras con sus raíces.
	var dip := smoothstep(0.0, 1030.0, x - 4.12*px_km*RATES[i]) * (383.0 if i>1 else 248.0)
	return [-12.0, -41.0, 93.0, 251.0][i] + roll + dip + clearing * 70.0

func _draw_plane(plane: Node2D, i: int) -> void:
	var right := px_km * OPEN * RATES[i] + MARGIN
	if i == 0:
		# La base de las montañas se funde con la niebla antes del corte.
		var extent := right + MARGIN
		plane.draw_texture_rect(ridge, Rect2(-MARGIN, -360, extent, 628), false)
		plane.draw_rect(Rect2(-MARGIN, 92, extent, 1000), Color("35455a"))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 61121 + 107 * i
	var edge := PackedVector2Array()
	var x := -MARGIN
	while x < right:
		edge.append(Vector2(x, _profile(x, i) + rng.randf_range(-6, 6)))
		x += 14.0
	# Banda de basalto de altura constante. Dos filas de vértices impiden
	# que la textura se estire hasta el fondo del valle en los claros.
	var indices := PackedInt32Array()
	var strip := PackedVector2Array()
	var uv := PackedVector2Array()
	for point in edge:
		var j := strip.size()
		if j > 0:
			indices.append_array([j-2,j,j+1, j-2,j+1,j-1])
		strip.append(point)
		strip.append(point + Vector2(0, 242))
		uv.append(Vector2(point.x / 540.0, 0.425))
		uv.append(Vector2(point.x / 540.0, 0.975))
	edge.append(Vector2(x, 1090))
	edge.append(Vector2(-MARGIN, 1090))
	plane.draw_colored_polygon(edge, Color("203e39"))
	RenderingServer.canvas_item_add_triangle_array(plane.get_canvas_item(), indices, strip,
		PackedColorArray([Color("84b9a2")]), uv, PackedInt32Array(), PackedFloat32Array(), rock_face.get_rid())
	var h: float = [0, 93, 185, 348][i]
	# Las primeras 40 columnas de la lámina contienen una rama de otro árbol.
	var crop := Rect2(40, 0, firs.get_width() - 40, firs.get_height())
	for row in (3 if i == 1 else 2):
		x = -MARGIN
		while x < right:
			var y := _profile(x, i) + row * h * 0.56
			var height := h * rng.randf_range(0.52, 1.24)
			var width := height * rng.randf_range(0.44, 0.85)
			var flip := rng.randf() > 0.5
			if i >= 2 and rng.randf() < 0.19:
				plane.draw_texture_rect(crags, Rect2(x - h*0.47, y - h*0.44, h*0.94, h*0.73), false, Color("a6c1ae"))
			var tint := Color("84aab4").lerp(Color("fff3b1"), rng.randf())
			plane.draw_texture_rect_region(firs, Rect2(x - width*0.5, y - height*0.77, -width if flip else width, height), crop, tint)
			x += h * rng.randf_range(0.14, 0.36)

func follow(view_x: float, horizon: Vector2, light := Color.WHITE, fog := 0.0, reduce_motion := false) -> void:
	position = horizon
	var km := view_x / px_km
	stacks.visible = km >= PASS_START
	stacks.position = Vector2((6.5*px_km - view_x)*0.115 + 87, 1.0)
	stacks.modulate = Color("b8ced4").lerp(Color.WHITE, fog) * light
	for plane in planes:
		plane.visible = km < OPEN
	if km >= OPEN:
		return
	water.modulate = light.lerp(Color("99afb5") * light, fog)
	water.material.set_shader_parameter("motion", 0.0 if reduce_motion else 1.0)
	for i in planes.size():
		var plane := planes[i]
		# Al ganar cota se ve primero por encima del valle y luego de las copas.
		# La cumbre baja por detrás de los pinos, siempre opaca. El cielo
		# y el mar sólo aparecen donde ya no hay relieve delante.
		var rise := smoothstep(4.0, 5.75, km) if i == 0 else smoothstep(3.84 + 0.12*i, 6.32 + 0.045*i, km)
		plane.position = Vector2(-view_x * RATES[i], rise * [748, 888, 948, 1060][i])
		plane.material.set_shader_parameter("light_color", Vector3(light.r, light.g, light.b))
		plane.material.set_shader_parameter("fog", fog)
