class_name PleamarStructure
extends RefCounted

## Geometría canónica, cuadrícula táctica (55x41 casillas · 1 casilla = 1,5 m) y cotas verticales
## de Las Cuevas de Pleamar (Capítulo 2 de Los Dragones de la Isla de las Tempestades).
## Revisión Fase 1.3 (27/12/2026):
## - Detección de zonas 100 % hermética (cero saltos falsos a "exterior" en los 5 túneles ni bordes de cámara).
## - Clasificación por sala (b1..b6) para revelado progresivo sala por sala y corte selectivo solo frontal.
## - Pasarela costera NW continua sin muescas de agua contra el acantilado (439ddcc5).
## - Escaleras exteriores Oeste y Sureste ensanchadas y despejadas sin muros que encajonen al jugador (c3313b40).
## - Afloramientos rocosos naturales elevados en B6 sin aspecto recortado (ef406039).

const GRID_COLS: int = 55
const GRID_ROWS: int = 41
const TILE_METERS: float = 1.5
const COL_OFFSET: int = 27 # col 0..54 -> g_col -27..+27 -> x in [-40.5, +42.0]
const ROW_OFFSET: int = 20 # row 0..40 -> g_row -20..+20 -> z in [-30.0, +31.5]
const TOTAL_WIDTH_METERS: float = float(GRID_COLS) * TILE_METERS  # 82.5 m
const TOTAL_DEPTH_METERS: float = float(GRID_ROWS) * TILE_METERS  # 61.5 m

# Cotas verticales canónicas (metros):
const ELEV_SEABED_DEEP: float = -4.50
const ELEV_TIDE_LOW: float = 0.00
const ELEV_WALKWAY_SUBMERGED: float = 0.55
const ELEV_TIDE_HIGH: float = 3.00
const ELEV_CAVE_MAIN: float = 3.25
const ELEV_B2_LOWER_POND_BED: float = 1.75
const ELEV_B2_LOWER_POND_WATER: float = 3.10
const ELEV_B2_UPPER: float = 6.25
const ELEV_B2_UPPER_POND_BED: float = 4.85
const ELEV_B2_UPPER_POND_WATER: float = 6.12
const ELEV_B5_SANCTUARY: float = 3.55
const ELEV_B6_WEST_VENT: float = 3.75

# Alturas de techo canónicas sobre el suelo local:
const CEIL_HEIGHT_B1: float = 12.0       # B1: Túnel de entrada (12 m)
const CEIL_HEIGHT_B2: float = 15.0       # B2: Granja de hongos (15 m)
const CEIL_HEIGHT_CHAMBER: float = 6.0   # B3, B4, B5, B6 (6 m)
const CEIL_HEIGHT_TUNNEL: float = 4.5    # Túneles conectores (4,5 m)
const CLIFF_EXTERIOR_HEIGHT: float = 28.0

# Altura de corte arquitectónico limpio solo para el borde frontal sur inmediato de la sala activa
const CUTAWAY_RIM_HEIGHT_ABOVE_FLOOR: float = 1.55

const ROOM_IDS: Array[String] = ["b1", "b2", "b3", "b4", "b5", "b6"]

enum CellKind {
	ROCK_WALL = 0,
	OPEN_SEA = 1,
	SEA_STACK = 2,
	CLIFF_STAIR_W = 3,
	CLIFF_STAIR_E = 4,
	TIDAL_WALKWAY = 5,
	B1_CHANNEL = 6,
	B1_TO_B2_STAIR = 7,
	B2_LOWER_FLOOR = 8,
	B2_LOWER_POND = 9,
	B2_EAST_STAIR = 10,
	B2_UPPER_FLOOR = 11,
	B2_UPPER_POND = 12,
	B2_WATERFALL = 13,
	TUNNEL_FLOOR = 14,
	B3_FLOOR = 15,
	B4_FLOOR = 16,
	B5_FLOOR = 17,
	B6_FLOOR = 18,
	B6_BOULDER = 19,
}

const ZONES: Dictionary = {
	"exterior": {
		"id": "exterior",
		"room_id": "exterior",
		"name": "Costa Exterior y Boca de Pleamar",
		"ceiling_m": 0.0,
		"floor_y": ELEV_WALKWAY_SUBMERGED,
		"col_range": Vector2i(0, 36),
		"row_range": Vector2i(21, 40),
	},
	"b1": {
		"id": "b1",
		"room_id": "b1",
		"name": "B1 · Túnel de Entrada (Canal Navegable)",
		"ceiling_m": CEIL_HEIGHT_B1,
		"floor_y": ELEV_WALKWAY_SUBMERGED,
		"col_range": Vector2i(27, 45),
		"row_range": Vector2i(27, 37),
	},
	"b2_lower": {
		"id": "b2_lower",
		"room_id": "b2",
		"name": "B2 · Granja de Hongos (Nivel Inferior)",
		"ceiling_m": CEIL_HEIGHT_B2,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(38, 53),
		"row_range": Vector2i(19, 29),
	},
	"b2_upper": {
		"id": "b2_upper",
		"room_id": "b2",
		"name": "B2 · Granja de Hongos (Terraza Norte +3 m)",
		"ceiling_m": CEIL_HEIGHT_B2,
		"floor_y": ELEV_B2_UPPER,
		"col_range": Vector2i(40, 53),
		"row_range": Vector2i(12, 19),
	},
	"b3": {
		"id": "b3",
		"room_id": "b3",
		"name": "B3 · Despensa",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(22, 34),
		"row_range": Vector2i(19, 28),
	},
	"b4": {
		"id": "b4",
		"room_id": "b4",
		"name": "B4 · Cámara Circular",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(23, 35),
		"row_range": Vector2i(7, 16),
	},
	"b5": {
		"id": "b5",
		"room_id": "b5",
		"name": "B5 · Santuario de Sinensa",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_B5_SANCTUARY,
		"col_range": Vector2i(34, 43),
		"row_range": Vector2i(2, 7),
	},
	"b6": {
		"id": "b6",
		"room_id": "b6",
		"name": "B6 · Cueva del Cristal",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(3, 18),
		"row_range": Vector2i(7, 19),
	},
}

# Centros canónicos de sala en coordenadas de celda (para resolución sin huecos de túneles y fronteras)
const ROOM_CENTERS_CELL: Dictionary = {
	"b1": Vector2(36.0, 32.8),
	"b2": Vector2(45.2, 21.0),
	"b3": Vector2(28.2, 24.2),
	"b4": Vector2(29.2, 11.8),
	"b5": Vector2(39.2, 4.5),
	"b6": Vector2(11.2, 13.8),
}

# Conexiones de túnel entre salas (para revelar limpiamente ambos extremos al cruzar un pasaje)
const TUNNEL_BRIDGES: Array[Dictionary] = [
	{"id": "b1_b2", "a": "b1", "b": "b2", "center": Vector2(41.8, 28.4), "radius": 3.0},
	{"id": "b2_b3", "a": "b2", "b": "b3", "center": Vector2(36.2, 25.3), "radius": 3.2},
	{"id": "b3_b4", "a": "b3", "b": "b4", "center": Vector2(29.3, 18.2), "radius": 3.8},
	{"id": "b2_b4", "a": "b2", "b": "b4", "center": Vector2(37.2, 14.8), "radius": 3.4},
	{"id": "b4_b5", "a": "b4", "b": "b5", "center": Vector2(32.8, 5.6), "radius": 3.3},
	{"id": "b4_b6", "a": "b4", "b": "b6", "center": Vector2(20.8, 10.4), "radius": 3.4},
]

# Geometría canónica de la rampa rocosa con salto entre B1 y B2 (cd3723ea)
const B1_RAMP_LIP_Y: float = 1.92
const B1_RAMP_LAUNCH_CELL: Vector2 = Vector2(42.0, 28.45)
const B2_RAMP_LANDING_CELL: Vector2 = Vector2(42.0, 26.35)

# Afloramientos rocosos naturales de B6 con silueta completa estilizada (no tocones recortados · ef406039)
const B6_ROCK_CLUSTERS: Array[Dictionary] = [
	{"id": "B6_Rock_NW", "col": 11.2, "row": 11.8, "rx": 1.10, "rz": 1.00, "h": 3.35},
	{"id": "B6_Rock_MidE", "col": 14.6, "row": 13.6, "rx": 0.95, "rz": 0.90, "h": 2.95},
	{"id": "B6_Rock_SW", "col": 10.8, "row": 15.2, "rx": 1.02, "rz": 0.95, "h": 3.15},
	{"id": "B6_Rock_SE", "col": 15.2, "row": 16.8, "rx": 1.05, "rz": 0.92, "h": 3.05},
	{"id": "B6_PurpleCrystalPlinth", "col": 15.0, "row": 9.0, "rx": 1.85, "rz": 1.25, "h": 3.45},
	{"id": "B6_WestVentCleftFrameN", "col": 4.5, "row": 13.4, "rx": 1.25, "rz": 0.90, "h": 4.80},
	{"id": "B6_WestVentCleftFrameS", "col": 4.5, "row": 17.0, "rx": 1.25, "rz": 0.90, "h": 4.80},
]

const B4_CIRCLE_ALCOVES: Array[Vector2] = [
	Vector2(26.6, 8.5),
	Vector2(31.8, 8.5),
	Vector2(33.5, 11.5),
	Vector2(31.7, 14.5),
	Vector2(26.7, 14.5),
	Vector2(24.9, 11.5),
]

const EXTERIOR_SEA_STACKS: Array[Dictionary] = [
	{"id": "SeaStack_WestLarge", "col": 3.5, "row": 33.5, "rx": 2.6, "rz": 2.8, "h": 5.4},
	{"id": "SeaStack_SouthMid", "col": 14.2, "row": 38.6, "rx": 2.1, "rz": 1.8, "h": 3.8},
	{"id": "SeaStack_MouthReef", "col": 19.6, "row": 39.2, "rx": 1.4, "rz": 1.2, "h": 2.4},
]

const PORTAL_ARCHES: Array[Dictionary] = [
	{"id": "Arch_B1_Mouth_12m", "from_c": Vector2(26.2, 32.8), "to_c": Vector2(35.6, 38.8), "floor_y": ELEV_WALKWAY_SUBMERGED, "clear_h": CEIL_HEIGHT_B1, "crown_thick": 5.8, "depth_rows": 4, "exterior_vault": true, "owner_room": "b1"},
	{"id": "Arch_B1_MidVault_12m", "from_c": Vector2(31.0, 30.6), "to_c": Vector2(38.4, 36.6), "floor_y": ELEV_WALKWAY_SUBMERGED, "clear_h": 11.4, "crown_thick": 4.4, "depth_rows": 3, "exterior_vault": true, "owner_room": "b1"},
	{"id": "Arch_B1_InnerVault_12m", "from_c": Vector2(35.0, 28.6), "to_c": Vector2(41.8, 34.0), "floor_y": ELEV_WALKWAY_SUBMERGED, "clear_h": 10.6, "crown_thick": 3.4, "depth_rows": 3, "exterior_vault": true, "owner_room": "b1"},
	{"id": "Arch_B1_To_B2", "from_c": Vector2(38.2, 26.8), "to_c": Vector2(45.6, 30.8), "floor_y": ELEV_CAVE_MAIN, "clear_h": 8.6, "crown_thick": 2.6, "depth_rows": 3, "exterior_vault": true, "owner_room": "b1"},
	{"id": "Arch_Tunnel_B2_B3", "from_c": Vector2(36.0, 23.4), "to_c": Vector2(36.0, 27.2), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 1.8, "depth_rows": 2, "exterior_vault": false, "owner_room": "b3"},
	{"id": "Arch_Tunnel_B3_B4", "from_c": Vector2(27.2, 17.6), "to_c": Vector2(31.4, 17.6), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 1.8, "depth_rows": 2, "exterior_vault": false, "owner_room": "b4"},
	{"id": "Arch_Tunnel_B2_B4", "from_c": Vector2(35.4, 13.0), "to_c": Vector2(38.6, 15.6), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 1.8, "depth_rows": 2, "exterior_vault": false, "owner_room": "b4"},
	{"id": "Arch_Tunnel_B4_B5", "from_c": Vector2(31.6, 4.0), "to_c": Vector2(34.4, 6.8), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 1.8, "depth_rows": 2, "exterior_vault": false, "owner_room": "b5"},
	{"id": "Arch_Tunnel_B4_B6", "from_c": Vector2(20.6, 8.4), "to_c": Vector2(20.6, 12.2), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 1.8, "depth_rows": 2, "exterior_vault": false, "owner_room": "b6"},
]

static var _cached_grid: PackedInt32Array = PackedInt32Array()

static func clear_grid_cache() -> void:
	_cached_grid.clear()

static func cell_to_grid(col: int, row: int) -> Vector2i:
	return Vector2i(col - COL_OFFSET, row - ROW_OFFSET)

static func cell_to_world(col: float, row: float, y: float = 0.0) -> Vector3:
	var gx := (col - float(COL_OFFSET) + 0.5) * TILE_METERS
	var gz := (row - float(ROW_OFFSET) + 0.5) * TILE_METERS
	return Vector3(gx, y, gz)

static func world_to_cell(pos: Vector3) -> Vector2i:
	var col := floori(pos.x / TILE_METERS) + COL_OFFSET
	var row := floori(pos.z / TILE_METERS) + ROW_OFFSET
	return Vector2i(col, row)

static func get_map_bounds_xz() -> Rect2:
	return Rect2(
		-float(COL_OFFSET) * TILE_METERS - 14.0,
		-float(ROW_OFFSET) * TILE_METERS - 3.0,
		TOTAL_WIDTH_METERS + 17.0,
		TOTAL_DEPTH_METERS + 6.0
	)

static func _ellipse_dist(c: float, r: float, cc: float, rc: float, rx: float, rz: float) -> float:
	var dx := (c - cc) / maxf(0.01, rx)
	var dz := (r - rc) / maxf(0.01, rz)
	return sqrt(dx * dx + dz * dz)

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _polyline_dist(p: Vector2, pts: Array[Vector2]) -> float:
	var best := INF
	for i in range(pts.size() - 1):
		best = minf(best, _seg_dist(p, pts[i], pts[i + 1]))
	return best

static func ensure_grid() -> PackedInt32Array:
	if _cached_grid.size() == GRID_COLS * GRID_ROWS:
		return _cached_grid
	_cached_grid.resize(GRID_COLS * GRID_ROWS)
	_cached_grid.fill(CellKind.ROCK_WALL)

	var b1_channel_line: Array[Vector2] = [
		Vector2(25.5, 39.6),
		Vector2(29.6, 37.0),
		Vector2(33.8, 34.4),
		Vector2(37.8, 32.0),
		Vector2(41.2, 30.0),
	]
	var b1_north_walkway: Array[Vector2] = [
		Vector2(13.2, 30.2),
		Vector2(17.6, 32.8),
		Vector2(21.8, 34.8),
		Vector2(25.2, 35.4),
		Vector2(28.4, 34.9),
		Vector2(32.5, 32.3),
		Vector2(36.5, 29.9),
		Vector2(39.6, 28.2),
	]
	var b1_south_walkway: Array[Vector2] = [
		Vector2(34.6, 37.0),
		Vector2(35.4, 36.4),
		Vector2(39.0, 34.1),
		Vector2(42.5, 32.1),
		Vector2(44.2, 29.8),
	]
	# Escaleras naturales exteriores holgadas (radio >= 1,28 casillas -> ~3,8 m despejados sin estrangulamientos)
	var west_cliff_stair: Array[Vector2] = [
		Vector2(2.0, 22.6), Vector2(5.8, 25.0), Vector2(9.6, 27.6), Vector2(13.2, 30.2)
	]
	var east_cliff_stair: Array[Vector2] = [
		Vector2(46.2, 39.2), Vector2(42.4, 38.6), Vector2(38.8, 37.8), Vector2(35.2, 36.8)
	]
	var tunnel_b2_b3: Array[Vector2] = [Vector2(33.2, 25.2), Vector2(36.2, 25.4), Vector2(39.0, 25.2)]
	var tunnel_b3_b4: Array[Vector2] = [Vector2(29.2, 20.6), Vector2(29.4, 17.8), Vector2(29.4, 15.0)]
	var tunnel_b2_b4: Array[Vector2] = [Vector2(39.4, 18.2), Vector2(37.5, 15.2), Vector2(35.5, 12.8), Vector2(33.6, 11.8)]
	var tunnel_b4_b5: Array[Vector2] = [Vector2(29.8, 7.6), Vector2(32.5, 5.4), Vector2(35.6, 4.4)]
	var tunnel_b4_b6: Array[Vector2] = [Vector2(24.4, 10.4), Vector2(20.8, 10.2), Vector2(17.2, 10.8)]

	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var idx := r * GRID_COLS + c
			var p := Vector2(float(c) + 0.5, float(r) + 0.5)
			var kind := CellKind.ROCK_WALL

			# 1. Bahía marina exterior abierta (sin muescas ni paredes cerrando el lado marítimo de la escalera SE)
			var cliff_coast_r := 22.6 + clampf(float(c) * 0.49, 0.0, 12.8)
			if c >= 25 and c <= 35:
				cliff_coast_r = 35.4 + float(c - 25) * 0.14
			elif c > 35:
				cliff_coast_r = 39.2 + float(c - 35) * 0.12
			if float(r) > cliff_coast_r:
				kind = CellKind.OPEN_SEA
				for st in EXTERIOR_SEA_STACKS:
					if _ellipse_dist(p.x, p.y, float(st["col"]), float(st["row"]), float(st["rx"]), float(st["rz"])) <= 1.0:
						kind = CellKind.SEA_STACK
						break

			# 2. Cámaras interiores principales (B2, B3, B4, B5, B6)
			if _ellipse_dist(p.x, p.y, 11.2, 13.8, 7.8, 5.6) <= 1.0 or _ellipse_dist(p.x, p.y, 6.2, 15.2, 3.6, 3.4) <= 1.0:
				kind = CellKind.B6_FLOOR
			if _ellipse_dist(p.x, p.y, 29.2, 11.8, 5.8, 4.8) <= 1.0:
				kind = CellKind.B4_FLOOR
			if _ellipse_dist(p.x, p.y, 39.2, 4.5, 4.4, 2.4) <= 1.0:
				kind = CellKind.B5_FLOOR
			if _ellipse_dist(p.x, p.y, 28.2, 24.2, 5.4, 4.3) <= 1.0 or _ellipse_dist(p.x, p.y, 25.4, 26.2, 2.8, 2.4) <= 1.0:
				kind = CellKind.B3_FLOOR
			if _ellipse_dist(p.x, p.y, 45.2, 22.8, 7.2, 6.4) <= 1.0:
				kind = CellKind.B2_LOWER_FLOOR
			if _ellipse_dist(p.x, p.y, 45.4, 16.0, 5.6, 3.6) <= 1.0:
				kind = CellKind.B2_UPPER_FLOOR

			# 3. Túneles conectores de 4,5 m (con margen generoso para paso fluido)
			if kind == CellKind.ROCK_WALL:
				if _polyline_dist(p, tunnel_b2_b3) <= 1.48:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b3_b4) <= 1.48:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b2_b4) <= 1.44:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b4_b5) <= 1.44:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b4_b6) <= 1.48:
					kind = CellKind.TUNNEL_FLOOR

			# 4. Hidrología y escalera oriental de B2 (+3 m)
			if kind == CellKind.B2_UPPER_FLOOR:
				if _ellipse_dist(p.x, p.y, 45.4, 16.4, 2.7, 1.7) <= 1.0:
					kind = CellKind.B2_UPPER_POND
			if (kind == CellKind.B2_UPPER_FLOOR or kind == CellKind.B2_LOWER_FLOOR) and c >= 44 and c <= 47 and r == 19:
				kind = CellKind.B2_WATERFALL
			if kind == CellKind.B2_LOWER_FLOOR:
				if _ellipse_dist(p.x, p.y, 45.2, 23.4, 3.1, 2.5) <= 1.0 and not (c >= 49):
					kind = CellKind.B2_LOWER_POND
			if c >= 49 and c <= 51 and r >= 18 and r <= 25 and _ellipse_dist(p.x, p.y, 45.2, 21.2, 7.3, 7.4) <= 1.04:
				kind = CellKind.B2_EAST_STAIR

			# 5. B1: Canal diagonal AMPLIO (5,8 m agua libre) + pasarelas laterales de 1,5 m enrasadas
			var ch_dist := _polyline_dist(p, b1_channel_line)
			if ch_dist <= 1.92:
				kind = CellKind.B1_CHANNEL
			if kind in [CellKind.ROCK_WALL, CellKind.OPEN_SEA]:
				if _polyline_dist(p, b1_north_walkway) <= 0.94 and ch_dist >= 1.88:
					kind = CellKind.TIDAL_WALKWAY
				elif _polyline_dist(p, b1_south_walkway) <= 0.94 and ch_dist >= 1.88:
					kind = CellKind.TIDAL_WALKWAY

			if c >= 39 and c <= 45 and r >= 27 and r <= 30:
				var stair_dist := _ellipse_dist(p.x, p.y, 42.0, 28.6, 3.2, 1.45)
				if stair_dist <= 1.0 and ch_dist >= 1.25:
					kind = CellKind.B1_TO_B2_STAIR

			# Escaleras naturales exteriores amplias y despejadas (radio 1,30 casillas -> sin encajonamiento · c3313b40)
			if _polyline_dist(p, west_cliff_stair) <= 1.28:
				kind = CellKind.CLIFF_STAIR_W
			elif _polyline_dist(p, east_cliff_stair) <= 1.32 and ch_dist >= 1.88:
				kind = CellKind.CLIFF_STAIR_E

			# 6. Rocas interiores de B6
			if kind == CellKind.B6_FLOOR:
				for rk in B6_ROCK_CLUSTERS:
					var rdist := _ellipse_dist(p.x, p.y, float(rk["col"]), float(rk["row"]), float(rk["rx"]) * 0.72, float(rk["rz"]) * 0.72)
					if rdist <= 1.0:
						kind = CellKind.B6_BOULDER
						break

			_cached_grid[idx] = kind

	# 7. Pasada de sellado costero NW (439ddcc5): eliminar cualquier charco/muesca cuadrada de OPEN_SEA
	#    atrapada entre el acantilado ROCK_WALL y la pasarela costera TIDAL_WALKWAY / CLIFF_STAIR_W.
	for _pass in range(2):
		for r in range(28, 37):
			for c in range(11, 28):
				var idx := r * GRID_COLS + c
				if _cached_grid[idx] != CellKind.OPEN_SEA:
					continue
				var n_rock := (r > 0 and _cached_grid[(r - 1) * GRID_COLS + c] == CellKind.ROCK_WALL)
				var s_walk := (r + 1 < GRID_ROWS and _cached_grid[(r + 1) * GRID_COLS + c] in [CellKind.TIDAL_WALKWAY, CellKind.CLIFF_STAIR_W])
				var w_walk := (c > 0 and _cached_grid[r * GRID_COLS + (c - 1)] in [CellKind.TIDAL_WALKWAY, CellKind.CLIFF_STAIR_W])
				var e_walk := (c + 1 < GRID_COLS and _cached_grid[r * GRID_COLS + (c + 1)] in [CellKind.TIDAL_WALKWAY, CellKind.CLIFF_STAIR_W])
				var w_rock := (c > 0 and _cached_grid[r * GRID_COLS + (c - 1)] == CellKind.ROCK_WALL)
				var e_rock := (c + 1 < GRID_COLS and _cached_grid[r * GRID_COLS + (c + 1)] == CellKind.ROCK_WALL)
				if (n_rock and (s_walk or w_walk or e_walk)) or (s_walk and (w_rock or e_rock)) or (w_walk and e_walk):
					_cached_grid[idx] = CellKind.TIDAL_WALKWAY

	return _cached_grid

static func get_cell_kind(col: int, row: int) -> int:
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		# Toda el agua exterior al sur de la línea costera (incluyendo col >= 37 cuando row >= GRID_ROWS) es mar abierto, nunca ROCK_WALL (c4a4a894)
		if row >= GRID_ROWS:
			return CellKind.OPEN_SEA
		if col < 0 and row >= 23:
			return CellKind.OPEN_SEA
		if row >= 26 and col <= 36:
			return CellKind.OPEN_SEA
		return CellKind.ROCK_WALL
	var g := ensure_grid()
	return g[row * GRID_COLS + col]

static func get_floor_height_at_cell(col: int, row: int) -> float:
	var kind := get_cell_kind(col, row)
	match kind:
		CellKind.OPEN_SEA, CellKind.B1_CHANNEL:
			return ELEV_SEABED_DEEP
		CellKind.SEA_STACK:
			return 2.8
		CellKind.TIDAL_WALKWAY:
			return ELEV_WALKWAY_SUBMERGED
		CellKind.CLIFF_STAIR_W:
			var tw := clampf((13.2 - float(col)) / 11.2, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, 9.8, tw)
		CellKind.CLIFF_STAIR_E:
			var te := clampf((float(col) - 35.2) / 11.0, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, 8.6, te)
		CellKind.B1_TO_B2_STAIR:
			var tb := clampf((29.8 - float(row)) / 2.6, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, ELEV_CAVE_MAIN, tb)
		CellKind.B2_LOWER_POND:
			return ELEV_B2_LOWER_POND_BED
		CellKind.B2_EAST_STAIR:
			var ts := clampf((25.0 - float(row)) / 7.0, 0.0, 1.0)
			return lerpf(ELEV_CAVE_MAIN, ELEV_B2_UPPER, ts)
		CellKind.B2_UPPER_FLOOR:
			return ELEV_B2_UPPER
		CellKind.B2_UPPER_POND:
			return ELEV_B2_UPPER_POND_BED
		CellKind.B2_WATERFALL:
			return lerpf(ELEV_B2_LOWER_POND_BED, ELEV_B2_UPPER_POND_BED, 0.5)
		CellKind.B5_FLOOR:
			return ELEV_B5_SANCTUARY
		CellKind.B6_FLOOR:
			var t6 := clampf((12.0 - float(col)) / 8.0, 0.0, 1.0)
			return lerpf(ELEV_CAVE_MAIN, ELEV_B6_WEST_VENT, t6)
		CellKind.TUNNEL_FLOOR:
			if row <= 6 and col >= 32:
				var t5 := clampf((7.0 - float(row)) / 3.0, 0.0, 1.0)
				return lerpf(ELEV_CAVE_MAIN, ELEV_B5_SANCTUARY, t5)
			return ELEV_CAVE_MAIN
		CellKind.B2_LOWER_FLOOR, CellKind.B3_FLOOR, CellKind.B4_FLOOR:
			return ELEV_CAVE_MAIN
		CellKind.B6_BOULDER:
			return ELEV_CAVE_MAIN + 3.10
		_:
			return ELEV_CAVE_MAIN + 6.0

static func is_walkable_cell_for_tide(col: int, row: int, is_high_tide: bool) -> bool:
	var kind := get_cell_kind(col, row)
	match kind:
		CellKind.B2_LOWER_FLOOR, CellKind.B2_UPPER_FLOOR, CellKind.B2_EAST_STAIR, \
		CellKind.TUNNEL_FLOOR, CellKind.B3_FLOOR, CellKind.B4_FLOOR, CellKind.B5_FLOOR, \
		CellKind.B6_FLOOR, CellKind.CLIFF_STAIR_W, CellKind.CLIFF_STAIR_E:
			return true
		CellKind.TIDAL_WALKWAY:
			return not is_high_tide
		CellKind.B1_TO_B2_STAIR:
			return (not is_high_tide) or (row <= 28)
		_:
			return false

static func is_interior_cave_cell(col: int, row: int) -> bool:
	var kind := get_cell_kind(col, row)
	if kind in [
		CellKind.B1_TO_B2_STAIR,
		CellKind.B2_LOWER_FLOOR, CellKind.B2_LOWER_POND, CellKind.B2_EAST_STAIR,
		CellKind.B2_UPPER_FLOOR, CellKind.B2_UPPER_POND, CellKind.B2_WATERFALL,
		CellKind.TUNNEL_FLOOR, CellKind.B3_FLOOR, CellKind.B4_FLOOR,
		CellKind.B5_FLOOR, CellKind.B6_FLOOR, CellKind.B6_BOULDER,
	]:
		return true
	var mouth_side := (float(col) - 27.5) * 0.82 - (float(row) - 33.4) * 0.92
	if kind in [CellKind.B1_CHANNEL, CellKind.TIDAL_WALKWAY] and mouth_side > 1.8 and col >= 30 and row <= 36:
		return true
	return false

static func get_ceiling_height_for_cell(col: int, row: int) -> float:
	var kind := get_cell_kind(col, row)
	match kind:
		CellKind.B1_CHANNEL, CellKind.B1_TO_B2_STAIR:
			return CEIL_HEIGHT_B1
		CellKind.TIDAL_WALKWAY:
			return CEIL_HEIGHT_B1 if col >= 28 else 0.0
		CellKind.B2_LOWER_FLOOR, CellKind.B2_LOWER_POND, CellKind.B2_EAST_STAIR, \
		CellKind.B2_UPPER_FLOOR, CellKind.B2_UPPER_POND, CellKind.B2_WATERFALL:
			return CEIL_HEIGHT_B2
		CellKind.TUNNEL_FLOOR:
			return CEIL_HEIGHT_TUNNEL
		CellKind.B3_FLOOR, CellKind.B4_FLOOR, CellKind.B5_FLOOR, CellKind.B6_FLOOR, CellKind.B6_BOULDER:
			return CEIL_HEIGHT_CHAMBER
		_:
			return 0.0

static func get_room_id_for_cell(col: int, row: int) -> String:
	var kind := get_cell_kind(col, row)
	match kind:
		CellKind.B5_FLOOR:
			return "b5"
		CellKind.B6_FLOOR, CellKind.B6_BOULDER:
			return "b6"
		CellKind.B4_FLOOR:
			return "b4"
		CellKind.B3_FLOOR:
			return "b3"
		CellKind.B2_LOWER_FLOOR, CellKind.B2_LOWER_POND, CellKind.B2_EAST_STAIR, \
		CellKind.B2_UPPER_FLOOR, CellKind.B2_UPPER_POND, CellKind.B2_WATERFALL:
			return "b2"
		CellKind.B1_TO_B2_STAIR:
			return "b1" if row >= 29 else "b2"
		CellKind.TUNNEL_FLOOR:
			return _nearest_interior_chamber(float(col) + 0.5, float(row) + 0.5)
		CellKind.B1_CHANNEL, CellKind.TIDAL_WALKWAY:
			var mouth_side := (float(col) - 27.5) * 0.82 - (float(row) - 33.4) * 0.92
			if mouth_side > 1.8 and col >= 30 and row <= 36:
				return "b1"
			return "exterior"
		_:
			return "exterior"

static func _nearest_interior_chamber(c: float, r: float) -> String:
	var p := Vector2(c, r)
	var best_id := "b4"
	var best_d := INF
	for rid: String in ["b2", "b3", "b4", "b5", "b6"]:
		var d := p.distance_to(ROOM_CENTERS_CELL[rid])
		if d < best_d:
			best_d = d
			best_id = rid
	return best_id

static func get_room_id_for_zone(zone_id: String) -> String:
	if zone_id in ["b2_lower", "b2_upper", "b2"]:
		return "b2"
	if zone_id in ROOM_IDS:
		return zone_id
	return "exterior"

## Detección hermética de zona (a9b9bed5): jamás devuelve "exterior" dentro de ningún túnel
## ni rozando muros interiores de las cámaras B1–B6.
static func get_zone_at(world_pos: Vector3) -> Dictionary:
	var cell := world_to_cell(world_pos)
	var c := cell.x
	var r := cell.y
	var kind := get_cell_kind(c, r)

	match kind:
		CellKind.B5_FLOOR:
			return ZONES["b5"]
		CellKind.B6_FLOOR, CellKind.B6_BOULDER:
			return ZONES["b6"]
		CellKind.B4_FLOOR:
			return ZONES["b4"]
		CellKind.B3_FLOOR:
			return ZONES["b3"]
		CellKind.B2_UPPER_FLOOR, CellKind.B2_UPPER_POND:
			return ZONES["b2_upper"]
		CellKind.B2_LOWER_FLOOR, CellKind.B2_LOWER_POND, CellKind.B2_EAST_STAIR, CellKind.B2_WATERFALL:
			return ZONES["b2_upper"] if world_pos.y >= 4.9 else ZONES["b2_lower"]
		CellKind.B1_TO_B2_STAIR:
			return ZONES["b2_lower"] if world_pos.y >= 2.25 else ZONES["b1"]
		CellKind.TUNNEL_FLOOR:
			var nr := _nearest_interior_chamber(float(c) + 0.5, float(r) + 0.5)
			return ZONES["b2_lower"] if nr == "b2" else ZONES[nr]
		CellKind.B1_CHANNEL, CellKind.TIDAL_WALKWAY:
			var mouth_side := (float(c) - 27.5) * 0.82 - (float(r) - 33.4) * 0.92
			if mouth_side > 1.8 and c >= 30 and c <= 46 and r >= 27 and r <= 36:
				return ZONES["b1"]
			return ZONES["exterior"]
		CellKind.ROCK_WALL:
			# Si el token o el foco roza un muro interior (r <= 31), heredar la sala interior adyacente
			if r <= 31 and c >= 2 and c <= 53:
				for dr in range(-1, 2):
					for dc in range(-1, 2):
						if dc == 0 and dr == 0:
							continue
						var adj_room := get_room_id_for_cell(c + dc, r + dr)
						if adj_room != "exterior":
							if adj_room == "b2":
								return ZONES["b2_upper"] if world_pos.y >= 4.9 else ZONES["b2_lower"]
							return ZONES[adj_room]
			return ZONES["exterior"]
		_:
			return ZONES["exterior"]

## Devuelve la lista de salas que deben revelarse al estar en world_pos (revelado sala por sala · 60b44b5e).
## - En exterior: [] (todas las salas interiores permanecen cerradas bajo roca volcánica).
## - Dentro de una sala: solo esa sala activa; al cruzar un túnel/umbral, abre suavemente los dos lados del paso.
static func get_revealed_rooms_for_pos(world_pos: Vector3) -> Array[String]:
	var z := get_zone_at(world_pos)
	var main_room := get_room_id_for_zone(str(z.get("id", "exterior")))
	if main_room == "exterior":
		return []
	var revealed: Array[String] = [main_room]
	var cell := world_to_cell(world_pos)
	var p := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	var kind := get_cell_kind(cell.x, cell.y)
	for br in TUNNEL_BRIDGES:
		var dist := p.distance_to(br["center"])
		var rad := float(br["radius"]) if kind == CellKind.TUNNEL_FLOOR or kind == CellKind.B1_TO_B2_STAIR else (float(br["radius"]) * 0.72)
		if dist <= rad:
			var a := str(br["a"])
			var b := str(br["b"])
			if a == main_room and not revealed.has(b):
				revealed.append(b)
			elif b == main_room and not revealed.has(a):
				revealed.append(a)
	return revealed

static func is_zone_inside_cave(zone_id: String) -> bool:
	return zone_id in ["b1", "b2", "b2_lower", "b2_upper", "b3", "b4", "b5", "b6"]

static func get_camera_presets() -> Dictionary:
	return {
		"overview": {
			"label": "Vista General",
			"target": cell_to_world(27.5, 20.5, ELEV_CAVE_MAIN),
			"distance": 66.0,
			"pitch": 25.0,
			"yaw": 0.0,
			"interior_perspective": false,
		},
		"exterior": {
			"label": "Exterior y Boca Diagonal B1",
			"target": cell_to_world(29.8, 36.0, 3.0),
			"distance": 36.5,
			"pitch": 19.5,
			"yaw": -16.0,
			"interior_perspective": false,
		},
		"b1": {
			"label": "B1 · Túnel de Entrada (Canal Barco/Pulpo)",
			"target": cell_to_world(35.6, 33.2, 1.0),
			"distance": 22.5,
			"pitch": 40.0,
			"yaw": -24.0,
			"interior_perspective": true,
		},
		"b2": {
			"label": "B2 · Granja de Hongos (2 Niveles)",
			"target": cell_to_world(45.2, 21.0, 4.2),
			"distance": 23.0,
			"pitch": 44.0,
			"yaw": 0.0,
			"interior_perspective": true,
		},
		"b3": {
			"label": "B3 · Despensa",
			"target": cell_to_world(28.2, 24.2, ELEV_CAVE_MAIN),
			"distance": 18.0,
			"pitch": 46.0,
			"yaw": 0.0,
			"interior_perspective": true,
		},
		"b4": {
			"label": "B4 · Cámara Circular",
			"target": cell_to_world(29.2, 11.7, ELEV_CAVE_MAIN),
			"distance": 21.6,
			"pitch": 50.0,
			"yaw": 0.0,
			"interior_perspective": true,
		},
		"b5": {
			"label": "B5 · Santuario de Sinensa",
			"target": cell_to_world(39.0, 4.6, ELEV_B5_SANCTUARY),
			"distance": 16.0,
			"pitch": 45.0,
			"yaw": 0.0,
			"interior_perspective": true,
		},
		"b6": {
			"label": "B6 · Cueva del Cristal",
			"target": cell_to_world(11.4, 13.8, ELEV_CAVE_MAIN),
			"distance": 20.5,
			"pitch": 45.0,
			"yaw": 8.0,
			"interior_perspective": true,
		},
	}
