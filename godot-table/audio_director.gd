extends Node

## Unified Mesa Audio & SFX Director for StormwreckTable.
## Manages 1 music channel, 4 ambience layers (ocean, wind, wood, rain),
## repeatable movement SFX loops, and a polyphonic one-shot SFX pool.

const HULL_AMBIENCE := "stormwreck-loop-wood"
const LOCAL_WOOD_AMBIENCE := "stormwreck-loop-forest-fire"
const PECIO_EFFECTS := ["sfx-boat-creak", "sfx-deck-boards"]

const MUSIC_LIBRARY := [
	{"id": "stormwreck-music-tempest", "label": "Isla de las Tempestades", "description": "Tema marítimo para navegación y tensión suave.", "files": ["music-tempest.wav", "ambience/stormwreck-loop-sanctuary.mp3"], "group": "Campaña"},
	{"id": "stormwreck-music-dragon-rest", "label": "Retiro del Dragón · Santuario", "description": "Calma solemne para Dragon's Rest y conversaciones.", "files": ["ambience/stormwreck-loop-sanctuary.mp3"], "group": "Escenas"},
	{"id": "stormwreck-music-rosa-vientos", "label": "El Rosa de los Vientos · Pecio", "description": "Oleaje y madera para explorar el barco varado.", "files": ["ambience/stormwreck-loop-boat-waves.mp3"], "group": "Escenas"},
	{"id": "stormwreck-combat-surf", "label": "Combate · Costa y pecio", "description": "Batalla contra no muertos y peligro del mar.", "files": ["music/pixabay-battle-epic.mp3"], "group": "Combate"},
	{"id": "stormwreck-combat-heroic", "label": "Combate · Dragones y aliados", "description": "Respuesta heroica para Runara y el clímax.", "files": ["music/pixabay-heroic-battle.mp3"], "group": "Combate"},
	{"id": "stormwreck-combat-shadow", "label": "Combate · Cicatriz dracónica", "description": "Tensión oscura para Sparkrender y magia corrupta.", "files": ["music/pixabay-blackout-battle.mp3"], "group": "Combate"},
]

const AMBIENCE_LIBRARY := [
	{"id": "pecio-loop-breakers", "label": "Pecio · Oleaje de cubierta", "description": "Olas contra el casco y las rocas del arrecife.", "files": ["pecio/breakers.ogg"]},
	{"id": "pecio-loop-hold", "label": "Pecio · Goteo en bodega", "description": "Gotas y aire grave bajo cubierta.", "files": ["pecio/hold.ogg"]},
	{"id": "stormwreck-loop-ocean", "label": "Oleaje de la isla", "description": "Mar constante contra las rocas.", "files": ["sfx/ambient-ocean.wav", "ambient-ocean.wav"]},
	{"id": "stormwreck-loop-wind", "label": "Viento costero", "description": "Viento de acantilado y mar abierto.", "files": ["sfx/ambient-wind.wav", "ambient-wind.wav"]},
	{"id": "stormwreck-loop-wood", "label": "Madera del pecio", "description": "Crujidos espaciados de madera vieja bajo tensión.", "files": ["pecio/hull-creaking.ogg"]},
	{"id": "stormwreck-loop-rain", "label": "Lluvia costera", "description": "Lluvia fina sostenida.", "files": ["ambience/stormwreck-loop-rain.mp3"]},
	{"id": "stormwreck-loop-storm", "label": "Tormenta de la isla", "description": "Lluvia y viento sostenidos.", "files": ["ambience/stormwreck-loop-storm.ogg", "ambience/stormwreck-loop-storm.mp3"]},
	{"id": "stormwreck-loop-tempest", "label": "Temporal · lluvia y viento", "description": "Lluvia con ráfagas intensas.", "files": ["ambience/stormwreck-loop-tempest.mp3"]},
	{"id": "stormwreck-loop-thunder", "label": "Tormenta · lluvia y truenos", "description": "Lluvia y truenos para tormenta eléctrica.", "files": ["ambience/stormwreck-loop-thunder.ogg"]},
	{"id": "stormwreck-loop-boat-waves", "label": "Olas contra el casco", "description": "Agua golpeando un barco varado.", "files": ["ambience/stormwreck-loop-boat-waves.mp3"]},
	{"id": "stormwreck-loop-cliff-wind", "label": "Viento del observatorio", "description": "Aire frío para ruinas elevadas.", "files": ["ambience/stormwreck-loop-cliff-wind.ogg"]},
	{"id": "stormwreck-loop-forest", "label": "Bosque de la isla", "description": "Vegetación y aves lejanas.", "files": ["ambience/stormwreck-loop-forest.mp3"]},
	{"id": "stormwreck-loop-forest-night", "label": "Bosque nocturno", "description": "Noche serena en los senderos.", "files": ["ambience/stormwreck-loop-forest-night.mp3"]},
	{"id": "stormwreck-loop-forest-fire", "label": "Hoguera del bosque", "description": "Fuego bajo y constante de campamento.", "files": ["ambience/stormwreck-loop-forest-fire.mp3"]},
	{"id": "stormwreck-loop-forest-river-01", "label": "Arroyo de Pleamar", "description": "Agua corriente para el bosque y caminos.", "files": ["ambience/stormwreck-loop-forest-river-01.mp3"]},
	{"id": "stormwreck-loop-sanctuary", "label": "Santuario de Runara", "description": "Calma solemne para el Retiro.", "files": ["ambience/stormwreck-loop-sanctuary.mp3"]},
	{"id": "stormwreck-loop-horse-trot", "label": "Cabalgar · Trote", "description": "Paso rítmico por camino.", "files": ["ambience/stormwreck-loop-horse-trot.ogg"]},
]

const AMBIENCE_PRESETS := [
	{"id": "sanctuary", "icon": "⛩", "label": "Santuario", "music": {"playing": true, "volume": 0.25, "asset_id": "stormwreck-music-dragon-rest"}, "layers": {
		"ocean": {"asset_id": "stormwreck-loop-ocean", "volume": 0.30, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-sanctuary", "volume": 0.28, "playing": true},
		"wood": {"asset_id": LOCAL_WOOD_AMBIENCE, "volume": 0.12, "playing": false},
		"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.35, "playing": false},
	}},
	{"id": "boat", "icon": "⛵", "label": "Pecio · Cubierta", "music": {"playing": false, "volume": 0.25}, "layers": {
		"ocean": {"asset_id": "pecio-loop-breakers", "volume": 0.39, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-wind", "volume": 0.26, "playing": true},
		"wood": {"asset_id": "stormwreck-loop-wood", "volume": 0.23, "playing": true},
		"rain": {"asset_id": "stormwreck-loop-storm", "volume": 0.30, "playing": false},
	}},
	{"id": "pecio_hold", "icon": "⚓", "label": "Pecio · Bodega", "music": {"playing": false}, "layers": {
		"ocean": {"asset_id": "pecio-loop-hold", "volume": 0.44, "playing": true},
		"wind": {"playing": false},
		"wood": {"asset_id": "stormwreck-loop-wood", "volume": 0.18, "playing": true},
		"rain": {"playing": false},
	}},
	{"id": "forest", "icon": "🌲", "label": "Bosque", "music": {"playing": false, "volume": 0.25}, "layers": {
		"ocean": {"asset_id": "stormwreck-loop-forest-river-01", "volume": 0.32, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-forest", "volume": 0.34, "playing": true},
		"wood": {"asset_id": "stormwreck-loop-forest-fire", "volume": 0.28, "playing": true},
		"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.30, "playing": false},
	}},
	{"id": "tavern", "icon": "🔥", "label": "Hoguera", "music": {"playing": false, "volume": 0.25}, "layers": {
		"ocean": {"asset_id": "stormwreck-loop-forest-night", "volume": 0.20, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-cliff-wind", "volume": 0.14, "playing": true},
		"wood": {"asset_id": "stormwreck-loop-forest-fire", "volume": 0.46, "playing": true},
		"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.25, "playing": false},
	}},
	{"id": "horse", "icon": "♞", "label": "Cabalgar", "music": {"playing": false, "volume": 0.25}, "layers": {
		"ocean": {"asset_id": "stormwreck-loop-horse-trot", "volume": 0.44, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-cliff-wind", "volume": 0.20, "playing": true},
		"wood": {"asset_id": LOCAL_WOOD_AMBIENCE, "volume": 0.12, "playing": false},
		"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.25, "playing": false},
	}},
	{"id": "storm_sea", "icon": "⛈", "label": "Temporal", "music": {"playing": false, "volume": 0.25}, "layers": {
		"ocean": {"asset_id": "stormwreck-loop-boat-waves", "volume": 0.48, "playing": true},
		"wind": {"asset_id": "stormwreck-loop-cliff-wind", "volume": 0.40, "playing": true},
		"wood": {"asset_id": "stormwreck-loop-wood", "volume": 0.20, "playing": true},
		"rain": {"asset_id": "stormwreck-loop-thunder", "volume": 0.52, "playing": true},
	}},
]

const SFX_LIBRARY := [
	# Movement (loopable)
	{"id": "sfx-step-stone", "label": "Paso sobre basalto", "description": "Senderos, templo y ruinas.", "category": "movement", "loopable": true, "files": ["sfx/pixabay-footsteps-stone.mp3", "sfx/d8-night-sfx-movement-stone-02.ogg"]},
	{"id": "sfx-step-wood", "label": "Paso sobre cubierta", "description": "Tablas, muelles y pecio.", "category": "movement", "loopable": true, "files": ["sfx/pixabay-footsteps-wood.mp3", "sfx/sfx-footstep-wood.ogg", "sfx/d8-night-sfx-movement-wood-02.ogg"]},
	{"id": "sfx-deck-boards", "label": "Tablones bajo los pies", "description": "Dos pisadas que hacen crujir las tablas de la cubierta.", "category": "movement", "loopable": false, "files": ["pecio/deck-footsteps.ogg"]},
	{"id": "sfx-step-gravel", "label": "Paso por senda", "description": "Playa, guijarros y tierra.", "category": "movement", "loopable": true, "files": ["sfx/pixabay-footsteps-gravel.mp3"]},
	{"id": "sfx-sprint", "label": "Carrera o huida", "description": "Correr, escapar o cubrirse.", "category": "movement", "loopable": true, "files": ["sfx/pixabay-running.mp3"]},
	# Combat
	{"id": "sfx-attack-swing", "label": "Ataque cuerpo a cuerpo", "description": "Garra, maza, hacha o espada.", "category": "combat", "loopable": false, "files": ["sfx/pixabay-sword-swing.mp3"]},
	{"id": "sfx-attack-hit", "label": "Impacto confirmado", "description": "Golpe de arma o proyectil.", "category": "combat", "loopable": false, "files": ["sfx/pixabay-sword-hit.mp3"]},
	{"id": "sfx-attack-dagger", "label": "Daga kobold", "description": "Daga o amenaza cercana.", "category": "combat", "loopable": false, "files": ["sfx/d8-night-sfx-attack-dagger-slash.ogg"]},
	{"id": "sfx-blade-parry", "label": "Bloqueo o esquiva", "description": "Parada o armadura.", "category": "combat", "loopable": false, "files": ["sfx/d8-night-sfx-combat-blade-parry.ogg"]},
	# Magic
	{"id": "sfx-spell-arcane", "label": "Conjuro arcano", "description": "Magia de mago o energía dracónica.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-arcane.mp3"]},
	{"id": "sfx-spell-fire", "label": "Fuego mágico", "description": "Proyectil o aliento ígneo.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-fire.mp3"]},
	{"id": "sfx-spell-frost", "label": "Escarcha arcana", "description": "Rayo de escarcha o frío.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-frost.mp3"]},
	{"id": "sfx-magic-impact", "label": "Impacto mágico", "description": "Onda atronadora o descarga.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-impact.mp3"]},
	{"id": "sfx-magic-heal", "label": "Curación divina", "description": "Palabra sanadora o alivio.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-heal.mp3"]},
	{"id": "sfx-magic-ward", "label": "Barrera y protección", "description": "Escudo de fe o defensa.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-ward.ogg"]},
	{"id": "sfx-magic-spark", "label": "Chispa de magia", "description": "Truco menor o señal arcana.", "category": "magic", "loopable": false, "files": ["sfx/pixabay-magic-spark.mp3"]},
	{"id": "sfx-magic-reveal", "label": "Luz o revelación", "description": "Llama sagrada o descubrimiento.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-reveal.ogg"]},
	{"id": "sfx-magic-ominous", "label": "Canto de arpía", "description": "Aviso mágico embriagador.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-ominous.ogg"]},
	{"id": "sfx-magic-curse", "label": "Maldición o presencia", "description": "Energía hostil o inquietante.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-curse.ogg"]},
	{"id": "sfx-magic-ritual", "label": "Ritual dracónico", "description": "Cicatriz o invocación.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-ritual.ogg"]},
	{"id": "sfx-magic-teleport", "label": "Ruptura de energía", "description": "Estallido o aparición.", "category": "magic", "loopable": false, "files": ["sfx/d8-night-sfx-magic-teleport.ogg"]},
	# Creatures
	{"id": "sfx-pecio-harpy-screech", "label": "Arpía · Chillido", "description": "Grito áspero de ataque.", "category": "creature", "loopable": false, "files": ["pecio/harpy-screech.ogg"]},
	{"id": "sfx-pecio-zombie-moaning", "label": "Zombi ahogado · Quejido", "description": "Gemido corto de ataque o forcejeo.", "category": "creature", "loopable": false, "files": ["pecio/zombie-moaning.ogg"]},
	{"id": "sfx-pecio-zombie-bite", "label": "Zombi ahogado · Mordisco", "description": "Voz húmeda y más grave.", "category": "creature", "loopable": false, "files": ["pecio/zombie-bite.ogg"]},
	{"id": "sfx-pecio-ghoul-snarl", "label": "Gul · Gruñido", "description": "Voz gutural de garras o mordisco.", "category": "creature", "loopable": false, "files": ["pecio/ghoul-snarl.ogg"]},
	{"id": "sfx-zombie-groan", "label": "Zombi ahogado · gemido", "description": "Marinero ahogado en cubierta o playa.", "category": "creature", "loopable": false, "files": ["sfx/stormwreck-sfx-zombie-groan-01.wav", "sfx/sfx-zombie-groan.wav"]},
	{"id": "sfx-zombie-groan-2", "label": "Zombi ahogado · gemido II", "description": "Variante de no muerto.", "category": "creature", "loopable": false, "files": ["sfx/stormwreck-sfx-zombie-groan-02.wav", "sfx/sfx-zombie-groan.wav"]},
	{"id": "sfx-undead-cry", "label": "No muerto · alarido", "description": "Entrada o ataque de gul/zombi.", "category": "creature", "loopable": false, "files": ["sfx/stormwreck-sfx-undead-cry.wav"]},
	{"id": "sfx-undead-defeat", "label": "No muerto · derrota", "description": "Caída de un no muerto.", "category": "creature", "loopable": false, "files": ["sfx/stormwreck-sfx-undead-defeat.wav"]},
	{"id": "sfx-creature-growl", "label": "Gruñido de bestia", "description": "Oso lechuza o draco alerta.", "category": "creature", "loopable": false, "files": ["sfx/pixabay-creature-growl.mp3"]},
	{"id": "sfx-creature-roar", "label": "Rugido dracónico", "description": "Runara o Sparkrender en escena.", "category": "creature", "loopable": false, "files": ["sfx/pixabay-creature-roar.mp3", "sfx/d8-night-sfx-creature-roar-02.ogg"]},
	{"id": "sfx-creature-hurt", "label": "Criatura herida", "description": "Reacción al recibir daño.", "category": "creature", "loopable": false, "files": ["sfx/d8-night-sfx-creature-hurt.ogg"]},
	{"id": "sfx-creature-defeat", "label": "Criatura derrotada", "description": "Final de amenaza monstruosa.", "category": "creature", "loopable": false, "files": ["sfx/d8-night-sfx-creature-defeat.ogg"]},
	# Objects
	{"id": "sfx-door-open", "label": "Puerta o escotilla", "description": "Apertura de puerta o acceso.", "category": "object", "loopable": false, "files": ["sfx/pixabay-door.mp3", "sfx/sfx-door-creak.mp3"]},
	{"id": "sfx-door-shut", "label": "Portazo", "description": "Cierre brusco de puerta.", "category": "object", "loopable": false, "files": ["sfx-door-shut.mp3", "sfx/sfx-door-shut.mp3"]},
	{"id": "sfx-lock", "label": "Cerradura y ganzúas", "description": "Forzar cierre o trampa.", "category": "object", "loopable": false, "files": ["sfx/d8-night-sfx-world-lock.ogg"]},
	{"id": "sfx-chain", "label": "Cadena y cabrestante", "description": "Anclas, aparejos o grilletes.", "category": "object", "loopable": false, "files": ["sfx/pixabay-chain.mp3", "sfx/sfx-chain.mp3"]},
	{"id": "sfx-boat-creak", "label": "Crujido de casco", "description": "Un crujido breve de madera bajo tensión.", "category": "object", "loopable": false, "files": ["pecio/hull-creak-cue.ogg"]},
	{"id": "sfx-wood-creak", "label": "Crujido de madera", "description": "Una tabla de madera cede bajo el peso.", "category": "object", "loopable": false, "files": ["sfx/wood-creak.ogg"]},
	{"id": "sfx-wood-impact", "label": "Golpe en madera", "description": "Caja, cubierta o timón caído.", "category": "object", "loopable": false, "files": ["sfx/pixabay-wood-impact.mp3"]},
	{"id": "sfx-stone-impact", "label": "Impacto en piedra", "description": "Salto, caída o derrumbe.", "category": "object", "loopable": false, "files": ["sfx/pixabay-stone-impact.mp3"]},
	{"id": "sfx-coins", "label": "Monedas y tesoro", "description": "Botín, talismán o compra.", "category": "object", "loopable": false, "files": ["sfx/pixabay-coins.mp3", "sfx/sfx-coins.mp3"]},
	{"id": "sfx-book", "label": "Diario o pergamino", "description": "Bitácora, pista o códice.", "category": "object", "loopable": false, "files": ["sfx/pixabay-page-turn.mp3"]},
	{"id": "sfx-pack", "label": "Equipo y sigilo", "description": "Mochila o preparación.", "category": "object", "loopable": false, "files": ["sfx/d8-night-sfx-world-leather-pack.ogg"]},
	# Scene / Atmospheric cues
	{"id": "sfx-pecio-wave-splash", "label": "Pecio · Golpe de ola", "description": "Rompiente puntual contra la cubierta.", "category": "scene", "loopable": false, "files": ["pecio/wave-splash.ogg"]},
	{"id": "sfx-thunder", "label": "Trueno y relámpago", "description": "Estallido atronador en escena.", "category": "scene", "loopable": false, "files": ["sfx/pixabay-thunder.mp3", "distant-thunder.wav"], "triggers_lightning": true},
	{"id": "sfx-heavy-thunder", "label": "Trueno intenso", "description": "Descarga larga de tormenta.", "category": "scene", "loopable": false, "files": ["sfx/stormwreck-sfx-heavy-thunder.mp3", "distant-thunder.wav"], "triggers_lightning": true},
	{"id": "sfx-water-drips", "label": "Goteras de cueva", "description": "Humedad en cuevas o sentina.", "category": "scene", "loopable": false, "files": ["sfx/sfx-water-drips.wav", "sheltered-drips.wav"]},
	{"id": "sfx-temple-bell", "label": "Campana del templo", "description": "Taňido solemne en A5.", "category": "scene", "loopable": false, "procedural": "bell"},
	{"id": "sfx-seagulls", "label": "Graznido de gaviotas", "description": "Costa, muelle y acantilados.", "category": "scene", "loopable": false, "procedural": "seagulls"},
	{"id": "sfx-dice-roll", "label": "Tirada de dados", "description": "Dados sobre la mesa.", "category": "scene", "loopable": false, "procedural": "dice"},
]

const SCENE_RECOMMENDED_SFX := {
	"retiro": ["sfx-temple-bell", "sfx-seagulls", "sfx-chain", "sfx-door-open", "sfx-wood-creak", "sfx-zombie-groan", "sfx-thunder", "sfx-creature-roar", "sfx-dice-roll"],
	"pleamar": ["sfx-water-drips", "sfx-stone-impact", "sfx-heavy-thunder", "sfx-creature-growl", "sfx-magic-reveal", "sfx-dice-roll"],
	"pecio": ["sfx-magic-ominous", "sfx-boat-creak", "sfx-deck-boards", "sfx-chain", "sfx-wood-impact", "sfx-zombie-groan", "sfx-undead-cry", "sfx-door-open", "sfx-thunder", "sfx-pecio-harpy-screech", "sfx-pecio-zombie-moaning", "sfx-pecio-zombie-bite", "sfx-pecio-ghoul-snarl", "sfx-pecio-wave-splash"],
	"camp-a1": ["sfx-door-open", "sfx-book", "sfx-magic-heal", "sfx-pack", "sfx-dice-roll"],
	"camp-bosque": ["sfx-step-gravel", "sfx-creature-growl", "sfx-magic-spark", "sfx-thunder", "sfx-dice-roll"],
	"camp-playa": ["sfx-seagulls", "sfx-zombie-groan", "sfx-thunder", "sfx-dice-roll"],
	"camp-acantilado": ["sfx-stone-impact", "sfx-heavy-thunder", "sfx-creature-roar", "sfx-magic-arcane", "sfx-dice-roll"],
	"camp-refugio": ["sfx-water-drips", "sfx-magic-heal", "sfx-thunder", "sfx-dice-roll"],
	"travel": ["sfx-step-gravel", "sfx-seagulls", "sfx-thunder", "sfx-creature-growl", "sfx-dice-roll"],
}

const SCENE_DEFAULT_PROFILES := {
	"retiro": {
		"music": {"asset_id": "stormwreck-music-dragon-rest", "volume": 0.35, "playing": false},
		"layers": {
			"ocean": {"asset_id": "stormwreck-loop-ocean", "volume": 0.45, "playing": true},
			"wind": {"asset_id": "stormwreck-loop-sanctuary", "volume": 0.35, "playing": true},
			"wood": {"asset_id": LOCAL_WOOD_AMBIENCE, "volume": 0.15, "playing": false},
			"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.55, "playing": false},
		},
	},
	"pecio": {
		"music": {"asset_id": "stormwreck-music-rosa-vientos", "volume": 0.35, "playing": false},
		"layers": {
			"ocean": {"asset_id": "pecio-loop-breakers", "volume": 0.39, "playing": true},
			"wind": {"asset_id": "stormwreck-loop-wind", "volume": 0.36, "playing": true},
			"wood": {"asset_id": "stormwreck-loop-wood", "volume": 0.24, "playing": true},
			"rain": {"asset_id": "stormwreck-loop-storm", "volume": 0.50, "playing": false},
		},
	},
	"camp-bosque": {
		"music": {"asset_id": "stormwreck-music-tempest", "volume": 0.30, "playing": false},
		"layers": {
			"ocean": {"asset_id": "stormwreck-loop-forest-river-01", "volume": 0.32, "playing": true},
			"wind": {"asset_id": "stormwreck-loop-forest", "volume": 0.34, "playing": true},
			"wood": {"asset_id": "stormwreck-loop-forest-fire", "volume": 0.30, "playing": true},
			"rain": {"asset_id": "stormwreck-loop-rain", "volume": 0.45, "playing": false},
		},
	},
}

var muted: bool = false
var current_scene_id: String = "retiro"
var music_state: Dictionary = {"playing": false, "volume": 0.35, "asset_id": "stormwreck-music-tempest"}
var layer_states: Dictionary = {
	"ocean": {"playing": true, "volume": 0.45, "asset_id": "stormwreck-loop-ocean", "loop": true, "rate": 1.0, "repeats": 4},
	"wind": {"playing": true, "volume": 0.35, "asset_id": "stormwreck-loop-wind", "loop": true, "rate": 1.0, "repeats": 4},
	"wood": {"playing": false, "volume": 0.25, "asset_id": LOCAL_WOOD_AMBIENCE, "loop": true, "rate": 1.0, "repeats": 4},
	"rain": {"playing": false, "volume": 0.55, "asset_id": "stormwreck-loop-rain", "loop": true, "rate": 1.0, "repeats": 4},
}
var sfx_loops: Dictionary = {} # sfx_id -> {"playing", "volume", "loop", "rate", "repeats", "remaining"}

var _players: Dictionary = {} # channel_id -> AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _sfx_loop_players: Dictionary = {} # sfx_id -> AudioStreamPlayer
var _stream_cache: Dictionary = {}
var _proc_cache: Dictionary = {}
var _resolved_paths: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 20261204
	process_mode = Node.PROCESS_MODE_ALWAYS
	for ch in ["music", "ocean", "wind", "wood", "rain"]:
		var p := AudioStreamPlayer.new()
		p.name = "TableAudio_" + ch
		add_child(p)
		if ch != "music":
			p.finished.connect(_on_layer_finished.bind(ch))
		else:
			p.finished.connect(_on_music_finished)
		_players[ch] = p
	for i in range(4):
		var sp := AudioStreamPlayer.new()
		sp.name = "TableSfx_" + str(i)
		add_child(sp)
		_sfx_pool.append(sp)

func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy"

func _resolve_audio_file(rel: String) -> String:
	if _resolved_paths.has(rel):
		return str(_resolved_paths[rel])
	var clean := rel.trim_prefix("/")
	var candidates := [
		"res://campamentos/assets/audio/" + clean,
		"res://campamentos/assets/audio/stormwreck/" + clean,
		"res://pecio/assets/audio/" + clean,
		"res://assets/audio/" + clean,
		"res://assets/audio/stormwreck/" + clean,
	]
	for c in candidates:
		if ResourceLoader.exists(c) or FileAccess.file_exists(c):
			_resolved_paths[rel] = c
			return c
	var root_abs := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var disk_bases := [
		root_abs.path_join("../../campaigns/stormwreck-isle/public/audio").simplify_path(),
		root_abs.path_join("../../campaigns/stormwreck-isle/public/audio/stormwreck").simplify_path(),
		root_abs.path_join("../../campaigns/camp-rests/public/audio").simplify_path(),
		root_abs.path_join("../campaigns/stormwreck-isle/public/audio").simplify_path(),
		root_abs.path_join("../campaigns/stormwreck-isle/public/audio/stormwreck").simplify_path(),
		root_abs.path_join("../godot-campamentos/assets/audio").simplify_path(),
		root_abs.path_join("../godot-pecio/assets/audio").simplify_path(),
	]
	for base in disk_bases:
		var abs_path := str(base).path_join(clean)
		if FileAccess.file_exists(abs_path):
			_resolved_paths[rel] = abs_path
			return abs_path
	_resolved_paths[rel] = ""
	return ""

func _load_stream_for_files(files: Array, make_loop: bool = false) -> AudioStream:
	for f in files:
		var rel := str(f)
		var cache_key := "%s|%d" % [rel, int(make_loop)]
		if _stream_cache.has(cache_key):
			return _stream_cache[cache_key]
		var path := _resolve_audio_file(rel)
		if path.is_empty():
			continue
		var stream: AudioStream = null
		if path.begins_with("res://") and ResourceLoader.exists(path):
			var loaded = ResourceLoader.load(path)
			if loaded is AudioStream:
				stream = loaded.duplicate() if loaded.has_method("duplicate") else loaded
		else:
			var abs := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs):
				var low := abs.to_lower()
				if low.ends_with(".mp3"):
					stream = AudioStreamMP3.load_from_file(abs)
				elif low.ends_with(".ogg"):
					stream = AudioStreamOggVorbis.load_from_file(abs)
				elif low.ends_with(".wav"):
					stream = AudioStreamWAV.load_from_file(abs)
		if stream != null:
			if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
				stream.loop = make_loop
			elif stream is AudioStreamWAV:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if make_loop else AudioStreamWAV.LOOP_DISABLED
				if make_loop and stream.loop_end <= stream.loop_begin:
					stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			_stream_cache[cache_key] = stream
			return stream
	return null

func _procedural_sfx(kind: String) -> AudioStreamWAV:
	if _proc_cache.has(kind):
		return _proc_cache[kind]
	var sr := 22050
	var dur := 0.85 if kind == "bell" else (0.60 if kind == "seagulls" else 0.42)
	var frames := maxi(1, int(round(dur * float(sr))))
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var tm := float(i) / float(sr)
		var sample := 0.0
		if kind == "bell":
			var env := exp(-tm * 2.4)
			sample = (sin(tm * 330.0 * TAU) * 0.55 + sin(tm * 662.0 * TAU) * 0.25 + sin(tm * 994.0 * TAU) * 0.12) * env * 0.55
		elif kind == "seagulls":
			var env := sin(clampf(tm / 0.52, 0.0, 1.0) * PI) * exp(-tm * 2.2)
			var freq := lerpf(1180.0, 740.0, clampf(tm / 0.45, 0.0, 1.0)) + sin(tm * 34.0) * 45.0
			sample = sin(tm * freq * TAU) * env * 0.40
		else:
			# Dice roll clatter
			var env := exp(-tm * 6.5)
			var click := sin(tm * 780.0 * TAU) * 0.45 + sin(tm * 1340.0 * TAU) * 0.25 + _rng.randf_range(-0.25, 0.25)
			sample = click * env * 0.48
		var pcm := clampi(int(round(clampf(sample, -0.95, 0.95) * 32000.0)), -32767, 32767)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = data
	_proc_cache[kind] = wav
	return wav

func _find_entry(lib: Array, id: String) -> Dictionary:
	for item in lib:
		if str(item.get("id", "")) == id:
			return item
	return {}

func _apply_channel(ch: String, restart_if_changed: bool = false) -> void:
	var player: AudioStreamPlayer = _players.get(ch)
	if not is_instance_valid(player):
		return
	var cfg: Dictionary = music_state if ch == "music" else layer_states.get(ch, {})
	var want_play := bool(cfg.get("playing", false)) and not muted
	var vol := clampf(float(cfg.get("volume", 0.35)), 0.0, 1.0)
	var rate := clampf(float(cfg.get("rate", 1.0)), 0.5, 1.5)
	player.volume_db = linear_to_db(maxf(0.001, vol)) if vol > 0.005 else -80.0
	player.pitch_scale = rate
	if _is_headless():
		return
	if not want_play or vol <= 0.005:
		player.stream_paused = true
		return
	var asset_id := str(cfg.get("asset_id", ""))
	var entry := _find_entry(MUSIC_LIBRARY if ch == "music" else AMBIENCE_LIBRARY, asset_id)
	var loop_mode := true if ch == "music" else bool(cfg.get("loop", true))
	var stream := _load_stream_for_files(entry.get("files", []), loop_mode)
	if stream == null:
		return
	var prev_id := str(player.get_meta("asset_id", ""))
	var prev_loop := bool(player.get_meta("loop_mode", true))
	if player.stream == null or prev_id != asset_id or prev_loop != loop_mode or restart_if_changed:
		player.stream = stream
		player.stream_paused = false
		player.set_meta("asset_id", asset_id)
		player.set_meta("loop_mode", loop_mode)
		if ch != "music":
			cfg["remaining"] = maxi(0, int(cfg.get("repeats", 4)) - 1)
		player.play()
	elif player.stream_paused and player.playing:
		player.stream_paused = false
	elif not player.playing:
		player.stream_paused = false
		if ch != "music":
			cfg["remaining"] = maxi(0, int(cfg.get("repeats", 4)) - 1)
		player.play()

func _on_music_finished() -> void:
	if bool(music_state.get("playing", false)) and not muted and not _is_headless():
		var p: AudioStreamPlayer = _players.get("music")
		if is_instance_valid(p) and p.stream != null:
			p.play()

func _on_layer_finished(ch: String) -> void:
	var cfg: Dictionary = layer_states.get(ch, {})
	if not bool(cfg.get("playing", false)) or muted:
		return
	if bool(cfg.get("loop", true)):
		var p: AudioStreamPlayer = _players.get(ch)
		if is_instance_valid(p) and p.stream != null and not _is_headless():
			p.play()
		return
	var rem := int(cfg.get("remaining", 0))
	if rem > 0:
		cfg["remaining"] = rem - 1
		var p: AudioStreamPlayer = _players.get(ch)
		if is_instance_valid(p) and p.stream != null and not _is_headless():
			p.play()
	else:
		cfg["playing"] = false

func sync_scene(scene_id: String, weather_id: String = "clear") -> void:
	current_scene_id = scene_id
	if scene_id != "pecio":
		for ch in layer_states:
			if layer_states[ch].asset_id == HULL_AMBIENCE:
				layer_states[ch]["asset_id"] = LOCAL_WOOD_AMBIENCE
				layer_states[ch]["playing"] = false
				_players[ch].stop()
		for player in _sfx_pool:
			if player.get_meta("sfx_id", "") in PECIO_EFFECTS:
				player.stop()
	var prof_key := scene_id
	if scene_id.begins_with("camp-") and not SCENE_DEFAULT_PROFILES.has(scene_id):
		prof_key = "camp-bosque"
	var prof: Dictionary = SCENE_DEFAULT_PROFILES.get(prof_key, {})
	if not prof.is_empty():
		var m_def: Dictionary = prof.get("music", {})
		music_state["asset_id"] = str(m_def.get("asset_id", music_state["asset_id"]))
		var layers_def: Dictionary = prof.get("layers", {})
		for ch in layers_def.keys():
			if layer_states.has(ch):
				var ld: Dictionary = layers_def[ch]
				layer_states[ch]["asset_id"] = str(ld.get("asset_id", layer_states[ch]["asset_id"]))
				layer_states[ch]["volume"] = float(ld.get("volume", layer_states[ch]["volume"]))
				layer_states[ch]["playing"] = bool(ld.get("playing", layer_states[ch]["playing"]))
	sync_weather(weather_id)
	for ch in ["music", "ocean", "wind", "wood", "rain"]:
		_apply_channel(ch, true)

func sync_weather(weather_id: String) -> void:
	var rain_cfg: Dictionary = layer_states.get("rain", {})
	if weather_id in ["rain", "storm", "tempest"]:
		rain_cfg["playing"] = true
		rain_cfg["asset_id"] = "stormwreck-loop-thunder" if weather_id in ["storm", "tempest"] else "stormwreck-loop-rain"
		if float(rain_cfg.get("volume", 0.0)) < 0.25:
			rain_cfg["volume"] = 0.55 if weather_id == "rain" else 0.72
	elif weather_id in ["snow", "fog", "mist"]:
		rain_cfg["playing"] = false
		if weather_id == "snow":
			layer_states["wind"]["asset_id"] = "stormwreck-loop-cliff-wind"
			layer_states["wind"]["playing"] = true
	else:
		rain_cfg["playing"] = false
	_apply_channel("rain")
	_apply_channel("wind")

func set_muted(val: bool) -> void:
	muted = val
	for ch in ["music", "ocean", "wind", "wood", "rain"]:
		_apply_channel(ch)
	for sfx_id in sfx_loops.keys():
		_apply_sfx_loop(sfx_id)

func set_channel(ch: String, patch: Dictionary) -> Dictionary:
	var is_music := ch == "music"
	if not is_music and not layer_states.has(ch):
		return {"ok": false, "error": "Canal de audio desconocido"}
	var cfg: Dictionary = music_state if is_music else layer_states[ch]
	var asset_id := str(patch.get("asset_id", cfg.asset_id))
	var entry := _find_entry(MUSIC_LIBRARY if is_music else AMBIENCE_LIBRARY, asset_id)
	if entry.is_empty():
		return {"ok": false, "error": "Pista de audio desconocida"}
	if asset_id == HULL_AMBIENCE and current_scene_id != "pecio":
		return {"ok": false, "error": "El crujido del casco solo está disponible en el Pecio"}
	var loop := is_music or bool(patch.get("loop", cfg.get("loop", true)))
	if bool(patch.get("playing", cfg.playing)) and _load_stream_for_files(entry.get("files", []), loop) == null:
		return {"ok": false, "error": "Archivo de audio no disponible"}
	cfg["asset_id"] = asset_id
	if patch.has("playing"): cfg["playing"] = bool(patch["playing"])
	if patch.has("volume"): cfg["volume"] = clampf(float(patch["volume"]), 0.0, 1.0)
	if not is_music:
		cfg["loop"] = loop
		if patch.has("rate"): cfg["rate"] = clampf(float(patch["rate"]), 0.5, 1.5)
		if patch.has("repeats"): cfg["repeats"] = clampi(int(patch["repeats"]), 1, 12)
	_apply_channel(ch)
	return {"ok": true, "channel": ch}

func set_all_layers_playing(playing: bool) -> void:
	for ch in ["ocean", "wind", "wood", "rain"]:
		layer_states[ch]["playing"] = playing
		_apply_channel(ch)

func apply_preset(preset_id: String, weather_id: String = "clear") -> Dictionary:
	var chosen := _find_entry(AMBIENCE_PRESETS, preset_id)
	if chosen.is_empty():
		return {"ok": false, "error": "Preset no encontrado"}
	var channels: Dictionary = chosen.get("layers", {}).duplicate()
	if current_scene_id != "pecio" and channels.get("wood", {}).get("asset_id") == HULL_AMBIENCE:
		channels.erase("wood")
	if weather_id in ["rain", "storm", "tempest"]:
		channels.erase("rain")
	if chosen.has("music"):
		channels["music"] = chosen["music"]
	for ch in channels:
		var result := set_channel(ch, channels[ch])
		if not result.get("ok", false):
			return result
	return {"ok": true, "preset": preset_id}

func play_sfx(sfx_id: String, table: Node = null, vol_override: float = 0.72) -> Dictionary:
	var entry := _find_entry(SFX_LIBRARY, sfx_id)
	# Also support legacy desktop button names (e.g. "Campana del templo")
	if entry.is_empty():
		var low := sfx_id.strip_edges().to_lower()
		for item in SFX_LIBRARY:
			if str(item.get("label", "")).to_lower() == low or low in str(item.get("label", "")).to_lower():
				entry = item
				break
		if entry.is_empty():
			if "campana" in low: entry = _find_entry(SFX_LIBRARY, "sfx-temple-bell")
			elif "gaviota" in low: entry = _find_entry(SFX_LIBRARY, "sfx-seagulls")
			elif "arpía" in low or "arpia" in low: entry = _find_entry(SFX_LIBRARY, "sfx-magic-ominous")
			elif "trueno" in low: entry = _find_entry(SFX_LIBRARY, "sfx-thunder")
			elif "cabrestante" in low: entry = _find_entry(SFX_LIBRARY, "sfx-chain")
			elif "madera" in low or "crujido" in low: entry = _find_entry(SFX_LIBRARY, "sfx-wood-creak")
			elif "acero" in low: entry = _find_entry(SFX_LIBRARY, "sfx-attack-hit")
			elif "dado" in low: entry = _find_entry(SFX_LIBRARY, "sfx-dice-roll")
	if entry.is_empty():
		return {"ok": false, "error": "Efecto no encontrado"}
	if entry.id in PECIO_EFFECTS and current_scene_id != "pecio":
		return {"ok": false, "error": "Este efecto solo está disponible en el Pecio"}

	if bool(entry.get("triggers_lightning", false)) and is_instance_valid(table):
		_trigger_scene_lightning(table)

	var stream := _load_stream_for_files(entry.get("files", []), false)
	if stream == null and entry.has("procedural"):
		stream = _procedural_sfx(str(entry["procedural"]))
	if stream == null:
		return {"ok": false, "error": "Archivo de audio no disponible"}
	if not _is_headless() and not muted and not _sfx_pool.is_empty():
		var p := _sfx_pool[_sfx_idx % _sfx_pool.size()]
		_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
		p.set_meta("sfx_id", entry.id)
		p.stream = stream
		p.volume_db = linear_to_db(clampf(vol_override, 0.05, 1.0))
		p.pitch_scale = randf_range(0.96, 1.04)
		p.play()

	return {"ok": true, "sfx_id": str(entry.get("id", sfx_id)), "label": str(entry.get("label", sfx_id))}

func set_sfx_loop(sfx_id: String, patch: Dictionary) -> Dictionary:
	var entry := _find_entry(SFX_LIBRARY, sfx_id)
	if entry.is_empty() or not bool(entry.get("loopable", false)):
		return {"ok": false, "error": "Efecto no repetible"}
	var cur: Dictionary = sfx_loops.get(sfx_id, {"playing": false, "volume": 0.45, "loop": false, "rate": 1.0, "repeats": 4, "remaining": 0})
	if bool(patch.get("playing", cur.playing)) and _load_stream_for_files(entry.get("files", []), bool(patch.get("loop", cur.loop))) == null:
		return {"ok": false, "error": "Archivo de audio no disponible"}
	if patch.has("playing"): cur["playing"] = bool(patch["playing"])
	if patch.has("volume"): cur["volume"] = clampf(float(patch["volume"]), 0.0, 1.0)
	if patch.has("loop"): cur["loop"] = bool(patch["loop"])
	if patch.has("rate"): cur["rate"] = clampf(float(patch["rate"]), 0.5, 1.5)
	if patch.has("repeats"): cur["repeats"] = clampi(int(patch["repeats"]), 1, 12)
	sfx_loops[sfx_id] = cur
	_apply_sfx_loop(sfx_id)
	return {"ok": true, "sfx_id": sfx_id}

func _apply_sfx_loop(sfx_id: String) -> void:
	var cur: Dictionary = sfx_loops.get(sfx_id, {})
	var player: AudioStreamPlayer = _sfx_loop_players.get(sfx_id)
	if not bool(cur.get("playing", false)) or muted:
		if is_instance_valid(player):
			player.stop()
		return
	if _is_headless():
		return
	var entry := _find_entry(SFX_LIBRARY, sfx_id)
	var loop_mode := bool(cur.get("loop", false))
	var stream := _load_stream_for_files(entry.get("files", []), loop_mode)
	if stream == null:
		return
	if not is_instance_valid(player):
		player = AudioStreamPlayer.new()
		player.name = "TableSfxLoop_" + sfx_id
		add_child(player)
		player.finished.connect(_on_sfx_loop_finished.bind(sfx_id))
		_sfx_loop_players[sfx_id] = player
	player.stream = stream
	player.volume_db = linear_to_db(maxf(0.01, float(cur.get("volume", 0.45))))
	player.pitch_scale = clampf(float(cur.get("rate", 1.0)), 0.5, 1.5)
	if not player.playing:
		cur["remaining"] = maxi(0, int(cur.get("repeats", 4)) - 1)
		player.play()

func _on_sfx_loop_finished(sfx_id: String) -> void:
	var cur: Dictionary = sfx_loops.get(sfx_id, {})
	if not bool(cur.get("playing", false)) or muted:
		return
	var player: AudioStreamPlayer = _sfx_loop_players.get(sfx_id)
	if not is_instance_valid(player):
		return
	if bool(cur.get("loop", false)):
		player.play()
		return
	var rem := int(cur.get("remaining", 0))
	if rem > 0:
		cur["remaining"] = rem - 1
		player.play()
	else:
		cur["playing"] = false

func _trigger_scene_lightning(table: Node) -> bool:
	if table.scene_id == "travel" and is_instance_valid(table.active_map):
		if table.active_map.has_method("apply_dm_command"):
			return bool(table.apply_travel_dm_command({"action": "trigger_lightning"}).get("ok", false))
	if is_instance_valid(table.active_map):
		var camp_fx: Node = table.active_map.find_child("CampAtmosphereFx", true, false)
		if is_instance_valid(camp_fx):
			camp_fx.call("_trigger_lightning")
			return true
	if table.get_tree():
		for n in table.get_tree().get_nodes_in_group("weather_listener"):
			if n.has_method("trigger_lightning"):
				return bool(n.call("trigger_lightning"))
	return false

func get_state() -> Dictionary:
	var music_items: Array = []
	for m in MUSIC_LIBRARY:
		music_items.append({"id": m["id"], "label": m["label"], "description": m["description"], "group": m["group"]})
	var amb_items: Array = []
	for a in AMBIENCE_LIBRARY:
		if a.id == HULL_AMBIENCE and current_scene_id != "pecio": continue
		amb_items.append({"id": a["id"], "label": a["label"], "description": a["description"]})
	var preset_items: Array = []
	for p in AMBIENCE_PRESETS:
		preset_items.append({"id": p["id"], "icon": p["icon"], "label": p["label"]})
	var sfx_items: Array = []
	for s in SFX_LIBRARY:
		if s.id in PECIO_EFFECTS and current_scene_id != "pecio": continue
		sfx_items.append({
			"id": s["id"], "label": s["label"], "description": s["description"],
			"category": s["category"], "loopable": bool(s.get("loopable", false)),
		})
	var rec_key := current_scene_id
	if rec_key.begins_with("camp-") and not SCENE_RECOMMENDED_SFX.has(rec_key):
		rec_key = "camp-bosque"
	return {
		"muted": muted,
		"music": music_state.duplicate(true),
		"layers": layer_states.duplicate(true),
		"sfx_loops": sfx_loops.duplicate(true),
		"recommended_sfx": SCENE_RECOMMENDED_SFX.get(rec_key, SCENE_RECOMMENDED_SFX["retiro"]),
		"catalog": {
			"music": music_items,
			"ambience": amb_items,
			"presets": preset_items,
			"sfx": sfx_items,
		},
	}
