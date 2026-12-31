extends Node
## Enrutador polifónico unificado de SFX para todas las acciones de combate,
## conjuros, exploración (BG3), entorno táctico y criaturas de Dungeons.
## Incluye calibración acústica por activo (recorte de silencio inicial, normalización
## de ganancia dB y recorte con fade-out suave para evitar colas largas de 4–36 s).

signal sfx_triggered(event: Dictionary)

const POOL_SIZE := 6

## Calibración acústica medida con FFmpeg sobre los 36 activos del repositorio:
## - start: segundos de silencio inicial a saltar al reproducir
## - gain: compensación en dB para equilibrar todos los SFX en una mezcla homogénea
## - max_dur: duración máxima útil en segundos (0 = reproducir entero) con fade-out suave
const ASSET_PROFILES := {
	"pecio/ghoul-snarl.ogg": {"start": 0.32, "gain": 4.0, "max_dur": 1.10},
	"pecio/harpy-screech.ogg": {"start": 0.06, "gain": 3.5, "max_dur": 1.45},
	"pecio/zombie-bite.ogg": {"start": 0.03, "gain": 3.5, "max_dur": 1.25},
	"pecio/zombie-moaning.ogg": {"start": 0.03, "gain": 3.5, "max_dur": 1.10},
	"pleamar-octopus/impact.wav": {"start": 0.02, "gain": 0.0, "max_dur": 1.35},
	"pleamar-octopus/whip.wav": {"start": 0.10, "gain": 3.0, "max_dur": 0.42},
	"res://combat/audio/spell.ogg": {"start": 0.0, "gain": 2.0, "max_dur": 1.50},
	"res://combat/audio/weapon.ogg": {"start": 0.02, "gain": -4.0, "max_dur": 0.25},
	"res://sprites/audio/harpy-song.ogg": {"start": 0.0, "gain": 13.5, "max_dur": 1.50},
	"res://sprites/audio/zombie-groan.wav": {"start": 0.07, "gain": -2.0, "max_dur": 0.85},
	"sfx/d8-night-sfx-attack-dagger-slash.ogg": {"start": 0.06, "gain": 0.5, "max_dur": 0.55},
	"sfx/d8-night-sfx-combat-blade-parry.ogg": {"start": 0.0, "gain": 0.0, "max_dur": 0.35},
	"sfx/d8-night-sfx-magic-curse.ogg": {"start": 0.0, "gain": 3.5, "max_dur": 1.55},
	"sfx/d8-night-sfx-magic-ominous.ogg": {"start": 0.0, "gain": 13.5, "max_dur": 1.50},
	"sfx/d8-night-sfx-magic-reveal.ogg": {"start": 0.0, "gain": 12.5, "max_dur": 1.35},
	"sfx/d8-night-sfx-magic-ritual.ogg": {"start": 0.01, "gain": -1.5, "max_dur": 0.60},
	"sfx/d8-night-sfx-magic-ward.ogg": {"start": 0.0, "gain": 10.0, "max_dur": 1.30},
	"sfx/d8-night-sfx-world-leather-pack.ogg": {"start": 0.05, "gain": 9.0, "max_dur": 0.35},
	"sfx/d8-night-sfx-world-lock.ogg": {"start": 0.04, "gain": -1.5, "max_dur": 0.40},
	"sfx/pixabay-coins.mp3": {"start": 0.13, "gain": -1.5, "max_dur": 1.05},
	"sfx/pixabay-creature-growl.mp3": {"start": 0.10, "gain": -1.5, "max_dur": 1.25},
	"sfx/pixabay-magic-arcane.mp3": {"start": 0.14, "gain": 2.0, "max_dur": 1.25},
	"sfx/pixabay-magic-fire.mp3": {"start": 0.08, "gain": -0.5, "max_dur": 1.15},
	"sfx/pixabay-magic-frost.mp3": {"start": 0.56, "gain": -1.5, "max_dur": 1.25},
	"sfx/pixabay-magic-heal.mp3": {"start": 0.02, "gain": 9.5, "max_dur": 1.55},
	"sfx/pixabay-magic-impact.mp3": {"start": 0.04, "gain": -2.5, "max_dur": 1.15},
	"sfx/pixabay-magic-spark.mp3": {"start": 0.08, "gain": 10.5, "max_dur": 1.10},
	"sfx/pixabay-page-turn.mp3": {"start": 0.02, "gain": 0.0, "max_dur": 0.65},
	"sfx/pixabay-running.mp3": {"start": 0.42, "gain": 1.0, "max_dur": 0.85},
	"sfx/pixabay-stone-impact.mp3": {"start": 0.35, "gain": 13.5, "max_dur": 0.75},
	"sfx/pixabay-sword-hit.mp3": {"start": 0.04, "gain": -3.0, "max_dur": 0.65},
	"sfx/pixabay-sword-swing.mp3": {"start": 0.10, "gain": -1.0, "max_dur": 0.75},
	"sfx/pixabay-thunder.mp3": {"start": 0.54, "gain": -2.5, "max_dur": 1.55},
	"sfx/pixabay-wood-impact.mp3": {"start": 0.32, "gain": 7.0, "max_dur": 0.85},
	"sfx/stormwreck-sfx-undead-cry.wav": {"start": 0.04, "gain": -2.5, "max_dur": 0.70},
	"sfx/stormwreck-sfx-zombie-groan-01.wav": {"start": 0.07, "gain": -2.0, "max_dur": 0.85},
}

var _pool: Array[AudioStreamPlayer] = []
var _pool_tweens: Array[Tween] = []
var _pool_idx: int = 0
var _stream_cache: Dictionary = {}
var _resolved_paths: Dictionary = {}
var _proc_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	var bus_name := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "ActionSfx_%d" % i
		p.bus = bus_name
		add_child(p)
		_pool.append(p)
		_pool_tweens.append(null)

static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy"

func _resolve_file(rel: String) -> String:
	if _resolved_paths.has(rel):
		return str(_resolved_paths[rel])
	if rel.begins_with("res://"):
		if ResourceLoader.exists(rel) or FileAccess.file_exists(rel):
			_resolved_paths[rel] = rel
			return rel
		var trimmed := rel.trim_prefix("res://")
		var root_abs_r := ProjectSettings.globalize_path("res://").rstrip("/\\")
		for base_r in [
			root_abs_r.path_join("../godot-pecio").simplify_path(),
			root_abs_r.path_join("../godot-retiro").simplify_path(),
			root_abs_r.path_join("../godot-shared").simplify_path(),
		]:
			var cand_r := str(base_r).path_join(trimmed)
			if FileAccess.file_exists(cand_r):
				_resolved_paths[rel] = cand_r
				return cand_r
		_resolved_paths[rel] = ""
		return ""

	var clean := rel.trim_prefix("/")
	var res_candidates := [
		"res://campamentos/assets/audio/" + clean,
		"res://campamentos/assets/audio/stormwreck/" + clean,
		"res://pecio/assets/audio/" + clean,
		"res://assets/audio/" + clean,
		"res://assets/audio/stormwreck/" + clean,
		"res://combat/audio/" + clean,
		"res://sprites/audio/" + clean,
	]
	for c in res_candidates:
		if ResourceLoader.exists(c) or FileAccess.file_exists(c):
			_resolved_paths[rel] = c
			return c

	var root_abs := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var disk_bases := [
		root_abs.path_join("../../campaigns/stormwreck-isle/public/audio/stormwreck").simplify_path(),
		root_abs.path_join("../../campaigns/stormwreck-isle/public/audio").simplify_path(),
		root_abs.path_join("../../campaigns/camp-rests/public/audio/camp-final-v1").simplify_path(),
		root_abs.path_join("../campaigns/stormwreck-isle/public/audio/stormwreck").simplify_path(),
		root_abs.path_join("../campaigns/stormwreck-isle/public/audio").simplify_path(),
		root_abs.path_join("../godot-pecio/assets/audio").simplify_path(),
		root_abs.path_join("../godot-retiro/assets/audio").simplify_path(),
		root_abs.path_join("../godot-shared/combat/audio").simplify_path(),
		root_abs.path_join("../godot-shared/sprites/audio").simplify_path(),
	]
	for base in disk_bases:
		var abs_path := str(base).path_join(clean)
		if FileAccess.file_exists(abs_path):
			_resolved_paths[rel] = abs_path
			return abs_path

	_resolved_paths[rel] = ""
	return ""

func _load_stream(candidates: Array) -> AudioStream:
	for rel in candidates:
		var key := str(rel)
		if _stream_cache.has(key):
			var cached: AudioStream = _stream_cache[key]
			if cached != null:
				return cached
			continue
		var path := _resolve_file(key)
		if path.is_empty():
			_stream_cache[key] = null
			continue
		var stream: AudioStream = null
		if path.begins_with("res://") and ResourceLoader.exists(path):
			var loaded = ResourceLoader.load(path)
			if loaded is AudioStream:
				stream = loaded
		else:
			var abs_p := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				var low := abs_p.to_lower()
				if low.ends_with(".mp3"):
					stream = AudioStreamMP3.load_from_file(abs_p)
				elif low.ends_with(".ogg"):
					stream = AudioStreamOggVorbis.load_from_file(abs_p)
				elif low.ends_with(".wav"):
					stream = AudioStreamWAV.load_from_file(abs_p)
		_stream_cache[key] = stream
		if stream != null:
			return stream
	return null

const PROC_DURS := {
	"bow_release": 0.32,
	"axe_throw": 0.46,
	"dagger_throw": 0.36,
	"weapon_impact_heavy": 0.34,
	"weapon_impact_pierce": 0.26,
	"potion_gulp": 0.48,
	"frost_ray_cast": 0.58,
	"frost_ray_impact": 0.74,
	"magic_missile_cast": 0.48,
	"magic_missile_impact": 0.44,
	"sacred_flame_cast": 0.56,
	"sacred_flame_impact": 0.64,
	"healing_chime": 0.72,
	"divine_boon": 0.62,
	"ward_shield_holy": 0.58,
	"ward_shield_arcane": 0.52,
	"arcane_pulse": 0.64,
	"thaumaturgy_boom": 0.66,
}

func _procedural_stream(kind: String) -> AudioStreamWAV:
	if _proc_cache.has(kind):
		return _proc_cache[kind]
	var sr := 22050
	var dur: float = float(PROC_DURS.get(kind, 0.32))
	var frames := int(round(dur * float(sr)))
	var data := PackedByteArray()
	data.resize(frames * 2)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(frames):
		var t := float(i) / float(sr)
		var sample := 0.0
		if kind == "bow_release":
			var twang_env := exp(-t * 23.0)
			var twang := (sin(t * 196.0 * TAU) * 0.48 + sin(t * 392.0 * TAU) * 0.28 + sin(t * 588.0 * TAU) * 0.16) * twang_env
			var snap_b := sin((140.0 * t + 340.0 * 0.012 * (1.0 - exp(-t / 0.012))) * TAU) * exp(-t * 68.0) * 0.42
			var whoosh_env := sin(clampf((t - 0.02) / 0.25, 0.0, 1.0) * PI) * exp(-t * 4.5)
			var n := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n, 0.28)
			var string_tick := (n - lp) * exp(-t * 155.0) * 0.48
			sample = twang * 0.62 + snap_b + string_tick + (n - lp) * whoosh_env * 0.30
		elif kind == "axe_throw":
			# Rhythmic heavy axe whup-whup-whup cutting the air + launch heave
			var env_a := smoothstep(0.0, 0.03, t) * exp(-maxf(0.0, t - 0.06) * 4.2)
			var spin_mod := 0.42 + 0.58 * pow(maxf(0.0, sin(t * 5.0 * TAU)), 1.6)
			var n_a := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_a, 0.18)
			lp2 = lerpf(lp2, lp, 0.05)
			var whoosh_a := (lp - lp2) * 3.1 * env_a * spin_mod * 0.72
			var blade_hum := sin((225.0 - 57.0 * t) * t * TAU) * spin_mod * env_a * 0.13
			var launch_th := sin(t * lerpf(155.0, 72.0, clampf(t / 0.07, 0.0, 1.0)) * TAU) * exp(-t * 34.0) * 0.34
			sample = whoosh_a + blade_hum + launch_th
		elif kind == "dagger_throw":
			# Ultra-fast sharp whistle + high metallic spinning glint
			var env_d := smoothstep(0.0, 0.018, t) * exp(-maxf(0.0, t - 0.025) * 6.5)
			var spin_d := 0.55 + 0.45 * sin(t * 14.5 * TAU)
			var n_d := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_d, 0.48)
			var zip_d := (n_d - lp) * env_d * spin_d * 0.68
			var ring_d := (sin(t * lerpf(2450.0, 1480.0, clampf(t / 0.30, 0.0, 1.0)) * TAU) * 0.26 + sin(t * 3680.0 * TAU) * 0.12) * exp(-t * 11.0)
			sample = zip_d + ring_d
		elif kind == "weapon_impact_heavy":
			var n_h := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_h, 0.32)
			var crunch := (n_h - lp) * exp(-t * 28.0) * 0.78
			var thud := sin(t * lerpf(168.0, 52.0, clampf(t / 0.11, 0.0, 1.0)) * TAU) * exp(-t * 19.0) * 0.62
			var clang := (sin(t * 890.0 * TAU) * 0.18 + sin(t * 1420.0 * TAU) * 0.12) * exp(-t * 22.0)
			sample = crunch * .74 + thud + clang * .68
		elif kind == "weapon_impact_pierce":
			var n_p := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_p, 0.52)
			var stab := (n_p - lp) * exp(-t * 42.0) * 0.72
			var punch := sin(t * lerpf(295.0, 92.0, clampf(t / 0.07, 0.0, 1.0)) * TAU) * exp(-t * 32.0) * 0.52
			var zing := sin(t * 2240.0 * TAU) * exp(-t * 30.0) * 0.20
			sample = stab + punch + zing * .45 + sin(TAU * 415.0 * t) * exp(-t * 24.0) * .14
		elif kind == "potion_gulp":
			var pop := sin(t * 420.0 * TAU) * exp(-t * 42.0) * 0.45
			var g1 := sin((t - 0.08) * (240.0 + (t - 0.08) * 650.0) * TAU) * exp(-absf(t - 0.14) * 30.0) * 0.35 if t > 0.07 else 0.0
			var g2 := sin((t - 0.22) * (280.0 + (t - 0.22) * 700.0) * TAU) * exp(-absf(t - 0.28) * 28.0) * 0.32 if t > 0.21 else 0.0
			var shimmer := (sin(t * 880.0 * TAU) * 0.14 + sin(t * 1320.0 * TAU) * 0.10) * exp(-maxf(0.0, t - 0.10) * 7.5) if t > 0.10 else 0.0
			sample = pop + g1 + g2 + shimmer
		elif kind == "frost_ray_cast":
			var env := smoothstep(0.0, 0.035, t) * exp(-maxf(0.0, t - 0.04) * 4.4)
			var sweep := lerpf(1.18, 0.78, clampf(t / 0.52, 0.0, 1.0))
			var chime := (sin(t * 1760.0 * sweep * TAU) * 0.26 + sin(t * 2637.0 * sweep * TAU) * 0.22 + sin(t * 3520.0 * sweep * TAU) * 0.16 + sin(t * 4698.0 * sweep * TAU) * 0.10) * exp(-t * 5.8)
			var n_f := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_f, 0.36)
			lp2 = lerpf(lp2, lp, 0.12)
			var jet := (lp - lp2) * 2.4 * env * 0.52
			var crackle := 0.0
			for ck in [0.05, 0.13, 0.21, 0.32]:
				var dt_c: float = t - float(ck)
				if dt_c >= 0.0 and dt_c < 0.025:
					crackle += sin(dt_c * (3200.0 + float(ck) * 4500.0) * TAU) * exp(-dt_c * 140.0) * 0.28
			sample = chime + jet + crackle
		elif kind == "frost_ray_impact":
			var snap_env := exp(-t * 52.0)
			var n_i := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_i, 0.45)
			var snap := (n_i - lp) * snap_env * 0.85
			var thump := sin(t * lerpf(145.0, 58.0, clampf(t / 0.14, 0.0, 1.0)) * TAU) * exp(-t * 18.0) * 0.46
			var shards := 0.0
			var freqs := [2349.0, 3136.0, 4186.0, 2793.0, 3729.0, 4978.0, 2093.0, 3520.0]
			var delays := [0.00, 0.03, 0.06, 0.10, 0.15, 0.21, 0.28, 0.36]
			for s_idx in range(freqs.size()):
				var dt_s: float = t - float(delays[s_idx])
				if dt_s >= 0.0 and dt_s < 0.34:
					shards += sin(dt_s * float(freqs[s_idx]) * TAU) * exp(-dt_s * 14.5) * 0.17
			var frost_crunch := (n_i - lp) * smoothstep(0.02, 0.10, t) * exp(-maxf(0.0, t - 0.10) * 5.2) * 0.26
			sample = snap + thump + shards + frost_crunch
		elif kind == "magic_missile_cast":
			# Triple ascending arcane zwiip-zwiip-zwiip salvo
			var m_dlys := [0.00, 0.055, 0.11]
			var m_f0 := [520.0, 660.0, 820.0]
			var sum_m := 0.0
			for k_m in range(3):
				var dm: float = t - float(m_dlys[k_m])
				if dm >= 0.0 and dm < 0.28:
					var f_sw: float = lerpf(float(m_f0[k_m]) * 1.9, float(m_f0[k_m]) * 0.85, clampf(dm / 0.22, 0.0, 1.0))
					var e_m := smoothstep(0.0, 0.014, dm) * exp(-dm * 12.5)
					sum_m += (sin(dm * f_sw * TAU) * 0.34 + sin(dm * f_sw * 2.02 * TAU) * 0.18) * e_m
			var n_m := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_m, 0.32)
			sample = sum_m + (n_m - lp) * exp(-t * 7.5) * 0.22
		elif kind == "magic_missile_impact":
			# Triple staggered arcane force pop
			var b_dlys := [0.00, 0.055, 0.11]
			var b_f := [980.0, 1180.0, 1390.0]
			var sum_b := 0.0
			var n_b := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_b, 0.40)
			for k_b in range(3):
				var db_t: float = t - float(b_dlys[k_b])
				if db_t >= 0.0 and db_t < 0.24:
					var punch_b := sin(db_t * lerpf(240.0, 75.0, clampf(db_t / 0.08, 0.0, 1.0)) * TAU) * exp(-db_t * 24.0) * 0.32
					var chime_b := sin(db_t * float(b_f[k_b]) * TAU) * exp(-db_t * 18.0) * 0.24
					var pop_b := (n_b - lp) * exp(-db_t * 48.0) * 0.32
					sum_b += punch_b + chime_b + pop_b
			sample = sum_b
		elif kind == "sacred_flame_cast":
			# Celestial descending golden bell + radiant whoosh
			var env_sf := smoothstep(0.0, 0.04, t) * exp(-maxf(0.0, t - 0.05) * 4.2)
			var desc := lerpf(1.22, 0.92, clampf(t / 0.48, 0.0, 1.0))
			var bell := (sin(t * 880.0 * desc * TAU) * 0.28 + sin(t * 1318.5 * desc * TAU) * 0.20 + sin(t * 1760.0 * TAU) * 0.14) * env_sf
			var n_sf := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_sf, 0.24)
			sample = bell + (n_sf - lp) * env_sf * 0.28
		elif kind == "sacred_flame_impact":
			# Radiant solar pillar burst + warm golden chord
			var env_si := exp(-t * 4.6)
			var boom_si := sin(t * lerpf(180.0, 68.0, clampf(t / 0.15, 0.0, 1.0)) * TAU) * exp(-t * 15.0) * 0.44
			var chord_si := (sin(t * 587.3 * TAU) * 0.20 + sin(t * 880.0 * TAU) * 0.22 + sin(t * 1174.6 * TAU) * 0.18 + sin(t * 1760.0 * TAU) * 0.12) * env_si
			var n_si := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_si, 0.35)
			var flare_si := (n_si - lp) * exp(-t * 14.0) * 0.42
			sample = boom_si + chord_si + flare_si
		elif kind == "healing_chime":
			# Warm ascending celestial harp/bell arpeggio (C5 E5 G5 C6 E6)
			var h_notes := [523.25, 659.25, 783.99, 1046.5, 1318.5]
			var h_dlys := [0.00, 0.065, 0.13, 0.20, 0.28]
			var sum_h := 0.0
			for hi in range(h_notes.size()):
				var dh: float = t - float(h_dlys[hi])
				if dh >= 0.0:
					var nf: float = float(h_notes[hi])
					var eh := smoothstep(0.0, 0.012, dh) * exp(-dh * 4.6)
					sum_h += (sin(dh * nf * TAU) * 0.22 + sin(dh * nf * 2.0 * TAU) * 0.08) * eh
			sample = sum_h
		elif kind == "divine_boon":
			# Golden radiant chord chime
			var env_db := smoothstep(0.0, 0.025, t) * exp(-maxf(0.0, t - 0.03) * 4.2)
			sample = (sin(t * 440.0 * TAU) * 0.20 + sin(t * 554.37 * TAU) * 0.22 + sin(t * 659.25 * TAU) * 0.22 + sin(t * 880.0 * TAU) * 0.16 + sin(t * 1318.5 * TAU) * 0.10) * env_db
		elif kind == "ward_shield_holy":
			var env_wh := smoothstep(0.0, 0.015, t) * exp(-t * 4.5)
			var ping_wh := (sin(t * 784.0 * TAU) * 0.26 + sin(t * 1175.0 * TAU) * 0.22 + sin(t * 1568.0 * TAU) * 0.15) * env_wh
			var hum_wh := sin(t * lerpf(220.0, 330.0, clampf(t / 0.28, 0.0, 1.0)) * TAU) * exp(-t * 5.8) * 0.28
			sample = ping_wh + hum_wh
		elif kind == "ward_shield_arcane":
			var env_wa := smoothstep(0.0, 0.01, t) * exp(-t * 5.2)
			var snap_wa := sin(t * lerpf(1600.0, 620.0, clampf(t / 0.09, 0.0, 1.0)) * TAU) * exp(-t * 24.0) * 0.36
			var field_wa := (sin(t * 494.0 * TAU) * 0.22 + sin(t * 740.0 * TAU) * 0.18 + sin(t * 1480.0 * TAU) * 0.14) * env_wa
			sample = snap_wa + field_wa
		elif kind == "arcane_pulse":
			var env_ap := smoothstep(0.0, 0.04, t) * exp(-maxf(0.0, t - 0.06) * 3.8)
			var sw_ap := lerpf(0.82, 1.24, clampf(t / 0.45, 0.0, 1.0))
			sample = (sin(t * 587.0 * sw_ap * TAU) * 0.24 + sin(t * 880.0 * sw_ap * TAU) * 0.20 + sin(t * 1760.0 * TAU) * 0.12) * env_ap
		elif kind == "thaumaturgy_boom":
			var sub_th := sin(t * lerpf(104.0, 38.0, clampf(t / 0.32, 0.0, 1.0)) * TAU) * exp(-t * 4.8) * 0.62
			var n_th := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n_th, 0.12)
			var rumble_th := lp * exp(-t * 4.2) * 0.48
			sample = sub_th + rumble_th
		else:
			var env := sin(clampf(t / 0.30, 0.0, 1.0) * PI) * exp(-t * 3.8)
			var n2 := _rng.randf_range(-1.0, 1.0)
			lp = lerpf(lp, n2, 0.14)
			lp2 = lerpf(lp2, lp, 0.06)
			sample = (lp - lp2) * 2.8 * env * 0.85
		if kind in ["bow_release", "axe_throw", "weapon_impact_heavy", "weapon_impact_pierce"]:
			sample = tanh(sample) * smoothstep(0.0, 0.012, dur - t)
		data.encode_s16(i * 2, clampi(int(round(clampf(sample, -0.95, 0.95) * 32000.0)), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = data
	_proc_cache[kind] = wav
	return wav

func _play_stream(stream: AudioStream, db: float = -8.5, pitch: float = 1.0, start_sec: float = 0.0, max_dur: float = 0.0) -> void:
	if stream == null or _is_headless() or _pool.is_empty():
		return
	var slot := _pool_idx % _pool.size()
	_pool_idx = (_pool_idx + 1) % _pool.size()
	var p := _pool[slot]
	if is_instance_valid(_pool_tweens[slot]):
		_pool_tweens[slot].kill()
		_pool_tweens[slot] = null
	p.stop()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play(maxf(0.0, start_sec))
	if max_dur > 0.08:
		var fade_d := minf(0.30, max_dur * 0.35)
		var hold_d := maxf(0.02, max_dur - fade_d)
		var tw := create_tween()
		tw.tween_interval(hold_d)
		tw.tween_property(p, "volume_db", -42.0, fade_d)
		tw.tween_callback(p.stop)
		_pool_tweens[slot] = tw

func _play_procedural(kind: String, muted: bool, db: float, pitch: float, jitter := 0.05) -> void:
	if muted:
		return
	var actual_pitch := clampf(pitch + _rng.randf_range(-jitter, jitter), 0.60, 1.55)
	var dur: float = float(PROC_DURS.get(kind, 0.34)) + 0.02
	sfx_triggered.emit({"path": "", "procedural": kind, "db": db, "pitch": actual_pitch, "start_sec": 0.0, "max_dur": dur})
	_play_stream(_procedural_stream(kind), db, actual_pitch, 0.0, 0.0)

func play_candidates(candidates: Array, muted: bool, db: float = -8.5, pitch: float = 1.0, jitter: float = 0.05, max_dur_override: float = -1.0) -> bool:
	if muted:
		return false
	var chosen_key := ""
	var resolved_path := ""
	var stream: AudioStream = null
	for rel in candidates:
		var key := str(rel)
		var p := _resolve_file(key)
		if not p.is_empty():
			var s := _load_stream([key])
			if s != null:
				chosen_key = key
				resolved_path = ProjectSettings.globalize_path(p)
				stream = s
				break
	if stream == null:
		return false
	var cal: Dictionary = ASSET_PROFILES.get(chosen_key, {})
	var start_sec := float(cal.get("start", 0.0))
	var final_db := clampf(db + float(cal.get("gain", 0.0)), -32.0, 6.0)
	var max_dur := max_dur_override if max_dur_override >= 0.0 else float(cal.get("max_dur", 0.0))
	var actual_pitch := clampf(pitch + _rng.randf_range(-jitter, jitter), 0.60, 1.55)
	sfx_triggered.emit({
		"path": resolved_path,
		"procedural": "",
		"db": final_db,
		"pitch": actual_pitch,
		"start_sec": start_sec,
		"max_dur": max_dur,
	})
	_play_stream(stream, final_db, actual_pitch, start_sec, max_dur)
	return true

func release_candidates_for(action: Dictionary, pose: String = "") -> Dictionary:
	var id := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
	var anim := str(action.get("animationType", ""))
	var dmg := str(action.get("damageType", "")).to_lower()
	var magical := bool(action.get("magical", false)) or pose.begins_with("spell")

	if id == "harpy-song" or pose == "song":
		return {"files": ["res://sprites/audio/harpy-song.ogg", "sfx/d8-night-sfx-magic-ominous.ogg"], "db": -7.5, "pitch": 1.0}
	if id in ["harpy-claws", "harpy-multiattack"]:
		return {"files": ["pecio/harpy-screech.ogg", "sfx/pixabay-creature-growl.mp3", "res://combat/audio/weapon.ogg"], "db": -8.0, "pitch": 1.0}
	if id == "harpy-club":
		return {"files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -8.5, "pitch": 0.84}
	if id in ["ghoul-claws", "ghoul-bite"]:
		return {"files": ["pecio/ghoul-snarl.ogg", "sfx/stormwreck-sfx-undead-cry.wav", "res://combat/audio/weapon.ogg"], "db": -8.0, "pitch": 1.0}
	if id == "zombie-bite":
		return {"files": ["pecio/zombie-bite.ogg", "res://sprites/audio/zombie-groan.wav"], "db": -8.0, "pitch": 1.0}
	if id.begins_with("zombie-"):
		return {"files": ["pecio/zombie-moaning.ogg", "sfx/stormwreck-sfx-zombie-groan-01.wav", "res://sprites/audio/zombie-groan.wav"], "db": -8.5, "pitch": 1.0}
	if id == "octo-tentacle":
		return {"files": ["pleamar-octopus/whip.wav", "sfx/pixabay-sword-swing.mp3"], "db": -7.5, "pitch": 0.96}
	if id == "thorn-bite":
		return {"files": ["sfx/pixabay-creature-growl.mp3", "res://combat/audio/weapon.ogg"], "db": -9.0, "pitch": 1.16}
	if id == "entangle":
		return {"files": ["sfx/d8-night-sfx-magic-curse.ogg", "res://combat/audio/spell.ogg"], "db": -8.5, "pitch": 0.96}

	if id in ["burning-hands", "fire-bolt"] or dmg == "fuego":
		return {"files": ["sfx/pixabay-magic-fire.mp3", "res://combat/audio/spell.ogg"], "db": -7.5, "pitch": 1.0}
	if id == "ray-of-frost" or dmg in ["frío", "frio", "cold"]:
		return {"procedural": "frost_ray_cast", "files": ["sfx/pixabay-magic-frost.mp3", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "magic-missile":
		return {"procedural": "magic_missile_cast", "files": ["sfx/pixabay-magic-arcane.mp3", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "sacred-flame":
		return {"procedural": "sacred_flame_cast", "files": ["sfx/d8-night-sfx-magic-reveal.ogg", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "radiant-arrows" or dmg == "radiante":
		return {"files": ["sfx/d8-night-sfx-magic-reveal.ogg", "res://combat/audio/spell.ogg"], "db": -7.5, "pitch": 1.04}
	if id == "channel-life":
		return {"procedural": "healing_chime", "files": ["sfx/pixabay-magic-heal.mp3", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 0.88}
	if id == "healing-word" or bool(action.get("healing", false)):
		return {"procedural": "healing_chime", "files": ["sfx/pixabay-magic-heal.mp3", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.02}
	if id == "shield-of-faith":
		return {"procedural": "ward_shield_holy", "files": ["sfx/d8-night-sfx-magic-ward.ogg", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "shield":
		return {"procedural": "ward_shield_arcane", "files": ["sfx/d8-night-sfx-magic-ward.ogg", "res://combat/audio/spell.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "bless":
		return {"procedural": "divine_boon", "files": ["sfx/d8-night-sfx-magic-reveal.ogg", "sfx/pixabay-magic-heal.mp3"], "db": -5.5, "pitch": 1.0}
	if id == "feather-fall":
		return {"procedural": "wind_whoosh", "files": ["sfx/pixabay-magic-spark.mp3"], "db": -7.5, "pitch": 1.15}
	if id.begins_with("fog-cloud"):
		return {"files": ["sfx/d8-night-sfx-magic-curse.ogg", "res://combat/audio/spell.ogg"], "db": -8.5, "pitch": 0.90}
	if id in ["detect-magic", "identify"]:
		return {"procedural": "arcane_pulse", "files": ["sfx/d8-night-sfx-magic-ritual.ogg", "sfx/d8-night-sfx-magic-reveal.ogg"], "db": -5.5, "pitch": 1.0}
	if id in ["steady-aim"]:
		return {"files": ["sfx/d8-night-sfx-world-leather-pack.ogg"], "db": -9.0, "pitch": 1.14}
	if id in ["arcane-recovery"]:
		return {"procedural": "arcane_pulse", "files": ["sfx/pixabay-magic-spark.mp3", "sfx/pixabay-magic-arcane.mp3"], "db": -5.5, "pitch": 1.18}

	if id in ["thrown-dagger", "aoife-thrown-dagger"]:
		return {"procedural": "dagger_throw", "files": ["sfx/d8-night-sfx-attack-dagger-slash.ogg", "res://combat/audio/weapon.ogg"], "db": -5.0, "pitch": 1.0}
	if id in ["dagger", "aoife-dagger"]:
		return {"files": ["sfx/d8-night-sfx-attack-dagger-slash.ogg", "sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -8.0, "pitch": 1.05}
	if id in ["shortbow", "longbow", "aoife-shortbow"] or anim == "arrow":
		return {"procedural": "bow_release", "files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -5.5, "pitch": 1.0}
	if id == "thrown-handaxe":
		return {"procedural": "axe_throw", "files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -5.0, "pitch": 1.0}
	if id in ["mace", "handaxe"]:
		return {"files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -8.0, "pitch": 0.86}
	if id in ["shortsword", "longsword"]:
		return {"files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -8.0, "pitch": 1.04}
	if id.ends_with("unarmed") or id.begins_with("villager-unarmed"):
		return {"files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -9.5, "pitch": 1.18}

	if magical:
		return {"files": ["sfx/pixabay-magic-arcane.mp3", "res://combat/audio/spell.ogg"], "db": -8.5, "pitch": 1.0}
	return {"files": ["sfx/pixabay-sword-swing.mp3", "res://combat/audio/weapon.ogg"], "db": -8.5, "pitch": 1.0}

func play_release(action: Dictionary, pose: String = "", muted: bool = false) -> void:
	if muted:
		return
	var spec := release_candidates_for(action, pose)
	var proc := str(spec.get("procedural", ""))
	if not proc.is_empty():
		_play_procedural(proc, muted, float(spec.get("db", -7.5)), float(spec.get("pitch", 1.0)))
		return
	play_candidates(spec.get("files", []), muted, float(spec.get("db", -8.5)), float(spec.get("pitch", 1.0)), 0.05)

func play_contact(action: Dictionary, outcome: String, muted: bool = false, critical: bool = false) -> void:
	if muted:
		return
	var id := str(action.get("id", "")).trim_suffix("-exploration").to_lower()
	var dmg := str(action.get("damageType", "")).to_lower()
	var magical := bool(action.get("magical", false)) or str(action.get("animationType", "")) in ["spell", "fireProjectile", "magicalProjectile", "radiantArrow"]

	match outcome:
		"blocked":
			if id == "shield-of-faith":
				_play_procedural("ward_shield_holy", muted, -5.5, 1.04, 0.04)
				return
			if id == "shield":
				_play_procedural("ward_shield_arcane", muted, -5.5, 1.04, 0.04)
				return
			var ward_files := ["sfx/d8-night-sfx-magic-ward.ogg"] if magical else ["sfx/d8-night-sfx-combat-blade-parry.ogg", "sfx/d8-night-sfx-magic-ward.ogg"]
			play_candidates(ward_files, muted, -7.5, 1.0, 0.05)
			return
		"miss":
			_play_procedural("wind_whoosh", muted, -11.5, 1.24, 0.06)
			return
		"heal":
			_play_procedural("healing_chime", muted, -6.0, 0.92 if id == "channel-life" else 1.06, 0.04)
			return
		"boon":
			_play_procedural("divine_boon" if id == "bless" else "arcane_pulse", muted, -6.0, 1.05, 0.04)
			return

	var crit_db := 1.5 if critical else 0.0
	var crit_pitch := 0.88 if critical else 1.0
	if dmg == "fuego" or id in ["burning-hands", "fire-bolt"]:
		play_candidates(["sfx/pixabay-magic-impact.mp3", "sfx/pixabay-magic-fire.mp3"], muted, -7.5 + crit_db, crit_pitch, 0.05)
	elif dmg in ["frío", "frio", "cold"] or id == "ray-of-frost":
		_play_procedural("frost_ray_impact", muted, -5.0 + crit_db, crit_pitch, 0.05)
	elif id == "sacred-flame":
		_play_procedural("sacred_flame_impact", muted, -5.0 + crit_db, crit_pitch, 0.04)
	elif dmg == "radiante" or id == "radiant-arrows":
		play_candidates(["sfx/pixabay-magic-impact.mp3", "sfx/d8-night-sfx-magic-reveal.ogg"], muted, -8.0 + crit_db, 1.12 * crit_pitch, 0.04)
	elif id == "magic-missile":
		_play_procedural("magic_missile_impact", muted, -5.0 + crit_db, crit_pitch, 0.04)
	elif magical or dmg == "fuerza":
		play_candidates(["sfx/pixabay-magic-impact.mp3", "sfx/pixabay-magic-arcane.mp3"], muted, -7.5 + crit_db, 1.02 * crit_pitch, 0.05)
	elif id == "thrown-handaxe":
		_play_procedural("weapon_impact_heavy", muted, -4.5 + crit_db, crit_pitch, 0.05)
	elif id in ["thrown-dagger", "aoife-thrown-dagger", "shortbow", "longbow", "aoife-shortbow"]:
		_play_procedural("weapon_impact_pierce", muted, -4.8 + crit_db, crit_pitch, 0.05)
	elif id == "octo-tentacle":
		play_candidates(["pleamar-octopus/impact.wav", "sfx/pixabay-wood-impact.mp3"], muted, -7.5 + crit_db, crit_pitch, 0.05)
	else:
		play_candidates(["sfx/pixabay-sword-hit.mp3", "res://combat/audio/weapon.ogg"], muted, -7.5 + crit_db, crit_pitch, 0.06)

func play_basic_or_explore(action_id: String, muted: bool = false) -> void:
	if muted:
		return
	var id := action_id.strip_edges().to_lower()
	match id:
		"light-cantrip":
			_play_procedural("divine_boon", muted, -5.8, 1.24, 0.03)
		"guidance":
			_play_procedural("divine_boon", muted, -6.2, 1.12, 0.03)
		"thaumaturgy":
			_play_procedural("thaumaturgy_boom", muted, -4.8, 1.0, 0.04)
		"prestidigitation":
			_play_procedural("arcane_pulse", muted, -6.2, 1.32, 0.04)
		"detect-magic":
			_play_procedural("arcane_pulse", muted, -5.5, 0.96, 0.03)
		"mage-hand":
			_play_procedural("arcane_pulse", muted, -6.0, 1.18, 0.04)
		"dip-weapon":
			play_candidates(["sfx/pixabay-magic-fire.mp3", "sfx/pixabay-magic-spark.mp3"], muted, -8.5, 1.12, 0.05, 0.85)
		"search", "study":
			play_candidates(["sfx/d8-night-sfx-magic-reveal.ogg", "sfx/pixabay-page-turn.mp3"], muted, -9.0, 1.18)
		"throw-object", "throw-oil":
			_play_procedural("axe_throw", muted, -6.2, 1.16, 0.05)
		"arcane-recovery":
			_play_procedural("arcane_pulse", muted, -5.5, 1.14, 0.03)
		"throw-ball-bearings":
			play_candidates(["sfx/pixabay-coins.mp3", "sfx-coins.mp3"], muted, -8.0, 1.12)
		"pick-lock", "disarm-trap":
			play_candidates(["sfx/d8-night-sfx-world-lock.ogg"], muted, -7.5, 1.02)
		"sleight-of-hand", "hide", "stealth", "use-object", "steady-aim":
			play_candidates(["sfx/d8-night-sfx-world-leather-pack.ogg"], muted, -8.5, 1.04)
		"dash", "cunning-dash":
			play_candidates(["sfx/pixabay-running.mp3"], muted, -8.5, 1.06, 0.05, 0.85)
		"dodge", "disengage":
			_play_procedural("wind_whoosh", muted, -8.5, 1.14)
		"shove", "grapple":
			play_candidates(["sfx/pixabay-wood-impact.mp3", "sfx/pixabay-stone-impact.mp3"], muted, -8.0, 0.96)
		"drink-potion":
			_play_procedural("potion_gulp", muted, -7.5, 1.04)
		"stabilize", "short-rest":
			play_candidates(["sfx/pixabay-magic-heal.mp3", "sfx/d8-night-sfx-magic-reveal.ogg"], muted, -8.0, 0.98)
		"torch":
			play_candidates(["sfx/pixabay-magic-fire.mp3"], muted, -9.5, 1.24, 0.05, 0.65)
		"jump":
			play_candidates(["sfx/pixabay-stone-impact.mp3"], muted, -9.0, 1.16)
		"help", "influence", "ready", "improvise":
			play_candidates(["sfx/pixabay-page-turn.mp3"], muted, -9.5, 1.04)
		_:
			pass
