extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LANTERN_FAIL ", message)

func _boat(clock: TravelClock, direction := TravelTypes.Direction.OUTBOUND) -> TravelVehicle:
	var boat := TravelVehicle.new()
	root.add_child(boat)
	boat.configure_for_route(TravelRoute.from_dict({"id": "test-boat", "transport_mode": "boat"}), direction, [], clock)
	return boat

func _measure_swing(boat: TravelVehicle, clock: TravelClock, weather: TravelWeather,
		dock_calm: float) -> Vector2:
	var tide := TravelTide.new()
	var angles := Vector2.ZERO
	for _sample in 420:
		boat.update_vessel(Vector2.ZERO, boat.facing_dir, weather, clock, tide, false, 1.0 / 60.0, {}, dock_calm)
		var angle := boat.bow_lantern.hinge.rotation
		angles.x = minf(angles.x, angle)
		angles.y = maxf(angles.y, angle)
	return angles

func _run() -> void:
	var clock := TravelClock.new()
	var weather := TravelWeather.new()
	var tide := TravelTide.new()
	var outbound := TravelTypes.Direction.OUTBOUND
	var inbound := TravelTypes.Direction.RETURN
	clock.set_clock(12 * 3600, 1)
	var boat := _boat(clock)
	var lantern := boat.bow_lantern
	boat.update_vessel(Vector2.ZERO, outbound, weather, clock, tide, false, 0.0)
	_check(lantern.position == lantern.POST_FOOT and lantern.hinge.position == lantern.HINGE, "post and hook are attached to the outbound bow")
	_check(lantern.hinge.position.x > 0.0 and lantern.lamp.position.y > 0.0, "glass hangs below the outward hook")
	_check(lantern.lamp.visible and not lantern.light.visible and not lantern.reflection.visible, "unlit glass remains visible by day")

	clock.set_clock(22 * 3600, 1)
	boat.update_vessel(Vector2.ZERO, outbound, weather, clock, tide, false, 0.0)
	_check(lantern.light.visible and lantern.light.energy > 0.6 and lantern.reflection.visible, "amber light and glint engage at night")
	_check(lantern.lamp.global_position.is_equal_approx(lantern.light.global_position), "light starts in the glass")
	var height := lantern.reflection.texture.get_height() * lantern.reflection.scale.y
	var line_y := lantern.reflection.position.y - height * 0.5
	_check(is_equal_approx(line_y, boat.WATERLINE_Y + boat.vessel_root.position.y * 0.18), "glint starts at the water")
	_check(is_equal_approx(boat.to_local(lantern.light.global_position).x, lantern.reflection.position.x), "glint follows the flame horizontally")

	var calm := _measure_swing(boat, clock, weather, 0.0)
	_check(calm.x < -0.02 and calm.y > 0.02, "hanging lantern swings on both sides in ordinary waves")
	_check(lantern.lamp.global_position.is_equal_approx(lantern.light.global_position), "light stays at the moving flame")
	_check(float((boat.hull_sprite.material as ShaderMaterial).get_shader_parameter("bow_light_strength")) > 0.5, "wood receives localized bow light")
	_check(is_equal_approx(boat.to_local(lantern.light.global_position).x, lantern.reflection.position.x), "glint follows the swing")
	var angle_before_turn := lantern.hinge.rotation
	boat.update_vessel(Vector2.ZERO, inbound, weather, clock, tide, false, 0.0)
	_check(lantern.position.x == -lantern.POST_FOOT.x and lantern.hinge.position.x == -lantern.HINGE.x, "turning mirrors the post and hook at the bow")
	_check(is_equal_approx(lantern.hinge.rotation, angle_before_turn), "switching route direction preserves swing phase")
	_check(boat.to_local(lantern.light.global_position).x < 0.0 and lantern.reflection.position.x < 0.0, "light and glint flip with the bow")

	weather.set_weather("storm", true)
	var storm_boat := _boat(clock)
	var storm := _measure_swing(storm_boat, clock, weather, 0.0)
	_check(storm.y - storm.x > (calm.y - calm.x) * 2.0, "storm naturally increases the swing")
	_check(maxf(absf(storm.x), absf(storm.y)) <= lantern.SWING_LIMIT + 0.001, "storm keeps the lamp swing bounded")
	var docked := _measure_swing(_boat(clock), clock, weather, 0.72)
	_check(docked.y - docked.x < (storm.y - storm.x) * 0.5, "dock damping reduces actual lamp movement")
	weather.reduced_effects = true
	var gentle_boat := _boat(clock)
	var gentle := _measure_swing(gentle_boat, clock, weather, 0.0)
	_check(gentle.y - gentle.x < (storm.y - storm.x) * 0.55 and gentle_boat.lantern_light.visible, "reduced effects soften the swing and preserve light")

	weather.set_weather("clear", true)
	clock.set_clock(12 * 3600, 1)
	boat.update_vessel(Vector2.ZERO, inbound, weather, clock, tide, false, 0.10)
	_check(lantern.light.visible and lantern.light.energy > 0.0 and lantern.light.energy < 0.65, "light fades on daylight transition")
	boat.update_vessel(Vector2.ZERO, inbound, weather, clock, tide, false, 0.35)
	_check(not lantern.light.visible and not lantern.reflection.visible and lantern.lamp.visible, "daylight extinguishes light and reflection together")
	weather.set_weather("mist", true)
	boat.update_vessel(Vector2.ZERO, inbound, weather, clock, tide, false, 0.0)
	_check(weather.fog_density > 0.25 and lantern.light.visible, "daylight fog can light the lantern")
	print("TRAVEL_BOAT_LANTERN ", checks, " checks, ", failures, " failures")
	quit(0 if failures == 0 else 1)
