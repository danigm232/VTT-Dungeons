extends Sprite2D
## La piedra, el agua y los pies se sitúan en el mismo sistema de coordenadas.
## Coordenadas en píxeles de la ilustración original (2688 x 1512).
const FOOT := Vector2(1060, 1220)
const SCALE := 0.76
var surf: Sprite2D
const LANDING_Y := 960.0
const STAIR := [Vector2(650,902), Vector2(740,925), Vector2(777,970),
	Vector2(810,1013), Vector2(856,1076), Vector2(914,1137),
	Vector2(967,1178), Vector2(1019,1205), FOOT]

static func tread_y(local_x: float) -> float:
	var x := FOOT.x + local_x / SCALE
	for i in range(1, STAIR.size()):
		var a: Vector2 = STAIR[i-1]
		var b: Vector2 = STAIR[i]
		if x <= b.x:
			var u := clampf((x-a.x)/(b.x-a.x),0.0,1.0)
			return LANDING_Y + (lerpf(a.y,b.y,u) - FOOT.y) * SCALE
	return LANDING_Y

func mount(parent: Node, anchor: Vector2, layer: int, from_sea := false, tidal_path := false) -> void:
	name = "PleamarB1Headland"
	texture = TravelResourceResolver.load_image_texture_safe("res://campaigns/stormwreck/pleamar/acantilado.jpeg")
	centered = false
	position = anchor
	# La barca se alinea con el canal libre entre la escalinata y la aguja.
	offset = -Vector2(1280,1230) if from_sea else -FOOT
	scale = Vector2.ONE * (0.80 if from_sea else SCALE)
	z_index = layer
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var water := ShaderMaterial.new()
	water.shader = preload("res://campaigns/stormwreck/pleamar/littoral.gdshader")
	water.set_shader_parameter("offshore",from_sea)
	material = water
	parent.add_child(self)
	if not from_sea:
		# Una banda de espuma del mismo mar pasa por delante del pie del
		# sendero. Solo se vuelve a dibujar el trozo que toca la cornisa.
		surf = Sprite2D.new()
		surf.name = "EspumaEscalera"
		surf.texture = texture
		surf.centered = false
		surf.region_enabled = true
		surf.region_rect = Rect2(0,957,1160,555)
		surf.position = offset + surf.region_rect.position
		surf.z_index = 33 if layer == -17 else 112
		surf.material = water.duplicate()
		surf.material.set_shader_parameter("spray",true)
		surf.material.set_shader_parameter("tidal_path",tidal_path)
		add_child(surf)

func set_sea(height: float, chop: float, night: float, reduced: bool) -> void:
	_weather(material,height,chop,night,reduced)
	if surf:
		_weather(surf.material,height,chop,night,reduced)

func _weather(mat: ShaderMaterial, height: float, chop: float, night: float, reduced: bool) -> void:
	mat.set_shader_parameter("tide", height)
	mat.set_shader_parameter("chop", chop)
	mat.set_shader_parameter("night", night)
	mat.set_shader_parameter("motion", 0.0 if reduced else 1.0)
