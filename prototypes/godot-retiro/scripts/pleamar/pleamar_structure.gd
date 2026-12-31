class_name PleamarStructure
extends RefCounted

## Geometría canónica, cuadrícula táctica (55x41 casillas · 1 casilla = 1,5 m) y cotas verticales
## de Las Cuevas de Pleamar (Capítulo 2 de Los Dragones de la Isla de las Tempestades).
## Coordenadas alineadas exactamente con WalkableGrid.square(g_col, g_row):
##   g_col = col - COL_OFFSET, g_row = row - ROW_OFFSET
##   x_min = g_col * 1.5, z_min = g_row * 1.5, centro = ((g_col + 0.5)*1.5, y, (g_row + 0.5)*1.5).

const GRID_COLS: int = 55
const GRID_ROWS: int = 41
const TILE_METERS: float = 1.5
const COL_OFFSET: int = 27 # col 0..54 -> g_col -27..+27 -> x in [-40.5, +42.0]
const ROW_OFFSET: int = 20 # row 0..40 -> g_row -20..+20 -> z in [-30.0, +31.5]
const TOTAL_WIDTH_METERS: float = float(GRID_COLS) * TILE_METERS  # 82.5 m
const TOTAL_DEPTH_METERS: float = float(GRID_ROWS) * TILE_METERS  # 61.5 m

# Cotas verticales canónicas (metros):
# - Bajamar = 0.00 m -> profundidad canal central B1 = 4.50 m (lecho a -4.50 m); descubre pasarelas (+0.55 m).
# - Pleamar = +3.00 m (+3.0 m exacta) -> profundidad canal B1 = 7.50 m y 2.45 m sobre pasarelas laterales.
# - Suelo principal cavernas (B2 baja, B3, B4, túneles) = +3.25 m (justo sobre la cota máxima de Pleamar).
# - Terraza norte superior de B2 (+3.0 m) = +6.25 m, conectada por escalera oriental de basalto.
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
const CLIFF_EXTERIOR_HEIGHT: float = 34.0 # Acantilado costero exterior de columnas de basalto

# Tipos de celda en el mapa maestro 55x41
enum CellKind {
	ROCK_WALL = 0,       # Macizo de columnas hexagonales de basalto (escalable en bordes de cámara)
	OPEN_SEA = 1,        # Mar abierto exterior (bahía suroeste / sur)
	SEA_STACK = 2,       # Farallón / escollo basáltico exterior
	CLIFF_STAIR_W = 3,   # Escalera natural exterior oeste en el acantilado
	CLIFF_STAIR_E = 4,   # Escalera natural exterior sureste en el acantilado
	TIDAL_WALKWAY = 5,   # Pasarela hundida de basalto (1,5 m ancho; seca en Bajamar, inundada en Pleamar)
	B1_CHANNEL = 6,      # Canal marino profundo de B1 (-4,5 m suelo; 4,5 m Bajamar / 7,5 m Pleamar)
	B1_TO_B2_STAIR = 7,  # Escalera natural de basalto B1 (+0,55 m) -> B2 (+3,25 m)
	B2_LOWER_FLOOR = 8,  # Suelo inferior de B2 Granja de hongos (+3,25 m)
	B2_LOWER_POND = 9,   # Estanque inferior de B2 (profundidad <= 1,5 m)
	B2_EAST_STAIR = 10,  # Escalera oriental de columnas de basalto (+3,25 m -> +6,25 m)
	B2_UPPER_FLOOR = 11, # Nivel superior norte de B2 (+6,25 m, +3 m sobre nivel inferior)
	B2_UPPER_POND = 12,  # Estanque superior de B2 (+6,12 m agua, profundidad <= 1,5 m)
	B2_WATERFALL = 13,   # Salto de cascada (+6,12 m -> +3,10 m)
	TUNNEL_FLOOR = 14,   # Túnel conector (techo 4,5 m)
	B3_FLOOR = 15,       # B3 Despensa (techo 6 m)
	B4_FLOOR = 16,       # B4 Cámara circular (techo 6 m)
	B5_FLOOR = 17,       # B5 Santuario de Sinensa (techo 6 m, +3,55 m)
	B6_FLOOR = 18,       # B6 Cueva del cristal (techo 6 m, +3,25..+3,75 m)
	B6_BOULDER = 19,     # Afloramiento / roca basáltica interior en B6 / B4
}

const ZONES: Dictionary = {
	"exterior": {
		"id": "exterior",
		"name": "Costa Exterior y Acantilado de Basalto",
		"ceiling_m": 0.0,
		"floor_y": ELEV_WALKWAY_SUBMERGED,
		"col_range": Vector2i(0, 36),
		"row_range": Vector2i(21, 40),
	},
	"b1": {
		"id": "b1",
		"name": "B1 · Túnel de Entrada",
		"ceiling_m": CEIL_HEIGHT_B1,
		"floor_y": ELEV_WALKWAY_SUBMERGED,
		"col_range": Vector2i(25, 43),
		"row_range": Vector2i(28, 37),
	},
	"b2_lower": {
		"id": "b2_lower",
		"name": "B2 · Granja de Hongos (Nivel Inferior)",
		"ceiling_m": CEIL_HEIGHT_B2,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(38, 52),
		"row_range": Vector2i(19, 29),
	},
	"b2_upper": {
		"id": "b2_upper",
		"name": "B2 · Granja de Hongos (Terraza Norte +3 m)",
		"ceiling_m": CEIL_HEIGHT_B2,
		"floor_y": ELEV_B2_UPPER,
		"col_range": Vector2i(40, 52),
		"row_range": Vector2i(12, 19),
	},
	"b3": {
		"id": "b3",
		"name": "B3 · Despensa",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(22, 34),
		"row_range": Vector2i(19, 28),
	},
	"b4": {
		"id": "b4",
		"name": "B4 · Cámara Circular",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(23, 35),
		"row_range": Vector2i(7, 16),
	},
	"b5": {
		"id": "b5",
		"name": "B5 · Santuario de Sinensa",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_B5_SANCTUARY,
		"col_range": Vector2i(34, 43),
		"row_range": Vector2i(2, 7),
	},
	"b6": {
		"id": "b6",
		"name": "B6 · Cueva del Cristal",
		"ceiling_m": CEIL_HEIGHT_CHAMBER,
		"floor_y": ELEV_CAVE_MAIN,
		"col_range": Vector2i(3, 18),
		"row_range": Vector2i(7, 19),
	},
}

# Rocas interiores y pedestales circulares fieles al mapa top-down adjunto (col, row, radio_celdas, altura_m)
const B6_ROCK_CLUSTERS: Array[Dictionary] = [
	{"id": "B6_Rock_NW", "col": 11.2, "row": 11.8, "rx": 1.15, "rz": 1.05, "h": 1.85},
	{"id": "B6_Rock_MidE", "col": 14.6, "row": 13.6, "rx": 0.95, "rz": 0.90, "h": 1.55},
	{"id": "B6_Rock_SW", "col": 10.8, "row": 15.2, "rx": 1.05, "rz": 0.95, "h": 1.65},
	{"id": "B6_Rock_SE", "col": 15.2, "row": 16.8, "rx": 1.10, "rz": 0.95, "h": 1.75},
	{"id": "B6_PurpleCrystalPlinth", "col": 15.0, "row": 9.0, "rx": 1.85, "rz": 1.25, "h": 2.45},
	{"id": "B6_WestVentCleftFrameN", "col": 4.5, "row": 13.4, "rx": 1.25, "rz": 0.90, "h": 3.40},
	{"id": "B6_WestVentCleftFrameS", "col": 4.5, "row": 17.0, "rx": 1.25, "rz": 0.90, "h": 3.40},
]

# Los 6 zócalos basálticos en anillo de B4 (donde se asientan los 6 cúmulos gigantes en Fase 2)
const B4_CIRCLE_ALCOVES: Array[Vector2] = [
	Vector2(25.2, 7.6),
	Vector2(30.8, 8.2),
	Vector2(34.4, 11.6),
	Vector2(32.8, 15.6),
	Vector2(26.6, 15.6),
	Vector2(23.6, 12.6),
]

# Los 3 farallones marinos (sea stacks) de la bahía suroeste (fieles al mapa top-down y al concept exterior)
const EXTERIOR_SEA_STACKS: Array[Dictionary] = [
	{"id": "SeaStack_WestLarge", "col": 3.5, "row": 33.5, "rx": 2.6, "rz": 2.8, "h": 5.4},
	{"id": "SeaStack_SouthMid", "col": 14.2, "row": 38.6, "rx": 2.1, "rz": 1.8, "h": 3.8},
	{"id": "SeaStack_MouthReef", "col": 21.6, "row": 39.2, "rx": 1.5, "rz": 1.2, "h": 2.5},
]

# Arquetas / portales de túneles conectores de 4,5 m de altura y boca de 12 m
const PORTAL_ARCHES: Array[Dictionary] = [
	{"id": "Arch_B1_Mouth_12m", "from_c": Vector2(26.0, 33.6), "to_c": Vector2(33.2, 36.2), "floor_y": ELEV_WALKWAY_SUBMERGED, "clear_h": CEIL_HEIGHT_B1, "crown_thick": 3.6},
	{"id": "Arch_B1_To_B2", "from_c": Vector2(39.4, 28.0), "to_c": Vector2(43.4, 30.8), "floor_y": ELEV_CAVE_MAIN, "clear_h": 7.5, "crown_thick": 2.4},
	{"id": "Arch_Tunnel_B2_B3", "from_c": Vector2(36.0, 23.4), "to_c": Vector2(36.0, 27.2), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 2.0},
	{"id": "Arch_Tunnel_B3_B4", "from_c": Vector2(27.2, 17.6), "to_c": Vector2(31.4, 17.6), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 2.0},
	{"id": "Arch_Tunnel_B2_B4", "from_c": Vector2(35.4, 13.0), "to_c": Vector2(38.6, 15.6), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 2.0},
	{"id": "Arch_Tunnel_B4_B5", "from_c": Vector2(31.6, 4.0), "to_c": Vector2(34.4, 6.8), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 2.0},
	{"id": "Arch_Tunnel_B4_B6", "from_c": Vector2(20.6, 8.4), "to_c": Vector2(20.6, 12.2), "floor_y": ELEV_CAVE_MAIN, "clear_h": CEIL_HEIGHT_TUNNEL, "crown_thick": 2.0},
]

static var _cached_grid: PackedInt32Array = PackedInt32Array()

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
		-float(COL_OFFSET) * TILE_METERS - 3.0,
		-float(ROW_OFFSET) * TILE_METERS - 3.0,
		TOTAL_WIDTH_METERS + 6.0,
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
		Vector2(26.5, 36.2), Vector2(30.5, 34.8), Vector2(35.0, 33.2), Vector2(39.0, 31.2), Vector2(41.2, 29.8)
	]
	var b1_north_walkway: Array[Vector2] = [
		Vector2(14.0, 30.8), Vector2(18.5, 33.6), Vector2(23.5, 35.2), Vector2(27.0, 34.2),
		Vector2(31.5, 32.8), Vector2(36.0, 31.0), Vector2(39.5, 29.0)
	]
	var b1_south_walkway: Array[Vector2] = [
		Vector2(34.5, 36.5), Vector2(37.5, 34.6), Vector2(40.8, 32.4), Vector2(42.8, 30.2)
	]
	var west_cliff_stair: Array[Vector2] = [
		Vector2(2.5, 22.8), Vector2(6.5, 25.0), Vector2(10.5, 27.8), Vector2(13.8, 30.4)
	]
	var east_cliff_stair: Array[Vector2] = [
		Vector2(44.5, 39.2), Vector2(40.5, 38.2), Vector2(36.8, 37.2), Vector2(34.6, 36.5)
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

			# 1. Bahía marina suroeste / sur (al exterior de la línea del acantilado costero)
			var cliff_coast_r := 23.0 + clampf(float(c) * 0.46, 0.0, 12.8)
			if c >= 27 and c <= 34:
				cliff_coast_r = 35.4
			elif c > 34:
				cliff_coast_r = 36.2 + float(c - 34) * 0.34
			if float(r) > cliff_coast_r:
				kind = CellKind.OPEN_SEA
				for st in EXTERIOR_SEA_STACKS:
					if _ellipse_dist(p.x, p.y, float(st["col"]), float(st["row"]), float(st["rx"]), float(st["rz"])) <= 1.0:
						kind = CellKind.SEA_STACK
						break

			# 2. Cámaras interiores principales (B2, B3, B4, B5, B6)
			# B6: Cueva del cristal (oeste, col 3..18, row 8..19)
			if _ellipse_dist(p.x, p.y, 11.2, 13.8, 7.8, 5.6) <= 1.0 or _ellipse_dist(p.x, p.y, 6.2, 15.2, 3.6, 3.4) <= 1.0:
				kind = CellKind.B6_FLOOR
			# B4: Cámara circular central (col 23..35, row 7..16)
			if _ellipse_dist(p.x, p.y, 29.2, 11.8, 5.8, 4.8) <= 1.0:
				kind = CellKind.B4_FLOOR
			# B5: Santuario de Sinensa (noreste, col 35..43, row 2..6)
			if _ellipse_dist(p.x, p.y, 39.2, 4.5, 4.4, 2.4) <= 1.0:
				kind = CellKind.B5_FLOOR
			# B3: Despensa (centro-sur, col 23..33, row 20..28)
			if _ellipse_dist(p.x, p.y, 28.2, 24.2, 5.4, 4.3) <= 1.0 or _ellipse_dist(p.x, p.y, 25.4, 26.2, 2.8, 2.4) <= 1.0:
				kind = CellKind.B3_FLOOR
			# B2: Granja de hongos (este, caverna amplia de dos niveles, col 38..52, row 13..29)
			if _ellipse_dist(p.x, p.y, 45.2, 22.8, 7.0, 6.6) <= 1.0:
				kind = CellKind.B2_LOWER_FLOOR
			if _ellipse_dist(p.x, p.y, 45.4, 16.0, 5.6, 3.6) <= 1.0:
				kind = CellKind.B2_UPPER_FLOOR

			# 3. Túneles conectores de 4,5 m (ancho ~3 m = 2 casillas holgadas)
			if kind == CellKind.ROCK_WALL:
				if _polyline_dist(p, tunnel_b2_b3) <= 1.35:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b3_b4) <= 1.35:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b2_b4) <= 1.30:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b4_b5) <= 1.30:
					kind = CellKind.TUNNEL_FLOOR
				elif _polyline_dist(p, tunnel_b4_b6) <= 1.35:
					kind = CellKind.TUNNEL_FLOOR

			# 4. Detalles hidrológicos y escalera oriental de B2 (+3 m)
			if kind == CellKind.B2_UPPER_FLOOR:
				if _ellipse_dist(p.x, p.y, 45.4, 16.4, 2.7, 1.7) <= 1.0:
					kind = CellKind.B2_UPPER_POND
			if (kind == CellKind.B2_UPPER_FLOOR or kind == CellKind.B2_LOWER_FLOOR) and c >= 44 and c <= 47 and r == 19:
				kind = CellKind.B2_WATERFALL
			if kind == CellKind.B2_LOWER_FLOOR:
				if _ellipse_dist(p.x, p.y, 45.2, 23.4, 3.1, 2.6) <= 1.0 and not (c >= 49):
					kind = CellKind.B2_LOWER_POND
			# Escalera oriental de columnas de basalto en B2 (recorre la pared este desde row 25 hasta row 18)
			if c >= 49 and c <= 51 and r >= 18 and r <= 25 and _ellipse_dist(p.x, p.y, 45.2, 21.2, 7.2, 7.4) <= 1.04:
				kind = CellKind.B2_EAST_STAIR

			# 5. B1 (Túnel de entrada), pasarelas hundidas de basalto (1,5 m) y escaleras naturales exteriores
			if _polyline_dist(p, b1_channel_line) <= 1.28:
				kind = CellKind.B1_CHANNEL
			if kind in [CellKind.ROCK_WALL, CellKind.OPEN_SEA, CellKind.B1_CHANNEL]:
				# Las pasarelas laterales de 1,5 m flanquean ambos bordes de B1 y el pie del acantilado
				if _polyline_dist(p, b1_north_walkway) <= 0.98 and _polyline_dist(p, b1_channel_line) > 0.70:
					kind = CellKind.TIDAL_WALKWAY
				elif _polyline_dist(p, b1_south_walkway) <= 0.98 and _polyline_dist(p, b1_channel_line) > 0.70:
					kind = CellKind.TIDAL_WALKWAY
			# Escalones naturales en la transición B1 -> B2
			if c >= 39 and c <= 43 and r >= 28 and r <= 30 and p.distance_to(Vector2(41.4, 29.0)) <= 2.15:
				kind = CellKind.B1_TO_B2_STAIR
			# Escaleras naturales a ambos lados del acantilado exterior
			if _polyline_dist(p, west_cliff_stair) <= 0.95:
				kind = CellKind.CLIFF_STAIR_W
			elif _polyline_dist(p, east_cliff_stair) <= 0.95:
				kind = CellKind.CLIFF_STAIR_E

			# 6. Rocas interiores de B6 (obstáculos tácticos del mapa adjunto)
			if kind == CellKind.B6_FLOOR:
				for rk in B6_ROCK_CLUSTERS:
					var rdist := _ellipse_dist(p.x, p.y, float(rk["col"]), float(rk["row"]), float(rk["rx"]) * 0.78, float(rk["rz"]) * 0.78)
					if rdist <= 1.0:
						kind = CellKind.B6_BOULDER
						break

			_cached_grid[idx] = kind
	return _cached_grid

static func get_cell_kind(col: int, row: int) -> int:
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		return CellKind.OPEN_SEA if (row >= 26 and col <= 36) else CellKind.ROCK_WALL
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
			# Desciende desde +9.8 m (col 2, row 23) hasta +0.55 m (col 14, row 30)
			var tw := clampf((14.0 - float(col)) / 11.5, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, 9.8, tw)
		CellKind.CLIFF_STAIR_E:
			# Desciende desde +8.6 m (col 44, row 39) hasta +0.55 m (col 34.5, row 36.5)
			var te := clampf((float(col) - 34.5) / 10.0, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, 8.6, te)
		CellKind.B1_TO_B2_STAIR:
			# Asciende desde +0.55 m (row 30.2) hasta +3.25 m (row 28.0)
			var tb := clampf((30.4 - float(row)) / 2.4, 0.0, 1.0)
			return lerpf(ELEV_WALKWAY_SUBMERGED, ELEV_CAVE_MAIN, tb)
		CellKind.B2_LOWER_POND:
			return ELEV_B2_LOWER_POND_BED
		CellKind.B2_EAST_STAIR:
			# Escalera oriental de B2: asciende +3,0 m exactos desde row 25 (+3,25 m) a row 18 (+6,25 m)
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
			# Desnivel rocoso suave hacia la grieta oeste del cristal naranja (+3,25 -> +3,75 m)
			var t6 := clampf((12.0 - float(col)) / 8.0, 0.0, 1.0)
			return lerpf(ELEV_CAVE_MAIN, ELEV_B6_WEST_VENT, t6)
		CellKind.TUNNEL_FLOOR:
			# Rampa suave hacia B5 en el túnel noreste
			if row <= 6 and col >= 32:
				var t5 := clampf((7.0 - float(row)) / 3.0, 0.0, 1.0)
				return lerpf(ELEV_CAVE_MAIN, ELEV_B5_SANCTUARY, t5)
			return ELEV_CAVE_MAIN
		CellKind.B2_LOWER_FLOOR, CellKind.B3_FLOOR, CellKind.B4_FLOOR:
			return ELEV_CAVE_MAIN
		CellKind.B6_BOULDER:
			return ELEV_CAVE_MAIN + 1.65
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
			# En Bajamar las pasarelas de basalto de 1,5 m quedan descubiertas; en Pleamar se inundan 2,45 m.
			return not is_high_tide
		CellKind.B1_TO_B2_STAIR:
			# El peldaño superior junto a B2 permanece seco; los inferiores se inundan en Pleamar.
			return (not is_high_tide) or (row <= 28)
		_:
			return false

static func is_climbable_wall_cell(col: int, row: int) -> bool:
	if get_cell_kind(col, row) != CellKind.ROCK_WALL:
		return false
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			if dc == 0 and dr == 0:
				continue
			var nk := get_cell_kind(col + dc, row + dr)
			if nk not in [CellKind.ROCK_WALL, CellKind.OPEN_SEA, CellKind.SEA_STACK]:
				return true
	return false

static func get_ceiling_height_for_cell(col: int, row: int) -> float:
	var kind := get_cell_kind(col, row)
	match kind:
		CellKind.B1_CHANNEL, CellKind.B1_TO_B2_STAIR:
			return CEIL_HEIGHT_B1
		CellKind.TIDAL_WALKWAY:
			return CEIL_HEIGHT_B1 if col >= 26 else 0.0
		CellKind.B2_LOWER_FLOOR, CellKind.B2_LOWER_POND, CellKind.B2_EAST_STAIR, \
		CellKind.B2_UPPER_FLOOR, CellKind.B2_UPPER_POND, CellKind.B2_WATERFALL:
			return CEIL_HEIGHT_B2
		CellKind.TUNNEL_FLOOR:
			return CEIL_HEIGHT_TUNNEL
		CellKind.B3_FLOOR, CellKind.B4_FLOOR, CellKind.B5_FLOOR, CellKind.B6_FLOOR, CellKind.B6_BOULDER:
			return CEIL_HEIGHT_CHAMBER
		_:
			return 0.0

static func get_zone_at(world_pos: Vector3) -> Dictionary:
	var cell := world_to_cell(world_pos)
	var c := cell.x
	var r := cell.y
	if c >= 34 and c <= 44 and r >= 1 and r <= 7:
		return ZONES["b5"]
	if c >= 2 and c <= 19 and r >= 7 and r <= 20:
		return ZONES["b6"]
	if c >= 23 and c <= 36 and r >= 7 and r <= 17:
		return ZONES["b4"]
	if c >= 22 and c <= 35 and r >= 18 and r <= 29:
		return ZONES["b3"]
	if c >= 38 and c <= 53 and r >= 12 and r <= 19 and world_pos.y >= 4.8:
		return ZONES["b2_upper"]
	if c >= 37 and c <= 53 and r >= 18 and r <= 30:
		return ZONES["b2_lower"]
	if c >= 25 and c <= 43 and r >= 28 and r <= 37:
		return ZONES["b1"]
	return ZONES["exterior"]

static func get_camera_presets() -> Dictionary:
	return {
		"overview": {
			"label": "Vista General",
			"target": cell_to_world(27.5, 20.5, ELEV_CAVE_MAIN),
			"distance": 66.0,
			"pitch": 25.0,
			"yaw": 0.0,
		},
		"exterior": {
			"label": "Exterior y Boca B1",
			"target": cell_to_world(27.5, 34.0, 1.5),
			"distance": 30.0,
			"pitch": 22.0,
			"yaw": -10.0,
		},
		"b1": {
			"label": "B1 · Túnel de Entrada",
			"target": cell_to_world(34.5, 32.5, 1.5),
			"distance": 24.0,
			"pitch": 24.0,
			"yaw": -15.0,
		},
		"b2": {
			"label": "B2 · Granja de Hongos (2 Niveles)",
			"target": cell_to_world(45.2, 20.8, 4.4),
			"distance": 27.0,
			"pitch": 24.0,
			"yaw": 0.0,
		},
		"b3": {
			"label": "B3 · Despensa",
			"target": cell_to_world(28.2, 24.2, ELEV_CAVE_MAIN),
			"distance": 21.0,
			"pitch": 25.0,
			"yaw": 0.0,
		},
		"b4": {
			"label": "B4 · Cámara Circular",
			"target": cell_to_world(29.2, 11.8, ELEV_CAVE_MAIN),
			"distance": 23.0,
			"pitch": 25.0,
			"yaw": 0.0,
		},
		"b5": {
			"label": "B5 · Santuario de Sinensa",
			"target": cell_to_world(39.0, 4.6, ELEV_B5_SANCTUARY),
			"distance": 19.0,
			"pitch": 25.0,
			"yaw": 0.0,
		},
		"b6": {
			"label": "B6 · Cueva del Cristal",
			"target": cell_to_world(11.0, 13.8, ELEV_CAVE_MAIN),
			"distance": 24.0,
			"pitch": 24.0,
			"yaw": 10.0,
		},
	}
