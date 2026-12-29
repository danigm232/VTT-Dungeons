extends SceneTree
## Renders a 6-frame realistic wingbeat sprite sheet + clean single-frame glide sprite
## directly from the shared 3D articulated herring gull (`prototypes/godot-shared/fauna/gull_model.gd`)
## for Dungeons Travel 2D (replaces the flat cartoon silhouette in wildlife_gull.png!).
## Usage: Godot --rendering-driver vulkan --path prototypes/godot-campamentos --resolution 384x256 --script <this>

const Model = preload("res://fauna/gull_model.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := ProjectSettings.globalize_path("res://../godot-travel/assets/art")
	DirAccess.make_dir_recursive_absolute(out_dir)

	root.size = Vector2i(384, 256)

	var sv := SubViewport.new()
	sv.size = Vector2i(384, 256)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)

	var scene := Node3D.new()
	sv.add_child(scene)

	var env := Environment.new()
	# Pure magenta chroma-key background (impossible in white/slate/amber herring gull plumage!)
	# Guarantees 100% deterministic alpha=0 transparency across all Windows Vulkan drivers.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1.0, 0.0, 1.0, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8cde0")
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff5e2")
	sun.light_energy = 1.65
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun.shadow_enabled = true
	scene.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#9cc2e2")
	fill.light_energy = 0.48
	fill.rotation_degrees = Vector3(22.0, 130.0, 0.0)
	scene.add_child(fill)

	var gull := Model.create({"name": "TravelGull2D", "shadows": false})
	# Present gull flying cleanly to the right (+X) in natural 3/4 sea-sky soaring view (slightly banked!)
	gull.rotation = Vector3(0.14, PI * 0.44, -0.08)
	scene.add_child(gull)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 30.0
	cam.position = Vector3(0.0, 0.36, 2.35)
	scene.add_child(cam)
	cam.look_at(Vector3(0.0, 0.16, 0.0), Vector3.UP)
	cam.current = true

	# 6-frame fluid ornithological wingbeat cycle: glide -> mid-up -> high-up -> downstroke -> low-down -> recovery
	var frames_cfg := [
		{"spread": 1.0, "tuck": 1.0, "flap":  0.08, "hand_flap": -0.08, "wrist_droop": 0.28, "pitch": 0.06, "neck": 0.25, "tail_spread": 0.28, "roll": 0.14},
		{"spread": 1.0, "tuck": 1.0, "flap":  0.48, "hand_flap":  0.22, "wrist_droop": 0.14, "pitch": 0.10, "neck": 0.22, "tail_spread": 0.24, "roll": 0.10},
		{"spread": 1.0, "tuck": 1.0, "flap":  0.86, "hand_flap":  0.54, "wrist_droop": 0.04, "pitch": 0.16, "neck": 0.20, "tail_spread": 0.22, "roll": 0.06},
		{"spread": 1.0, "tuck": 1.0, "flap":  0.18, "hand_flap": -0.26, "wrist_droop": 0.08, "pitch": 0.12, "neck": 0.22, "tail_spread": 0.30, "roll": 0.12},
		{"spread": 1.0, "tuck": 1.0, "flap": -0.74, "hand_flap": -0.52, "wrist_droop": 0.02, "pitch": 0.04, "neck": 0.26, "tail_spread": 0.34, "roll": 0.18},
		{"spread": 1.0, "tuck": 1.0, "flap": -0.32, "hand_flap": -0.18, "wrist_droop": 0.18, "pitch": 0.05, "neck": 0.26, "tail_spread": 0.30, "roll": 0.16},
	]

	var fw := 96
	var fh := 64
	var sheet := Image.create(fw * frames_cfg.size(), fh, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	for i in range(frames_cfg.size()):
		Model.set_pose(gull, frames_cfg[i])
		for _k in range(4):
			await process_frame
		var img := sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		# Key out magenta chroma background BEFORE downsampling so LANCZOS never mixes magenta into feather edges!
		_key_out_magenta(img)
		img.resize(fw, fh, Image.INTERPOLATE_LANCZOS)
		# Crisp subtle ink edge stabilization so tiny soaring gulls stay legible against bright clouds & sea
		_polish_gull_frame(img)
		if i == 0:
			print("GULL_CORNER_ALPHA=", img.get_pixel(0, 0).a)
		sheet.blit_rect(img, Rect2i(0, 0, fw, fh), Vector2i(i * fw, 0))
		if i == 0:
			img.save_png(out_dir.path_join("wildlife_gull.png"))
			print("SAVED wildlife_gull.png ", img.get_size())

	sheet.save_png(out_dir.path_join("wildlife_gull_sheet.png"))
	print("SAVED wildlife_gull_sheet.png ", sheet.get_size())
	quit(0)

static func _key_out_magenta(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	for y in range(h):
		for x in range(w):
			var c := im.get_pixel(x, y)
			var mag := minf(c.r, c.b) - c.g
			if mag > 0.14:
				im.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif mag > 0.04:
				# Clean antialiased fringe pixel: despill magenta and feather alpha smoothly
				var keep_a := clampf(1.0 - (mag - 0.04) / 0.10, 0.0, 1.0)
				var g_ref := c.g
				im.set_pixel(x, y, Color(minf(c.r, g_ref + 0.05), g_ref, minf(c.b, g_ref + 0.06), keep_a))
	im.fix_alpha_edges()

static func _polish_gull_frame(im: Image) -> void:
	var w := im.get_width()
	var h := im.get_height()
	var copy := im.duplicate() as Image
	for y in range(h):
		for x in range(w):
			var c := copy.get_pixel(x, y)
			if c.a > 0.18:
				# Crisp solid feather albedo (prevents pale ghosting against sky)
				var a := clampf((c.a - 0.12) / 0.72, 0.0, 1.0)
				im.set_pixel(x, y, Color(clampf(c.r * 1.04, 0.0, 1.0), clampf(c.g * 1.04, 0.0, 1.0), clampf(c.b * 1.03, 0.0, 1.0), a))
			else:
				var max_na := 0.0
				for dy in range(-1, 2):
					var ny := clampi(y + dy, 0, h - 1)
					for dx in range(-1, 2):
						var nx := clampi(x + dx, 0, w - 1)
						max_na = maxf(max_na, copy.get_pixel(nx, ny).a)
				if max_na > 0.45:
					im.set_pixel(x, y, Color(0.14, 0.19, 0.25, clampf(max_na * 0.42, 0.0, 0.42)))
				else:
					im.set_pixel(x, y, Color(0, 0, 0, 0))
	im.fix_alpha_edges()
