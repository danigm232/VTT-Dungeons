class_name TravelAudio
extends Node
## Studio-grade V3 Travel Audio Engine reusing licensed Dungeons Stormwreck assets:
## dual-deck smooth crossfades between biome soundscapes, secondary acoustic layers,
## surface-accurate footsteps (gravel/stone/wood) & boat oars/hull creaks,
## physically delayed thunder synchronized to weather lightning, differentiated route
## music beds, contemplative silence dips, and progressive Retiro homecoming warmth.

const AMBIENT_TRACKS := {
	"forest": "ambience/stormwreck-loop-forest.mp3",
	"forest_night": "ambience/stormwreck-loop-forest-night.mp3",
	"cliff_wind": "ambience/stormwreck-loop-cliff-wind.ogg",
	"river": "ambience/stormwreck-loop-forest-river-01.mp3",
	"boat_waves": "ambience/stormwreck-loop-boat-waves.mp3",
	"rain": "ambience/stormwreck-loop-rain.mp3",
	"storm": "ambience/stormwreck-loop-storm.ogg",
	"sanctuary": "ambience/stormwreck-loop-sanctuary.mp3",
	"ocean": "ambient-ocean.wav",
	"ship_creak": "sfx/d8-night-sfx-world-boat-creak-02.ogg",
	"tempest": "ambience/stormwreck-loop-thunder.ogg",
}

const MUSIC_TRACKS := {
	"sanctuary_home": "ambience/stormwreck-loop-sanctuary.mp3",
	"pecio_tension": "music-tempest.wav",
}

const SFX_CLIPS := {
	"footstep_gravel": "sfx/pixabay-footsteps-gravel.mp3",
	"footstep_stone": "sfx/pixabay-footsteps-stone.mp3",
	"footstep_wood": "sfx/pixabay-footsteps-wood.mp3",
	"footstep_fallback": "sfx/sfx-footstep-wood.ogg",
	"boat_creak": "sfx/d8-night-sfx-world-boat-creak-02.ogg",
	"ship_creak": "sfx/sfx-ship-creak.ogg",
	"water_drips": "sfx/sfx-water-drips.wav",
	"thunder_heavy": "sfx/stormwreck-sfx-heavy-thunder.mp3",
	"thunder": "distant-thunder.wav",
	"ominous": "sfx/d8-night-sfx-magic-ominous.ogg",
	"reveal": "sfx/d8-night-sfx-magic-reveal.ogg",
}

const CROSSFADE_SECONDS := 1.8

var player_primary: AudioStreamPlayer
var player_primary_alt: AudioStreamPlayer
var player_secondary: AudioStreamPlayer
var player_weather: AudioStreamPlayer
var player_music: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0

var current_ambient_key: String = ""
var current_secondary_key: String = ""
var current_weather_key: String = ""
var current_music_key: String = ""
var _primary_use_alt: bool = false
var _primary_xfade: float = 1.0
var _primary_target_db: float = -8.0
var _homecoming_blend: float = 0.0
var silence_timer: float = 0.0
var step_timer: float = 0.0
var muted: bool = false
var stream_cache: Dictionary = {}

func _ready() -> void:
	player_primary = AudioStreamPlayer.new()
	player_primary.name = "TravelAmbiencePrimaryA"
	add_child(player_primary)

	player_primary_alt = AudioStreamPlayer.new()
	player_primary_alt.name = "TravelAmbiencePrimaryB"
	add_child(player_primary_alt)

	player_secondary = AudioStreamPlayer.new()
	player_secondary.name = "TravelAmbienceSecondary"
	add_child(player_secondary)

	player_weather = AudioStreamPlayer.new()
	player_weather.name = "TravelWeatherOverlay"
	add_child(player_weather)

	player_music = AudioStreamPlayer.new()
	player_music.name = "TravelMusicBed"
	add_child(player_music)

	for i in range(3):
		var sp := AudioStreamPlayer.new()
		sp.name = "TravelSFX_%d" % i
		add_child(sp)
		sfx_pool.append(sp)

func _load_stream(rel: String) -> AudioStream:
	if rel.is_empty():
		return null
	if stream_cache.has(rel):
		return stream_cache[rel]
	var path := TravelResourceResolver.resolve_audio_path(rel)
	if path.is_empty():
		return null
	var stream: AudioStream = null
	var abs := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs):
		var low := abs.to_lower()
		if low.ends_with(".mp3"):
			var mp3 := AudioStreamMP3.load_from_file(abs)
			if mp3:
				mp3.loop = rel.contains("loop-") or rel.contains("ambience/")
			stream = mp3
		elif low.ends_with(".ogg"):
			var ogg := AudioStreamOggVorbis.load_from_file(abs)
			if ogg:
				ogg.loop = rel.contains("loop-") or rel.contains("ambience/")
			stream = ogg
		elif low.ends_with(".wav"):
			stream = AudioStreamWAV.load_from_file(abs)
	elif TravelResourceResolver.is_unified_table() and ResourceLoader.exists(path):
		var loaded = ResourceLoader.load(path)
		if loaded is AudioStream:
			stream = loaded
	if stream != null:
		stream_cache[rel] = stream
	return stream

func _load_sfx_with_fallback(keys: Array[String]) -> AudioStream:
	for k in keys:
		var rel := String(SFX_CLIPS.get(k, ""))
		var st := _load_stream(rel)
		if st != null:
			return st
	return null

func _play_on_sfx_pool(stream: AudioStream, vol_db: float, pitch_scale: float = 1.0) -> void:
	if stream == null or muted or DisplayServer.get_name() == "headless" or sfx_pool.is_empty():
		return
	var p := sfx_pool[_sfx_idx % sfx_pool.size()]
	_sfx_idx = (_sfx_idx + 1) % sfx_pool.size()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch_scale
	p.play()

func sync_segment(seg: TravelSegment, weather: TravelWeather, clock: TravelClock) -> void:
	if seg == null:
		return
	var target_key := seg.ambient_audio_id
	if clock.is_night_or_dusk() and target_key == "forest":
		target_key = "forest_night"
	if seg.route_id in ["P1", "P2", "P3", "R1"] and seg.index_in_route == 0 and clock.is_night_or_dusk():
		target_key = "sanctuary" # Warm sanctuary lantern homecoming mood near Retiro

	if target_key != current_ambient_key:
		current_ambient_key = target_key
		var rel := String(AMBIENT_TRACKS.get(target_key, AMBIENT_TRACKS["cliff_wind"]))
		var stream := _load_stream(rel)
		if stream and not muted:
			_primary_use_alt = not _primary_use_alt
			var incoming := player_primary_alt if _primary_use_alt else player_primary
			incoming.stream = stream
			incoming.volume_db = -36.0
			_primary_xfade = 0.0
			if DisplayServer.get_name() != "headless":
				incoming.play()

	# Secondary layered environmental soundscape (e.g. ocean surf beneath cliff wind)
	var sec_key := seg.secondary_audio_id if not seg.secondary_audio_id.is_empty() else ""
	if sec_key != current_secondary_key:
		current_secondary_key = sec_key
		if sec_key.is_empty():
			player_secondary.stop()
		else:
			var sec_stream := _load_stream(String(AMBIENT_TRACKS.get(sec_key, "")))
			if sec_stream and not muted:
				player_secondary.stream = sec_stream
				player_secondary.volume_db = -17.0
				if DisplayServer.get_name() != "headless":
					player_secondary.play()

	# Weather overlay bed
	var w_key := ""
	if weather.current_kind == TravelTypes.WeatherKind.STORM:
		w_key = "storm"
	elif weather.current_kind == TravelTypes.WeatherKind.RAIN:
		w_key = "rain"
	if w_key != current_weather_key:
		current_weather_key = w_key
		if w_key.is_empty():
			player_weather.stop()
		else:
			var w_stream := _load_stream(String(AMBIENT_TRACKS.get(w_key, "")))
			if w_stream and not muted:
				player_weather.stream = w_stream
				player_weather.volume_db = -11.0
				if DisplayServer.get_name() != "headless":
					player_weather.play()

	# Differentiated subtle route music bed (R1 northern wreck tension vs peaceful sanctuary return)
	var m_key := "pecio_tension" if seg.route_id == "R1" else ("sanctuary_home" if seg.index_in_route == 0 else "")
	if m_key != current_music_key:
		current_music_key = m_key
		if m_key.is_empty():
			player_music.stop()
		else:
			var m_stream := _load_stream(String(MUSIC_TRACKS.get(m_key, "")))
			if m_stream and not muted:
				player_music.stream = m_stream
				player_music.volume_db = -20.0 if m_key == "pecio_tension" else -16.0
				if DisplayServer.get_name() != "headless":
					player_music.play()

func trigger_contemplative_silence(duration_s: float = 4.5) -> void:
	silence_timer = maxf(0.5, duration_s)

func play_thunder(strength: float = 1.0) -> void:
	var st := _load_sfx_with_fallback(["thunder_heavy", "thunder"])
	var vol := lerpf(-16.0, -7.5, clampf(strength, 0.2, 1.0))
	var pitch := randf_range(0.88, 1.06)
	_play_on_sfx_pool(st, vol, pitch)

func play_stinger(key: String, vol_db: float = -12.0) -> void:
	var st := _load_sfx_with_fallback([key])
	_play_on_sfx_pool(st, vol_db, 1.0)

func update_audio(dt: float, is_moving: bool, pace: int, seg: TravelSegment, weather: TravelWeather, clock: TravelClock, outbound_km: float = 5.0, direction: int = TravelTypes.Direction.OUTBOUND, boat_mode: bool = false) -> void:
	if muted:
		return

	# Contemplative silence dip envelope
	var silence_atten_db := 0.0
	if silence_timer > 0.0:
		silence_timer = maxf(0.0, silence_timer - dt)
		silence_atten_db = -18.0

	# Progressive Retiro Sanctuary recovery when returning home (outbound_km < 2.2)
	var target_home := clampf(1.0 - (outbound_km / 2.2), 0.0, 1.0) if direction == TravelTypes.Direction.RETURN else 0.0
	_homecoming_blend = lerpf(_homecoming_blend, target_home, clampf(dt * 1.5, 0.0, 1.0))
	if _homecoming_blend > 0.15 and current_music_key != "sanctuary_home":
		current_music_key = "sanctuary_home"
		var h_stream := _load_stream(String(MUSIC_TRACKS["sanctuary_home"]))
		if h_stream:
			player_music.stream = h_stream
			player_music.volume_db = -28.0
			if DisplayServer.get_name() != "headless":
				player_music.play()
	if player_music and player_music.playing:
		var base_m_db := lerpf(-26.0, -11.5, _homecoming_blend) if current_music_key == "sanctuary_home" else -20.0
		player_music.volume_db = base_m_db + silence_atten_db

	# Smooth dual-deck crossfade on primary ambient soundscape
	if _primary_xfade < 1.0:
		_primary_xfade = minf(1.0, _primary_xfade + dt / CROSSFADE_SECONDS)
	var incoming := player_primary_alt if _primary_use_alt else player_primary
	var outgoing := player_primary if _primary_use_alt else player_primary_alt
	if incoming:
		incoming.volume_db = lerpf(-36.0, _primary_target_db, _primary_xfade) + silence_atten_db
	if outgoing and outgoing.playing:
		outgoing.volume_db = lerpf(_primary_target_db, -42.0, _primary_xfade) + silence_atten_db
		if _primary_xfade >= 0.99:
			outgoing.stop()
	if player_secondary and player_secondary.playing:
		player_secondary.volume_db = -17.0 + silence_atten_db

	# Surface-accurate footsteps (gravel / stone / wood) & boat rowing oar/hull creaks
	if is_moving and seg != null:
		var cadence := 1.45 if boat_mode else (0.58 if pace == TravelTypes.TravelPace.SLOW else (0.34 if pace == TravelTypes.TravelPace.FAST else 0.45))
		step_timer -= dt
		if step_timer <= 0.0:
			step_timer = cadence
			if boat_mode:
				var bs := _load_sfx_with_fallback(["boat_creak", "ship_creak"])
				_play_on_sfx_pool(bs, -18.0, randf_range(0.92, 1.08))
			elif seg.id in ["P2.4", "P3.4"]:
				var ds := _load_sfx_with_fallback(["water_drips", "footstep_stone"])
				_play_on_sfx_pool(ds, -17.0, randf_range(0.94, 1.06))
			else:
				var surf := seg.footstep_surface
				var keys: Array[String] = ["footstep_gravel", "footstep_fallback"]
				if surf == "stone":
					keys = ["footstep_stone", "footstep_fallback"]
				elif surf == "wood":
					keys = ["footstep_wood", "footstep_fallback"]
				var fs := _load_sfx_with_fallback(keys)
				_play_on_sfx_pool(fs, -17.5, randf_range(0.92, 1.08))

func get_audio_state() -> Dictionary:
	return {
		"primary_key": current_ambient_key,
		"secondary_key": current_secondary_key,
		"weather_key": current_weather_key,
		"music_key": current_music_key,
		"silence_active": silence_timer > 0.0,
		"homecoming_blend": _homecoming_blend,
		"resolved_count": AMBIENT_TRACKS.size(),
	}
