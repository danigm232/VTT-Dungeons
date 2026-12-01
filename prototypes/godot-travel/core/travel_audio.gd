class_name TravelAudio
extends Node
## Integrated travel audio engine reusing authentic Dungeons Stormwreck assets:
## crossfades ambient loops per biome/time/weather, plays step/oar cues,
## creates deliberate contemplative silence pauses, and warms homecoming themes.

const AMBIENT_TRACKS := {
	"forest": "ambience/stormwreck-loop-forest.mp3",
	"forest_night": "ambience/stormwreck-loop-forest-night.mp3",
	"cliff_wind": "ambience/stormwreck-loop-cliff-wind.ogg",
	"river": "ambience/stormwreck-loop-forest-river-01.mp3",
	"boat_waves": "ambience/stormwreck-loop-boat-waves.mp3",
	"rain": "ambience/stormwreck-loop-rain.mp3",
	"storm": "ambience/stormwreck-loop-storm.ogg",
	"sanctuary": "ambience/stormwreck-loop-sanctuary.mp3",
	"ocean": "sfx/ambient-ocean.wav",
	"ship_creak": "sfx/sfx-ship-creak.ogg",
	"tempest": "ambience/stormwreck-loop-thunder.ogg",
}

const SFX_CLIPS := {
	"footstep_wood": "sfx/sfx-footstep-wood.ogg",
	"ship_creak": "sfx/sfx-ship-creak.ogg",
	"water_drips": "sfx/sfx-water-drips.wav",
	"thunder": "distant-thunder.wav",
}

var player_primary: AudioStreamPlayer
var player_weather: AudioStreamPlayer
var player_sfx: AudioStreamPlayer

var current_ambient_key: String = ""
var current_weather_key: String = ""
var silence_timer: float = 0.0
var step_timer: float = 0.0
var muted: bool = false
var stream_cache: Dictionary = {}

func _ready() -> void:
	player_primary = AudioStreamPlayer.new()
	player_primary.name = "TravelAmbiencePrimary"
	add_child(player_primary)

	player_weather = AudioStreamPlayer.new()
	player_weather.name = "TravelWeatherOverlay"
	add_child(player_weather)

	player_sfx = AudioStreamPlayer.new()
	player_sfx.name = "TravelSFX"
	add_child(player_sfx)

func _load_stream(rel: String) -> AudioStream:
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
			stream = AudioStreamMP3.load_from_file(abs)
		elif low.ends_with(".ogg"):
			stream = AudioStreamOggVorbis.load_from_file(abs)
		elif low.ends_with(".wav"):
			stream = AudioStreamWAV.load_from_file(abs)
	elif TravelResourceResolver.is_unified_table() and ResourceLoader.exists(path):
		var loaded = ResourceLoader.load(path)
		if loaded is AudioStream:
			stream = loaded
	if stream != null:
		stream_cache[rel] = stream
	return stream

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
			player_primary.stream = stream
			player_primary.volume_db = -8.0
			if DisplayServer.get_name() != "headless":
				player_primary.play()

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
				player_weather.volume_db = -10.0
				if DisplayServer.get_name() != "headless":
					player_weather.play()

func trigger_contemplative_silence(duration_s: float = 4.5) -> void:
	silence_timer = duration_s
	if player_primary:
		player_primary.volume_db = -26.0

func update_audio(dt: float, is_moving: bool, pace: int, seg: TravelSegment, weather: TravelWeather, clock: TravelClock) -> void:
	if muted:
		return
	if silence_timer > 0.0:
		silence_timer -= dt
		if silence_timer <= 0.0 and player_primary:
			player_primary.volume_db = -8.0
	if is_moving and seg != null:
		var cadence := 0.55 if pace == TravelTypes.TravelPace.SLOW else (0.32 if pace == TravelTypes.TravelPace.FAST else 0.44)
		step_timer -= dt
		if step_timer <= 0.0:
			step_timer = cadence
			var clip_key := "water_drips" if seg.id in ["P2.4", "P3.4"] else ("footstep_wood" if seg.footstep_surface == "wood" else "")
			if not clip_key.is_empty() and DisplayServer.get_name() != "headless":
				var s := _load_stream(String(SFX_CLIPS[clip_key]))
				if s:
					player_sfx.stream = s
					player_sfx.volume_db = -16.0
					player_sfx.play()
	if weather.storm_flash > 0.85 and DisplayServer.get_name() != "headless":
		var ts := _load_stream(String(SFX_CLIPS["thunder"]))
		if ts:
			player_sfx.stream = ts
			player_sfx.volume_db = -12.0
			player_sfx.play()

func get_audio_state() -> Dictionary:
	return {
		"primary_key": current_ambient_key,
		"weather_key": current_weather_key,
		"silence_active": silence_timer > 0.0,
		"resolved_count": AMBIENT_TRACKS.size(),
	}
