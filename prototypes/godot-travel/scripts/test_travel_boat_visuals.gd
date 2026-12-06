extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BOAT_FAIL ", message)

func _check_support(boat: TravelVehicle, entry: Dictionary, action: String) -> void:
	var sprite: AnimatedSprite2D = entry.sprite
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var pin := boat._seat_contact(entry, action)
	var pixel := pin * frame.get_size()
	var contact := sprite.transform * (pixel - frame.get_size() * 0.5 + sprite.offset)
	var bench := Vector2(entry.bench)
	bench.x *= -1.0 if boat.facing_dir == TravelTypes.Direction.RETURN else 1.0
	_check(contact.distance_to(bench) < 0.01, "%s %s stays on the bench" % [entry.id, sprite.animation])
	_check(frame.get_image().get_pixelv(Vector2i(pixel)).a > 0.3, "%s support lies on painted clothing" % entry.id)

func _run() -> void:
	var boat := TravelVehicle.new()
	root.add_child(boat)
	var route := TravelRoute.from_dict({"id": "test-boat", "transport_mode": "boat"})
	var clock := TravelClock.new()
	var weather := TravelWeather.new()
	var tide := TravelTide.new()
	var heroes := ["cleric", "wizard", "rogue"]
	for rower: String in heroes:
		var crew: Array[Dictionary] = []
		for hero: String in heroes:
			crew.append({"id": hero, "activity": TravelTypes.PartyActivity.ROW if hero == rower else TravelTypes.PartyActivity.WATCH})
		for direction: int in [TravelTypes.Direction.OUTBOUND, TravelTypes.Direction.RETURN]:
			boat.configure_for_route(route, direction, crew, clock)
			var seats := boat.seated_nodes
			_check(boat.visible and seats.size() == 3 and boat.oar_sprites.size() == 2, "hull and crew")
			var ret := direction == TravelTypes.Direction.RETURN
			_check(boat.hull_sprite.flip_h == ret and boat.hull_front.flip_h == ret and boat.hull_reflection.flip_h == ret, "consistent mirrors")
			_check(boat.hull_sprite.texture == boat.hull_front.texture and boat.hull_sprite.texture == boat.hull_reflection.texture, "one native hull texture")
			_check(boat.oar_sprites[0].z_index < seats[0].sprite.z_index and boat.oar_sprites[1].z_index > boat.hull_front.z_index, "the spare stays inside and the held blade outside")
			_check(boat.working_handle.z_index < seats[0].sprite.z_index and not boat.oar_sprites[1].visible, "no oar floats outside when the crew is seated")
			_check(boat.hull_reflection.get_parent() == boat and boat.wake_sprite.get_parent() == boat, "water remains level while the hull pitches")
			var entry: Dictionary = seats[heroes.find(rower)]
			var sprite: AnimatedSprite2D = entry.sprite
			for passenger: Dictionary in seats:
				_check_support(boat, passenger, "seat")
				if not passenger.is_rower:
					_check(absf(sprite.position.x - passenger.sprite.position.x) >= 80.0, "passengers clear the rowing seat")
			var seat_world_stature := sprite.scale.x * float(TravelSpriteAdapter.pose_registration(rower, "seat", entry.heading).reference)
			var wet_frames := 0
			var deepest := 0.0
			for index in 8:
				boat.row_phase = TAU * (float(index) + 0.5) / 8.0
				boat.row_strength = 1.0
				boat.update_vessel(Vector2.ZERO, direction, weather, clock, tide, true, 0.0)
				var grip := boat._painted_grip(entry)
				_check(grip.is_finite() and sprite.frame == index, "grip from the displayed frame")
				_check_support(boat, entry, "row")
				var row_world_stature := sprite.scale.x * float(TravelSpriteAdapter.pose_registration(rower, "row", entry.heading).reference)
				_check(is_equal_approx(seat_world_stature, row_world_stature), "same standing reference for seat and stroke")
				var points: Array = boat._grips[rower][entry.heading]
				var image := sprite.sprite_frames.get_frame_texture(sprite.animation, index).get_image()
				var point := Vector2(points[index][0], points[index][1]) * Vector2(image.get_size())
				_check(image.get_pixel(roundi(point.x), roundi(point.y)).a > 0.55, "grip touches a painted hand")
				var oar := boat.oar_sprites[1]
				var tip := oar.transform * (boat.OAR_TIP - boat.OAR_GRIP)
				var pin: Vector2 = boat.ROWLOCK * Vector2(-1.0 if ret else 1.0, 1.0)
				var expected := Geometry2D.get_closest_point_to_segment(pin, grip, tip)
				_check(oar.visible and oar.position.distance_to(grip) < 0.01 and pin.distance_to(expected) < 0.01, "continuous shaft between grip, rowlock and blade")
				var exterior := oar.material as ShaderMaterial
				var interior := boat.working_handle.material as ShaderMaterial
				var split := float(exterior.get_shader_parameter("rowlock_px"))
				var cut := oar.transform * (boat.OAR_GRIP.direction_to(boat.OAR_TIP) * split)
				_check(boat.working_handle.transform == oar.transform and is_equal_approx(split, float(interior.get_shader_parameter("rowlock_px"))) and cut.distance_to(pin) < 0.01, "split shaft meets at the painted rowlock")
				if boat.oar_water.depth > 1.0:
					wet_frames += 1
					var water_tip := boat.vessel_root.transform * tip
					deepest = maxf(deepest, boat.oar_water.depth)
					_check(is_equal_approx(water_tip.y - boat.surface_y, boat.oar_water.depth), "submersion follows the real blade tip")
			_check(wet_frames > 0 and wet_frames < 8, "%s both dips and recovers when facing %s" % [rower, entry.heading])
			_check(deepest >= 9.0, "%s sinks a readable part of the blade in %s" % [rower, entry.heading])
			boat.update_vessel(Vector2.ZERO, direction, weather, clock, tide, false, 1.0)
			_check(not boat.oar_splash_particles.emitting and not boat.wake_sprite.visible and str(sprite.animation).begins_with("seat_"), "parked pose returns cleanly")
			_check_support(boat, entry, "seat")
			weather.reduced_effects = true
			boat.update_vessel(Vector2.ZERO, direction, weather, clock, tide, true, 1.0)
			_check(not boat.oar_splash_particles.emitting, "reduced effects respected")
			weather.reduced_effects = false
	_check_surface_marks(boat)
	print("TRAVEL_BOAT_VISUALS ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)

func _check_surface_marks(boat: TravelVehicle) -> void:
	var water := boat.oar_water
	water.reset()
	var point := Vector2(510, 750)
	_check(water.update_contact(point, 8.0, 1.0, .04, 0.0, false, true) == 1, "entry triggers a splash")
	_check(water._marks.size() == 2 and water._marks[0].ring and not water._marks[1].ring, "entry ripple and first foam streak")
	boat.position.x += 75.0
	_check(water._marks[0].point == point, "ripple stays in the sea as the boat moves")
	_check(water.update_contact(point, 14.0, 1.0, .08, 0.0, false, true) == 0 and water._marks.size() == 3, "pull adds foam without a new splash")
	_check(water.update_contact(point, 0.0, 1.0, .04, 0.0, false, true) == -1 and water._marks[-1].ring, "lifting triggers a final ripple")
	water.update_contact(point, 0.0, 1.0, .6, 0.0, false, false)
	_check(water._marks.is_empty(), "old water marks expire")
	_check(water.update_contact(point, 14.0, -1.0, .04, .8, true, true) == 0 and water.depth > 0.0 and water._marks.is_empty(), "reduced effects preserve immersion without foam or spray")
