extends Node2D
## Reproduce las filas direccionales existentes. No edita ni importa fotogramas.
var sprite := AnimatedSprite2D.new()
var contacts := {}
var sizes := {}
var facing := "e"
var actor_id: String
var walking := false
var path := PackedVector2Array()
var next := 0

func setup(id: String) -> void:
	actor_id = id
	var atlas := "rogue-run" if id=="rogue" else id+"-walk"
	var frames := SpriteFrames.new()
	var target := TravelSpriteAdapter.get_target_visual_height_px(id)*.88
	var image: Image
	for dir in TravelSpriteAdapter.DIRECTIONS:
		assert_dir(frames,atlas,dir)
		var soles := PackedFloat32Array()
		var height := 1.0
		for i in frames.get_frame_count(dir):
			var t := frames.get_frame_texture(dir,i)
			if image == null: image = (t as AtlasTexture).atlas.get_image()
			var bounds := image.get_region((t as AtlasTexture).region).get_used_rect()
			soles.append(t.get_height()*.5-bounds.end.y)
			height = maxf(height,bounds.size.y)
		contacts[dir] = soles
		sizes[dir] = target/height
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	sprite.frame_changed.connect(ground_feet)
	show_motion(Vector2.RIGHT)
	show_motion(Vector2.ZERO)

func assert_dir(frames: SpriteFrames,atlas: String,dir: String) -> void:
	if not TravelSpriteAdapter._append_atlas_row(frames,dir,atlas,dir,10.5):
		push_error("Falta atlas %s, fila %s" % [atlas,dir])

func ground_feet() -> void:
	sprite.offset.y = contacts[facing][sprite.frame]

func show_motion(v: Vector2) -> void:
	walking = v.length_squared()>.000001
	if walking:
		var angle := roundi(v.angle()/(PI/4))
		facing = TravelSpriteAdapter.DIRECTIONS[posmod(angle+2,8)]
		sprite.play(facing)
	else:
		sprite.pause()
		sprite.frame = 0
	sprite.scale = Vector2.ONE*sizes[facing]
	ground_feet()

func _draw() -> void:
	for i in 4:
		var oval := PackedVector2Array()
		for j in 28:
			oval.append(Vector2.from_angle(j*TAU/28)*Vector2(29,8)*(1.-i*.16))
		draw_colored_polygon(oval,Color(.06,.046,.026,.24))

func follow(points: PackedVector2Array) -> void:
	path = points
	next = 0

func target_delta(p: Vector2,step: float) -> Vector2:
	while next<path.size() and p.distance_to(path[next])<.055:
		next+=1
	return (path[next]-p).limit_length(step) if next<path.size() else Vector2.ZERO
