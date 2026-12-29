extends SceneTree
## Actual TravelParty and diorama Walker, independent of route saves or a live table.
const Walker = preload("res://core/diorama/walker.gd")
const HEROES := ["cleric", "wizard", "rogue"]
var count := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		print("FAIL ",label)

func visible_sole(image: Image) -> int:
	# Mismo umbral que el shader, ignora el halo de alfa de la compresión WebP.
	var bounds := image.get_used_rect()
	for y in range(bounds.end.y - 1,bounds.position.y-1,-1):
		for x in range(bounds.position.x,bounds.end.x):
			if image.get_pixel(x,y).a >= .05:
				return y + 1
	return 0

func run() -> void:
	var start := Time.get_ticks_msec()
	var party := TravelParty.new()
	root.add_child(party)
	var group: Array[Dictionary] = [{"id":"cleric"}, {"id":"wizard"}, {"id":"rogue"}]
	party.rebuild_party(group)
	print("Party prepare ms ",Time.get_ticks_msec()-start)
	for hero in HEROES:
		var info: Dictionary = party.actor_nodes[hero]
		var sf: SpriteFrames = info.sprite.sprite_frames
		check(not sf.has_animation("row_w"), hero+" lazy crew")
		check(sf == TravelSpriteAdapter.build_hero_sprite_frames(hero), hero+" cache")
		check(sf.get_frame_count("idle_e") == 48 and sf.get_animation_speed("idle_e") == 14, hero+" rest")
		check(sf.get_frame_texture("idle_e",0) == sf.get_frame_texture("idle_w",0), hero+" idle shared")
		check(sf.get_frame_texture("walk_e",0) != sf.get_frame_texture("run_e",0), hero+" walk")
		check(sf.get_frame_count("seat_e") > 0 and sf.get_frame_count("row_w") > 0, hero+" boat")
		if hero == "rogue":
			check(sf.get_frame_texture("walk_e",0) == sf.get_frame_texture("walk_w",4), "Trinity half stride")
	for returning in [false,true]:
		var dir := TravelTypes.Direction.RETURN if returning else TravelTypes.Direction.OUTBOUND
		for action: String in ["idle","walk","run","torch","idle"]:
			var fast := action == "run"
			var pace := TravelTypes.TravelPace.FAST if fast else TravelTypes.TravelPace.NORMAL
			var moving := action != "idle"
			party.set_travel_state(dir,moving,pace,action == "torch",false)
			var states := {}
			for hero in HEROES:
				states[hero] = {"is_moving":moving,"facing":dir}
			party.apply_actor_world_states(states,null,200.0)
			party._process(0.1)
			for hero in HEROES:
				var entry: Dictionary = party.actor_nodes[hero]
				var spr: AnimatedSprite2D = entry.sprite
				var anim: String = action+("_w" if returning else "_e")
				check(spr.animation == anim,hero+" "+anim)
				var flip: bool = returning if not moving else (hero=="rogue" and action=="walk" and not returning)
				check(spr.flip_h == flip,hero+" facing "+anim)
				check(is_zero_approx(spr.position.y),hero+" no artificial bob")
				check(is_equal_approx(spr.scale.x,spr.scale.y),hero+" uniform scale")
				var sf := spr.sprite_frames
				var registration: Dictionary = sf.get_meta(anim,{})
				check(is_equal_approx(spr.scale.y*float(registration.get("height",0)),entry.target_h),hero+" stature "+anim)
				if action == "walk":
					var midpoint := 0.0
					for i in sf.get_frame_count(anim):
						var cell := sf.get_frame_texture(anim,i)
						var bounds := cell.get_image().get_used_rect()
						midpoint += bounds.position.x + bounds.size.x * 0.5 - cell.get_width() * 0.5 + spr.offset.x
					if hero != "rogue":
						check(absf(midpoint / sf.get_frame_count(anim))<2.0,hero+" cycle center "+anim)
				if action == "idle":
					check(is_zero_approx(spr.offset.x),hero+" idle anchor")
				var worst := 0.0
				for i in sf.get_frame_count(anim):
					var tex := sf.get_frame_texture(anim,i)
					var sole := visible_sole(tex.get_image())
					worst = maxf(worst,absf(sole - tex.get_height()*.5 + spr.offset.y))
				check(worst <= 1.01,"%s %s sole error %.2f texels" % [hero,anim,worst])
	var begin := Time.get_ticks_msec()
	for hero in HEROES:
		var walker := Walker.new()
		root.add_child(walker)
		walker.setup(hero)
		for index in 8:
			var dir: String = TravelSpriteAdapter.DIRECTIONS[index]
			walker.show_motion(Vector2.UP.rotated(index*PI*.25))
			var spr := walker.sprite
			check(walker.facing == dir and spr.animation == dir,hero+" bearing "+dir)
			check(spr.flip_h == (hero=="rogue" and dir=="e"),hero+" walk mirror "+dir)
			for i in 8:
				spr.frame = i
				var tex := spr.sprite_frames.get_frame_texture(dir,i)
				var sole := tex.get_image().get_used_rect().end.y
				check(absf(sole-tex.get_height()*.5+spr.offset.y)<.001,hero+" sole "+dir)
			walker.show_motion(Vector2.ZERO)
			check(not walker.walking,hero+" stopped")
			if dir in ["n","ne","nw"]:
				check(spr.animation == dir and not spr.is_playing(),hero+" back view")
			else:
				check(spr.is_playing() and spr.sprite_frames.get_frame_count(spr.animation)==48,hero+" rest "+dir)
				check(spr.flip_h == (dir in ["w","sw"]),hero+" rest mirror "+dir)
	print("Diorama extra ms ",Time.get_ticks_msec()-begin)
	print("TRAVEL_HERO_MOTION ",count," checks, ",failures," failures")
	quit(1 if failures else 0)
