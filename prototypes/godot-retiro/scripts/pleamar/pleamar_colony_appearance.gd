extends RefCounted
## Stable pairs of cap and root pigments. Keep the original value modelling and gill highlights.
const ADULTS := ["Hipsiz","Rugoso","Agric","Omphalo","Craterel","Pleuro","Subrufus","Virosa","Auranta","Enoc"]
const SPROUTS := ["Molen","Kraz","Bispo","Valup","Popple"]
const DREAMS := {"Craterel":"trance","Pleuro":"dreamfold","Subrufus":"dreambow","Virosa":"dreamopen"}
const ADULT := [
	["df8b42","d3ad80"],["943e35","b79882"],["73965c","cfbf85"],["497ca0","b7a18e"],
	["ebb044","d2a46d"],["4cae9c","adc3a2"],["c44d41","d49971"],["9764a0","b4969a"],
	["e36e32","dfb181"],["bfcdaa","a49076"]]
const SPROUT := [
	["cb84b6","e2aaa2"],["69b899","c6ba91"],["e89a52","e0a57b"],["8b89d4","d1a6c4"],
	["d45468","db9b86"],["66afcd","adc6c7"],["dfbe68","d5b986"],["91af57","b6ba88"],
	["ac6190","cc99a5"],["dac9b3","bf927c"]]

static func apply(spr: Sprite3D, small: bool, index: int) -> void:
	var pair: Array = (SPROUT if small else ADULT)[posmod(index,10)]
	var mat := spr.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("cap_pigment",Color(pair[0]))
		mat.set_shader_parameter("root_pigment",Color(pair[1]))
		mat.set_shader_parameter("cap_edge",0.50 if small else 0.34)
	else:
		spr.modulate=Color(pair[0]).lerp(Color.WHITE,0.42)

static func assign(entry: Dictionary) -> void:
	var small: bool = entry.char_id=="sw-myconid-sprout"
	var who := str(entry.node.name).get_slice("_",2)
	var index := (SPROUTS if small else ADULTS).find(who)
	if index<0: index=posmod(who.hash(),10)
	entry.node.set_meta("colony_palette",index)
	entry.dream=DREAMS.get(who,"trance")
	apply(entry.sprite,small,index)
