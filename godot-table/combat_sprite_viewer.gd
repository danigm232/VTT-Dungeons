extends VBoxContainer
## Private clip inspection. Never mutate the board state or its cast.
const Kit = preload("res://scripts/vtt_ui_theme.gd")
const Library = preload("res://sprites/sprite_library.gd")
const TITLES := {
	"attack_offhand":"Segunda daga","attack_second":"Daga restante","attack":"Daga · ataque y oportunidad",
	"attack_arrow":"Arco corto","attack_throw":"Lanzamiento","attack_unarmed":"Golpe sin armas",
	"sneak_attack":"Furtivo · daga","sneak_attack_arrow":"Furtivo · arco","sneak_attack_throw":"Furtivo · lanzar",
	"sneak_attack_offhand":"Furtivo · segunda daga","sneak_attack_second":"Furtivo · daga restante",
	"combat_idle":"Guardia HD","idle":"Reposo HD","guard":"Preparar","walk":"Marcha","run":"Carrera y retirada",
	"stealth":"Sigilo","crawl":"Arrastre","climb":"Trepa","jump":"Salto","swim":"Nado",
	"dodge":"Esquiva","disengage":"Destrabarse","grapple":"Agarre","shove":"Empuje",
	"hit_physical":"Impacto físico","hit_fire":"Fuego","hit_arcane":"Magia","fall":"Caída","prone":"Derribada",
	"defeated":"Inconsciente","death":"Muerte","stand":"Incorporación","drink_potion":"Beber poción",
	"stabilize":"Estabilizar","help":"Ayudar","inspect":"Buscar","read_scroll":"Estudiar","interact":"Usar objeto",
	"influence":"Influir","thieves_tools":"Herramientas","disarm_trap":"Desarmar trampa","use_torch":"Antorcha","sit":"Sentarse"
}
var profile: Dictionary
var options := []
var menu := OptionButton.new()
var direction := OptionButton.new()
var frame := TextureRect.new()
var step := Button.new()
var pause := Button.new()
var timer := 0.0
var index := 0
var rate := 1.0
var state := {}
var speed := OptionButton.new()
var rail := HSlider.new()

func setup(data: Dictionary,memory: Dictionary={},party: Dictionary={}) -> void:
	profile = data
	state = memory
	name = "SpriteViewer"
	var bar := HBoxContainer.new()
	add_child(bar)
	bar.add_child(menu)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in TITLES:
		menu.add_item(TITLES[key])
		options.append([profile,key])
	var labels := {"combat_idle":"Guardia","idle":"Reposo","spell":"Conjuro","hit":"Impacto","attack":"Ataque","attack_throw":"Lanzar hacha"}
	for id in ["mia","mike"]:
		if not party.has(id): continue
		for key in labels:
			if key == "attack_throw" and id != "mia": continue
			menu.add_item(("Mía" if id=="mia" else "Mike")+" · "+labels[key])
			options.append([party[id].profile,key])
	bar.add_child(direction)
	for dir in Library.DIRECTIONS: direction.add_item(dir.to_upper())
	direction.select(state.get("dir",2))
	menu.select(state.get("menu",0) if state.get("menu",0)<menu.item_count else 0)
	menu.item_selected.connect(reset)
	direction.item_selected.connect(func(_i): render())
	var stage := ColorRect.new()
	stage.color = Color("17282e")
	stage.custom_minimum_size.y = 182
	stage.clip_contents = true
	add_child(stage)
	stage.add_child(frame)
	var base := ColorRect.new()
	base.color = Color("456063")
	base.position = Vector2(6,168)
	base.size = Vector2(330,1)
	stage.add_child(base)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rail.step = 1
	rail.tooltip_text = "Arrastra para recorrer los fotogramas"
	add_child(rail)
	rail.value_changed.connect(func(value):
		pause.button_pressed = true
		index = int(value)
		render())
	var controls := HBoxContainer.new()
	add_child(controls)
	for value in ["¼×","½×","1×","1½×"]: speed.add_item(value)
	speed.select(state.get("speed",2))
	controls.add_child(speed)
	rate = [.25,.5,1.0,1.5][speed.selected]
	speed.item_selected.connect(func(i):
		rate = [.25,.5,1.0,1.5][i]
		state.speed = i)
	for btn in [pause,step]:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(btn)
		Kit.style_button(btn,"secondary",7,11,7)
	pause.toggle_mode = true
	pause.text = "Pausa"
	pause.toggled.connect(func(stopped):
		pause.text = "Reproducir" if stopped else "Pausa"
		state.paused = stopped)
	pause.button_pressed = state.get("paused",false)
	step.pressed.connect(func():
		pause.button_pressed = true
		index += 1
		render())
	index = state.get("frame",0)
	render()

func reset(_i: int) -> void:
	timer = 0
	index = 0
	render()

func render() -> void:
	profile = options[menu.selected][0]
	var key: String = options[menu.selected][1]
	var dir: String = Library.DIRECTIONS[direction.selected]
	var views: Dictionary = profile.get("dir_"+key,profile.dir_states.get(key,{}))
	var clip: Dictionary = views.get(dir,profile.clips.get(key,{}))
	var authored := preload("res://sprites/hero_combat.gd").clip(profile.get("hero_skin","rogue"),dir,key)
	if not authored.is_empty(): clip = authored
	if key=="idle" and profile.get("idle_hd",false):
		clip = profile.clips.idle
		views = {}
	if clip.is_empty(): return
	index = posmod(index,clip.frames.size())
	state.frame = index
	state.menu = menu.selected
	state.dir = direction.selected
	rail.set_value_no_signal(0)
	rail.max_value = clip.frames.size()-1
	rail.set_value_no_signal(index)
	var f: Dictionary = clip.frames[index]
	frame.texture = f.tex
	frame.flip_h = f.get("flip_h",false) or clip.get("flip_h",false)
	if not clip.has("hero_sheet") and views.is_empty() and dir in ["w","nw","sw"]: frame.flip_h = not frame.flip_h
	var h: float = f.height_scale*138
	frame.size = f.tex.get_size()*(h/f.tex.get_height())
	frame.position = Vector2(frame.get_parent().size.x*.5,168-h*(.5+f.get("floor_offset",0)))-frame.size*.5
	step.text = "%d / %d   ›"%[index+1,clip.frames.size()]
	timer = 1.0/clip.fps

func _process(delta: float) -> void:
	if not is_visible_in_tree() or profile.is_empty(): return
	frame.position.x = (size.x-frame.size.x)*.5
	if pause.button_pressed: return
	timer -= delta*rate
	if timer<=0:
		# Carry over partial frames at non-integral display refresh rates.
		var overdue := -timer
		index += 1
		render()
		if timer>0:
			if overdue>=timer:
				index += floori(overdue/timer)
				render()
			timer -= fmod(overdue,timer)
