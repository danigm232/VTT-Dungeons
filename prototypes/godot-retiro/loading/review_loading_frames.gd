extends SceneTree
## Standalone inspector of the installed loading stage (skills, variants, contests, phase jumps, contacts & audio).

const Stage = preload("res://loading/loading_stage.gd")
const Session = preload("res://loading/loading_session.gd")
const Tones = preload("res://loading/performance_tones.gd")

class Reviewer extends Control:
	const FPS := 60
	const OUTCOMES := ["Ambiente", "Éxito", "Fallo", "Duelo (2 jugadores)"]
	const HEROES := ["mike", "mia", "maria"]
	const HERO_LABELS := ["Mike", "Mía", "Trinity"]
	const PHASES := {
		"ambient": "Ambiente", "roll": "Tirada", "prepare": "Preparación",
		"success": "Éxito", "failure": "Fallo",
		"settledSuccess": "Desenlace · éxito", "settledFailure": "Desenlace · fallo",
	}

	var data: Dictionary
	var session
	var stage
	var sound: AudioStreamPlayer
	var skill_menu: OptionButton
	var hero_menu: OptionButton
	var outcome_menu: OptionButton
	var guest_menu: OptionButton
	var speed_menu: OptionButton
	var zoom_menu: OptionButton
	var loop_toggle: CheckButton
	var reduced_toggle: CheckButton
	var debug_toggle: CheckButton
	var audio_toggle: CheckButton
	var preview: Control
	var dragging := false
	var pan := Vector2.ZERO
	var play: Button
	var timeline: HSlider
	var status: Label
	var actor: String
	var playing := false
	var playhead := 0.0
	var tick := 0
	var last_tick := 0
	var action_duration := 3.8
	var clock_starts := {}
	var poses := PackedInt32Array()
	var scene_sigs := PackedStringArray()
	var audio_triggered := false

	func setup() -> void:
		data = JSON.parse_string(FileAccess.get_file_as_string("res://loading/catalog.json"))
		session = Session.new(data)
		sound = AudioStreamPlayer.new()
		add_child(sound)
		var ui_font := load("res://assets/ui/fonts/Almendra-Regular.ttf") as Font
		var background := ColorRect.new()
		background.color = Color("0a1d21")
		add_child(background)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var layout := VBoxContainer.new()
		layout.add_theme_constant_override("separation", 5)
		add_child(layout)
		layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var header := HFlowContainer.new()
		header.add_theme_constant_override("h_separation", 8)
		layout.add_child(header)

		var skills := PackedStringArray()
		for skill in data.scenes:
			skills.append("%02d · %s" % [skills.size() + 1, skill.name])
		skill_menu = menu(header, "Habilidad", skills, ui_font)
		hero_menu = menu(header, "Personaje", PackedStringArray(HERO_LABELS), ui_font)
		outcome_menu = menu(header, "Resultado", PackedStringArray(OUTCOMES), ui_font)
		guest_menu = menu(header, "Quién se esconde", PackedStringArray(), ui_font)
		speed_menu = menu(header, "Velocidad", ["¼×", "½×", "1×"], ui_font)
		speed_menu.select(2)
		zoom_menu = menu(header, "Ampliación", ["1×", "1½×", "2×"], ui_font)
		zoom_menu.item_selected.connect(func(_index): pan = Vector2.ZERO; fit_preview())

		loop_toggle = toggle_btn(header, "Bucle", false, func(_v): pass)
		reduced_toggle = toggle_btn(header, "Reducido", false, func(v): stage.reduced = v; render_tick())
		debug_toggle = toggle_btn(header, "Contactos", false, func(v): stage.debug_overlay = v; stage.queue_redraw())
		audio_toggle = toggle_btn(header, "Audio", true, func(v): if not v: sound.stop())

		preview = Control.new()
		preview.clip_contents = true
		preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		preview.custom_minimum_size.y = 250
		preview.resized.connect(fit_preview)
		preview.gui_input.connect(pan_preview)
		layout.add_child(preview)
		stage = Stage.new()
		preview.add_child(stage)
		stage.configure(data, session)
		stage.set_process(false)

		var controls := HFlowContainer.new()
		controls.add_theme_constant_override("h_separation", 6)
		layout.add_child(controls)
		play = button(controls, "Reproducir", toggle, ui_font)
		button(controls, "Volver al inicio", restart, ui_font)
		button(controls, "‹ Fotograma", func(): step(-1), ui_font)
		button(controls, "Fotograma ›", func(): step(1), ui_font)
		button(controls, "‹ Dibujo héroe", func(): step_drawing(-1), ui_font)
		button(controls, "Dibujo héroe ›", func(): step_drawing(1), ui_font)
		button(controls, "‹ Cambio escena", func(): step_scene(-1), ui_font)
		button(controls, "Cambio escena ›", func(): step_scene(1), ui_font)
		button(controls, "Ambiente", func(): jump_phase("ambient"), ui_font)
		button(controls, "Preparación", func(): jump_phase("prepare"), ui_font)
		button(controls, "Acción", func(): jump_phase("action"), ui_font)
		button(controls, "Desenlace", func(): jump_phase("settled"), ui_font)

		timeline = HSlider.new()
		timeline.step = 1
		timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		timeline.custom_minimum_size.y = 22
		timeline.value_changed.connect(func(value): pause(); seek(int(value)))
		layout.add_child(timeline)
		status = Label.new()
		if ui_font != null: status.add_theme_font_override("font", ui_font)
		layout.add_child(status)
		var help := Label.new()
		if ui_font != null: help.add_theme_font_override("font", ui_font)
		help.text = "Espacio · reproducir/pausar  |  ← → · fotograma  |  Mayús+← → · dibujo héroe  |  Ctrl+← → · cambio escena (PNJ/props)  |  Arrastra para mover vista ampliada"
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.modulate = Color("a7c4bc")
		layout.add_child(help)

		for selector in [skill_menu, hero_menu, outcome_menu]:
			selector.item_selected.connect(func(_index): refresh(true))
		guest_menu.item_selected.connect(func(_index): refresh(false))
		skill_menu.select(data.scenes.find_custom(func(skill): return skill.id == "medicine"))
		outcome_menu.select(1)
		refresh(true)
		fit_preview()

	func menu(row: HFlowContainer, name: String, values: PackedStringArray, f: Font = null) -> OptionButton:
		var box := VBoxContainer.new()
		row.add_child(box)
		var label := Label.new()
		label.text = name
		label.modulate = Color("b7d0c7")
		if f != null: label.add_theme_font_override("font", f)
		box.add_child(label)
		var selector := OptionButton.new()
		selector.custom_minimum_size.y = 32
		selector.get_popup().max_size.y = 560
		if f != null: selector.add_theme_font_override("font", f)
		for title in values: selector.add_item(title)
		selector.item_selected.connect(func(_index): selector.release_focus())
		box.add_child(selector)
		return selector

	func toggle_btn(row: HFlowContainer, title: String, initial: bool, action: Callable) -> CheckButton:
		var cb := CheckButton.new()
		cb.text = title
		cb.button_pressed = initial
		cb.toggled.connect(func(v): cb.release_focus(); action.call(v))
		row.add_child(cb)
		return cb

	func button(row: HFlowContainer, title: String, action: Callable, f: Font = null) -> Button:
		var control := Button.new()
		control.text = title
		control.custom_minimum_size.y = 32
		if f != null: control.add_theme_font_override("font", f)
		control.pressed.connect(action)
		row.add_child(control)
		return control

	func jump_phase(target: String) -> void:
		pause()
		if outcome_menu.selected == 0:
			seek(0)
			return
		match target:
			"ambient": seek(0)
			"prepare": seek(int(1.38 * FPS))
			"action": seek(int((1.6 + action_duration * 0.55) * FPS))
			"settled": seek(mini(last_tick, int((1.6 + action_duration + 0.5) * FPS)))

	func refresh(reset_guest: bool) -> void:
		pause()
		sound.stop()
		audio_triggered = false
		var skill: Dictionary = data.scenes[skill_menu.selected]
		actor = HEROES[hero_menu.selected]
		var contest := outcome_menu.selected == 3
		if contest and skill.id not in ["acrobatics", "performance"]:
			var target_id := "acrobatics" if (skill_menu.selected % 2 == 0) else "performance"
			var idx: int = data.scenes.find_custom(func(s): return s.id == target_id)
			if idx >= 0:
				skill_menu.select(idx)
				skill = data.scenes[idx]
		var visitors := ["owl", "goblin", "mouse", "kobold"]
		var visitor_names := ["Lechuza", "Trasgo", "Ratón", "Kobold"]
		for i in range(HEROES.size()):
			if HEROES[i] != actor:
				visitors.append(HEROES[i])
				visitor_names.append(HERO_LABELS[i])
		if reset_guest:
			guest_menu.clear()
			for name in visitor_names: guest_menu.add_item(name)
			guest_menu.select(0)
		(guest_menu.get_parent() as Control).visible = skill.id == "perception" and not contest
		var partner: String = str(HEROES[(hero_menu.selected + 1) % HEROES.size()])
		var title_tag: String = "Visor de animaciones · " + (str(HERO_LABELS[hero_menu.selected]) + " vs " + str(HERO_LABELS[(hero_menu.selected + 1) % HEROES.size()]) if contest else str(HERO_LABELS[hero_menu.selected]))
		session.begin(skill.id, title_tag, false)
		if contest:
			session.entry.mode = "contest"
			session.entry.participants = [actor, partner]
			session.entry.rolls[actor] = {"natural": 18, "total": 18, "at": 0}
			session.entry.rolls[partner] = {"natural": 9, "total": 9, "at": 0}
			session.entry.resolved = 0
		else:
			session.entry.participants = [actor]
			session.entry.variant = visitors[guest_menu.selected] if skill.id == "perception" else "owl"
		stage.scene = skill
		var success := outcome_menu.selected == 1 or contest
		var action_key := "success" if success else "failure"
		var action: Dictionary = skill.successAnimation if success else skill.failureAnimation
		if outcome_menu.selected in [1, 2]:
			var value := 20 if success else 1
			session.entry.rolls[actor] = {"natural": value, "total": value, "at": 0}
		action_duration = float(action.get("durationMs", 3800)) / 1000.0
		var duration := 6.4 if outcome_menu.selected == 0 else 1.6 + action_duration + 4.0
		last_tick = ceili(duration * FPS)
		index_drawings(skill, action_key, action)
		timeline.max_value = last_tick
		seek(0)

	func fit_preview() -> void:
		if not is_instance_valid(stage):
			return
		var scale_factor: float = [1.0, 1.5, 2.0][zoom_menu.selected]
		stage.size = preview.size * scale_factor
		var limit: Vector2 = (stage.size - preview.size) * 0.5
		pan = pan.clamp(-limit, limit)
		stage.position = pan - limit
		preview.mouse_default_cursor_shape = Control.CURSOR_DRAG if scale_factor > 1 else Control.CURSOR_ARROW

	func pan_preview(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed and zoom_menu.selected > 0
		elif event is InputEventMouseMotion and dragging:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				pan += event.relative
				fit_preview()
			else:
				dragging = false

	func remember_clip(character: String, choice: Dictionary) -> int:
		var key := character + ":clip:" + str(choice.clip)
		if not clock_starts.has(key):
			clock_starts[key] = stage.clock
		var clip: Dictionary = data.selections[int(choice.clip)]
		var elapsed: float = stage.clock - float(clock_starts[key])
		var index := Stage.playback_frame(clip.frames.size(), clip.fps, elapsed, clip.loop, choice.get("pose", -1))
		return int(clip.frames[index])

	func _prop_sig(skill: Dictionary, action_key: String) -> String:
		var parts: PackedStringArray = []
		var resolved: bool = str(stage.phase) not in ["ambient", "roll", "prepare"]
		var cycle: int = int(stage.clock * 3.8) % 4
		for prop in skill.props:
			var m: Dictionary = stage._motion(prop, action_key)
			if float(m.opacity) < 0.001: continue
			var art := str(prop.art)
			if art == "owl": art = str(session.entry.variant)
			var cue := float(m.cue)
			if art == "mechanism":
				parts.append("mech:%d" % (9 if cue < 0 else 8 + mini(3, int(cue * 3.99))))
			elif art == "owl":
				parts.append("owl:%d" % (13 + int([0, 1, 2, 1][int(stage.clock * 9) % 4]) if cue > 0.6 else 12))
			elif art == "horse":
				var order: Array = [0, 1, 2, 1]
				if cue > 0.65: order = [6, 8, 6, 8] if float(data.actors[actor].height) < 75 else [5, 7, 5, 7]
				elif cue > 0.1: order = [2, 3, 4, 3]
				elif cue < -0.4: order = [10, 11, 10, 11] if stage.phase.begins_with("settled") else [8, 9, 10, 11]
				parts.append("horse:%d" % order[cycle])
			elif art in ["guard", "sleepy-guard", "bandit", "traveler", "audience"]:
				parts.append("%s:%d:%d" % [art, 1 if resolved else 0, int(stage.clock * 4.4) % 8 if resolved else cycle])
			elif art in ["goblin", "kobold", "mouse"]:
				parts.append("%s:%d" % [art, 2 + int(stage.clock * 7.5) % 6 if (resolved and not stage.success) else 1])
		return ",".join(parts)

	func index_drawings(skill: Dictionary, action_key: String, action: Dictionary) -> void:
		clock_starts.clear()
		poses.resize(last_tick + 1)
		scene_sigs.resize(last_tick + 1)
		var hero_motion := {"ambient": skill.actor.get("ambient", []), action_key: action.get("actor", [])}
		var visitor: String = session.entry.variant
		var visitor_prop: Dictionary = {}
		if skill.id == "perception" and data.actors.has(visitor):
			for prop in skill.props:
				if prop.art == "owl":
					visitor_prop = prop
					break
		for i in range(last_tick + 1):
			stage.clock = float(i) / FPS
			stage.override_elapsed = stage.clock
			stage._set_phase(actor)
			var motion: Dictionary = stage._motion(hero_motion, action_key)
			poses[i] = -1
			if float(motion.opacity) > 0.001:
				poses[i] = remember_clip(actor, stage._selection(actor))
			var v_id := -1
			if not visitor_prop.is_empty() and stage._motion(visitor_prop, action_key).opacity > 0.001:
				var role := "walk" if action_key == "success" else "run"
				if stage.phase.begins_with("settled") or action_key == "success" and stage.progress > 0.62:
					role = "idle"
				v_id = remember_clip(visitor, data.actors[visitor].guest[role])
			scene_sigs[i] = "%d|%d|%s" % [poses[i], v_id, _prop_sig(skill, action_key)]
		stage.role_clocks = clock_starts.duplicate()

	func seek(value: int) -> void:
		tick = clampi(value, 0, last_tick)
		playhead = float(tick)
		render_tick()

	func render_tick() -> void:
		stage.clock = float(tick) / FPS
		stage.override_elapsed = stage.clock
		stage._set_phase(actor)
		timeline.set_value_no_signal(tick)
		var choice: Dictionary = stage._selection(actor)
		var drawing := "Fuera de escena"
		if poses[tick] >= 0:
			var f: Dictionary = data.frames[poses[tick]]
			var clip: Dictionary = data.selections[int(choice.clip)]
			var sc := float(data.actors[actor].height) / float(clip.referenceHeight)
			drawing = "Dibujo #%d (atlas %d · clip #%d · %s · ×%.2f)" % [poses[tick], int(f.atlas), int(choice.clip), str(choice.role), sc]
		var extra_props: Array = stage.last_debug_info.get("props", [])
		var prop_txt := "" if extra_props.is_empty() else "   ·   Escena: " + ", ".join(PackedStringArray(extra_props))
		status.text = "%s   ·   %.3f s   ·   Fotograma %d / %d   ·   %s%s" % [
			PHASES[stage.phase], stage.clock, tick + 1, last_tick + 1, drawing, prop_txt,
		]
		stage.queue_redraw()

	func pause() -> void:
		playing = false
		play.text = "Reproducir"

	func toggle() -> void:
		if playing:
			pause()
			return
		if tick == last_tick:
			seek(0)
			audio_triggered = false
		playing = true
		play.text = "Pausar"

	func restart() -> void:
		pause()
		sound.stop()
		audio_triggered = false
		seek(0)

	func step(direction: int) -> void:
		pause()
		seek(tick + direction)

	func step_drawing(direction: int) -> void:
		pause()
		var next := tick + direction
		while next >= 0 and next <= last_tick and poses[next] == poses[tick]:
			next += direction
		if next >= 0 and next <= last_tick:
			seek(next)

	func step_scene(direction: int) -> void:
		pause()
		var next := tick + direction
		while next >= 0 and next <= last_tick and scene_sigs[next] == scene_sigs[tick]:
			next += direction
		if next >= 0 and next <= last_tick:
			seek(next)

	func _process(delta: float) -> void:
		if not playing:
			return
		var rate: float = [0.25, 0.5, 1.0][speed_menu.selected]
		playhead += delta * FPS * rate
		var next := mini(int(playhead), last_tick)
		if next != tick:
			tick = next
			render_tick()
			if audio_toggle.button_pressed and not audio_triggered and stage.scene.id == "performance" and outcome_menu.selected != 0 and stage.clock >= 1.6:
				audio_triggered = true
				sound.stream = Tones.make(outcome_menu.selected != 2)
				sound.play()
		if tick == last_tick:
			if loop_toggle.button_pressed:
				audio_triggered = false
				seek(0)
			else:
				pause()

	func _input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or not is_instance_valid(play):
			return
		for selector in [skill_menu, hero_menu, outcome_menu, guest_menu, speed_menu, zoom_menu]:
			if selector.get_popup().visible:
				return
		match event.keycode:
			KEY_SPACE:
				if not event.echo: toggle()
			KEY_HOME:
				restart()
			KEY_LEFT, KEY_RIGHT:
				var direction := -1 if event.keycode == KEY_LEFT else 1
				if event.ctrl_pressed: step_scene(direction)
				elif event.shift_pressed: step_drawing(direction)
				else: step(direction)
			_:
				return
		get_viewport().set_input_as_handled()

func _initialize() -> void:
	open.call_deferred()

func open() -> void:
	root.title = "Animaciones de carga · Godot"
	root.min_size = Vector2i(760, 620)
	root.size = Vector2i(1360, 860)
	var reviewer := Reviewer.new()
	root.add_child(reviewer)
	reviewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reviewer.setup()
