class_name StormwreckEncounters
extends RefCounted
## Official Stormwreck encounters (Adventure pp. 14-15) plus 18 Dungeons travel events.
## Every entry supports deterministic seeded triggers, player-safe presentation vs DM notes,
## real D&D 5e 2014 skill/save mechanics, and combat pause/resume integration.

static func get_all_definitions() -> Dictionary:
	return {
		# =====================================================================
		# 3 OFFICIAL CAMPAIGN ENCOUNTERS (Adventure pp. 14-15)
		# =====================================================================
		"enc_hot_springs_stir": {
			"id": "enc_hot_springs_stir",
			"official": true,
			"title": "Agitación en las aguas termales",
			"subtitle": "El vapor se ondula sobre pozas turquesa y hongos de tonos vibrantes.",
			"player_prompt": "Vapor sulfuroso y destellos turquesa brotan entre rocas volcánicas rodeadas de hongos brillantes. Algo se mueve bajo el agua.",
			"dm_notes": "PDF p.14: 3 dracos de humo invisibles en el agua (Percepción CD 10 revela siluetas). Baño de 10 min cura 1 DG + CON (1/día). Naturaleza CD 15 identifica 2d4 esporas de viento (30 po c/u, 1 h sin respirar bajo el agua).",
			"creatures": [
				{"sprite_id": "sw-fume-drake", "name": "Draco de humo", "count": 3, "hidden_initially": true},
			],
			"routes": ["P2", "P3"],
			"actions": [
				{"id": "spot_perception", "label": "Escudriñar el agua (Percepción CD 10)", "skill": "perception", "dc": 10},
				{"id": "identify_fungi", "label": "Examinar hongos (Naturaleza CD 15 · Esporas de viento)", "skill": "nature", "dc": 15},
				{"id": "bathe_healing", "label": "Bañarse 10 min (Cura 1 DG + CON · 1/día)", "skill": "rest", "dc": 0},
				{"id": "engage_combat", "label": "Combatir contra los dracos de humo", "skill": "combat", "dc": 0},
				{"id": "continue_cautious", "label": "Rodear la poza con sigilo", "skill": "stealth", "dc": 11},
			],
		},
		"enc_renegade_kobolds": {
			"id": "enc_renegade_kobolds",
			"official": true,
			"title": "Los kobolds renegados",
			"subtitle": "Un grupo desesperado de kobolds vigila los acantilados y calas en busca de comida.",
			"player_prompt": "Siluetas escamosas con hondas y alas coriáceas os observan desde detrás de los peñascos, nerviosas y hambrientas.",
			"dm_notes": "PDF p.14-15: Sigilo grupal kobold d20+2 vs Percepción pasiva (sorpresa). Escala por nivel: Nv1 (4 kobolds + 1 alado), Nv2 (6+2), Nv3 (8+3). Pueden sobornarse con comida o monedas.",
			"creatures": [
				{"sprite_id": "sw-kobold", "name": "Kobold", "count": 4, "hostile_pose": true},
				{"sprite_id": "sw-winged-kobold", "name": "Kobold alado", "count": 1, "hostile_pose": true},
			],
			"routes": ["P1", "P2"],
			"actions": [
				{"id": "check_ambush", "label": "Comprobar sorpresa (Sigilo d20+2 vs PP)", "skill": "perception_ambush", "dc": 0},
				{"id": "bribe_kobolds", "label": "Sobornar con provisiones o 10 po", "skill": "persuasion", "dc": 10},
				{"id": "intimidate_kobolds", "label": "Intimidar para que cedan el paso (CD 12)", "skill": "intimidation", "dc": 12},
				{"id": "engage_combat", "label": "Iniciar combate táctico", "skill": "combat", "dc": 0},
			],
		},
		"enc_owlbear_skirmish": {
			"id": "enc_owlbear_skirmish",
			"official": true,
			"title": "La escaramuza con el oso lechuza",
			"subtitle": "Un oso lechuza territorial emerge entre los pinos luciendo un silbato de madera al cuello.",
			"player_prompt": "Un rugido grave estremece los pinos costeros: un oso lechuza enorme avanza marcando territorio. Un extraño silbato cuelga de una correa en su cuello.",
			"dm_notes": "PDF p.15: Territorial (si huyen fuera de su zona deja de perseguir). FUE CD 12 a 1,5 m para coger el silbato + acción soplar con Trato con animales CD 10 -> amistoso con el portador.",
			"creatures": [
				{"sprite_id": "sw-owlbear", "name": "Oso lechuza", "count": 1},
			],
			"routes": ["P1"],
			"actions": [
				{"id": "grab_whistle", "label": "Arrebatar silbato del cuello (Atletismo/FUE CD 12)", "skill": "athletics", "dc": 12},
				{"id": "blow_whistle_calm", "label": "Soplar silbato (Trato con animales CD 10 · requiere silbato)", "skill": "animal_handling", "dc": 10, "requires_whistle": true},
				{"id": "retreat_territory", "label": "Retirarse despacio fuera de su territorio", "skill": "survival", "dc": 10},
				{"id": "engage_combat", "label": "Enfrentar al oso lechuza", "skill": "combat", "dc": 0},
			],
		},

		# =====================================================================
		# 18 DUNGEONS CATALOG EVENTS (atmospheric, nautical, discovery, hazards)
		# =====================================================================
		"ev_seagull_flock": {
			"id": "ev_seagull_flock", "official": false,
			"title": "Bandada de gaviotas sobre la escollera",
			"player_prompt": "Decenas de gaviotas alzan el vuelo en espiral revelando corrientes térmicas sobre el mar.",
			"dm_notes": "Evento 01/18 · Señal natural positiva; ventaja en el siguiente chequeo de Supervivencia/Navegación.",
			"routes": ["P1", "P3"], "actions": [{"id": "observe_sky", "label": "Observar su rumbo (+2 Navegación)", "skill": "survival", "dc": 9}],
		},
		"ev_drift_shrine": {
			"id": "ev_drift_shrine", "official": false,
			"title": "Mojón de piedra del claustro",
			"player_prompt": "Un pequeño altar de piedra grabado con la efigie de Bahamut marca antiguas ofrendas de viajeros.",
			"dm_notes": "Evento 02/18 · Breve momento de silencio contemplativo y orientación segura.",
			"routes": ["P1"], "actions": [{"id": "offer_prayer", "label": "Detenerse en silencio y orientar ruta", "skill": "religion", "dc": 8}],
		},
		"ev_wind_gust": {
			"id": "ev_wind_gust", "official": false,
			"title": "Ráfaga salada en la cornisa",
			"player_prompt": "Una racha violenta sacude los pinos costeros mientras la espuma sube desde las rocas abajo.",
			"dm_notes": "Evento 03/18 · Sin daño directo; pone a prueba equilibrio si van en ritmo Rápido.",
			"routes": ["P1"], "actions": [{"id": "brace_stance", "label": "Afirmar el paso y sujetar capas (Atletismo CD 10)", "skill": "athletics", "dc": 10}],
		},
		"ev_loose_scree": {
			"id": "ev_loose_scree", "official": false,
			"title": "Gravilla suelta en el sendero",
			"player_prompt": "La senda estrecha sobre el basalto cede levemente bajo las botas con un chasquido seco.",
			"dm_notes": "Evento 04/18 · Acrobacias/Atletismo CD 10 evita perder 10 min de marcha.",
			"routes": ["P1"], "actions": [{"id": "steady_ropes", "label": "Asegurar el paso en cuerda", "skill": "athletics", "dc": 10}],
		},
		"ev_smuggler_cache": {
			"id": "ev_smuggler_cache", "official": false,
			"title": "Escondrijo entre raíces y salitre",
			"player_prompt": "Bajo unas raíces retorcidas asoma una caja encerada olvidada con suministros viejos.",
			"dm_notes": "Evento 05/18 · Percepción/Investigación CD 12 revela antorcha extra y 4 po.",
			"routes": ["P1", "P2"], "actions": [{"id": "search_cache", "label": "Inspeccionar el escondrijo (CD 12)", "skill": "perception", "dc": 12}],
		},
		"ev_distant_harpy_shadow": {
			"id": "ev_distant_harpy_shadow", "official": false,
			"title": "Sombra alada en la distancia",
			"player_prompt": "Una silueta con alas cruza brevemente por encima de las nubes hacia el norte y se pierde en la bruma.",
			"dm_notes": "Evento 06/18 · Presagio narrativo de la arpía cazando lejos del pecio (canon p.23).",
			"routes": ["P1", "R1"], "actions": [{"id": "track_flight", "label": "Seguir su vuelo con la vista (Percepción CD 11)", "skill": "perception", "dc": 11}],
		},
		"ev_eagle_thermal": {
			"id": "ev_eagle_thermal", "official": false,
			"title": "Águila pescadera en calma",
			"player_prompt": "El silencio cae sobre los acantilados mientras un ave marina planea sin batir las alas sobre el océano.",
			"dm_notes": "Evento 07/18 · Pausa contemplativa de viaje; calma y claridad de ritmo.",
			"routes": ["P1"], "actions": [{"id": "rest_breath", "label": "Tomar un respiro frente al mar", "skill": "none", "dc": 0}],
		},
		"ev_bioluminescent_spores": {
			"id": "ev_bioluminescent_spores", "official": false,
			"title": "Polvo bioluminiscente en la penumbra",
			"player_prompt": "Esporas azuladas y violetas flotan en el aire húmedo cerca de las grietas húmedas de Pleamar.",
			"dm_notes": "Evento 08/18 · Prepara visualmente el ecosistema de Pleamar; Naturaleza CD 11 confirma que no son tóxicas.",
			"routes": ["P1", "P2", "P3"], "actions": [{"id": "inspect_spores", "label": "Analizar esporas (Naturaleza CD 11)", "skill": "nature", "dc": 11}],
		},
		"ev_echoing_cavern_horn": {
			"id": "ev_echoing_cavern_horn", "official": false,
			"title": "Mugido resonante de Pleamar",
			"player_prompt": "El aire comprimido por las olas resuena como un cuerno grave desde las profundidades marinas.",
			"dm_notes": "Evento 09/18 · Advierte con claridad si la marea empieza a cambiar cerca de B1.",
			"routes": ["P1", "P2", "P3"], "actions": [{"id": "gauge_tide", "label": "Calcular el estado de la marea (Supervivencia CD 9)", "skill": "survival", "dc": 9}],
		},
		"ev_crabs_scatter": {
			"id": "ev_crabs_scatter", "official": false,
			"title": "Cangrejos rojos en fuga intermareal",
			"player_prompt": "Cientos de pequeños cangrejos corren lateralmente sobre la arena mojada hacia las grietas.",
			"dm_notes": "Evento 10/18 · Señal natural de movimiento de marea en las calas inferiores.",
			"routes": ["P2"], "actions": [{"id": "check_shore", "label": "Observar la línea de espuma", "skill": "perception", "dc": 9}],
		},
		"ev_sea_shell_omen": {
			"id": "ev_sea_shell_omen", "official": false,
			"title": "Caracola nacarada intacta",
			"player_prompt": "Un reflejo iridiscente brilla en la arena húmeda: una caracola enorme pulida por la corriente.",
			"dm_notes": "Evento 11/18 · Recuerdo de campaña menor sin combate.",
			"routes": ["P2"], "actions": [{"id": "collect_shell", "label": "Recoger la caracola y continuar", "skill": "none", "dc": 0}],
		},
		"ev_driftwood_rune": {
			"id": "ev_driftwood_rune", "official": false,
			"title": "Madero tallado arrastrado por la resaca",
			"player_prompt": "Un tablón antiguo con herrajes oxidados y restos de pintura verdosa yace entre algas.",
			"dm_notes": "Evento 12/18 · Indicio temprano de los naufragios al norte de la isla.",
			"routes": ["P2", "P3"], "actions": [{"id": "examine_timber", "label": "Examinar marcas del navío (Investigación CD 11)", "skill": "perception", "dc": 11}],
		},
		"ev_tidal_rockpool": {
			"id": "ev_tidal_rockpool", "official": false,
			"title": "Charca de marea con reflejos turquesa",
			"player_prompt": "Una poza clara refleja el cielo mientras estrellas de mar anaranjadas brillan en el fondo.",
			"dm_notes": "Evento 13/18 · Paisaje contemplativo característico de P2.",
			"routes": ["P2"], "actions": [{"id": "linger_pool", "label": "Contemplar la poza y seguir", "skill": "none", "dc": 0}],
		},
		"ev_cliff_cascade_drink": {
			"id": "ev_cliff_cascade_drink", "official": false,
			"title": "Cascada de agua dulce sobre el basalto",
			"player_prompt": "Un chorro limpio desciende desde lo alto del acantilado llenando los cantimploras con frescor.",
			"dm_notes": "Evento 14/18 · Rellena agua potable del grupo en viaje largo.",
			"routes": ["P2"], "actions": [{"id": "refill_water", "label": "Rellenar odres con agua fresca", "skill": "none", "dc": 0}],
		},
		"ev_thermal_fumarole": {
			"id": "ev_thermal_fumarole", "official": false,
			"title": "Fumarola cálida entre basaltos",
			"player_prompt": "Una columna de vapor mineral escapa entre grietas templadas disipando la humedad fría del viaje.",
			"dm_notes": "Evento 15/18 · Alivia ligeramente el frío de la costa antes de Pleamar.",
			"routes": ["P2", "P3"], "actions": [{"id": "warm_hands", "label": "Aprovechar el calor y seguir", "skill": "none", "dc": 0}],
		},
		"ev_calm_sea_silence": {
			"id": "ev_calm_sea_silence", "official": false,
			"title": "Calma silenciosa en la superficie",
			"player_prompt": "El viento cesa por un instante; solo se oye el goteo acompasado de los remos sobre el agua quieta.",
			"dm_notes": "Evento 16/18 · Momento de silencio contemplativo deliberado pedido en dirección artística.",
			"routes": ["P3", "R1"], "actions": [{"id": "silent_rowing", "label": "Remar en silencio", "skill": "none", "dc": 0}],
		},
		"ev_lantern_reflection": {
			"id": "ev_lantern_reflection", "official": false,
			"title": "Reflejo de los faroles sobre las olas",
			"player_prompt": "La luz cálida del farol de proa dibuja senderos dorados sobre el mar oscuro.",
			"dm_notes": "Evento 17/18 · Realza la atmósfera nocturna/crepuscular marítima.",
			"routes": ["P3", "R1"], "actions": [{"id": "trim_lantern", "label": "Avivar la llama del farol", "skill": "none", "dc": 0}],
		},
		"ev_wreck_flotsam": {
			"id": "ev_wreck_flotsam", "official": false,
			"title": "Barril astillado y soga en aguas frías",
			"player_prompt": "Maderos antiguos flotando frente a la proa obligan a maniobrar el bote con cuidado.",
			"dm_notes": "Evento 18/18 · Presagio directo del pecio Rosa de los Vientos; Atletismo/Navegación CD 10 maniobra limpia.",
			"routes": ["R1", "P3"], "actions": [{"id": "steer_around", "label": "Esquivar restos con los remos (Atletismo CD 10)", "skill": "athletics", "dc": 10}],
		},
	}

static func get_catalog_summary() -> Dictionary:
	var all := get_all_definitions()
	var official_count := 0
	var custom_count := 0
	for k in all:
		if bool(all[k].get("official", false)):
			official_count += 1
		else:
			custom_count += 1
	return {"total": all.size(), "official": official_count, "custom": custom_count}
