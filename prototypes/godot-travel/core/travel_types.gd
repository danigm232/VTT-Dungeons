class_name TravelTypes
extends RefCounted
## Canon constants, enumerations, and conversion helpers for Dungeons Travel System 2D V2.

const TIME_COMPRESSION_RATIO := 30.0 ## 1 game minute = 2 real seconds (60s / 30)
const REAL_SECONDS_PER_GAME_MINUTE := 2.0
const BOAT_BASE_SPEED_KMH := 2.25 ## 7.5 km / 200 min = 2.25 km/h; 4.0 km / 100 min ~= 2.4 km/h
const FORCED_MARCH_SAFE_HOURS := 8.0
const SHORT_REST_MINUTES := 60.0
const LONG_REST_MINUTES := 480.0
const ELF_TRANCE_MINUTES := 240.0
const TIDE_WARNING_LEAD_MINUTES := 45.0
const TIDE_PERIOD_HOURS := 6.0 ## Canon Stormwreck table p.17: 0-6 low, 6-12 high, 12-18 low, 18-24 high

const DELIVERY_1_ROUTES := ["P1", "P2", "P3", "R1"]
const DELIVERY_2_STUB_ROUTES := ["O1", "O2", "O3", "G1"]

const ROWBOAT_SINGLETON_ID := "retiro_rowboat_01"
const SHARED_HOT_SPRINGS_ID := "loc_hot_springs"

const PECIO_NARRATIVE_STATES := [
	"undiscovered",
	"discovered_intact",
	"c1_shrouds_boarded",
	"c9_hull_breached",
	"harpy_returned",
	"talisman_recovered",
	"curse_broken_mist",
	"vanished_forever",
]

const OFFICIAL_ENCOUNTERS := [
	"enc_hot_springs_stir",
	"enc_renegade_kobolds",
	"enc_owlbear_skirmish",
]

const CINEMATICS := [
	"cin_retiro_departure",
	"cin_cliffs_vista",
	"cin_hot_springs_steam",
	"cin_tide_surge",
	"cin_pleamar_cliff_descent",
	"cin_pleamar_b1_approach",
	"cin_dragon_bones",
	"cin_compass_rose_reveal",
	"cin_curse_mist",
	"cin_retiro_night_return",
]

enum Direction {
	OUTBOUND, ## From origin (e.g. Retiro) to destination (Pleamar / Pecio)
	RETURN,   ## From destination back to origin (reversed segments, no horizontal flip of landmarks)
}

enum TransportMode {
	FOOT,
	BOAT,
}

enum TravelPace {
	SLOW,
	NORMAL,
	FAST,
}

enum TideLevel {
	LOW,
	RISING,
	HIGH,
	FALLING,
}

enum DayPhase {
	DAWN,
	MORNING,
	NOON,
	AFTERNOON,
	SUNSET,
	DUSK,
	NIGHT,
}

enum WeatherKind {
	CLEAR,
	BREEZE,
	OVERCAST,
	MIST,
	RAIN,
	STORM,
}

enum LightLevel {
	BRIGHT,
	DIM,
	DARK,
}

enum PartyActivity {
	WATCH,
	NAVIGATE,
	FORAGE,
	STEALTH,
	MAP,
	ROW,
	LOOKOUT,
}

enum DiceMode {
	DIGITAL_SEEDED,
	PHYSICAL_MANUAL,
}

static func direction_to_string(dir: int) -> String:
	return "return" if dir == Direction.RETURN else "outbound"

static func direction_from_string(s: String) -> int:
	return Direction.RETURN if s.to_lower() in ["return", "back", "vuelta"] else Direction.OUTBOUND

static func pace_to_string(pace: int) -> String:
	match pace:
		TravelPace.SLOW:
			return "slow"
		TravelPace.FAST:
			return "fast"
		_:
			return "normal"

static func pace_from_string(s: String) -> int:
	match s.to_lower():
		"slow", "lento":
			return TravelPace.SLOW
		"fast", "rapido", "rápido":
			return TravelPace.FAST
		_:
			return TravelPace.NORMAL

static func pace_speed_multiplier(pace: int) -> float:
	match pace:
		TravelPace.SLOW:
			return 0.67
		TravelPace.FAST:
			return 1.33
		_:
			return 1.0

static func pace_passive_perception_modifier(pace: int) -> int:
	return -5 if pace == TravelPace.FAST else 0

static func weather_speed_multiplier(weather: int, transport: int) -> float:
	match weather:
		WeatherKind.STORM:
			return 0.55 if transport == TransportMode.BOAT else 0.72
		WeatherKind.RAIN:
			return 0.80 if transport == TransportMode.BOAT else 0.88
		WeatherKind.MIST:
			return 0.85
		WeatherKind.BREEZE:
			return 1.05 if transport == TransportMode.BOAT else 1.0
		_:
			return 1.0

static func weather_to_string(weather: int) -> String:
	match weather:
		WeatherKind.BREEZE:
			return "breeze"
		WeatherKind.OVERCAST:
			return "overcast"
		WeatherKind.MIST:
			return "mist"
		WeatherKind.RAIN:
			return "rain"
		WeatherKind.STORM:
			return "storm"
		_:
			return "clear"

static func weather_from_string(s: String) -> int:
	match s.to_lower():
		"breeze", "wind", "brisa", "viento":
			return WeatherKind.BREEZE
		"overcast", "cloudy", "nublado":
			return WeatherKind.OVERCAST
		"mist", "fog", "bruma", "niebla":
			return WeatherKind.MIST
		"rain", "lluvia":
			return WeatherKind.RAIN
		"storm", "tempest", "tormenta":
			return WeatherKind.STORM
		_:
			return WeatherKind.CLEAR

static func day_phase_to_env_time(phase: int) -> String:
	match phase:
		DayPhase.DAWN, DayPhase.SUNSET, DayPhase.DUSK:
			return "dusk"
		DayPhase.NIGHT:
			return "night"
		_:
			return "day"
