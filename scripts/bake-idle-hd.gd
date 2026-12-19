extends SceneTree
## Offline sprite baker. Run in an empty Godot project two levels below the repo.
## Joint coordinates are in 1024-unit art space, +Y down, +Z towards the viewer.
const ART := "campaigns/stormwreck-isle/public/art/m3/"
const LIB := "prototypes/godot-shared/characters/"
const N := 48
const STEPS := 96
# Calibrated against the opaque soles in the native workshop.
const SOLES := {"maria-guard":409.0,"maria-rest":410.0,"zombie":399.0,"zombie-4":399.0}
const DATA := {
	"mia-rest":["mia","mia/idle-01",14.0,512,1000,970,466],
	"mia-guard":["mia","mia/idle-05",18.0,512,1000,970,466],
	"mia-spell":["mia","mia/idle-05",14.0,512,1000,970,466],
	"mia-hit":["mia","mia/idle-05",20.0,512,1000,970,466],
	"mike-rest":["mike","mike/idle-01",14.0,512,1000,970,336],
	"mike-guard":["mike","mike/idle-05",18.0,512,1000,970,336],
	"mike-spell":["mike","mike/idle-05",14.0,512,1000,970,336],
	"mike-hit":["mike","mike/idle-05",20.0,512,1000,970,336],
	"maria-guard":["maria","trinity/maria_combate_idle_01",18.0,533,985,960,388],
	"maria-rest":["maria","trinity/maria_idle_01",14.0,516,974,946,274],
	"zombie":["zombie","zombie/zombie1_base",14.0,529,1024,1024,256],
	"zombie-2":["zombie-2","zombie/zombie2_base",16.0,529,1021,1015,258],
	"zombie-3":["zombie-3","zombie/zombie3_base",12.5,527,1016,1010,278],
	"zombie-4":["zombie-4","zombie/zombie4_base",13.5,529,1024,1015,254]
}
var base := ProjectSettings.globalize_path("res://../../").simplify_path().trim_suffix("/")+"/"
var surface := MeshInstance2D.new()
var viewport := SubViewport.new()
var points := PackedVector3Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()

func _initialize():
	bake.call_deferred()

func joint(anchor: Vector3, angles: Vector3, shift := Vector3.ZERO) -> Transform3D:
	var b := Basis.from_euler(angles)
	return Transform3D(b,shift+anchor-b*anchor)

# Base-v1 heroes. Work in a height-normalised space so the elf's robe and
# the dwarf's shield keep the proportions of the nonsquare sources.
func caster_pose(id: String, t: float) -> Dictionary:
	var dwarf := id.begins_with("mia-")
	var ready := not id.ends_with("-rest")
	var casting := id.ends_with("-spell")
	var hit := id.ends_with("-hit")
	var u := t/TAU
	var charge := smoothstep(0,.35,u)*(1-smoothstep(.35,.55,u)) if casting else 0.0
	var send := smoothstep(.34,.55,u)*(1-smoothstep(.6,1,u)) if casting else 0.0
	var recoil := smoothstep(0,.18,u)*(1-smoothstep(.21,.76,u)) if hit else 0.0
	var recover := smoothstep(.4,.68,u)*(1-smoothstep(.68,1,u)) if hit else 0.0
	var breath := sin(t)+.18*sin(2*t-.5)
	var shift := sin(t-.72)
	var drag := sin(t-1.42)
	var focus := pow(.5+.5*cos(t-4.1),5)
	var lean := (1.0 if ready else 0.0)+.38*shift
	var weight := (10.0 if dwarf else 14.0)*lean+17*send-28*recoil-10*charge
	var rise := 12*lean-(10.0 if dwarf else 13.0)*breath-17*charge+16*send+32*recoil+12*recover
	var turn := .023*lean+.011*shift+.052*send-.034*charge-.085*recoil
	var nod := .029*sin(t-.5)+.028*focus-.093*charge+.138*recoil-.035*recover
	var lift := (23.0 if dwarf else 11.0)*lean+5*drag+(26 if dwarf else 10)*charge+9*send+11*recoil
	var reach := 7*lean+4*drag+11*send-5*charge-9*recoil
	var brace := 7*lean+4*breath+10*charge+10*send+9*recoil
	var hip := Vector3(520,540 if dwarf else 440,0)
	var neck := Vector3(568,300,38) if dwarf else Vector3(512,206,35)
	var elbow_l := Vector3(298,442,44) if dwarf else Vector3(394,370,23)
	var elbow_r := Vector3(739,448,65) if dwarf else Vector3(640,377,33)
	var hand_l := Vector3(258,536,70) if dwarf else Vector3(322,502,30)
	var hand_r := Vector3(799,498,110) if dwarf else Vector3(661,509,44)
	return {
		"hips":joint(hip,Vector3(0,.017*shift,0),Vector3(weight,rise*.23,0)),
		"spine":joint(hip,Vector3(.022*breath,.034*shift+.078*send,turn),Vector3(0,rise*.77,8*breath)),
		"neck":joint(neck,Vector3(.04*breath,.086*drag,nod)),
		"left":joint(elbow_l,Vector3(.06*drag,0,.046*lean+.034*drag+.075*charge),Vector3(-lift*.27,-lift,7*shift)),
		"right":joint(elbow_r,Vector3(.04*shift,.05*drag,-.04*lean-.06*send),Vector3(reach,-brace,25*send)),
		"wrist_l":joint(hand_l,Vector3(.032*drag,0,.104*lean+.07*drag+.17*charge-.11*send)),
		"wrist_r":joint(hand_r,Vector3(.06*drag,.13*lean+.18*send,-.038*drag-.09*charge)),
		"jaw":0.0,"cloth":drag+1.6*charge-2*send,"chest":breath
	}

func caster_weights(p: Vector3, dwarf: bool) -> PackedFloat32Array:
	var x := p.x
	var y := p.y
	var head := 1.0-smoothstep(175,281,y)
	var left := (1-smoothstep(348,425,x))*smoothstep(215,368,y)*(1-smoothstep(500,660,y))
	var right := smoothstep(502,673,x)*smoothstep(232,360,y)*(1-smoothstep(523,668,y))
	var cloth := smoothstep(502,750,y)*(1-smoothstep(777,866,y))*smoothstep(80,166,absf(x-520))
	var wrist_l := smoothstep(421,505,y)
	var wrist_r := smoothstep(420,511,y)
	if dwarf:
		head = (1-smoothstep(244,411,y))*smoothstep(324,443,x)*(1-smoothstep(637,737,x))
		left = (1-smoothstep(269,294+85*(1-smoothstep(387,569,y)),x))*smoothstep(300,480,y)*(1-smoothstep(759,809,y))
		var shield_edge := 680+101*smoothstep(463,731,y)
		right = smoothstep(shield_edge-53,shield_edge+26,x)*smoothstep(180,300,y)*(1-smoothstep(688,768,y))
		wrist_l = smoothstep(468,544,y)
		wrist_r = smoothstep(658,740,x)
		cloth = smoothstep(591,814,y)*(1-smoothstep(829,896,y))*(1-smoothstep(61,114,absf(x-524)))
	var upper := maxf(maxf(left,right),1-smoothstep(411 if dwarf else 331,639 if dwarf else 538,y))
	var hips := maxf(upper,1-smoothstep(573 if dwarf else 452,801,y))
	var depth := 52.0*upper+44*left+88*right+head*22
	return PackedFloat32Array([hips,upper,head,left,right,wrist_l,wrist_r,cloth,0,depth])

func pose(id: String, t: float) -> Dictionary:
	if id.begins_with("mi"): return caster_pose(id,t)
	var guard := id=="maria-guard"
	var hero := id.begins_with("maria")
	var captain := id=="zombie-3"
	# A quicker inhale followed by a longer release. Corpses pitch under their own weight.
	var breath := sin(t)+.20*sin(2*t-.55)
	var sway := sin(t-.7)+.21*sin(2*t+.45)
	var check := pow(.5+.5*cos(t-4.1),6.0)
	var hitch := pow(.5+.5*cos(t-1.6),10.0)
	var roll := (.013 if guard else .008)*sway
	var rise := (-12.0 if guard else -9.0)*breath
	var tilt := .025*sin(t-.9)+.032*check
	var jaw := 0.0
	var reach := sin(t-1.1)
	var hip := Vector3(512,505,0)
	var neck := Vector3(557,273,0) if guard else Vector3(510,236,0)
	var elbow_l := Vector3(315,364,55) if guard else Vector3(348,425,5)
	var elbow_r := Vector3(742,396,80) if guard else Vector3(650,418,12)
	var hand_l := Vector3(248,359,75) if guard else Vector3(310,518,12)
	var hand_r := Vector3(789,466,110) if guard else Vector3(683,524,24)
	if not hero:
		neck = Vector3(516,165,11) if captain else Vector3(557,168,12)
		elbow_l = Vector3(285,456,20) if captain else Vector3(353,325,6)
		elbow_r = Vector3(731,389,42) if captain else Vector3(683,401,12)
		hand_l = Vector3(296,558,40) if captain else Vector3(314,455,13)
		hand_r = Vector3(773,306,95) if captain else Vector3(717,582,18)
		roll = .043*sway
		rise = 8.0*sin(t+.6)
		tilt = -.074*sin(t-.85)
		match id:
			"zombie":
				tilt += .055*check
				jaw = 5.0*(1.0+sin(t-.8))
			"zombie-2":
				roll += .025*hitch
				tilt -= .09*hitch
				rise += 11*hitch
				jaw = 6.0*(1.0+sin(t+.6))
			"zombie-3":
				roll *= -.6
				tilt = .051*sin(t-.55)
				reach += 1.1*check
			"zombie-4":
				roll *= .78
				tilt += .066*check
				rise += 9.0*check
	var weight := (5.0 if hero else 10.0)*sway
	var shoulder := sin(t-.35)
	var lift := (7 if guard else 3)*shoulder
	var dagger := .084*reach+.063*check
	return {
		"hips":joint(hip,Vector3(0,.012*sway,-.006*sway),Vector3(weight,rise*.23,0)),
		"spine":joint(hip,Vector3(.028*breath,.034*sway,roll),Vector3(0,rise*.77,8*breath)),
		"neck":joint(neck,Vector3(.052*sin(t-.55),.055*reach,tilt),Vector3(0,3*sin(t-.45),0)),
		"left":joint(elbow_l,Vector3(.048*reach,.036*reach,.045*reach),Vector3(-lift,-lift,3*reach)),
		"right":joint(elbow_r,Vector3(.066*reach,.052*reach,-.06*reach),Vector3(lift,lift,9*reach)),
		"wrist_l":joint(hand_l,Vector3(.024*reach,0,dagger if guard else .064*sin(t-1.6))),
		"wrist_r":joint(hand_r,Vector3(.066*reach,0,.108*sin(t-1.35) if captain else -.049*sin(t-1.5))),
		"jaw":jaw,"cloth":sin(t-1.6),"chest":breath
	}

func make_rig(id: String) -> Array:
	var guard := id=="maria-guard"
	var hero := id.begins_with("maria")
	var captain := id=="zombie-3"
	var weights := []
	for p in points:
		if id.begins_with("mi"):
			weights.append(caster_weights(p,id.begins_with("mia-")))
			continue
		var x := p.x
		var y := p.y
		var upper := 1.0-smoothstep(324,590,y)
		var head := 1.0-smoothstep(118,216,y)
		var left := (1.0-smoothstep(373,425,x))*smoothstep(165,331,y)
		var right := smoothstep(626,671,x)*smoothstep(224,405,y)
		var wrist_l := smoothstep(387,452,y)
		var wrist_r := smoothstep(490,578,y)
		var cloth := 0.0
		var jaw := 0.0
		if hero:
			head = (1.0-smoothstep(214,317,y))*smoothstep(310,409,x)
			if guard:
				left = 1.0-smoothstep(270,384,x)
				right = smoothstep(670,766,x)*smoothstep(214,375,y)
				wrist_l = 1.0-smoothstep(263,321,x)
				wrist_r = smoothstep(729,799,x)
			else:
				left = (1.0-smoothstep(316,386,x))*smoothstep(233,386,y)
				right = smoothstep(578,640,x)*smoothstep(244,392,y)
				wrist_l = smoothstep(435,502,y)
				wrist_r = smoothstep(441,523,y)
			cloth = smoothstep(490,610,y)*(1-smoothstep(605,710,y))*smoothstep(353,426,x)*(1-smoothstep(579,688,x))
		elif captain:
			left = (1.0-smoothstep(337,397,x))*smoothstep(214,392,y)
			right = smoothstep(654,732,x)
			wrist_l = smoothstep(496,571,y)
			wrist_r = 1.0-smoothstep(267,361,y)
			cloth = (1-smoothstep(285,445,x))*(1-smoothstep(168,256,y))
			head = maxf(head,cloth)
		else:
			jaw = (1.0-smoothstep(10,46,absf(x-580))) * (1.0-smoothstep(6,29,absf(y-155)))
			cloth = smoothstep(469,630,y)*(1-smoothstep(636,750,y))*smoothstep(502,591,x)*(1-smoothstep(632,683,x))
		left *= 1.0-smoothstep(553 if guard else 664,705 if guard else 771,y)
		right *= 1.0-smoothstep(575 if guard else 701,690 if guard else 779,y)
		upper = maxf(upper,maxf(left,right))
		var hip := maxf(1.0-smoothstep(568,805,y),upper)
		var depth := 72.0*(1.0-smoothstep(29,193,absf(x-527)))*upper+left*40+right*84+head*28
		weights.append(PackedFloat32Array([hip,upper,head,left,right,wrist_l,wrist_r,cloth,jaw,depth]))
	return weights

func render_mesh(pose_data: Dictionary, rig: Array, spec: Array) -> ArrayMesh:
	var vertices := PackedVector2Array()
	vertices.resize(points.size())
	var hips: Transform3D = pose_data.hips
	var torso: Transform3D = hips*pose_data.spine
	var head: Transform3D = torso*pose_data.neck
	var left: Transform3D = torso*pose_data.left
	var right: Transform3D = torso*pose_data.right
	var wl: Transform3D = left*pose_data.wrist_l
	var wr: Transform3D = right*pose_data.wrist_r
	var center := Vector2(spec[6]*.5,400)
	for i in points.size():
		var w: PackedFloat32Array = rig[i]
		var p := points[i]
		p.z = w[9]
		var v := p.lerp(hips*p,w[0]).lerp(torso*p,w[1])
		if w[2]>0: v = v.lerp(head*p,w[2])
		if w[3]>0: v = v.lerp((left*p).lerp(wl*p,w[5]),w[3])
		if w[4]>0: v = v.lerp((right*p).lerp(wr*p,w[6]),w[4])
		v.y += w[8]*pose_data.jaw
		v.x += w[7]*pose_data.cloth*6.0
		v.x += w[1]*(1-w[2])*(1-w[3]-w[4])*(p.x-520)*.018*pose_data.chest
		var planar := Vector2(v.x,v.y)-Vector2(512,512)
		var projection := planar*(3400.0/(3400.0+p.z-v.z))+Vector2(512,512)
		vertices[i] = center+(projection-Vector2(spec[3],spec[4]))*(368.0/spec[5])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func bake():
	root.add_child(viewport)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(surface)
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type canvas_item; render_mode unshaded,blend_disabled; void fragment(){ COLOR = texture(TEXTURE,UV); }"
	surface.material = mat
	for y in STEPS+1:
		for x in STEPS+1:
			var v := Vector2(x,y)/STEPS
			points.append(Vector3(v.x*1024,v.y*1024,0))
			uv.append(v)
			if x<STEPS and y<STEPS:
				var a := y*(STEPS+1)+x
				var b := a+STEPS+1
				indices.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
	for id in DATA:
		if OS.get_cmdline_user_args().size() and not id in OS.get_cmdline_user_args(): continue
		var spec: Array = DATA[id]
		var caster: bool = spec[0] in ["mia","mike"]
		var src: String = ("campaigns/stormwreck-isle/public/art/characters/base-v1/" if caster else ART)+spec[1]+".png"
		var img := Image.load_from_file(base+src)
		for j in points.size():
			points[j].x = 512+(uv[j].x-.5)*1024*img.get_width()/img.get_height() if caster else uv[j].x*1024
		var rig := make_rig(id)
		var looped: bool = not (id.ends_with("-spell") or id.ends_with("-hit"))
		var count := N if looped else 12
		var action := "idle" if id.ends_with("-rest") else "combat_idle"
		if not looped: action = id.get_slice("-",1)
		img.fix_alpha_edges()
		img.generate_mipmaps()
		surface.texture = ImageTexture.create_from_image(img)
		viewport.size = Vector2i(spec[6],416)
		var folder: String = LIB+"sources/idle-hd/"+id+"/"
		DirAccess.make_dir_recursive_absolute(base+folder)
		var frames := []
		for i in count:
			surface.mesh = render_mesh(pose(id,TAU*i/count),rig,spec)
			await RenderingServer.frame_post_draw
			var cel := viewport.get_texture().get_image()
			var file := folder+"%02d.webp"%(i+1)
			if cel.save_webp(base+file,true,.965)!=OK:
				printerr("Save failed ",file)
				quit(1)
				return
			frames.append(file)
		var clip := {"id":"sw-hd-"+id,"character":spec[0],"campaign":"stormwreck-isle",
			"anatomy":"humanoid-small" if spec[0]=="maria" else "humanoid-dwarf" if spec[0]=="mia" else "humanoid-tall",
			"kind":"animation","version":1,"action":action,
			"direction":"e","loop":looped,"fps":spec[2],"referenceHeight":378 if spec[0]=="maria" else 368,
			"directionAliases":{"s":false,"se":false,"ne":false,"n":false,"w":true,"nw":true,"sw":true},
			"frames":frames,"minimumDistinctFrames":count,"pivot":[.5,SOLES.get(id,399.0 if spec[0]=="mike" else 400.0)/416],
			"production":{"method":"Godot joint animation, offline orthographic sprite bake","preserveNativeResolution":true,
				"original":src,"originalSha256":FileAccess.get_sha256(base+src),"rig":"scripts/bake-idle-hd.gd"},
			"compatibility":{"preservesAppearance":true,"embeddedSlotsRetained":true,"overlay":"none"},
			"review":{"userAcceptance":"pending","visual":"see scoped native review"}}
		FileAccess.open(base+LIB+"definitions/animations/"+clip.id+".json",FileAccess.WRITE).store_string(JSON.stringify(clip,"  ")+"\n")
		print("BAKED ",id," ",count)
	quit()
