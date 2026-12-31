extends Node2D
## Reproduce las filas direccionales y los reposos compartidos con la marcha lateral.
const Air = preload("res://core/woodland/forest_air.gd")
var cast := Sprite2D.new()
var sprite := AnimatedSprite2D.new()
var contacts := {}
var sizes := {}
var facing := "e"
var actor_id: String
var height_px: float
var walking := false
var path := PackedVector2Array()
var next := 0
var _rear_support := {}

func setup(id: String) -> void:
	actor_id = TravelSpriteAdapter.canonical_hero_key(id)
	var frames := SpriteFrames.new()
	height_px = TravelSpriteAdapter.get_target_visual_height_px(actor_id)*.88
	var atlas_image: Image
	for dir in TravelSpriteAdapter.DIRECTIONS:
		if not TravelSpriteAdapter.append_walk(frames, dir, actor_id, dir):
			push_error("Falta la marcha de %s, fila %s" % [actor_id,dir])
			return
		var soles := PackedFloat32Array()
		var narrowest := INF
		for i in frames.get_frame_count(dir):
			var t := frames.get_frame_texture(dir,i)
			var bounds: Rect2i
			if t is AtlasTexture:
				if atlas_image == null: atlas_image = t.atlas.get_image()
				bounds = atlas_image.get_region(t.region).get_used_rect()
			else:
				bounds = t.get_image().get_used_rect()
			soles.append(t.get_height()*.5-bounds.end.y)
			if bounds.size.x<narrowest:
				_rear_support[dir] = i
				narrowest = bounds.size.x
		contacts[dir] = soles
		sizes[dir] = TravelSpriteAdapter.compute_uniform_scale_for_sprite(frames,dir,height_px)
	TravelSpriteAdapter.append_rest(frames,actor_id)
	for anim in ["idle_e","idle_w"]:
		sizes[anim] = TravelSpriteAdapter.compute_uniform_scale_for_sprite(frames,anim,height_px)
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var projection := ShaderMaterial.new()
	projection.shader = preload("res://core/woodland/shade.gdshader")
	cast.material = projection
	cast.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(cast)
	add_child(sprite)
	sprite.frame_changed.connect(ground_feet)
	show_motion(Vector2.ZERO)

func ground_feet() -> void:
	var anim := String(sprite.animation)
	if contacts.has(anim):
		var registration: Dictionary = sprite.sprite_frames.get_meta(anim,{})
		sprite.offset = Vector2(-float(registration.get("center_x",0.0)), contacts[anim][sprite.frame])
	else:
		sprite.offset = TravelSpriteAdapter.compute_foot_offset(sprite.sprite_frames,anim)
	cast.texture = sprite.sprite_frames.get_frame_texture(anim,sprite.frame)
	cast.offset = sprite.offset
	cast.flip_h = sprite.flip_h
	cast.scale = sprite.scale
	cast.set_instance_shader_parameter("object_height",float(cast.texture.get_height()))

func show_motion(v: Vector2) -> void:
	var moving := v.length_squared()>.000001
	var direction := facing
	if moving:
		var angle := roundi(v.angle()/(PI/4))
		direction = TravelSpriteAdapter.DIRECTIONS[posmod(angle+2,8)]
	if moving == walking and direction == facing and sprite.animation != &"default":
		return
	walking = moving
	facing = direction
	# El reposo HD es frontal. De espaldas conservamos la vista real y la fase de pies juntos.
	var back := facing in ["n","ne","nw"]
	var anim := facing if walking or back else ("idle_w" if facing in ["w","sw"] else "idle_e")
	var resume_step := sprite.is_playing() and contacts.has(String(sprite.animation)) and walking
	var previous_frame := sprite.frame
	var previous_progress := sprite.frame_progress
	sprite.play(anim)
	if not walking and back:
		sprite.pause()
		sprite.frame = _rear_support[facing]
	elif resume_step:
		sprite.set_frame_and_progress(previous_frame,previous_progress)
	elif not walking:
		sprite.frame = posmod(actor_id.hash(),sprite.sprite_frames.get_frame_count(anim))
	sprite.flip_h = TravelSpriteAdapter.mirrored(sprite.sprite_frames,anim)
	sprite.scale = Vector2.ONE*sizes[anim]
	ground_feet()

func _draw() -> void:
	var radius := Vector2(.31,.091)*height_px
	draw_texture_rect(Air.soft(),Rect2(-radius,radius*2.),false,Color(.03,.022,.03,.87))

func follow(points: PackedVector2Array) -> void:
	path = points
	next = 0

func target_delta(p: Vector2,step: float) -> Vector2:
	while next<path.size() and p.distance_to(path[next])<.055:
		next+=1
	return (path[next]-p).limit_length(step) if next<path.size() else Vector2.ZERO
