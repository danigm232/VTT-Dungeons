extends RefCounted

# Durations measure a whole cycle or a complete gesture. Angles are local deltas.
const CLIPS := {
	"idle": ["Reposo", 12, 2.4, true],
	"walk": ["Caminar", 16, 0.5, true],
	"run": ["Correr", 16, 0.444444, true],
	"wave": ["Saludar", 12, 1.7, false],
	"sit": ["Sentarse", 12, 1.15, false],
	"rise": ["Levantarse", 12, 1.15, false],
	"seated_idle": ["Reposo sentado", 12, 2.5, true],
	"row": ["Remar", 16, 1.0, true],
	"fish": ["Pescar", 16, 2.4, false],
	"read": ["Leer sentado", 12, 2.8, true],
	"eat": ["Comer sentado", 16, 2.2, false],
	"drink": ["Beber sentado", 12, 1.8, false],
	"pickup": ["Recoger objeto", 12, 1.3, false],
	"door": ["Abrir puerta", 12, 0.8, false],
	"dagger": ["Ataque con daga", 16, 0.8, false],
}

const PROP_CLIPS := ["row", "read", "fish", "eat", "drink", "dagger"]

const TRACKS := {
	"wave": [[0.0,0.0],[0.2,1.0],[0.78,1.0],[1.0,0.0]],
	"sit": [[0.0,0.0],[0.2,0.12],[0.72,0.92],[1.0,1.0]],
	"fish": [[0.0,0.02],[0.24,-0.36],[0.38,1.0],[0.55,0.62],[1.0,0.62]],
	"eat": [[0.0,0.0],[0.24,0.15],[0.48,1.0],[0.64,1.0],[0.9,0.0],[1.0,0.0]],
	"drink": [[0.0,0.0],[0.23,0.45],[0.48,1.0],[0.67,1.0],[1.0,0.0]],
	"pickup": [[0.0,0.0],[0.15,0.08],[0.55,1.0],[0.65,1.0],[1.0,0.0]],
	"door": [[0.0,0.0],[0.27,0.62],[0.56,1.0],[0.72,0.93],[1.0,0.12]],
	"dagger": [[0.0,0.0],[0.26,-0.29],[0.42,1.0],[0.57,0.75],[1.0,0.0]],
}

static func phase_for(index: int, count: int, loop: bool) -> float:
	return float(index) / float(maxi(1, count if loop else count - 1))

static func track(id: String, phase: float) -> float:
	var keys: Array = TRACKS[id]
	for i in range(1, keys.size()):
		var left: Array = keys[i - 1]
		var right: Array = keys[i]
		if phase <= right[0]:
			return lerpf(left[1], right[1], smoothstep(left[0], right[0], phase))
	return keys.back()[1]

static func original_index(phase: float, count: int, loop: bool) -> int:
	if loop:
		return mini(floori(phase * count + 0.00001), count - 1)
	return roundi(phase * (count - 1))

static func _step(phase: float, length: float, lift: float, stance: float) -> Vector2:
	if phase < stance:
		return Vector2(lerpf(-length, length, phase / stance), 0.0)
	var swing := (phase - stance) / (1.0 - stance)
	return Vector2(lerpf(length, -length, smoothstep(0.0, 1.0, swing)), -sin(swing * PI) * lift)

static func sample(id: String, phase: float) -> Dictionary:
	var wave := sin(phase * TAU)
	var breath := cos(phase * TAU)
	var state := {"root": Vector2(0, 0), "angles": {"torso": 0.8 * wave, "head": -0.55 * wave, "skirt": 1.2 * wave},
		"near": Vector2(129, 441), "far": Vector2(184, 439), "cloth": 2.2 * wave, "variant": "base"}
	var a: Dictionary = state.angles
	match id:
		"walk", "run":
			var run := id == "run"
			var length := 65.0 if run else 48.0
			var lift := 83.0 if run else 41.0
			var stance := 0.43 if run else 0.62
			state.near = Vector2(137, 441) + _step(phase, length, lift, stance)
			state.far = Vector2(166, 439) + _step(fposmod(phase + 0.5, 1.0), length, lift, stance)
			state.root = Vector2(-4.0 if run else 0.0, (5.0 if run else 4.0) * cos(phase * TAU * 2.0) + (9.0 if run else 6.0))
			a.torso = (15.0 if run else 2.0) + 2.5 * wave
			a.head = -0.44 * a.torso
			a.arm_near = 38.0 + (35.0 if run else 24.0) * cos(phase * TAU)
			a.arm_far = -22.0 - (32.0 if run else 17.0) * cos(phase * TAU)
			a.forearm_near = (51.0 if run else 14.0) + 8.0 * wave
			a.forearm_far = (32.0 if run else 8.0) - 8.0 * wave
			state.variant = "cerrada" if phase >= 0.5 else "base"
			state.cloth = (8.0 if run else 4.0) * wave
		"sit", "rise", "seated_idle", "row", "read", "eat", "drink":
			var seated := 1.0
			if id == "sit" or id == "rise":
				seated = track("sit", phase if id == "sit" else 1.0 - phase)
			state.root = Vector2(23.0, 90.0) * seated
			a.torso += (8.0 + 1.2 * breath) * seated
			a.arm_near = 42.0 + 54.0 * seated
			a.forearm_near = 12.0 + 27.0 * seated
			a.arm_far = -20.0 + 34.0 * seated
			a.forearm_far = 20.0 * seated
			if id == "row":
				a.torso += 16.0 * wave
				a.arm_near += 23.0 + 14.0 * wave
				a.forearm_near += 24.0 - 20.0 * wave
				a.arm_far += 22.0 + 13.0 * wave
				a.forearm_far += 36.0 - 16.0 * wave
			elif id == "read":
				a.head = -13.0 + 3.5 * wave
				a.forearm_near += 19.0
				a.forearm_far += 25.0
			elif id in ["eat", "drink"]:
				var reach := track(id, phase)
				a.arm_near += 18.0 * reach
				a.forearm_near += 55.0 * reach
				a.head += (14.0 if id == "drink" else -8.0) * reach
		"wave", "fish", "pickup", "door", "dagger":
			var weight := track(id, phase)
			a.arm_near = 35.0 + 79.0 * weight
			a.forearm_near = 12.0 + 27.0 * weight
			a.arm_far = -16.0 + 7.0 * weight
			if id == "wave":
				a.forearm_near += 64.0 * weight
				a.hand_near = sin(phase * TAU * 4.0) * 30.0 * weight
			elif id == "pickup":
				state.root = Vector2(12, 84) * weight
				a.torso += 34.0 * weight
				a.arm_near = 25.0 + 35.0 * weight
				a.forearm_near = 14.0 + 8.0 * weight
			elif id in ["fish", "dagger"]:
				a.torso += 13.0 * weight
				a.hand_near = -12.0 * weight
				state.variant = "cerrada"
			else:
				a.torso += 7.0 * weight
		_:
			state.root.y = -1.5 * breath
			a.arm_near = 38.0
			a.arm_far = -21.0
	return state
