extends SceneTree
# Inspect imported sprites only. No encounter, combat controller or dice.
func _initialize():
	var builder=load("res://scripts/pleamar/pleamar_npcs_builder.gd").new()
	var actor=load("res://scripts/pleamar/pleamar_fauna_actions.gd").new()
	var sheet=JSON.parse_string(FileAccess.get_file_as_string("res://characters/scopes/pleamar-embers.candidate.json"))
	builder._clips.merge(sheet.animations)
	var base=ProjectSettings.globalize_path("res://../../")
	var index=JSON.parse_string(FileAccess.get_file_as_string(base+"campaigns/stormwreck-isle/public/art/characters/pleamar-embers-v1/index.json"))
	var grid=Image.create(1200,1330,false,Image.FORMAT_RGBA8)
	grid.fill(Color("#223444"))
	var count=0
	var clips=0
	for entry in index:
		var id=entry.id
		var clip=sheet.animations[id]
		var frames=[]
		if clip.character=="sw-fire-snake":
			var pose=id.trim_prefix("sw-fire-snake-pleamar-")
			var asset=builder._load_character_asset(clip.character,pose)
			if asset.pose!=pose: continue
			for i in asset.frames.size():
				frames.append(builder.rest_frame(clip.character,pose,asset.frames,i))
		else:
			frames=load("res://characters/registry.gd")._animation_frames(clip)
		if frames.size()!=10: continue
		for i in 10:
			if frames[i]==null or FileAccess.get_sha256(base+entry.frames[i])!=entry.hashes[i]: continue
			var img=(frames[i].tex if frames[i] is Dictionary else frames[i]).get_image()
			if img.is_compressed(): img.decompress()
			if not img.get_used_rect().has_area(): continue
			count+=1
			if i%2: continue
			img.convert(Image.FORMAT_RGBA8)
			var ratio=minf(118.0/img.get_width(),68.0/img.get_height())
			img.resize(roundi(ratio*img.get_width()),roundi(ratio*img.get_height()),Image.INTERPOLATE_LANCZOS)
			grid.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i((clips%2*5+i/2)*120+60-img.get_width()/2,clips/2*70+69-img.get_height()))
		clips+=1
	print("SPRITES ",count," / ",clips)
	grid.save_png(base+"output/pleamar-fauna/embers.png")
	actor.free()
	builder.free()
	quit(int(count!=370 or clips!=37))
