extends RefCounted
## Assemble from native poses. Recovery and anticipation never change rules timing.
const HD = preload("res://table/idle_motion.gd")
const Sprites = preload("res://scripts/character_sprite_catalog.gd")
const Library = preload("res://sprites/sprite_library.gd")
static var profiles := {}

static func once(frames: Array, fps: float) -> Dictionary:
	return {"frames":frames,"fps":fps,"drawn_motion":true,"loop":false}

static func caster(skin: String) -> Dictionary:
	if profiles.has(skin): return profiles[skin]
	var p: Dictionary = Sprites.get_character_clips(skin).duplicate(true)
	var c: Dictionary = p.clips
	if not c.has("idle"): c.idle = p.dir_idle.s.duplicate()
	c.idle.loop = true
	if not c.has("combat_idle"): c.combat_idle = c.idle
	c.guard = c.combat_idle
	HD.install(p,skin)
	c.attack_throw = c.attack
	c.disengage = c.dodge
	for action in ["interact","drink_potion","thieves_tools","disarm_trap"]: c[action] = c.backpack_take
	for action in ["inspect","read_scroll","influence"]: c[action] = c.stealth
	for action in ["shove","grapple"]: c[action] = c.attack
	if not c.has("hit"): c.hit = c.dodge
	var down: Array = c.stealth.frames.slice(0,5)+c.crawl.frames.slice(0,3)
	c.fall = once(down,13)
	c.prone = once([down.back()],1)
	c.defeated = c.prone
	var rise := down.duplicate()
	rise.reverse()
	c.stand = once(rise,12)
	for key in ["attack_throw","fall","stand","prone","defeated","dodge","disengage"]:
		directions(p,key)
	profiles[skin] = p
	return p

static func directions(profile: Dictionary,key: String) -> void:
	var direct: Dictionary = profile.clips[key]
	var west := direct.duplicate()
	west.flip_h = true
	var bank := {}
	for dir in Library.DIRECTIONS:
		bank[dir] = west if dir in ["w","sw","nw"] else direct
	profile.dir_states[key] = bank

static func rogue(profile: Dictionary) -> void:
	var c: Dictionary = profile.clips
	var rest: Array = c.combat_idle.frames
	# Keep the six bow drawings in order, finish by lowering into guard.
	c.attack_arrow = once(c.attack_arrow.frames+rest.slice(0,2),12)
	c.attack_second = once(rest.slice(0,2)+c.attack_second.frames+rest.slice(2,3),13)
	for key in ["hit_physical","hit_fire","hit_arcane"]:
		c[key] = once(rest.slice(0,2)+c[key].frames+rest.slice(4,6),14)
		directions(profile,key)
	# Short utility clips retain their original centre and return to unarmed rest.
	var free: Array = c.idle.frames
	for key in ["guard","inspect","read_scroll","help","influence","interact","use_torch"]:
		var art: Array = c[key].frames
		if art.size()>=4 and art.size()<8:
			c[key] = once(free.slice(0,2)+art+free.slice(10,12),11)
			directions(profile,key)
	c.hit = c.hit_physical
	c.fall = once(c.hit.frames.slice(2,6)+c.fall.frames,14)
	c.stand = once(c.stand.frames+rest.slice(0,4),13)
	for key in ["attack_second","fall","stand","hit","attack_arrow"]: directions(profile,key)
