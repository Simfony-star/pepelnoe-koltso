extends RefCounted

# Bespoke 3D Moscow Biome Maps for the Campaign:
#   - "arbat"          (M1): Old Arbat pedestrian promenade, globe lamps, MID skyscraper, stage & bench ruins
#   - "moscow_city"    (Z3): Dark cyber skyscrapers, Moskva canal, twin glass Bagration bridges, cyan fiber plazas
#   - "zil_factory"    (M3): Industrial rail corridor, red lattice cranes, 40-floor unfinished tower, ZIL brick halls
#   - "mkad_highway"   (Z4): Sweeping MKAD ring-road interchange, cargo tankers, giant blue/yellow warehouse hangars
#   - "vdnh_park"      (M4): Colonnade triumphal arch, golden "Druzhba" fountain, Vostok rocket, glowing cables
#   - "ostankino"      (Z5): Ostankino TV tower needle, pond, satellite dishes, hovering emerald AI monoliths
#   - "msu_hills"      (M5): Sparrow Hills green forest terrace, stone overlook balustrade, Stalinist MSU spire
#   - "kremlin_finale" (F7): Fortified Red Square & Zaryadye, Kremlin towers, St. Basil's, emerald AI citadel

const DistrictArt := preload("res://scripts/district_art.gd")
const HumorProps := preload("res://scripts/moscow_humor_props.gd")
const GroundShader := preload("res://scripts/moscow_paving.gdshader")
const FlowShader := preload("res://scripts/moskva_water.gdshader")
const Grain := preload("res://scripts/district_grain.tres")
const Weather := preload("res://scripts/district_weather.gd")
const ContactAO := preload("res://scripts/contact_ao.gdshader")
static var _landmark_ao_mat: ShaderMaterial

const TILE_ASH := 0
const TILE_ROAD := 1
const TILE_RUBBLE := 2
const TILE_CRATER := 3
const TILE_LITHIUM := 4
const TILE_WATER := 5

const THEME_PALETTES := {
	"arbat": {
		"ground": "#8f8579", "patch": "#7f766b", "curb": "#cfc3b2", "road": "#454a54", "dash": "#f0e4ce",
		"accent": "#f0b04e", "park": "#4a7538", "has_water": false
	},
	"moscow_city": {
		"ground": "#56616e", "patch": "#495461", "curb": "#7d8e9e", "road": "#3e4754", "dash": "#4fe8ff",
		"accent": "#4fe8ff", "park": "#376168", "has_water": true, "water_z": 22, "water_h": 4
	},
	"zil_factory": {
		"ground": "#9d9284", "patch": "#8c8175", "curb": "#b8ad9e", "road": "#4e535c", "dash": "#d9a23b",
		"accent": "#d96b38", "park": "#5f7a44", "has_water": false
	},
	"mkad_highway": {
		"ground": "#848d94", "patch": "#737c84", "curb": "#b2bac2", "road": "#49525e", "dash": "#f0c94d",
		"accent": "#2d78c9", "park": "#527d46", "has_water": false
	},
	"vdnh_park": {
		"ground": "#98a186", "patch": "#849173", "curb": "#cfc4b2", "road": "#535b66", "dash": "#f2e8d4",
		"accent": "#f2b844", "park": "#558239", "has_water": false
	},
	"ostankino": {
		"ground": "#5e6a75", "patch": "#4f5b66", "curb": "#8594a1", "road": "#3f4854", "dash": "#76f2a6",
		"accent": "#66f2a1", "park": "#436e46", "has_water": true, "water_z": 19, "water_h": 6
	},
	"msu_hills": {
		"ground": "#948e82", "patch": "#857f73", "curb": "#c8c0b2", "road": "#454c56", "dash": "#e2ddd2",
		"accent": "#f5c258", "park": "#446530", "has_water": false
	},
	"kremlin_finale": {
		"ground": "#847e78", "patch": "#706b66", "curb": "#b5aca0", "road": "#454c57", "dash": "#f06e58",
		"accent": "#68f29e", "park": "#4b7048", "has_water": false
	}
}

static var atlas_cache: Dictionary = {}


static func build_grid(grid: Node, map_id: String) -> void:
	var cells: int = grid.CELLS
	grid._tiles.fill(TILE_ASH)
	grid.landmark_plots = {}
	grid.park_rect = Rect2i()

	match map_id:
		"arbat":
			_build_arbat(grid)
		"moscow_city":
			_build_moscow_city(grid)
		"zil_factory":
			_build_zil_factory(grid)
		"mkad_highway":
			_build_mkad_highway(grid)
		"vdnh_park":
			_build_vdnh_park(grid)
		"ostankino":
			_build_ostankino(grid)
		"msu_hills":
			_build_msu_hills(grid)
		_:
			_build_kremlin_finale(grid)

	# Keep NW Player Base (0..10, 0..10) & SE Enemy AI Base (34..47, 34..47) clear and walkable!
	_clear_base_zones(grid)

	# 3 Capture Nodes + walkable 3x3 plazas (keep sidewalks as TILE_ASH, never overwrite with car road!)
	for mc: Vector2i in grid.metro_cells:
		grid._tiles[mc.y * cells + mc.x] = TILE_RUBBLE
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nc := mc + Vector2i(dx, dz)
				if grid.is_inside(nc) and grid.kind_at(nc) in [TILE_CRATER, TILE_LITHIUM]:
					grid._tiles[nc.y * cells + nc.x] = TILE_ASH

	# 8 Balanced Lithium Deposits (omitted on moscow_city where Data Centers drive economy)
	if map_id == "kremlin_finale":
		var kr_ores := [
			Vector2i(12, 12), Vector2i(35, 12),
			Vector2i(5, 29), Vector2i(42, 29),
			Vector2i(3, 34), Vector2i(15, 43),
			Vector2i(32, 43), Vector2i(44, 34)
		]
		for center: Vector2i in kr_ores:
			_ore_field(grid, center)
	elif map_id == "mkad_highway":
		var mkad_ores := [
			Vector2i(11, 5), Vector2i(4, 12),
			Vector2i(36, 13), Vector2i(43, 14),
			Vector2i(4, 29), Vector2i(10, 41),
			Vector2i(27, 43), Vector2i(36, 29)
		]
		for center: Vector2i in mkad_ores:
			_ore_field(grid, center)
	elif map_id != "moscow_city":
		var ores := [
			Vector2i(15, 4), Vector2i(4, 15),
			Vector2i(19, 8), Vector2i(6, 21), Vector2i(40, 17), Vector2i(21, 39),
			Vector2i(33, 43), Vector2i(43, 32)
		]
		for center: Vector2i in ores:
			_ore_field(grid, center)

	# Crater accents outside bases
	for cr: Vector2i in [Vector2i(14, 14), Vector2i(31, 16), Vector2i(16, 32)]:
		if grid.kind_at(cr) == TILE_ASH:
			grid._tiles[cr.y * cells + cr.x] = TILE_CRATER


static func _clear_base_zones(grid: Node) -> void:
	var zones: Array[Rect2i] = []
	if str(grid.map_id) == "kremlin_finale":
		zones = [Rect2i(16, 9, 16, 10), Rect2i(4, 38, 12, 10), Rect2i(33, 38, 15, 10)]
	else:
		zones = [Rect2i(0, 0, 11, 11), Rect2i(34, 34, 14, 14)]
	for rect: Rect2i in zones:
		for z in range(rect.position.y, mini(grid.CELLS, rect.end.y)):
			for x in range(rect.position.x, mini(grid.CELLS, rect.end.x)):
				var c := Vector2i(x, z)
				if grid.kind_at(c) in [TILE_WATER, TILE_RUBBLE]:
					grid._tiles[z * grid.CELLS + x] = TILE_ASH


static func _fill_rect(grid: Node, rect: Rect2i, kind: int) -> void:
	for z in range(maxi(0, rect.position.y), mini(grid.CELLS, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(grid.CELLS, rect.end.x)):
			grid._tiles[z * grid.CELLS + x] = kind


static func _ore_field(grid: Node, preferred: Vector2i) -> void:
	var shape := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(-1, 1)]
	for r in range(0, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var base := preferred + Vector2i(dx, dz)
				var ok := true
				for off: Vector2i in shape:
					var c := base + off
					if not grid.is_inside(c) or grid.kind_at(c) != TILE_ASH:
						ok = false
						break
					if c.x <= 9 and c.y <= 9:
						ok = false
						break
					if c.x >= 35 and c.y >= 35:
						ok = false
						break
				if ok:
					for off: Vector2i in shape:
						var c := base + off
						grid._tiles[c.y * grid.CELLS + c.x] = TILE_LITHIUM
					return


static func _place_ruin_blocks(grid: Node, candidates: Array) -> void:
	var is_kr := str(grid.map_id) == "kremlin_finale"
	for r_v in candidates:
		var r: Rect2i = r_v
		if is_kr:
			if r.intersects(Rect2i(16, 9, 16, 10)) or r.intersects(Rect2i(4, 38, 12, 10)) or r.intersects(Rect2i(33, 38, 15, 10)):
				continue
		else:
			if r.intersects(Rect2i(0, 0, 11, 11)) or r.intersects(Rect2i(34, 34, 14, 14)):
				continue
		var ok := true
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if grid.kind_at(Vector2i(x, z)) != TILE_ASH:
					ok = false
					break
			if not ok:
				break
		if ok:
			grid.ruins.append(r)
			_fill_rect(grid, r, TILE_RUBBLE)


static func _build_arbat(grid: Node) -> void:
	# Broad pedestrian Arbat promenade connected edge-to-edge + Gogolevsky boulevard greenery
	grid.park_rect = Rect2i(8, 16, 4, 14)
	_fill_rect(grid, Rect2i(0, 12, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 31, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(12, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(31, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(15, 20, 16, 6), TILE_ROAD) # Central Arbat pedestrian mall (seamless into avenues)
	_fill_rect(grid, Rect2i(21, 15, 4, 16), TILE_ROAD)

	grid.landmark_plots = {
		"mid_tower": Rect2i(26, 15, 3, 3),
		"arbat_stage": Rect2i(18, 22, 2, 2)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(16, 10), Vector2i(26, 19), Vector2i(35, 29)])
	grid.corridor_waypoints.assign([Vector2i(13, 22), Vector2i(23, 23), Vector2i(32, 22)])
	grid.crate_spots.assign([Vector2i(19, 17), Vector2i(26, 28), Vector2i(16, 29), Vector2i(27, 18), Vector2i(11, 27), Vector2i(36, 19)])
	_place_ruin_blocks(grid, [
		Rect2i(16, 16, 2, 2), Rect2i(29, 17, 2, 2), Rect2i(17, 27, 2, 2), Rect2i(27, 27, 2, 2),
		Rect2i(16, 5, 3, 2), Rect2i(24, 5, 3, 2), Rect2i(20, 2, 3, 3), Rect2i(28, 2, 3, 3), Rect2i(28, 7, 3, 3),
		# NE Historic Arbat courtyard quarter (x=36..46, z=2..10)
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 7, 3, 3), Rect2i(43, 7, 3, 3),
		# West & East mid-district mansions
		Rect2i(1, 18, 3, 3), Rect2i(5, 18, 3, 3), Rect2i(1, 25, 3, 3), Rect2i(5, 25, 3, 3),
		Rect2i(36, 16, 3, 3), Rect2i(42, 16, 4, 3), Rect2i(37, 23, 3, 3), Rect2i(42, 24, 4, 3),
		# SW Khamovniki / Sivtsev Vrazhek courtyard quarter (x=2..10, z=35..45)
		Rect2i(2, 35, 4, 3), Rect2i(7, 35, 3, 3), Rect2i(2, 41, 4, 3), Rect2i(7, 42, 3, 3),
		# South Arbat residential perimeter
		Rect2i(17, 36, 3, 3), Rect2i(25, 36, 3, 3), Rect2i(18, 42, 4, 3), Rect2i(25, 42, 4, 3)
	])


static func _build_moscow_city(grid: Node) -> void:
	# Authentic Moscow-City Business District:
	# - Continuous Moskva River canal (z=22..25) flanked by full-width Presnenskaya & Taras Shevchenko embankments
	# - 3 full-span north-south avenues crossing 3 bridges (West, Central Bagration Glass Bridge, East)
	# - Afimall / City Plaza in the center surrounded by Federation, Evolution & Mercury skyscrapers
	_fill_rect(grid, Rect2i(0, 22, 48, 4), TILE_WATER)

	# Full-width continuous avenues & embankments (edge-to-edge, no cut-off stubs!)
	_fill_rect(grid, Rect2i(0, 10, 48, 3), TILE_ROAD) # Northern Testovskaya Avenue
	_fill_rect(grid, Rect2i(0, 19, 48, 3), TILE_ROAD) # Presnenskaya Embankment (North bank)
	_fill_rect(grid, Rect2i(0, 26, 48, 3), TILE_ROAD) # Taras Shevchenko Embankment (South bank)
	_fill_rect(grid, Rect2i(0, 33, 48, 3), TILE_ROAD) # Kutuzovsky Approach (South)

	# 3 continuous vertical avenues + 3 bridges across Moskva River
	_fill_rect(grid, Rect2i(11, 0, 3, 48), TILE_ROAD) # West Avenue & Bridge
	_fill_rect(grid, Rect2i(22, 0, 5, 48), TILE_ROAD) # Central Bagration Axis & Glass Sky-Bridge
	_fill_rect(grid, Rect2i(34, 0, 3, 48), TILE_ROAD) # East Avenue & Bridge

	# Central Moscow-City Plaza (Afimall esplanade between Federation & Evolution towers)
	_fill_rect(grid, Rect2i(19, 13, 11, 6), TILE_ROAD)
	grid.park_rect = Rect2i(1, 29, 10, 4)

	grid.landmark_plots = {
		"city_fed": Rect2i(15, 14, 3, 3),
		"city_evo": Rect2i(30, 14, 3, 3),
		"city_mercury": Rect2i(15, 29, 3, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(15, 8), Vector2i(24, 16), Vector2i(37, 30)])
	grid.corridor_waypoints.assign([Vector2i(12, 27), Vector2i(24, 27), Vector2i(35, 27)])
	grid.crate_spots.assign([Vector2i(18, 20), Vector2i(30, 20), Vector2i(18, 27), Vector2i(30, 27), Vector2i(7, 27), Vector2i(40, 18)])
	_place_ruin_blocks(grid, [
		# Dense northern skyline blocks
		Rect2i(15, 3, 3, 3), Rect2i(19, 3, 2, 3), Rect2i(28, 3, 3, 3), Rect2i(31, 6, 2, 3),
		Rect2i(38, 3, 3, 3), Rect2i(43, 3, 3, 3), Rect2i(38, 6, 3, 3), Rect2i(43, 6, 3, 3),
		# West & East mid-district office towers
		Rect2i(2, 14, 3, 3), Rect2i(6, 14, 3, 3),
		Rect2i(38, 14, 3, 3), Rect2i(43, 14, 3, 3),
		# South-West & South-Center business blocks
		Rect2i(2, 29, 3, 3), Rect2i(6, 29, 3, 3),
		Rect2i(28, 29, 3, 3), Rect2i(39, 29, 3, 3),
		Rect2i(2, 37, 3, 3), Rect2i(6, 37, 3, 3), Rect2i(2, 42, 3, 3), Rect2i(6, 42, 3, 3),
		Rect2i(15, 37, 3, 3), Rect2i(19, 37, 2, 3), Rect2i(15, 42, 3, 3),
		Rect2i(28, 37, 3, 3), Rect2i(28, 42, 3, 3)
	])


static func _build_zil_factory(grid: Node) -> void:
	# Continuous edge-to-edge industrial avenues + ZIL freight corridors
	_fill_rect(grid, Rect2i(0, 12, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 30, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(22, 14, 4, 18), TILE_ROAD)
	_fill_rect(grid, Rect2i(32, 0, 3, 48), TILE_ROAD)

	grid.landmark_plots = {
		"zil_tower40": Rect2i(16, 17, 4, 4),
		"zil_crane": Rect2i(28, 17, 3, 3),
		"zil_hall": Rect2i(16, 25, 4, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(15, 10), Vector2i(21, 22), Vector2i(36, 28)])
	grid.corridor_waypoints.assign([Vector2i(12, 22), Vector2i(24, 21), Vector2i(34, 22)])
	grid.crate_spots.assign([Vector2i(21, 16), Vector2i(26, 27), Vector2i(15, 15), Vector2i(27, 26), Vector2i(8, 25), Vector2i(36, 17)])
	_place_ruin_blocks(grid, [
		Rect2i(16, 5, 3, 3), Rect2i(25, 6, 3, 3), Rect2i(20, 2, 3, 2), Rect2i(28, 3, 3, 3),
		# NE Industrial Depot & Warehouses
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 7, 4, 3), Rect2i(42, 7, 4, 3),
		# West & East factory halls
		Rect2i(4, 17, 3, 3), Rect2i(4, 24, 3, 3),
		Rect2i(38, 16, 4, 3), Rect2i(38, 23, 4, 3), Rect2i(43, 20, 3, 3),
		# SW Foundry & Rail Workshops
		Rect2i(2, 34, 4, 3), Rect2i(7, 34, 3, 3), Rect2i(2, 40, 4, 3), Rect2i(7, 41, 3, 3),
		# South industrial blocks
		Rect2i(16, 35, 3, 3), Rect2i(26, 35, 3, 3), Rect2i(15, 41, 4, 3), Rect2i(26, 41, 4, 3),
		Rect2i(28, 25, 3, 3), Rect2i(27, 13, 2, 2)
	])


static func _build_mkad_highway(grid: Node) -> void:
	# Divided 6-lane MKAD Ring Motorway (Westbound z=18..20, 4m median z=21..22, Eastbound z=23..25)
	_fill_rect(grid, Rect2i(0, 18, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 23, 48, 3), TILE_ROAD)
	# Two North-South radial highways + flared interchange slip-ramps
	_fill_rect(grid, Rect2i(13, 0, 4, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 17, 8, 1), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 26, 8, 1), TILE_ROAD)
	_fill_rect(grid, Rect2i(30, 0, 4, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(28, 17, 8, 1), TILE_ROAD)
	_fill_rect(grid, Rect2i(28, 26, 8, 1), TILE_ROAD)
	# MEGA / IKEA Belaya Dacha parking lot + West/East road access + East freight dock apron
	_fill_rect(grid, Rect2i(19, 9, 6, 4), TILE_ROAD)
	_fill_rect(grid, Rect2i(17, 9, 2, 2), TILE_ROAD) # Keeps (18, 11) as TILE_ASH curb for IKEA sign
	_fill_rect(grid, Rect2i(25, 10, 5, 2), TILE_ROAD)
	_fill_rect(grid, Rect2i(25, 5, 4, 5), TILE_ROAD) # East loading dock apron
	# Roadside Gas Station / Truck Lay-by forecourt along North shoulder of Westbound MKAD
	_fill_rect(grid, Rect2i(4, 15, 6, 3), TILE_ROAD)
	# Secret Lab BD-14 access road from Eastbound MKAD + concrete security gate apron
	_fill_rect(grid, Rect2i(21, 26, 3, 8), TILE_ROAD)
	_fill_rect(grid, Rect2i(19, 34, 7, 2), TILE_ROAD)

	grid.landmark_plots = {
		"mkad_ikea": Rect2i(19, 5, 6, 4),
		"mkad_secret_lab": Rect2i(20, 36, 5, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(12, 13), Vector2i(22, 22), Vector2i(34, 31)])
	grid.corridor_waypoints.assign([Vector2i(15, 21), Vector2i(22, 22), Vector2i(31, 21)])
	grid.crate_spots.assign([Vector2i(21, 11), Vector2i(8, 17), Vector2i(22, 29), Vector2i(15, 32), Vector2i(8, 27), Vector2i(38, 27)])
	_place_ruin_blocks(grid, [
		# North-East Belaya Dacha mega-warehouse park
		Rect2i(35, 3, 5, 3), Rect2i(41, 3, 5, 3), Rect2i(35, 8, 5, 3), Rect2i(41, 8, 5, 3),
		Rect2i(29, 2, 3, 2),
		# Retail strip between IKEA parking and MKAD
		Rect2i(19, 14, 4, 3), Rect2i(24, 14, 4, 3),
		# East MKAD logistics block
		Rect2i(41, 28, 5, 3),
		# South-West industrial yards & roadside service blocks
		Rect2i(2, 28, 3, 3), Rect2i(7, 29, 3, 2),
		Rect2i(2, 33, 4, 3), Rect2i(7, 33, 4, 3), Rect2i(2, 38, 4, 3), Rect2i(2, 43, 5, 3),
		# Secret Lab BD-14 perimeter security outbuildings
		Rect2i(17, 29, 3, 3), Rect2i(25, 29, 4, 3), Rect2i(18, 41, 4, 3)
	])


static func _build_vdnh_park(grid: Node) -> void:
	# Symmetrical VDNH Exhibition Boulevard (edge-to-edge) + Fountain Plaza + Park lawns
	grid.park_rect = Rect2i(14, 13, 20, 22)
	_fill_rect(grid, Rect2i(0, 11, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 32, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(32, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(17, 21, 14, 5), TILE_ROAD) # Central fountain square
	_fill_rect(grid, Rect2i(22, 14, 4, 18), TILE_ROAD)

	grid.landmark_plots = {
		"vdnh_arch": Rect2i(14, 22, 2, 3),
		"vdnh_fountain": Rect2i(23, 22, 2, 2),
		"vdnh_rocket": Rect2i(29, 16, 3, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(15, 9), Vector2i(19, 20), Vector2i(36, 30)])
	grid.corridor_waypoints.assign([Vector2i(12, 23), Vector2i(24, 19), Vector2i(35, 23)])
	grid.crate_spots.assign([Vector2i(20, 17), Vector2i(26, 28), Vector2i(18, 28), Vector2i(28, 17), Vector2i(8, 21), Vector2i(36, 24)])
	_place_ruin_blocks(grid, [
		Rect2i(16, 5, 3, 3), Rect2i(23, 5, 3, 3), Rect2i(28, 4, 3, 3),
		# NE Exhibition Pavilions
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 6, 3, 3), Rect2i(42, 6, 4, 3),
		# West & East park pavilions
		Rect2i(4, 17, 3, 3), Rect2i(4, 24, 3, 3),
		Rect2i(38, 16, 3, 3), Rect2i(43, 16, 3, 3), Rect2i(38, 24, 3, 3), Rect2i(43, 24, 3, 3),
		# SW Botanical / Park Quarter
		Rect2i(2, 36, 4, 3), Rect2i(7, 36, 3, 3), Rect2i(2, 41, 4, 3), Rect2i(7, 41, 3, 3),
		# South exhibition halls
		Rect2i(16, 36, 3, 3), Rect2i(24, 36, 3, 3), Rect2i(15, 42, 4, 3), Rect2i(25, 42, 4, 3),
		Rect2i(17, 16, 2, 2), Rect2i(27, 28, 2, 2)
	])


static func _build_ostankino(grid: Node) -> void:
	# Ostankino TV Pond (x=14..31, z=19..24) framed cleanly between West & East Avenues + Central Granite Arch Bridge Promenade
	grid.park_rect = Rect2i(13, 15, 22, 18)
	_fill_rect(grid, Rect2i(14, 19, 18, 6), TILE_WATER)
	_fill_rect(grid, Rect2i(23, 17, 2, 14), TILE_ROAD) # Central Park Promenade from Ostankino TV Tower across pond to South Avenue
	_fill_rect(grid, Rect2i(0, 12, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 31, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(32, 0, 3, 48), TILE_ROAD)

	grid.landmark_plots = {
		"ostankino_tower": Rect2i(22, 14, 4, 3),
		"ostankino_studio": Rect2i(16, 26, 4, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(15, 10), Vector2i(15, 29), Vector2i(36, 29)])
	grid.corridor_waypoints.assign([Vector2i(12, 27), Vector2i(23, 27), Vector2i(33, 27)])
	grid.crate_spots.assign([Vector2i(18, 16), Vector2i(29, 16), Vector2i(21, 28), Vector2i(30, 28), Vector2i(8, 22), Vector2i(39, 22)])
	_place_ruin_blocks(grid, [
		Rect2i(16, 5, 3, 3), Rect2i(24, 5, 3, 3), Rect2i(28, 4, 3, 3),
		# NE Telecenter Technical Quarter
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 7, 3, 3), Rect2i(42, 7, 4, 3),
		# West & East district blocks
		Rect2i(4, 16, 3, 3), Rect2i(4, 24, 3, 3),
		Rect2i(38, 16, 3, 3), Rect2i(43, 16, 3, 3), Rect2i(38, 25, 3, 3), Rect2i(43, 24, 3, 3),
		# SW Marfino Quarter
		Rect2i(2, 35, 4, 3), Rect2i(7, 35, 3, 3), Rect2i(2, 41, 4, 3), Rect2i(7, 41, 3, 3),
		# South blocks
		Rect2i(16, 35, 3, 3), Rect2i(24, 35, 3, 3), Rect2i(15, 41, 4, 3), Rect2i(25, 41, 4, 3),
		Rect2i(27, 15, 2, 2), Rect2i(28, 27, 2, 2)
	])


static func _build_msu_hills(grid: Node) -> void:
	# Lush Sparrow Hills green plateau + continuous edge-to-edge campus avenues + axial University Esplanade
	grid.park_rect = Rect2i(14, 14, 18, 18)
	_fill_rect(grid, Rect2i(0, 11, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(0, 32, 48, 3), TILE_ROAD)
	_fill_rect(grid, Rect2i(11, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(32, 0, 3, 48), TILE_ROAD)
	_fill_rect(grid, Rect2i(20, 19, 7, 3), TILE_ROAD)  # MSU Entrance Forecourt (flush to facade z=19)
	_fill_rect(grid, Rect2i(14, 22, 18, 4), TILE_ROAD) # Grand University Esplanade (West Ave <-> East Ave)
	_fill_rect(grid, Rect2i(21, 26, 5, 6), TILE_ROAD)  # Axial Overlook Promenade (Esplanade <-> Kosygina St)

	grid.landmark_plots = {
		"msu_main": Rect2i(21, 15, 5, 4),
		"msu_overlook": Rect2i(22, 28, 3, 2)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(15, 9), Vector2i(28, 20), Vector2i(36, 30)])
	grid.corridor_waypoints.assign([Vector2i(12, 24), Vector2i(23, 24), Vector2i(33, 24)])
	grid.crate_spots.assign([Vector2i(18, 17), Vector2i(29, 17), Vector2i(18, 28), Vector2i(29, 28), Vector2i(8, 21), Vector2i(39, 21)])
	_place_ruin_blocks(grid, [
		Rect2i(16, 5, 3, 3), Rect2i(24, 5, 3, 3), Rect2i(28, 4, 3, 3),
		# NE Faculty Dormitory Quarter
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 6, 3, 3), Rect2i(42, 6, 4, 3),
		# West & East campus blocks
		Rect2i(4, 16, 3, 3), Rect2i(4, 24, 3, 3),
		Rect2i(38, 16, 3, 3), Rect2i(43, 16, 3, 3), Rect2i(38, 24, 3, 3), Rect2i(43, 24, 3, 3),
		# SW Ramenki Campus Quarter
		Rect2i(2, 36, 4, 3), Rect2i(7, 36, 3, 3), Rect2i(2, 41, 4, 3), Rect2i(7, 41, 3, 3),
		# South campus blocks
		Rect2i(16, 36, 3, 3), Rect2i(24, 36, 3, 3), Rect2i(15, 42, 4, 3), Rect2i(25, 42, 4, 3)
	])


static func _build_kremlin_finale(grid: Node) -> void:
	# North-vs-South Kremlin Citadel Assault:
	# - Top Center (z=1..8): Kremlin Citadel + Boss spawn plaza at (24, 7)
	# - Upper Center (z=10..18): RKN Enemy Base (Yard at 22, 11)
	# - Upper-Mid Defense Line (z=20..21): 3 Fortified RKN Wall+Turret sectors (West, Center, East)
	# - Center (z=24..34): Grand Red Square + 3 Kremlin Beacons
	# - Bottom-Left (z=38..46): Order Base | Bottom-Right (z=38..46): Syndicate Base
	grid.park_rect = Rect2i(14, 24, 20, 8)
	_fill_rect(grid, Rect2i(17, 5, 14, 4), TILE_ROAD) # Kremlin Boss Plaza
	_fill_rect(grid, Rect2i(6, 22, 36, 2), TILE_ROAD) # Approach boulevard before 3 RKN fortifications
	_fill_rect(grid, Rect2i(16, 24, 16, 8), TILE_ROAD) # Grand Red Square
	_fill_rect(grid, Rect2i(8, 22, 3, 16), TILE_ROAD) # West Avenue (Order -> West breach)
	_fill_rect(grid, Rect2i(23, 22, 3, 14), TILE_ROAD) # Central Axis (Red Square -> Kremlin)
	_fill_rect(grid, Rect2i(37, 22, 3, 16), TILE_ROAD) # East Avenue (Syndicate -> East breach)
	_fill_rect(grid, Rect2i(7, 35, 34, 3), TILE_ROAD) # Southern Allied Boulevard (Order <-> Syndicate)

	grid.landmark_plots = {
		"kremlin_spasskaya": Rect2i(17, 2, 3, 3),
		"ai_citadel": Rect2i(22, 1, 4, 4),
		"kremlin_basil": Rect2i(28, 2, 3, 3)
	}
	for p: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, p, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(12, 28), Vector2i(24, 28), Vector2i(35, 28)])
	grid.corridor_waypoints.assign([Vector2i(10, 22), Vector2i(24, 22), Vector2i(38, 22)])
	grid.crate_spots.assign([Vector2i(16, 25), Vector2i(31, 25), Vector2i(16, 32), Vector2i(31, 32), Vector2i(4, 26), Vector2i(43, 26)])
	_place_ruin_blocks(grid, [
		# NW Manezhnaya / Alexander Garden Flank & NE Kitay-Gorod Flank
		Rect2i(2, 2, 4, 3), Rect2i(8, 2, 3, 3), Rect2i(2, 7, 4, 3), Rect2i(8, 7, 3, 3),
		Rect2i(36, 2, 4, 3), Rect2i(42, 2, 4, 3), Rect2i(36, 7, 4, 3), Rect2i(42, 7, 4, 3),
		# West & East Perimeter Blocks
		Rect2i(1, 13, 3, 3), Rect2i(44, 13, 3, 3),
		Rect2i(1, 22, 3, 3), Rect2i(44, 22, 3, 3),
		Rect2i(1, 30, 2, 3), Rect2i(45, 30, 2, 3),
		Rect2i(19, 40, 3, 3), Rect2i(26, 40, 3, 3)
	])


static func _is_pedestrian_plaza(mid: String, x: int, z: int) -> bool:
	var c := Vector2i(x, z)
	match mid:
		"arbat":
			return Rect2i(15, 20, 16, 6).has_point(c) or Rect2i(21, 15, 4, 16).has_point(c)
		"moscow_city":
			return Rect2i(19, 13, 11, 6).has_point(c)
		"vdnh_park":
			return Rect2i(17, 21, 14, 5).has_point(c) or Rect2i(22, 14, 4, 18).has_point(c)
		"ostankino":
			return Rect2i(23, 17, 2, 14).has_point(c)
		"msu_hills":
			return Rect2i(20, 19, 7, 3).has_point(c) or Rect2i(14, 22, 18, 4).has_point(c) or Rect2i(21, 26, 5, 6).has_point(c)
		"kremlin_finale":
			return Rect2i(16, 24, 16, 8).has_point(c) or Rect2i(17, 5, 14, 4).has_point(c)
	return false


static func _build_atlas(grid: Node) -> ImageTexture:
	var mid := str(grid.map_id)
	var pal: Dictionary = THEME_PALETTES.get(mid, THEME_PALETTES["arbat"])
	var res := 2048 if OS.has_feature("web") else 4096
	var s := PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 48 48">' % [res, res]])
	s.append('<rect x="0" y="0" width="48" height="48" fill="%s"/>' % pal.ground)
	s.append('<rect x="0" y="0" width="18" height="14" fill="%s"/>' % pal.patch)
	s.append('<rect x="30" y="30" width="18" height="18" fill="%s"/>' % pal.patch)

	if grid.park_rect.size.x > 0:
		var pr: Rect2i = grid.park_rect
		s.append('<rect x="%d" y="%d" width="%d" height="%d" rx="1.2" fill="%s"/>' % [pr.position.x, pr.position.y, pr.size.x, pr.size.y, pal.park])

	if mid == "msu_hills":
		# Outer Sparrow Hills park groves flanking West & East avenues + botanical dappled meadow inside central park
		for flank_lawn: Rect2 in [Rect2(1.2, 15.2, 9.2, 15.6), Rect2(35.6, 15.2, 11.2, 15.6)]:
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="0.9" fill="#476b33" opacity="0.88"/>' % [flank_lawn.position.x, flank_lawn.position.y, flank_lawn.size.x, flank_lawn.size.y])
		var msu_rng := RandomNumberGenerator.new()
		msu_rng.seed = 195309
		for k in 56:
			var px := msu_rng.randf_range(14.7, 31.3)
			var pz := msu_rng.randf_range(14.7, 31.3)
			var pr_c := msu_rng.randf_range(0.65, 1.55)
			var shade := "#527839" if k % 3 == 0 else ("#395727" if k % 3 == 1 else "#4a6d33")
			s.append('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s" fill-opacity="0.72"/>' % [px, pz, pr_c, shade])
		# Graceful curved warm stone park paths through all 4 quadrant lawns
		for park_walk: PackedVector2Array in [
			PackedVector2Array([Vector2(14.4, 15.2), Vector2(16.6, 17.6), Vector2(19.6, 20.4)]),
			PackedVector2Array([Vector2(31.6, 15.2), Vector2(29.4, 17.6), Vector2(26.6, 20.4)]),
			PackedVector2Array([Vector2(14.4, 30.8), Vector2(17.4, 28.4), Vector2(21.0, 26.8)]),
			PackedVector2Array([Vector2(31.6, 30.8), Vector2(28.6, 28.4), Vector2(25.8, 26.8)])
		]:
			var pts_str := "%.3f,%.3f %.3f,%.3f %.3f,%.3f" % [park_walk[0].x, park_walk[0].y, park_walk[1].x, park_walk[1].y, park_walk[2].x, park_walk[2].y]
			s.append('<polyline points="%s" fill="none" stroke="#857c6e" stroke-width="0.62" stroke-linecap="round" stroke-linejoin="round" opacity="0.85"/>' % pts_str)
			s.append('<polyline points="%s" fill="none" stroke="#b5ab9a" stroke-width="0.38" stroke-linecap="round" stroke-linejoin="round"/>' % pts_str)
		# Formal stone-bordered flowerbed parterres in South Sparrow Hills lawns
		for fb: Rect2 in [Rect2(15.6, 27.0, 3.8, 2.8), Rect2(27.4, 27.0, 3.8, 2.8)]:
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.45" fill="#9c9385" stroke="#cfc6b6" stroke-width="0.14"/>' % [fb.position.x, fb.position.y, fb.size.x, fb.size.y])
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.25" fill="#3a5e29"/>' % [fb.position.x + 0.35, fb.position.y + 0.35, fb.size.x - 0.70, fb.size.y - 0.70])

	# Moscow inner-courtyard pocket-gardens (or industrial concrete aprons on ZIL/MKAD) in outer NE/SW quarters
	if mid in ["zil_factory", "mkad_highway"]:
		for cy: Rect2 in [Rect2(35.5, 1.5, 11.0, 9.0), Rect2(1.5, 34.5, 9.5, 10.5)]:
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="0.4" fill="#4b5058" opacity="0.62"/>' % [cy.position.x, cy.position.y, cy.size.x, cy.size.y])
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="0.4" fill="none" stroke="#d9a838" stroke-width="0.10" stroke-dasharray="0.6 0.35" opacity="0.52"/>' % [cy.position.x, cy.position.y, cy.size.x, cy.size.y])
	else:
		var yard_gardens: Array[Rect2] = [Rect2(38.5, 4.5, 4.5, 3.2)]
		if mid != "kremlin_finale":
			yard_gardens.append(Rect2(4.5, 38.0, 3.5, 3.5))
		else:
			yard_gardens.append(Rect2(4.5, 4.5, 4.0, 3.0))
		for yg: Rect2 in yard_gardens:
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="0.6" fill="%s" stroke="#b5ada0" stroke-width="0.16" opacity="0.92"/>' % [yg.position.x, yg.position.y, yg.size.x, yg.size.y, pal.park])

	# Light granite sidewalks flanking MSU car avenues for clean asphalt -> curb -> sidewalk -> lawn transitions
	if mid == "msu_hills":
		for z in grid.CELLS:
			for x in grid.CELLS:
				if grid.kind_at(Vector2i(x, z)) == TILE_ROAD and not _is_pedestrian_plaza(mid, x, z):
					s.append('<rect x="%.2f" y="%.2f" width="1.56" height="1.56" fill="#a8a093"/>' % [float(x) - 0.28, float(z) - 0.28])

	# Draw seamless roads onto SVG atlas (outer curb around perimeter, continuous asphalt inside)
	for z in grid.CELLS:
		for x in grid.CELLS:
			if grid.kind_at(Vector2i(x, z)) == TILE_ROAD:
				s.append('<rect x="%.2f" y="%.2f" width="1.14" height="1.14" fill="%s"/>' % [float(x) - 0.07, float(z) - 0.07, pal.curb])
	for z in grid.CELLS:
		for x in grid.CELLS:
			if grid.kind_at(Vector2i(x, z)) == TILE_ROAD:
				s.append('<rect x="%.2f" y="%.2f" width="1.02" height="1.02" fill="%s"/>' % [float(x) - 0.01, float(z) - 0.01, pal.road])
	# Crisp road-center dashed lane lines, restrained GOST crosswalk zebras & half-lane stop-lines (car avenues only!)
	var is_car_road := func(cx: int, cz: int) -> bool:
		return grid.is_inside(Vector2i(cx, cz)) and int(grid.kind_at(Vector2i(cx, cz))) == TILE_ROAD and not _is_pedestrian_plaza(mid, cx, cz)
	var has_car_arm := func(cx: int, cz: int, dx: int, dz: int) -> bool:
		for step_k in 4:
			if not is_car_road.call(cx + dx * step_k, cz + dz * step_k):
				return false
		return true
	var placed_h_zebras: Dictionary = {}
	var placed_v_zebras: Dictionary = {}
	for z in range(2, grid.CELLS - 2):
		for x in range(2, grid.CELLS - 2):
			if not is_car_road.call(x, z):
				continue
			# A. Horizontal straight avenue (triggered once per column at top curb edge z)
			if not is_car_road.call(x, z - 1):
				var rw := 0
				while z + rw < grid.CELLS and rw < 5 and is_car_road.call(x, z + rw):
					rw += 1
				if rw >= 2 and rw <= 4 and z + rw < grid.CELLS:
					var straight_h: bool = (
						is_car_road.call(x - 1, z) and is_car_road.call(x + 1, z)
						and not is_car_road.call(x - 1, z - 1) and not is_car_road.call(x - 1, z + rw)
						and not is_car_road.call(x + 1, z - 1) and not is_car_road.call(x + 1, z + rw)
					)
					if straight_h:
						var y0 := float(z)
						var y1 := float(z + rw)
						var yc := y0 + float(rw) * 0.5
						var west_zebra := false
						var east_zebra := false
						if mid != "mkad_highway":
							if is_car_road.call(x + 2, z):
								var n_cross: bool = has_car_arm.call(x + 2, z - 1, 0, -1)
								var s_cross: bool = has_car_arm.call(x + 2, z + rw, 0, 1)
								west_zebra = n_cross or s_cross
							if is_car_road.call(x - 2, z):
								var n_cross_e: bool = has_car_arm.call(x - 2, z - 1, 0, -1)
								var s_cross_e: bool = has_car_arm.call(x - 2, z + rw, 0, 1)
								east_zebra = n_cross_e or s_cross_e
						if (west_zebra or east_zebra) and x - int(placed_h_zebras.get(z, -99)) >= 5:
							placed_h_zebras[z] = x
							var span_y := float(rw) - 0.42
							var nb := maxi(4, roundi(span_y / 0.38))
							var step_y := span_y / float(nb)
							var bar_h := step_y * 0.50
							for bi in nb:
								var by := y0 + 0.21 + (float(bi) + 0.5) * step_y - bar_h * 0.5
								s.append('<rect x="%.2f" y="%.2f" width="0.48" height="%.2f" fill="#dde1e6" opacity="0.70"/>' % [float(x) + 0.26, by, bar_h])
							if west_zebra:
								var st_y := yc + 0.08
								var st_h := maxf(0.2, (y1 - 0.21) - st_y)
								s.append('<rect x="%.2f" y="%.2f" width="0.09" height="%.2f" fill="#dde1e6" opacity="0.76"/>' % [float(x) - 0.14, st_y, st_h])
							if east_zebra:
								var st_y_e := y0 + 0.21
								var st_h_e := maxf(0.2, (yc - 0.08) - st_y_e)
								s.append('<rect x="%.2f" y="%.2f" width="0.09" height="%.2f" fill="#dde1e6" opacity="0.76"/>' % [float(x) + 1.05, st_y_e, st_h_e])
						elif not (west_zebra or east_zebra):
							var clear_junc: bool = (
								not is_car_road.call(maxi(0, x - 3), z - 1) and not is_car_road.call(mini(grid.CELLS - 1, x + 3), z - 1)
								and not is_car_road.call(maxi(0, x - 3), z + rw) and not is_car_road.call(mini(grid.CELLS - 1, x + 3), z + rw)
							)
							if clear_junc and x % 2 == 0:
								s.append('<rect x="%.2f" y="%.2f" width="0.56" height="0.06" fill="#eaedf0"/>' % [float(x) + 0.22, yc - 0.03])
							elif clear_junc and mid in ["moscow_city", "kremlin_finale"] and x % 11 == 5:
								s.append('<rect x="%.2f" y="%.2f" width="0.65" height="0.06" fill="#f5c842" opacity="0.72"/>' % [float(x) + 0.18, y1 - 0.22])

			# B. Vertical straight avenue (triggered once per row at left curb edge x)
			if not is_car_road.call(x - 1, z):
				var rw_v := 0
				while x + rw_v < grid.CELLS and rw_v < 5 and is_car_road.call(x + rw_v, z):
					rw_v += 1
				if rw_v >= 2 and rw_v <= 4 and x + rw_v < grid.CELLS:
					var straight_v: bool = (
						is_car_road.call(x, z - 1) and is_car_road.call(x, z + 1)
						and not is_car_road.call(x - 1, z - 1) and not is_car_road.call(x + rw_v, z - 1)
						and not is_car_road.call(x - 1, z + 1) and not is_car_road.call(x + rw_v, z + 1)
					)
					if straight_v:
						var x0 := float(x)
						var x1 := float(x + rw_v)
						var xc := x0 + float(rw_v) * 0.5
						var north_zebra := false
						var south_zebra := false
						if mid != "mkad_highway":
							if is_car_road.call(x, z + 2):
								var w_cross: bool = has_car_arm.call(x - 1, z + 2, -1, 0)
								var e_cross: bool = has_car_arm.call(x + rw_v, z + 2, 1, 0)
								north_zebra = w_cross or e_cross
							if is_car_road.call(x, z - 2):
								var w_cross_s: bool = has_car_arm.call(x - 1, z - 2, -1, 0)
								var e_cross_s: bool = has_car_arm.call(x + rw_v, z - 2, 1, 0)
								south_zebra = w_cross_s or e_cross_s
						if (north_zebra or south_zebra) and z - int(placed_v_zebras.get(x, -99)) >= 5:
							placed_v_zebras[x] = z
							var span_x := float(rw_v) - 0.42
							var nb_v := maxi(4, roundi(span_x / 0.38))
							var step_x := span_x / float(nb_v)
							var bar_w := step_x * 0.50
							for bi in nb_v:
								var bx := x0 + 0.21 + (float(bi) + 0.5) * step_x - bar_w * 0.5
								s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="0.48" fill="#dde1e6" opacity="0.70"/>' % [bx, float(z) + 0.26, bar_w])
							if north_zebra:
								var st_x := x0 + 0.21
								var st_w := maxf(0.2, (xc - 0.08) - st_x)
								s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="0.09" fill="#dde1e6" opacity="0.76"/>' % [st_x, float(z) - 0.14, st_w])
							if south_zebra:
								var st_x_s := xc + 0.08
								var st_w_s := maxf(0.2, (x1 - 0.21) - st_x_s)
								s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="0.09" fill="#dde1e6" opacity="0.76"/>' % [st_x_s, float(z) + 1.05, st_w_s])
						elif not (north_zebra or south_zebra):
							var clear_junc_v: bool = (
								not is_car_road.call(x - 1, maxi(0, z - 3)) and not is_car_road.call(x - 1, mini(grid.CELLS - 1, z + 3))
								and not is_car_road.call(x + rw_v, maxi(0, z - 3)) and not is_car_road.call(x + rw_v, mini(grid.CELLS - 1, z + 3))
							)
							if clear_junc_v and z % 2 == 0:
								s.append('<rect x="%.2f" y="%.2f" width="0.06" height="0.56" fill="#eaedf0"/>' % [xc - 0.03, float(z) + 0.22])

	# Biome floor details
	if mid == "arbat":
		# Warm historic Old Arbat cobblestone promenade, granite curbs, MID forecourt & Gogolevsky boulevard beds
		s.append('<rect x="25.6" y="14.8" width="3.8" height="3.6" rx="0.18" fill="#b8ac9c" stroke="#dfd3c2" stroke-width="0.12"/>')
		s.append('<rect x="25.9" y="15.1" width="3.2" height="3.0" rx="0.10" fill="#8c8276"/>')
		s.append('<rect x="20.9" y="15.0" width="4.2" height="16.0" fill="#cfc0ab"/>')
		s.append('<rect x="21.15" y="15.0" width="3.7" height="16.0" fill="#876350"/>')
		s.append('<rect x="15.0" y="19.9" width="16.0" height="6.2" fill="#cfc0ab"/>')
		s.append('<rect x="15.0" y="20.15" width="16.0" height="5.7" fill="#926c57"/>')
		for ci in range(15, 31):
			if ci % 2 == 0:
				s.append('<rect x="%.2f" y="20.30" width="0.95" height="5.40" fill="#845f4b" opacity="0.34"/>' % float(ci))
		s.append('<rect x="15.25" y="20.42" width="15.5" height="5.16" fill="none" stroke="#dfd0bc" stroke-width="0.14" opacity="0.78"/>')
		s.append('<rect x="17.7" y="21.7" width="2.6" height="2.6" rx="0.14" fill="#5e524b" stroke="#e6b868" stroke-width="0.10" opacity="0.88"/>')
		s.append('<circle cx="23.0" cy="23.0" r="2.05" fill="#7c5947" stroke="#e8bc72" stroke-width="0.14" opacity="0.90"/>')
		s.append('<circle cx="23.0" cy="23.0" r="1.25" fill="#99715a" stroke="#f2d69c" stroke-width="0.09" opacity="0.82"/>')
		s.append('<rect x="8.5" y="16.5" width="2.6" height="13.0" rx="0.25" fill="#3f6632" stroke="#b9ad9b" stroke-width="0.14" opacity="0.90"/>')
		s.append('<rect x="9.35" y="16.7" width="0.9" height="12.6" fill="#b4a694" opacity="0.82"/>')
	elif mid == "zil_factory":
		# Continuous edge-to-edge ZIL industrial freight rail line (y=0..48) + gravel embankments + 2 road level crossings
		# Off-road crushed-gravel embankment shoulders (North y=0..12, South y=33..48)
		s.append('<rect x="23.36" y="0.0" width="1.28" height="12.0" fill="#524e4a" opacity="0.88"/>')
		s.append('<rect x="23.36" y="33.0" width="1.28" height="15.0" fill="#524e4a" opacity="0.88"/>')
		# Continuous inner track bed from North edge to South edge
		s.append('<rect x="23.56" y="0.0" width="0.88" height="48.0" fill="#3a3d42" opacity="0.88"/>')
		# Concrete road-rail level crossing decks + yellow hazard stripes at North (y=12..15) & South (y=30..33) avenues
		for cross_y: float in [12.0, 30.0]:
			s.append('<rect x="23.34" y="%.1f" width="1.32" height="3.0" fill="#686d73" opacity="0.92"/>' % cross_y)
			s.append('<rect x="23.22" y="%.1f" width="0.10" height="3.0" fill="#e6a82e" opacity="0.88"/>' % cross_y)
			s.append('<rect x="24.68" y="%.1f" width="0.10" height="3.0" fill="#e6a82e" opacity="0.88"/>' % cross_y)
		# Wooden sleepers every 0.5 tiles (omitted under the flush concrete road-crossing decks)
		for ri in range(0, 96):
			var ry := float(ri) * 0.5 + 0.18
			if (ry >= 12.0 and ry <= 14.9) or (ry >= 30.0 and ry <= 32.9):
				continue
			s.append('<rect x="23.56" y="%.2f" width="0.88" height="0.13" fill="#6b523b" opacity="0.86"/>' % ry)
		# Continuous steel rails + dark flange grooves edge-to-edge (y=0..48)
		s.append('<rect x="23.69" y="0.0" width="0.13" height="48.0" fill="#262a2f" opacity="0.85"/>')
		s.append('<rect x="24.18" y="0.0" width="0.13" height="48.0" fill="#262a2f" opacity="0.85"/>')
		s.append('<rect x="23.72" y="0.0" width="0.07" height="48.0" fill="#bcc4cc"/>')
		s.append('<rect x="24.21" y="0.0" width="0.07" height="48.0" fill="#bcc4cc"/>')
	elif mid == "vdnh_park":
		# Symmetrical VDNKh exhibition parterre lawns, stone walkways & floral carpets
		for q: Array in [
			[14.5, 14.3, 6.9, 6.2],
			[26.6, 14.3, 5.0, 6.2],
			[14.5, 26.4, 6.9, 5.2],
			[26.6, 26.4, 5.0, 5.2],
		]:
			var qx := float(q[0])
			var qy := float(q[1])
			var qw := float(q[2])
			var qh := float(q[3])
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.35" fill="#4f6d42" stroke="#cfc1a5" stroke-width="0.14"/>' % [qx, qy, qw, qh])
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.22" fill="#5d7e4a" opacity="0.72"/>' % [qx + 0.45, qy + 0.45, qw - 0.90, qh - 0.90])
		# Crimson & gold exhibition tulip carpet strips flanking the Central Alley
		for fl: Array in [
			[15.2, 15.0, 1.3, 4.6, "#b84540"],
			[19.6, 15.0, 1.1, 4.4, "#d6a43e"],
			[15.2, 27.1, 1.3, 3.8, "#d6a43e"],
			[19.6, 27.1, 1.1, 3.8, "#b84540"],
			[27.2, 27.1, 1.1, 3.8, "#b84540"],
			[29.8, 27.1, 1.1, 3.8, "#d6a43e"],
			[27.1, 14.9, 1.2, 4.2, "#c85b6a"],
		]:
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.25" fill="%s" opacity="0.58"/>' % [float(fl[0]), float(fl[1]), float(fl[2]), float(fl[3]), str(fl[4])])
		# Grand Central Exhibition Alley + Fountain Plaza in warm cream limestone & granite tiles
		s.append('<rect x="21.9" y="13.9" width="4.2" height="18.2" rx="0.14" fill="#d8cbb2"/>')
		s.append('<rect x="22.15" y="14.1" width="3.7" height="17.8" fill="#baa98e"/>')
		s.append('<rect x="16.9" y="20.9" width="14.2" height="5.2" rx="0.18" fill="#d8cbb2"/>')
		s.append('<rect x="17.15" y="21.15" width="13.7" height="4.7" rx="0.12" fill="#c2b296"/>')
		# Geometric stone paving joints along plaza & alley
		for px_l in range(18, 31, 2):
			s.append('<rect x="%.2f" y="21.2" width="0.06" height="4.6" fill="#9c8c72" opacity="0.52"/>' % float(px_l))
		for pz_l in range(15, 32, 2):
			s.append('<rect x="22.2" y="%.2f" width="3.6" height="0.06" fill="#9c8c72" opacity="0.52"/>' % float(pz_l))
		# Double-ring golden Friendship of Peoples Fountain Medallion
		s.append('<circle cx="24" cy="23.5" r="2.45" fill="#d8cbb2" stroke="#b88d3a" stroke-width="0.12"/>')
		s.append('<circle cx="24" cy="23.5" r="2.05" fill="#dba944"/>')
		s.append('<circle cx="24" cy="23.5" r="1.45" fill="none" stroke="#fff0c2" stroke-width="0.09" opacity="0.72"/>')
		# Vostok Rocket orbital stone apron
		s.append('<circle cx="30.5" cy="17.5" r="2.35" fill="#7c8791" opacity="0.72" stroke="#52f2e0" stroke-width="0.09"/>')
		s.append('<circle cx="30.5" cy="17.5" r="1.75" fill="none" stroke="#d8cbb2" stroke-width="0.08" stroke-dasharray="0.45 0.25" opacity="0.75"/>')
		# Substation "Kosmos-66" telemetry pad south of Vostok rocket at (30, 20)
		s.append('<rect x="29.1" y="19.2" width="2.7" height="1.8" fill="#2f3e44" opacity="0.86"/>')
		s.append('<rect x="29.1" y="19.2" width="2.7" height="1.8" fill="none" stroke="#52f2e0" stroke-width="0.11" stroke-dasharray="0.45 0.25" opacity="0.72"/>')
	elif mid == "msu_hills":
		# Seamless Sparrow Hills granite University Square + MSU Forecourt + Axial Overlook Promenade
		s.append('<rect x="13.95" y="21.90" width="18.10" height="4.20" rx="0.16" fill="#cfc6b6"/>')
		s.append('<rect x="19.90" y="18.90" width="7.20" height="3.30" rx="0.16" fill="#cfc6b6"/>')
		s.append('<rect x="20.90" y="25.90" width="5.20" height="6.20" rx="0.16" fill="#cfc6b6"/>')
		s.append('<rect x="14.12" y="22.14" width="17.76" height="3.72" rx="0.10" fill="#9b9183"/>')
		s.append('<rect x="20.14" y="19.14" width="6.72" height="3.10" rx="0.10" fill="#9b9183"/>')
		s.append('<rect x="21.14" y="25.80" width="4.72" height="6.12" rx="0.10" fill="#9b9183"/>')
		for sx in range(15, 32, 2):
			s.append('<rect x="%.2f" y="22.18" width="0.06" height="3.64" fill="#82786a" opacity="0.55"/>' % float(sx))
		s.append('<rect x="14.18" y="23.97" width="17.64" height="0.06" fill="#82786a" opacity="0.55"/>')
		# Central circular University Square Medallion at (23.5, 24.0)
		s.append('<circle cx="23.5" cy="24.0" r="1.68" fill="#cfc6b6"/>')
		s.append('<circle cx="23.5" cy="24.0" r="1.44" fill="#7e766b"/>')
		s.append('<circle cx="23.5" cy="24.0" r="0.96" fill="none" stroke="#c49a4c" stroke-width="0.10" opacity="0.88"/>')
		s.append('<circle cx="23.5" cy="24.0" r="0.34" fill="#c49a4c" opacity="0.90"/>')
		# Architectural granite steps descending south of msu_overlook toward Kosygina St
		for st_y: float in [30.25, 30.65, 31.05, 31.45]:
			s.append('<rect x="21.35" y="%.2f" width="4.30" height="0.12" fill="#cfc6b6" opacity="0.82"/>' % st_y)
	elif mid == "kremlin_finale":
		# Top-Center Kremlin Citadel & Boss Spawn Plaza
		s.append('<circle cx="24" cy="5.2" r="5.6" fill="#4f1622" opacity="0.82"/>')
		s.append('<circle cx="24" cy="5.2" r="4.8" fill="none" stroke="#b83b4a" stroke-width="0.18" opacity="0.7"/>')
		# Grand Red Square cobblestone plaza
		s.append('<rect x="16" y="24" width="16" height="8" fill="#4f3b38"/>')
		# 3 RKN Fortification line concrete pads (West, Center, East at z=20..21)
		for fx in [5.5, 19.5, 33.5]:
			s.append('<rect x="%.1f" y="19.7" width="9.0" height="2.6" fill="#3a2a38" opacity="0.85"/>' % fx)
			s.append('<rect x="%.1f" y="19.7" width="9.0" height="0.16" fill="#d92be8" opacity="0.65"/>' % fx)
	elif mid == "moscow_city":
		# Afimall glass plaza & glowing cyan geometric esplanade
		s.append('<rect x="19" y="13" width="11" height="6" fill="#2c455c"/>')
		s.append('<circle cx="24.5" cy="16.0" r="2.4" fill="#1e5678" stroke="#5ef0ff" stroke-width="0.16" opacity="0.88"/>')
		s.append('<rect x="22" y="21" width="5" height="6" fill="#325e78"/>')
	elif mid == "mkad_highway":
		# Divided MKAD motorway edge lines & lane dividers
		for ez: float in [18.10, 20.90, 23.10, 25.90]:
			s.append('<rect x="0" y="%.2f" width="48" height="0.08" fill="#f5c842" opacity="0.70"/>' % ez)
		for dz_l: float in [19.0, 20.0, 24.0, 25.0]:
			s.append('<line x1="0" y1="%.2f" x2="48" y2="%.2f" stroke="#eaedf0" stroke-width="0.07" stroke-dasharray="0.9 0.9" opacity="0.78"/>' % [dz_l, dz_l])
		# IKEA Belaya Dacha customer parking lot stripes (x=19..25, z=9..13)
		s.append('<rect x="19.2" y="9.2" width="5.6" height="3.6" fill="#444b54" opacity="0.84"/>')
		for px in range(20, 25):
			s.append('<rect x="%.2f" y="9.5" width="0.07" height="1.25" fill="#f5c842" opacity="0.75"/>' % float(px))
			s.append('<rect x="%.2f" y="11.2" width="0.07" height="1.25" fill="#f5c842" opacity="0.75"/>' % float(px))
		# Roadside Gas Station forecourt apron markings (x=4..10, z=15..18)
		s.append('<rect x="4.2" y="15.2" width="5.6" height="2.6" fill="#464d56" opacity="0.84"/>')
		s.append('<rect x="4.3" y="15.3" width="5.4" height="0.08" fill="#e03c28" opacity="0.78"/>')
		# Secret Lab BD-14 bio-hazard concrete compound pad (x=19..26, z=34..40)
		s.append('<rect x="19.2" y="34.2" width="6.6" height="5.4" fill="#36423d" opacity="0.82"/>')
		s.append('<rect x="19.2" y="34.2" width="6.6" height="5.4" fill="none" stroke="#52ff9a" stroke-width="0.11" stroke-dasharray="0.6 0.35" opacity="0.58"/>')
	elif mid == "ostankino":
		# Granite park promenade connecting Ostankino TV Tower plaza across the central arch bridge to South Avenue
		s.append('<rect x="22.86" y="16.85" width="2.28" height="14.25" fill="#747f8c"/>')
		s.append('<rect x="23.02" y="16.95" width="1.96" height="14.05" fill="#646f7c"/>')

	# Concrete slabs under starting yards
	if mid == "kremlin_finale":
		var kr_depots := [
			{"r": Rect2(16, 10, 16, 9), "fill": "#6e686d", "trim": "#d92be8"}, # RKN Base (Upper Center)
			{"r": Rect2(4, 38, 11, 9), "fill": "#9a958d", "trim": "#e03646"},  # Order Base (Bottom Left)
			{"r": Rect2(34, 38, 11, 9), "fill": "#9a958d", "trim": "#2b6ee8"}  # Syndicate Base (Bottom Right)
		]
		for kd: Dictionary in kr_depots:
			var r: Rect2 = kd.r
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="0.86"/>' % [r.position.x, r.position.y, r.size.x, r.size.y, kd.fill])
			s.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="none" stroke="%s" stroke-width="0.14" opacity="0.42"/>' % [r.position.x, r.position.y, r.size.x, r.size.y, kd.trim])
			for jx in int(r.size.x):
				s.append('<rect x="%.2f" y="%.1f" width="0.025" height="%.1f" fill="#6b6e70" opacity="0.55"/>' % [r.position.x + jx, r.position.y, r.size.y])
			for jz in int(r.size.y):
				s.append('<rect x="%.1f" y="%.2f" width="%.1f" height="0.025" fill="#6b6e70" opacity="0.55"/>' % [r.position.x, r.position.y + jz, r.size.x])
	else:
		for depot: Vector2 in [Vector2(0, 0), Vector2(39, 39)]:
			s.append('<rect x="%.1f" y="%.1f" width="9" height="9" fill="#9a958d" opacity="0.85"/>' % [depot.x, depot.y])
			for j in 9:
				s.append('<rect x="%.2f" y="%.1f" width="0.03" height="9" fill="#6b6e70"/>' % [depot.x + j, depot.y])
				s.append('<rect x="%.1f" y="%.2f" width="9" height="0.03" fill="#6b6e70"/>' % [depot.x, depot.y + j])

	# Architectural paved granite/concrete station forecourts under every capture point
	for mc: Vector2i in grid.metro_cells:
		s.append('<rect x="%.2f" y="%.2f" width="2.50" height="2.50" rx="0.22" fill="#6b7078" stroke="#b6bcc4" stroke-width="0.10" opacity="0.90"/>' % [
			float(mc.x) - 0.75, float(mc.y) - 0.75
		])
		s.append('<rect x="%.2f" y="%.2f" width="1.26" height="1.26" rx="0.10" fill="#2c3038" fill-opacity="0.62"/>' % [
			float(mc.x) - 0.13, float(mc.y) - 0.13
		])
	if mid == "zil_factory":
		for gc: Vector2i in grid.metro_cells:
			s.append('<rect x="%.2f" y="%.2f" width="2.70" height="2.70" rx="0.24" fill="none" stroke="#f0b83a" stroke-width="0.13" stroke-dasharray="0.45 0.25" opacity="0.84"/>' % [
				float(gc.x) - 0.85, float(gc.y) - 0.85
			])

	# AO under landmarks & ruins (with paved university courtyard aprons on msu_hills)
	if mid == "msu_hills":
		for plot: Rect2i in grid.ruins:
			s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" rx="0.25" fill="#a49c8f" stroke="#c8c0b2" stroke-width="0.10"/>' % [
				plot.position.x - 0.55, plot.position.y - 0.55, plot.size.x + 1.10, plot.size.y + 1.10
			])
	for plot: Rect2i in grid.landmark_plots.values():
		s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#2d2926" fill-opacity="0.65"/>' % [
			plot.position.x - 0.16, plot.position.y - 0.16, plot.size.x + 0.32, plot.size.y + 0.32
		])
	for plot: Rect2i in grid.ruins:
		s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#3b3632" fill-opacity="0.65"/>' % [
			plot.position.x - 0.15, plot.position.y - 0.15, plot.size.x + 0.30, plot.size.y + 0.30
		])

	# Cutout for water strip if present
	if bool(pal.has_water):
		var wz := int(pal.water_z)
		var wh := int(pal.water_h)
		if mid == "ostankino":
			s.append('<rect x="14" y="%d" width="9" height="%d" fill="#ff00ff"/>' % [wz, wh])
			s.append('<rect x="25" y="%d" width="7" height="%d" fill="#ff00ff"/>' % [wz, wh])
		else:
			s.append('<rect x="0" y="%d" width="48" height="%d" fill="#ff00ff"/>' % [wz, wh])

	s.append('</svg>')
	var img := Image.new()
	if img.load_svg_from_string("".join(s)) != OK:
		push_error("Не удалось создать атлас биома: " + mid)
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func populate(parent: Node3D, grid: Node) -> Dictionary:
	var mid := str(grid.map_id)
	var art := DistrictArt.Pieces.new()
	var lithium_lamps: Dictionary = {}
	var step: float = grid.STEP
	var half: float = grid.HALF_WORLD
	var pal: Dictionary = THEME_PALETTES.get(mid, THEME_PALETTES["arbat"])

	art.part("ground", Vector3(0.0, -2.28 if mid == "moscow_city" else -1.86, 0.0), Vector3(1200.0, 0.44, 1200.0), Color(pal.patch))
	if not atlas_cache.has(mid):
		if atlas_cache.size() >= 2:
			atlas_cache.clear()
		atlas_cache[mid] = _build_atlas(grid)

	var paving := ShaderMaterial.new()
	paving.shader = GroundShader
	paving.set_shader_parameter("atlas", atlas_cache[mid])
	paving.set_shader_parameter("grain", Grain)
	paving.set_shader_parameter("square_enabled", 1.0 if mid in ["kremlin_finale", "vdnh_park", "arbat"] else 0.0)
	preload("res://scripts/district_weather.gd").apply_paving_pbr(paving)
	var base_mesh := PlaneMesh.new()
	base_mesh.size = Vector2.ONE * half * 2.0
	var ground := MeshInstance3D.new()
	ground.name = "Улицы и площади"
	ground.mesh = base_mesh
	ground.material_override = paving
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)

	# Optional canal / pond water plane ("Москва-река" name auto-binds DayNight reflections)
	if bool(pal.has_water):
		var wz := float(pal.water_z)
		var wh := float(pal.water_h)
		var wx0 := 14.0 if mid == "ostankino" else 0.0
		var ww := 18.0 if mid == "ostankino" else 48.0
		var w_mesh := PlaneMesh.new()
		w_mesh.size = Vector2(ww * step + 0.6, wh * step + 0.6)
		w_mesh.subdivide_width = 16
		w_mesh.subdivide_depth = 12
		var flow := ShaderMaterial.new()
		flow.shader = FlowShader
		var water_node := MeshInstance3D.new()
		water_node.name = "Москва-река"
		water_node.mesh = w_mesh
		water_node.material_override = flow
		water_node.position = Vector3((wx0 + ww * 0.5) * step - half, -1.72 if mid == "moscow_city" else -0.78, (wz + wh * 0.5) * step - half)
		water_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(water_node)

		# Draw bridges across canal / pond
		var bridge_xs := [13.0, 24.5, 36.0] if mid == "moscow_city" else ([24.0] if mid == "ostankino" else [13.0, 24.5, 35.0])
		for bx in bridge_xs:
			var bpos := Vector3(bx * step - half, 0.0, (wz + wh * 0.5) * step - half)
			if mid == "moscow_city" and absf(bx - 24.5) < 1.0:
				# Bespoke Blender Bagration glazed sky-bridge
				art.place_glb("city_bagration_bridge", Transform3D(Basis.IDENTITY, bpos))
				for lz in [-4.2, 0.0, 4.2]:
					art.part("lamp_pool", bpos + Vector3(0.0, 0.07, lz), Vector3(6.2, 1.0, 3.8), Color("#4fe8ff"))
			elif mid == "moscow_city":
				# Flanked cyber road bridges with granite parapets, piers & streetlamps
				var span_z := wh * step + 2.0
				art.box(bpos + Vector3(0.0, -0.14, 0.0), Vector3(9.2, 0.36, span_z), Color("#2d3642"))
				for sx in [-4.15, 4.15]:
					for sz in [-2.6, 2.6]:
						art.box(bpos + Vector3(sx, -1.04, sz), Vector3(0.75, 2.16, 1.45), Color("#586370"))
				for sx in [-4.45, 4.45]:
					art.box(bpos + Vector3(sx, 0.28, 0.0), Vector3(0.32, 0.44, span_z), Color("#4e5a68"))
					art.part("city_lamp", bpos + Vector3(sx * 0.94, 0.53, 0.0), Vector3(0.09, 0.06, span_z - 0.6), Color("#4fe8ff"))
					for sz in [-3.4, 3.4]:
						art.box(bpos + Vector3(sx, 1.45, sz), Vector3(0.11, 2.35, 0.11), Color("#26313d"))
						art.part("city_lamp", bpos + Vector3(sx * 0.93, 2.58, sz), Vector3(0.42, 0.12, 0.16), Color("#5ef0ff"))
						art.part("lamp_pool", bpos + Vector3(sx * 0.62, 0.07, sz), Vector3(3.6, 1.0, 3.6), Color("#4fe8ff"))
			elif mid == "ostankino":
				# Bespoke Blender HQ Granite Twin-Arch Park Bridge centered on the Ostankino TV Tower axis
				art.place_glb("ostankino_pond_bridge", Transform3D(Basis.IDENTITY, bpos))
				for lz_o: float in [-4.5, 0.0, 4.5]:
					art.part("lamp_pool", bpos + Vector3(0.0, 0.07, lz_o), Vector3(4.2, 1.0, 3.4), Color("#ffe09e"))
			elif mid == "kremlin_finale":
				var span_z_kr := wh * step + 2.0
				art.box(bpos + Vector3(0.0, -0.14, 0.0), Vector3(9.4, 0.36, span_z_kr), Color("#2c3138"))
				for sx: float in [-4.25, 4.25]:
					for sz: float in [-2.6, 2.6]:
						art.box(bpos + Vector3(sx, -0.58, sz), Vector3(0.82, 1.24, 1.50), Color("#6e5c52"))
				for sx: float in [-4.50, 4.50]:
					art.box(bpos + Vector3(sx, 0.30, 0.0), Vector3(0.36, 0.48, span_z_kr), Color("#7d2e26"))
					art.part("city_lamp", bpos + Vector3(sx * 0.94, 0.56, 0.0), Vector3(0.09, 0.06, span_z_kr - 0.6), Color("#ffcf66"))
					for sz: float in [-3.4, 3.4]:
						art.box(bpos + Vector3(sx, 1.50, sz), Vector3(0.12, 2.40, 0.12), Color("#262224"))
						art.part("city_lamp", bpos + Vector3(sx * 0.92, 2.68, sz), Vector3(0.38, 0.16, 0.18), Color("#ffcf66"))
						art.part("lamp_pool", bpos + Vector3(sx * 0.60, 0.07, sz), Vector3(3.6, 1.0, 3.6), Color("#ffcf66"))
			else:
				var bw := 6.2
				art.box(bpos + Vector3(0.0, 0.05, 0.0), Vector3(bw, 0.24, wh * step + 1.4), Color("#3b444f"))

		# Kremlin granite embankments & red-brick merlon wall along Moskva River banks
		if mid == "kremlin_finale":
			var z_north_kr := wz * step - half - 0.14
			var z_south_kr := (wz + wh) * step - half + 0.14
			for span: Vector2i in [Vector2i(0, 11), Vector2i(15, 22), Vector2i(27, 33), Vector2i(37, 48)]:
				var cx_k := (float(span.x + span.y) * 0.5) * step - half
				var slen_k := float(span.y - span.x) * step
				for bz_k: float in [z_north_kr, z_south_kr]:
					var is_nk: bool = bz_k < (wz + wh * 0.5) * step - half
					art.box(Vector3(cx_k, -0.34, bz_k + (0.28 if is_nk else -0.28)), Vector3(slen_k, 0.96, 0.66), Color("#5c4f48"))
					art.box(Vector3(cx_k, 0.24, bz_k), Vector3(slen_k, 0.44, 0.34), Color("#852e26") if is_nk else Color("#6e625a"))
					art.part("city_lamp", Vector3(cx_k, 0.49, bz_k), Vector3(slen_k - 0.3, 0.06, 0.08), Color("#ffcf66") if is_nk else Color("#34f5d8"))
				# Kremlin wall merlons along the north bank facing the river
				var mx_k := float(span.x) * step - half + 1.2
				var mx_end := float(span.y) * step - half - 1.0
				while mx_k <= mx_end:
					art.box(Vector3(mx_k, 0.66, z_north_kr), Vector3(0.68, 0.42, 0.34), Color("#8f2f25"))
					art.box(Vector3(mx_k, 0.90, z_north_kr), Vector3(0.74, 0.09, 0.38), Color("#ded4c3"))
					mx_k += 1.65

		# Full 4-sided granite & emerald pond embankments framing both open Ostankino Pond basins (x = 14..23 & 25..32)
		if mid == "ostankino":
			var z_north_ost := wz * step - half - 0.14
			var z_south_ost := (wz + wh) * step - half + 0.14
			for span: Vector2i in [Vector2i(14, 23), Vector2i(25, 32)]:
				var cx_o := (float(span.x + span.y) * 0.5) * step - half
				var slen_o := float(span.y - span.x) * step
				for bz_o: float in [z_north_ost, z_south_ost]:
					var is_no: bool = bz_o < (wz + wh * 0.5) * step - half
					art.box(Vector3(cx_o, -0.34, bz_o + (0.28 if is_no else -0.28)), Vector3(slen_o, 0.96, 0.62), Color("#525b66"))
					art.box(Vector3(cx_o, 0.22, bz_o), Vector3(slen_o, 0.40, 0.30), Color("#7c8692"))
					art.part("city_lamp", Vector3(cx_o, 0.44, bz_o), Vector3(slen_o - 0.3, 0.05, 0.07), Color("#5effa8"))
				var lx_o := (float(span.x + span.y) * 0.5) * step - half
				for side_o in 2:
					var bz_o := z_north_ost if side_o == 0 else z_south_ost
					var arm_o := 0.24 if side_o == 0 else -0.24
					art.box(Vector3(lx_o, 1.30, bz_o), Vector3(0.10, 2.15, 0.10), Color("#232c35"))
					art.part("city_lamp", Vector3(lx_o, 2.38, bz_o + arm_o), Vector3(0.16, 0.10, 0.42), Color("#5effa8"))
					art.part("lamp_pool", Vector3(lx_o, 0.05, bz_o + (-1.1 if side_o == 0 else 1.1)), Vector3(3.6, 1.0, 3.2), Color("#5effa8"))
			# West (x=14) & East (x=32) granite pond end-walls separating West & East Avenues cleanly from the water
			var cz_o := (wz + wh * 0.5) * step - half
			var zlen_o := wh * step + 0.56
			for end_i in 2:
				var bx_o := (14.0 * step - half - 0.14) if end_i == 0 else (32.0 * step - half + 0.14)
				var in_dir := 0.28 if end_i == 0 else -0.28
				art.box(Vector3(bx_o + in_dir, -0.34, cz_o), Vector3(0.62, 0.96, zlen_o), Color("#525b66"))
				art.box(Vector3(bx_o, 0.22, cz_o), Vector3(0.30, 0.40, zlen_o), Color("#7c8692"))
				art.part("city_lamp", Vector3(bx_o, 0.44, cz_o), Vector3(0.07, 0.05, zlen_o - 0.3), Color("#5effa8"))

		# Granite canal embankments, parapets & cyber waterfront lamps along moscow_city banks
		if mid == "moscow_city":
			var z_north := wz * step - half - 0.14
			var z_south := (wz + wh) * step - half + 0.14
			for span: Vector2i in [Vector2i(0, 11), Vector2i(15, 22), Vector2i(27, 34), Vector2i(38, 48)]:
				var cx := (float(span.x + span.y) * 0.5) * step - half
				var slen := float(span.y - span.x) * step
				for bz: float in [z_north, z_south]:
					var is_n: bool = bz < (wz + wh * 0.5) * step - half
					art.box(Vector3(cx, -0.84, bz + (0.28 if is_n else -0.28)), Vector3(slen, 1.96, 0.64), Color("#444d59"))
					art.box(Vector3(cx, 0.22, bz), Vector3(slen, 0.42, 0.30), Color("#636e7d"))
					art.part("city_lamp", Vector3(cx, 0.45, bz), Vector3(slen - 0.3, 0.06, 0.09), Color("#4fe8ff"))
				var lx := float(span.x) * step - half + 2.4
				var lx_end := float(span.y) * step - half - 2.0
				while lx <= lx_end:
					for side_i in 2:
						var bz := z_north if side_i == 0 else z_south
						var arm_dir := 0.26 if side_i == 0 else -0.26
						art.box(Vector3(lx, 1.35, bz), Vector3(0.11, 2.25, 0.11), Color("#26313d"))
						art.part("city_lamp", Vector3(lx, 2.45, bz + arm_dir), Vector3(0.16, 0.10, 0.46), Color("#5ef0ff"))
						art.part("lamp_pool", Vector3(lx, 0.05, bz + (-1.1 if side_i == 0 else 1.1)), Vector3(3.4, 1.0, 3.0), Color("#4fe8ff"))
					lx += 7.2

	# Build unique architectural landmarks per biome + grounded ContactAO pads
	_build_biome_landmarks(art, grid, mid, parent)
	if mid == "moscow_city":
		for i in grid.metro_cells.size():
			var dc_pos: Vector3 = grid.cell_center(grid.metro_cells[i])
			art.place_glb("city_datacenter_node", Transform3D(Basis.IDENTITY, dc_pos))
			art.part("lamp_pool", dc_pos + Vector3(0.0, 0.05, 0.0), Vector3(4.8, 1.0, 4.8), Color("#4fe8ff"))
		# Moscow-City avenue streetlamps, illuminated citylight totems, granite planters & glass sky-arches
		for lx_c: float in [6.0, 17.5, 31.5, 42.0]:
			for lz_c: float in [9.6, 13.4, 32.6, 36.4]:
				var lp := Vector3(lx_c * step - half, 0.0, lz_c * step - half)
				art.box(lp + Vector3(0.0, 1.55, 0.0), Vector3(0.12, 3.1, 0.12), Color("#24303c"))
				art.part("city_lamp", lp + Vector3(0.0, 3.12, 0.0), Vector3(0.58, 0.12, 0.18), Color("#5ef0ff"))
				art.part("lamp_pool", lp + Vector3(0.0, 0.06, 0.0), Vector3(4.2, 1.0, 4.2), Color("#4fe8ff"))
		# Illuminated cyber-totem billboards & granite planters framing Afimall Plaza & avenues
		var totems := [
			Vector2(18.5, 15.5), Vector2(30.5, 13.5), Vector2(18.5, 18.4), Vector2(30.5, 18.4),
			Vector2(14.5, 18.5), Vector2(33.5, 18.5), Vector2(14.5, 29.5), Vector2(33.5, 29.5)
		]
		for ti in totems.size():
			var tp := Vector3(totems[ti].x * step - half, 0.0, totems[ti].y * step - half)
			var tcol := Color("#4fe8ff") if ti % 2 == 0 else Color("#ffd27d")
			art.box(tp + Vector3(0.0, 1.35, 0.0), Vector3(0.62, 2.7, 0.18), Color("#1e2834"))
			art.part("city_lamp", tp + Vector3(0.0, 1.48, 0.0), Vector3(0.52, 1.85, 0.22), tcol)
			# Adjacent granite planter with sculpted greenery tucked inside the sidewalk cell
			var px_off := -0.46 if totems[ti].x > 24.0 else 0.46
			art.box(tp + Vector3(px_off, 0.24, 0.0), Vector3(0.68, 0.48, 0.68), Color("#58626e"))
			art.box(tp + Vector3(px_off, 0.60, 0.0), Vector3(0.54, 0.36, 0.54), Color("#366c44"))
		# Sleek glass-and-steel sky-arches spanning the Central Bagration Avenue from sidewalk curbs
		for az_c: float in [8.5, 29.5, 38.5]:
			var ap := Vector3(24.5 * step - half, 0.0, az_c * step - half)
			for sx: float in [-5.35, 5.35]:
				art.box(ap + Vector3(sx, 2.2, 0.0), Vector3(0.42, 4.4, 0.55), Color("#263442"))
			art.box(ap + Vector3(0.0, 4.45, 0.0), Vector3(11.2, 0.42, 0.72), Color("#2e4052"))
			art.part("glass", ap + Vector3(0.0, 4.52, 0.0), Vector3(10.6, 0.24, 1.15), Color("#4688ab"))
			art.part("city_lamp", ap + Vector3(0.0, 4.22, 0.0), Vector3(10.4, 0.08, 0.14), Color("#4fe8ff"))
	elif mid == "mkad_highway":
		for i in grid.metro_cells.size():
			var chk_pos: Vector3 = grid.cell_center(grid.metro_cells[i])
			var chk_yaw := PI * 0.5 if i == 1 else 0.0
			art.place_glb("mkad_checkpoint_post", Transform3D(Basis(Vector3.UP, chk_yaw), chk_pos))
			art.part("lamp_pool", chk_pos + Vector3(0.0, 0.05, 0.0), Vector3(4.4, 1.0, 4.4), Color("#ffc468"))
		# 4 MKAD overhead motorway gantries with ALL 8 support legs resting strictly on TILE_ASH shoulders/medians
		var gantry_specs: Array = [
			[15.0, 7.5, 0.0],
			[32.0, 14.5, 0.0],
			[38.5, 19.5, PI * 0.5],
			[8.5, 24.5, PI * 0.5]
		]
		for gs: Array in gantry_specs:
			var gpos := Vector3(float(gs[0]) * step - half, 0.0, float(gs[1]) * step - half)
			art.place_glb("mkad_highway_gantry", Transform3D(Basis(Vector3.UP, float(gs[2])), gpos))
		# 4 Parked logistics semi-trucks: 2 backed cleanly into IKEA East loading docks, 1 at Gas Station lay-by, 1 at East warehouse apron
		var truck_specs: Array = [
			[26.8, 6.1, PI * 0.5],
			[26.8, 7.9, PI * 0.5],
			[5.6, 16.0, PI * 0.5],
			[38.5, 27.2, -PI * 0.5]
		]
		for ts: Array in truck_specs:
			var tpos := Vector3(float(ts[0]) * step - half, 0.0, float(ts[1]) * step - half)
			art.place_glb("mkad_semi_truck", Transform3D(Basis(Vector3.UP, float(ts[2])), tpos))
		# Continuous concrete New Jersey barriers along the divided MKAD central median (z = 22.0)
		var med_z := 22.0 * step - half
		var med_spans: Array[Vector2] = [
			Vector2(1.0, 12.2), Vector2(17.4, 20.4), Vector2(24.6, 29.2), Vector2(34.4, 47.0)
		]
		for ms: Vector2 in med_spans:
			var mcx := (ms.x + ms.y) * 0.5 * step - half
			var mlen := (ms.y - ms.x) * step
			art.box(Vector3(mcx, 0.36, med_z), Vector3(mlen, 0.72, 0.44), Color("#8c9196"))
			art.box(Vector3(mcx, 0.74, med_z), Vector3(mlen, 0.10, 0.46), Color("#e6a82e"))
		# Tall twin-arm galvanized MKAD motorway light masts along the central median projecting over BOTH carriageways
		for lx_m: float in [3.5, 9.5, 18.8, 26.8, 36.5, 43.5]:
			var mlp := Vector3(lx_m * step - half, 0.0, med_z)
			art.box(mlp + Vector3(0.0, 2.10, 0.0), Vector3(0.14, 4.2, 0.14), Color("#464f59"))
			art.box(mlp + Vector3(0.0, 4.18, 0.0), Vector3(0.10, 0.10, 2.30), Color("#464f59"))
			for arm_z: float in [-1.15, 1.15]:
				art.part("city_lamp", mlp + Vector3(0.0, 4.16, arm_z), Vector3(0.28, 0.12, 0.56), Color("#ffc468"))
				art.part("lamp_pool", mlp + Vector3(0.0, 0.06, arm_z * 2.2), Vector3(4.6, 1.0, 4.2), Color("#ffbe5c"))
	elif mid == "ostankino":
		for i in grid.metro_cells.size():
			var rel_pos: Vector3 = grid.cell_center(grid.metro_cells[i])
			art.place_glb("ostankino_relay_dish", Transform3D(Basis.IDENTITY, rel_pos))
			art.part("lamp_pool", rel_pos + Vector3(0.0, 0.05, 0.0), Vector3(4.6, 1.0, 4.6), Color("#5effa8"))
	elif mid == "kremlin_finale":
		for i in grid.metro_cells.size():
			var kr_pos: Vector3 = grid.cell_center(grid.metro_cells[i])
			art.place_glb("kremlin_banner_node", Transform3D(Basis.from_scale(Vector3(0.70, 0.88, 0.70)), kr_pos))
			art.part("lamp_pool", kr_pos + Vector3(0.0, 0.05, 0.0), Vector3(4.8, 1.0, 4.8), Color("#ffcf66"))
	else:
		for i in grid.metro_cells.size():
			var mc: Vector2i = grid.metro_cells[i]
			var yaw := 0.0
			if grid.is_inside(mc + Vector2i(0, 2)) and grid.kind_at(mc + Vector2i(0, 2)) == TILE_ROAD:
				yaw = 0.0
			elif grid.is_inside(mc + Vector2i(0, -2)) and grid.kind_at(mc + Vector2i(0, -2)) == TILE_ROAD:
				yaw = PI
			elif grid.is_inside(mc + Vector2i(-2, 0)) and grid.kind_at(mc + Vector2i(-2, 0)) == TILE_ROAD:
				yaw = -PI * 0.5
			elif grid.is_inside(mc + Vector2i(2, 0)) and grid.kind_at(mc + Vector2i(2, 0)) == TILE_ROAD:
				yaw = PI * 0.5
			_place_capture_structure(art, mid, grid.cell_center(mc), yaw)

	# Lithium & ground props
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x, z)
			var pos: Vector3 = grid.cell_center(cell)
			var k: int = grid.kind_at(cell)
			if k == TILE_LITHIUM:
				var first: int = art.transforms.get("lamp", []).size()
				DistrictArt._salvage(art, pos, step)
				lithium_lamps[cell] = Vector2i(first, art.transforms["lamp"].size() - first)

	# Ruin buildings (recorded into ruin_slices for Harvester demolition)
	DistrictArt.ruin_slices.clear()
	for idx in grid.ruins.size():
		var plot: Rect2i = grid.ruins[idx]
		var before := {}
		for shape_k: String in art.transforms:
			before[shape_k] = art.transforms[shape_k].size()
		var center: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
		var rotated := plot.size.y > plot.size.x
		art.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if rotated else 0.0), center)
		var w := maxf(float(plot.size.x), float(plot.size.y)) * step * 0.86
		var d := minf(float(plot.size.x), float(plot.size.y)) * step * 0.82
		_draw_biome_ruin(art, mid, w, d, plot.position.x * 7 + plot.position.y * 13, -1 if rotated else 1)
		art.frame = Transform3D.IDENTITY
		var slices := {}
		for shape_k: String in art.transforms:
			var start_i: int = int(before.get(shape_k, 0))
			var count_i: int = art.transforms[shape_k].size() - start_i
			if count_i > 0:
				slices[shape_k] = Vector2i(start_i, count_i)
		DistrictArt.ruin_slices[idx] = slices

	# Pre-register satire signboards and fixed biome props so biome_props, _ash_detail & trees never overlap them
	for s_spec: Dictionary in _biome_sign_specs(mid):
		grid.prop_cells[s_spec.cell] = "sign"
	if mid == "vdnh_park":
		for kc: Vector2i in [Vector2i(30, 18), Vector2i(30, 19), Vector2i(30, 20)]:
			grid.prop_cells[kc] = "kosmos"
	elif mid == "moscow_city":
		for mc_p: Vector2i in [Vector2i(19, 13), Vector2i(19, 14), Vector2i(20, 13), Vector2i(20, 14), Vector2i(18, 21), Vector2i(19, 21)]:
			grid.prop_cells[mc_p] = "city_prop"
	elif mid == "zil_factory":
		for rz in grid.CELLS:
			grid.prop_cells[Vector2i(23, rz)] = "rail"
			grid.prop_cells[Vector2i(24, rz)] = "rail"
		for rc_c: Vector2i in [Vector2i(22, 11), Vector2i(25, 11), Vector2i(22, 33), Vector2i(25, 33)]:
			grid.prop_cells[rc_c] = "rail_crossing"

	preload("res://scripts/biome_props.gd").populate(art, parent, grid, mid)
	# Sidewalk micro-details run AFTER biome_props so scooters/lamps/cones never overlap kiosks, bus stops or LED pylons
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x, z)
			if grid.kind_at(cell) == TILE_ASH:
				DistrictArt._ash_detail(art, grid, cell, grid.cell_center(cell))
	DistrictArt._periphery(art, grid, half)
	art.bake(parent)
	_spawn_monolith_fx(parent, mid)
	Weather.plant(parent, art.weeds, art.roof_sites, grid)
	_spawn_biome_signs(parent, grid, mid)
	preload("res://scripts/street_decals.gd").populate(parent, grid, "biome")
	return lithium_lamps


static func _place_capture_structure(art, mid: String, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	if mid == "arbat":
		# Classic Moscow street electrical switchboard / transformer substation («ЭЛЕКТРОЩИТОВАЯ ТП-11»)
		art.box(Vector3(0.0, 0.09, 0.0), Vector3(2.30, 0.18, 1.80), Color("#7a7e82"))
		art.box(Vector3(0.0, 1.16, 0.0), Vector3(1.86, 1.98, 1.36), Color("#d8b24c"))
		art.box(Vector3(0.0, 2.20, 0.0), Vector3(2.02, 0.16, 1.52), Color("#3a424a"))
		# Armored double steel doors + high-voltage yellow hazard stripe
		art.box(Vector3(0.0, 1.05, 0.70), Vector3(1.16, 1.48, 0.06), Color("#2b333c"))
		art.box(Vector3(0.0, 1.58, 0.74), Vector3(1.18, 0.16, 0.03), Color("#ffd84d"))
		art.box(Vector3(0.0, 0.42, 0.74), Vector3(1.18, 0.12, 0.03), Color("#ffd84d"))
		# Roof ceramic high-voltage insulators
		for ix: float in [-0.52, 0.0, 0.52]:
			art.part("round", Vector3(ix, 2.48, -0.18), Vector3(0.16, 0.44, 0.16), Color("#cfd6dc"))
			art.part("round", Vector3(ix, 2.72, -0.18), Vector3(0.22, 0.08, 0.22), Color("#7e8a96"))
		# Glowing amber/cyan status meter + warm ground pool
		art.part("city_lamp", Vector3(0.0, 1.86, 0.72), Vector3(0.62, 0.18, 0.06), Color("#ffd866"))
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.0), Vector3(4.6, 1.0, 4.6), Color("#ffd466"))
	elif mid == "zil_factory":
		# Industrial ZIL Dispatcher / BTI booth
		art.box(Vector3(0.0, 0.09, 0.0), Vector3(2.35, 0.18, 1.85), Color("#6a6e74"))
		art.box(Vector3(0.0, 0.68, 0.0), Vector3(2.05, 1.02, 1.55), Color("#7d4436"))
		art.box(Vector3(0.0, 1.66, 0.0), Vector3(2.05, 0.96, 1.55), Color("#2b343d"))
		art.part("glass", Vector3(0.0, 1.66, 0.80), Vector3(1.65, 0.62, 0.05), Color("#589ec2"))
		art.box(Vector3(0.0, 2.20, 0.0), Vector3(2.22, 0.16, 1.72), Color("#38424c"))
		art.part("city_lamp", Vector3(0.0, 2.42, 0.0), Vector3(0.32, 0.28, 0.32), Color("#ff9e38"))
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.0), Vector3(4.6, 1.0, 4.6), Color("#ffb052"))
	elif mid == "vdnh_park":
		# Stalinist park electrical distribution kiosk near the fountain («ЭЛЕКТРОУЗЕЛ»)
		art.box(Vector3(0.0, 0.10, 0.0), Vector3(2.25, 0.20, 1.78), Color("#8e857a"))
		art.box(Vector3(0.0, 1.18, 0.0), Vector3(1.88, 1.96, 1.44), Color("#dfd2b8"))
		art.box(Vector3(0.0, 2.22, 0.0), Vector3(2.08, 0.18, 1.62), Color("#dba944"))
		art.box(Vector3(0.0, 1.04, 0.74), Vector3(1.12, 1.44, 0.06), Color("#2a353e"))
		art.box(Vector3(0.0, 1.54, 0.78), Vector3(1.14, 0.14, 0.03), Color("#52f2e0"))
		art.part("city_lamp", Vector3(0.0, 1.88, 0.76), Vector3(0.66, 0.18, 0.06), Color("#52f2e0"))
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.0), Vector3(4.6, 1.0, 4.6), Color("#52f2e0"))
	elif mid == "msu_hills":
		# Sparrow Hills observation telemetry post («СМОТРОВАЯ МГУ») with warm amber/gold beacons
		art.box(Vector3(0.0, 0.12, 0.0), Vector3(2.30, 0.24, 1.80), Color("#8a8278"))
		art.box(Vector3(0.0, 0.92, 0.0), Vector3(1.75, 1.38, 1.38), Color("#c9bea8"))
		art.box(Vector3(0.0, 1.66, 0.0), Vector3(1.94, 0.14, 1.56), Color("#6d6860"))
		art.part("round", Vector3(0.0, 2.38, 0.0), Vector3(0.14, 1.35, 0.14), Color("#36424d"))
		art.part("city_lamp", Vector3(0.0, 3.08, 0.0), Vector3(0.36, 0.24, 0.36), Color("#ffd470"))
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.0), Vector3(4.2, 1.0, 4.2), Color("#ffd470"))
	else:
		art.frame = Transform3D.IDENTITY
		DistrictArt.place_metro_station_at(art, pos, yaw)
		return
	art.frame = Transform3D.IDENTITY


static func _plot_center(grid: Node, plot: Rect2i) -> Vector3:
	return grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * grid.STEP * 0.5


static func _draw_biome_ruin(art: DistrictArt.Pieces, mid: String, w: float, d: float, seed_v: int, blank_side: int = 0) -> void:
	match mid:
		"moscow_city":
			# Signature Moscow-City high-rise glass skyscraper annex (tiered curtain-wall tower + podium + neon crown)
			var palettes := [
				[Color("#1b2a3a"), Color("#3e88b8"), Color("#4fe8ff")], # Imperia / Federation sapphire glass
				[Color("#24201c"), Color("#c48638"), Color("#ffd27d")], # Mercury golden-bronze glass
				[Color("#172a28"), Color("#2c8e82"), Color("#5effc8")], # Evolution emerald-teal glass
				[Color("#1d2330"), Color("#5674a8"), Color("#78c8ff")]  # OKO / Neva steel-blue glass
			]
			var pal_c: Array = palettes[posmod(seed_v, palettes.size())]
			var c_frame: Color = pal_c[0]
			var c_glass: Color = pal_c[1]
			var c_neon: Color = pal_c[2]
			var h := 8.8 + float(seed_v % 4) * 1.55
			# Granite & glass podium stylobate
			art.box(Vector3(0, 0.85, 0), Vector3(w * 0.96, 1.7, d * 0.96), Color("#26303c"))
			art.part("city_lamp", Vector3(0, 1.72, 0), Vector3(w * 0.98, 0.08, d * 0.98), c_neon)
			# Main tall curtain-wall skyscraper shaft
			art.box(Vector3(0, 1.7 + h * 0.5, 0), Vector3(w * 0.80, h, d * 0.80), c_frame)
			art.part("glass", Vector3(0, 1.7 + h * 0.52, 0), Vector3(w * 0.84, h * 0.92, d * 0.74), c_glass)
			art.part("glass", Vector3(0, 1.7 + h * 0.52, 0), Vector3(w * 0.74, h * 0.92, d * 0.84), c_glass)
			# Horizontal illuminated floor bands + architectural mullions
			var bands := int(h / 2.2)
			for bi in range(1, bands):
				var by := 1.7 + float(bi) * 2.2
				art.box(Vector3(0, by, 0), Vector3(w * 0.86, 0.14, d * 0.86), c_frame)
				if bi % 2 == 1:
					art.part("city_lamp", Vector3(0, by + 0.35, d * 0.43), Vector3(w * 0.68, 0.14, 0.06), c_neon)
					art.part("city_lamp", Vector3(0, by + 0.35, -d * 0.43), Vector3(w * 0.68, 0.14, 0.06), c_neon)
			# Stepped penthouse crown + glowing neon parapet + aviation spire
			var top_y := 1.7 + h
			art.box(Vector3(0, top_y + 0.75, 0), Vector3(w * 0.56, 1.5, d * 0.56), c_frame)
			art.part("glass", Vector3(0, top_y + 0.75, 0), Vector3(w * 0.60, 1.2, d * 0.50), c_glass)
			art.part("city_lamp", Vector3(0, top_y + 1.54, 0), Vector3(w * 0.60, 0.14, d * 0.60), c_neon)
			art.box(Vector3(0, top_y + 2.65, 0), Vector3(0.14, 2.2, 0.14), Color("#7a8a9c"))
			art.part("city_lamp", Vector3(0, top_y + 3.80, 0), Vector3(0.22, 0.22, 0.22), Color("#ff4c58"))
		"zil_factory":
			# Classic brick ZIL factory workshop hall
			DistrictArt._factory_hall(art, w, d, seed_v)
		"mkad_highway":
			# Modern Belaya Dacha corrugated steel logistics distribution warehouse (3.5..4.2m tall)
			var wh_pals := [
				[Color("#475666"), Color("#f2c629"), Color("#2c3540")], # Logistics grey + yellow fascia
				[Color("#2b4d78"), Color("#e8ecf0"), Color("#1e2e44")], # Blue industrial hangar + white trim
				[Color("#545b62"), Color("#e87c24"), Color("#30363c")], # Graphite depot + orange stripe
				[Color("#3b525c"), Color("#4fe8ff"), Color("#223038")]  # Tech warehouse + cyan band
			]
			var wpal: Array = wh_pals[posmod(seed_v, wh_pals.size())]
			var c_wall: Color = wpal[0]
			var c_band: Color = wpal[1]
			var c_roof: Color = wpal[2]
			var wh := 3.5 + float(seed_v % 3) * 0.35
			# Concrete loading plinth + corrugated main hangar box
			art.box(Vector3(0, 0.18, 0), Vector3(w * 1.02, 0.36, d * 1.02), Color("#7a8086"))
			art.box(Vector3(0, 0.36 + wh * 0.5, 0), Vector3(w, wh, d), c_wall)
			# Bright upper fascia band & dark steel roof coping
			art.box(Vector3(0, 0.36 + wh - 0.34, 0), Vector3(w * 1.015, 0.42, d * 1.015), c_band)
			art.box(Vector3(0, 0.36 + wh + 0.10, 0), Vector3(w * 1.03, 0.22, d * 1.03), c_roof)
			# Vertical cladding pilaster ribs + roll-up aluminium loading dock doors on front & back
			var bays := clampi(roundi(w / 2.2), 2, 4)
			var bw := w / float(bays)
			for bi in bays:
				var bx := -w * 0.5 + (float(bi) + 0.5) * bw
				for s: int in [-1, 1]:
					var fz := float(s) * (d * 0.5 + 0.04)
					art.box(Vector3(bx, 1.15, fz), Vector3(bw * 0.58, 1.55, 0.08), Color("#adb6bf"))
					art.box(Vector3(bx, 2.02, fz + float(s) * 0.08), Vector3(bw * 0.66, 0.14, 0.26), c_roof)
					art.box(Vector3(bx, 0.36, fz + float(s) * 0.10), Vector3(bw * 0.62, 0.22, 0.22), Color("#585e64"))
			# Rooftop industrial HVAC unit
			art.box(Vector3(0, 0.36 + wh + 0.46, 0), Vector3(minf(2.2, w * 0.38), 0.52, minf(1.6, d * 0.38)), c_roof)
		"ostankino":
			# High-tech modular pavilion / broadcast annex with plinth, pilasters, canopy & rooftop HVAC
			var h := 3.6 + float(seed_v % 2) * 1.2
			art.box(Vector3(0, 0.24, 0), Vector3(w * 1.04, 0.48, d * 1.04), Color("#2c333b"))
			art.box(Vector3(0, 0.48 + h * 0.5, 0), Vector3(w, h, d), Color("#3d4650"))
			art.box(Vector3(0, 0.48 + h + 0.16, 0), Vector3(w * 1.06, 0.32, d * 1.06), Color("#242a32"))
			for px: float in [-w * 0.42, 0.0, w * 0.42]:
				art.box(Vector3(px, 0.48 + h * 0.5, d * 0.51), Vector3(0.20, h, 0.12), Color("#56626e"))
				art.box(Vector3(px, 0.48 + h * 0.5, -d * 0.51), Vector3(0.20, h, 0.12), Color("#56626e"))
			art.part("glass", Vector3(0, 0.48 + h * 0.48, d * 0.505), Vector3(w * 0.78, h * 0.34, 0.05), Color("#264454"))
			art.part("city_lamp", Vector3(0, 0.48 + h * 0.76, d * 0.52), Vector3(w * 0.76, 0.20, 0.06), Color("#68f29e"))
			art.box(Vector3(0, 1.38, d * 0.62), Vector3(minf(1.8, w * 0.45), 0.14, 0.46), Color("#262e36"))
			art.box(Vector3(0, 0.48 + h + 0.54, 0), Vector3(minf(1.8, w * 0.40), 0.44, minf(1.4, d * 0.40)), Color("#2b323b"))
		"kremlin_finale":
			# Multi-story Moscow stone facade with granite plinth, pilasters, cornice, canopy & audio-reactive windows
			var floors := 3 + (seed_v % 2)
			var h := float(floors) * 1.55 + 0.9
			art.box(Vector3(0, 0.32, 0), Vector3(w * 1.05, 0.64, d * 1.05), Color("#363136"))
			art.box(Vector3(0, h * 0.5, 0), Vector3(w, h, d), Color("#4c454a"))
			art.box(Vector3(0, h + 0.18, 0), Vector3(w * 1.07, 0.36, d * 1.07), Color("#2e272c"))
			art.box(Vector3(0, h + 0.44, 0), Vector3(w * 0.94, 0.16, d * 0.94), Color("#6e6468"))
			art.box(Vector3(0, h + 0.72, 0), Vector3(minf(1.9, w * 0.38), 0.48, minf(1.5, d * 0.38)), Color("#342e33"))
			for sx_p: float in [-w * 0.47, w * 0.47]:
				for sz_p: float in [-d * 0.47, d * 0.47]:
					art.box(Vector3(sx_p, h * 0.5, sz_p), Vector3(0.24, h, 0.24), Color("#665d62"))
			art.box(Vector3(0, 1.42, d * 0.58), Vector3(minf(1.7, w * 0.42), 0.14, 0.42), Color("#2d262b"))
			for fl in floors:
				var wy := 1.05 + float(fl) * 1.45
				var cols := maxi(2, int(w / 1.45))
				for ci in cols:
					var wx := -w * 0.36 + (w * 0.72 * float(ci) / maxf(1.0, float(cols - 1)))
					var wcol := Color(0.95, 0.80, 0.48, 0.85) if ((fl + ci + seed_v) % 2 == 0) else Color(0.32, 0.96, 0.86, 0.85)
					art.part("city_lamp", Vector3(wx, wy, d * 0.506), Vector3(0.76, 0.72, 0.06), wcol)
					art.part("city_lamp", Vector3(wx, wy, -d * 0.506), Vector3(0.76, 0.72, 0.06), wcol)
				var s_cols := maxi(2, int(d / 1.45))
				for si in s_cols:
					var wz := -d * 0.36 + (d * 0.72 * float(si) / maxf(1.0, float(s_cols - 1)))
					var scol := Color(0.95, 0.80, 0.48, 0.85) if ((fl + si + seed_v) % 2 == 0) else Color(0.32, 0.96, 0.86, 0.85)
					art.part("city_lamp", Vector3(w * 0.506, wy, wz), Vector3(0.06, 0.72, 0.76), scol)
					art.part("city_lamp", Vector3(-w * 0.506, wy, wz), Vector3(0.06, 0.72, 0.76), scol)
		"msu_hills":
			# Stately 3-story Stalinist Moscow State University faculty & dormitory wing matching MSU Main
			var msu_walls := [Color("#cbb998"), Color("#d4c5a6"), Color("#c2b18f")]
			var c_stone: Color = msu_walls[posmod(seed_v, msu_walls.size())]
			var c_trim := Color("#e0d4bc")
			var c_gran := Color("#6d473d")
			var c_roof := Color("#2e3742")
			var floors := 3
			var wall_h := 4.2 + float(seed_v % 2) * 0.55
			# Stepped red granite plinth
			art.box(Vector3(0.0, 0.26, 0.0), Vector3(w * 1.04, 0.52, d * 1.04), c_gran)
			# Main ashlar limestone masonry block
			art.box(Vector3(0.0, 0.52 + wall_h * 0.5, 0.0), Vector3(w, wall_h, d), c_stone)
			# Travertine corner piers & vertical pilasters on long facades
			for sx_p: float in [-w * 0.47, w * 0.47]:
				for sz_p: float in [-d * 0.47, d * 0.47]:
					art.box(Vector3(sx_p, 0.52 + wall_h * 0.5, sz_p), Vector3(0.24, wall_h, 0.24), c_trim)
			var piers := maxi(2, int(w / 1.85))
			for pi in piers:
				var px_p := -w * 0.34 + (w * 0.68 * float(pi) / maxf(1.0, float(piers - 1)))
				art.box(Vector3(px_p, 0.52 + wall_h * 0.5, d * 0.505), Vector3(0.18, wall_h, 0.10), c_trim)
				art.box(Vector3(px_p, 0.52 + wall_h * 0.5, -d * 0.505), Vector3(0.18, wall_h, 0.10), c_trim)
			# Classical overhanging cornice + travertine roof parapet
			art.box(Vector3(0.0, 0.52 + wall_h + 0.14, 0.0), Vector3(w * 1.06, 0.28, d * 1.06), c_trim)
			art.box(Vector3(0.0, 0.52 + wall_h + 0.40, 0.0), Vector3(w * 0.94, 0.24, d * 0.94), c_stone)
			# Standing-seam slate-zinc roof + raised central Stalinist attic
			art.box(Vector3(0.0, 0.52 + wall_h + 0.62, 0.0), Vector3(w * 0.88, 0.22, d * 0.88), c_roof)
			art.box(Vector3(0.0, 0.52 + wall_h + 0.98, 0.0), Vector3(w * 0.44, 0.56, d * 0.56), c_trim)
			art.box(Vector3(0.0, 0.52 + wall_h + 1.32, 0.0), Vector3(w * 0.48, 0.14, d * 0.60), c_roof)
			# Front classical portico canopy & stone entry steps on +Z
			art.box(Vector3(0.0, 1.38, d * 0.58), Vector3(minf(1.85, w * 0.40), 0.16, 0.44), c_trim)
			art.box(Vector3(0.0, 0.16, d * 0.58), Vector3(minf(1.95, w * 0.42), 0.28, 0.48), c_gran)
			# 3 tiers of tall academic windows on all 4 facades (cool dark glass + warm lit lecture rooms)
			for fl in floors:
				var wy := 1.05 + float(fl) * (wall_h * 0.295)
				var wcols := maxi(3, int(w / 1.35))
				for ci in wcols:
					var wx := -w * 0.37 + (w * 0.74 * float(ci) / maxf(1.0, float(wcols - 1)))
					var lit := ((fl * 3 + ci + seed_v) % 5 == 0)
					if lit:
						art.part("city_lamp", Vector3(wx, wy, d * 0.506), Vector3(0.56, 0.72, 0.06), Color(1.0, 0.84, 0.50, 0.88))
						art.part("city_lamp", Vector3(wx, wy, -d * 0.506), Vector3(0.56, 0.72, 0.06), Color(1.0, 0.84, 0.50, 0.88))
					else:
						art.part("glass", Vector3(wx, wy, d * 0.506), Vector3(0.56, 0.72, 0.05), Color("#1f3344"))
						art.part("glass", Vector3(wx, wy, -d * 0.506), Vector3(0.56, 0.72, 0.05), Color("#1f3344"))
				var scols := maxi(2, int(d / 1.40))
				for si in scols:
					var wz := -d * 0.34 + (d * 0.68 * float(si) / maxf(1.0, float(scols - 1)))
					var lit_s := ((fl * 2 + si + seed_v) % 4 == 0)
					if lit_s:
						art.part("city_lamp", Vector3(w * 0.506, wy, wz), Vector3(0.06, 0.72, 0.56), Color(1.0, 0.84, 0.50, 0.88))
						art.part("city_lamp", Vector3(-w * 0.506, wy, wz), Vector3(0.06, 0.72, 0.56), Color(1.0, 0.84, 0.50, 0.88))
					else:
						art.part("glass", Vector3(w * 0.506, wy, wz), Vector3(0.05, 0.72, 0.56), Color("#1f3344"))
						art.part("glass", Vector3(-w * 0.506, wy, wz), Vector3(0.05, 0.72, 0.56), Color("#1f3344"))
		_:
			DistrictArt._street_house(art, w, d, seed_v, (seed_v % 2) == 0, blank_side)


static func _build_biome_landmarks(art: DistrictArt.Pieces, grid: Node, mid: String, parent: Node3D = null) -> void:
	if _landmark_ao_mat == null:
		_landmark_ao_mat = ShaderMaterial.new()
		_landmark_ao_mat.shader = ContactAO
		_landmark_ao_mat.render_priority = 1
		_landmark_ao_mat.set_shader_parameter("rect_shape", true)
		_landmark_ao_mat.set_shader_parameter("darkness", 0.54)
	for lname: String in grid.landmark_plots:
		var plot: Rect2i = grid.landmark_plots[lname]
		var c := _plot_center(grid, plot)
		if is_instance_valid(parent):
			var ao_mesh := PlaneMesh.new()
			ao_mesh.size = Vector2(float(plot.size.x) * float(grid.STEP) * 1.14, float(plot.size.y) * float(grid.STEP) * 1.14)
			var ao := MeshInstance3D.new()
			ao.name = lname + "_AO"
			ao.mesh = ao_mesh
			ao.material_override = _landmark_ao_mat
			ao.position = Vector3(c.x, 0.024, c.z)
			ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(ao)
		match lname:
			"mid_tower":
				art.place_glb("arbat_mid_tower", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(7.6, 1.0, 7.6), Color("#ffd27d"))
			"arbat_stage":
				art.place_glb("arbat_stage", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(5.6, 1.0, 5.6), Color("#4fe8ff"))
			"city_fed":
				art.place_glb("city_federation_tower", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(8.2, 1.0, 7.6), Color("#4fe8ff"))
			"city_evo":
				art.place_glb("city_evolution_tower", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(8.0, 1.0, 8.0), Color("#4fe8ff"))
			"city_mercury":
				art.place_glb("city_mercury_tower", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(8.0, 1.0, 8.0), Color("#ffc468"))
			"zil_tower40":
				art.place_glb("zil_tower40", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(9.4, 1.0, 9.4), Color("#ff9852"))
			"zil_crane":
				art.place_glb("zil_crane", Transform3D(Basis.IDENTITY, c))
			"zil_hall":
				art.place_glb("zil_factory_hall", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(9.2, 1.0, 7.2), Color("#ffb86c"))
			"mkad_ikea":
				art.place_glb("mkad_ikea_hangar", Transform3D(Basis.from_scale(Vector3(0.82, 0.88, 0.72)), c))
			"mkad_secret_lab":
				art.place_glb("mkad_secret_lab", Transform3D(Basis.from_scale(Vector3(0.86, 0.90, 0.78)), c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(11.6, 1.0, 7.6), Color("#52ff9a"))
			"mkad_warehouse":
				# Fallback generic warehouse hangar
				art.box(c + Vector3(0, 2.4, 0), Vector3(10.8, 4.8, 6.8), Color("#4a5866"))
				art.box(c + Vector3(0, 4.2, 0), Vector3(11.0, 0.8, 7.0), Color("#f2c629"))
				art.part("city_lamp", c + Vector3(0, 2.8, 3.45), Vector3(5.2, 0.65, 0.1), Color("#ffe169"))
			"vdnh_arch":
				art.place_glb("vdnh_arch", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(5.4, 1.0, 7.2), Color("#ffd873"))
			"vdnh_fountain":
				art.place_glb("vdnh_fountain", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(5.6, 1.0, 5.6), Color("#ffd873"))
			"vdnh_rocket":
				art.place_glb("vdnh_rocket", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(7.4, 1.0, 7.4), Color("#ff8c42"))
			"ostankino_tower":
				art.place_glb("ostankino_tv_tower", Transform3D(Basis.IDENTITY, c))
			"ostankino_studio":
				art.place_glb("ostankino_studio", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(9.6, 1.0, 7.2), Color("#5effa8"))
			"msu_main":
				art.place_glb("msu_main", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(10.5, 1.0, 8.5), Color("#ffd278"))
			"msu_overlook":
				art.place_glb("msu_overlook", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.05, 0.0), Vector3(7.2, 1.0, 5.2), Color("#ffd873"))
			"kremlin_spasskaya":
				art.place_glb("kremlin_spasskaya", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(8.2, 1.0, 8.2), Color("#ffcf66"))
			"kremlin_basil":
				art.place_glb("kremlin_basil", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(8.4, 1.0, 8.4), Color("#ffbe5c"))
			"ai_citadel":
				art.place_glb("kremlin_ai_citadel", Transform3D(Basis.IDENTITY, c))
				art.part("lamp_pool", c + Vector3(0.0, 0.06, 0.0), Vector3(11.6, 1.0, 11.6), Color("#34f5d8"))

	# Bonus biome atmosphere: floating SEELE/RKN cyber monoliths over open park plazas (clear of tower silhouettes & swans!)
	for ms: Array in _monolith_specs(mid):
		art.place_glb("ostankino_rkn_monolith", Transform3D(Basis(Vector3.UP, float(ms[1])), Vector3(ms[0])))


static func _monolith_specs(mid: String) -> Array:
	if mid == "ostankino":
		return [
			[Vector3(-13.0, 5.2, -14.0), 0.32],
			[Vector3(12.0, 5.6, -13.0), -0.38],
			[Vector3(-6.0, 5.2, 5.0), 0.22]
		]
	if mid == "kremlin_finale":
		return [
			[Vector3(-15.0, 5.4, 6.0), 0.28],
			[Vector3(15.0, 5.6, 6.0), -0.32],
			[Vector3(-14.0, 5.6, -26.0), 0.20]
		]
	return []


static func _spawn_monolith_fx(parent: Node3D, mid: String) -> void:
	var specs := _monolith_specs(mid)
	if specs.is_empty():
		return
	var mmi := parent.get_node_or_null("District_ostankino_rkn_monolith") as MultiMeshInstance3D
	if mmi == null or mmi.multimesh == null or mmi.multimesh.instance_count <= 0:
		return

	var base_positions: Array[Vector3] = []
	var base_yaws: PackedFloat32Array = PackedFloat32Array()
	for ms: Array in specs:
		base_positions.append(Vector3(ms[0]))
		base_yaws.append(float(ms[1]))

	var local_xf: Transform3D = mmi.get_meta("local_xf", Transform3D.IDENTITY)

	var em_mats: Array[StandardMaterial3D] = []
	if mmi.multimesh.mesh != null:
		for si in mmi.multimesh.mesh.get_surface_count():
			var sm := mmi.multimesh.mesh.surface_get_material(si) as StandardMaterial3D
			if sm != null and sm.emission_enabled:
				em_mats.append(sm)

	# 1. Counter-rotating glowing cyber halo ring materials (unshaded additive — zero WebGL2 light cost)
	var ring_sh := Shader.new()
	ring_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;
uniform vec3 ring_color = vec3(0.22, 1.0, 0.84);
uniform float intensity = 1.15;
void fragment() {
	float pulse = 0.78 + 0.22 * sin(TIME * 3.2 + UV.x * 18.8495);
	ALBEDO = ring_color * intensity * pulse;
	ALPHA = 0.72 * pulse;
}
"""
	var ring_mag_mat := ShaderMaterial.new()
	ring_mag_mat.shader = ring_sh
	ring_mag_mat.set_shader_parameter("ring_color", Vector3(1.0, 0.16, 0.46))
	ring_mag_mat.set_shader_parameter("intensity", 1.10)
	var ring_cyan_mat := ShaderMaterial.new()
	ring_cyan_mat.shader = ring_sh
	ring_cyan_mat.set_shader_parameter("ring_color", Vector3(0.20, 1.0, 0.84))
	ring_cyan_mat.set_shader_parameter("intensity", 1.20)

	var torus_up := TorusMesh.new()
	torus_up.inner_radius = 1.24
	torus_up.outer_radius = 1.38
	torus_up.rings = 24
	torus_up.ring_segments = 8
	var torus_lo := TorusMesh.new()
	torus_lo.inner_radius = 0.72
	torus_lo.outer_radius = 0.84
	torus_lo.rings = 20
	torus_lo.ring_segments = 8

	# 2. Shimmering downward anti-gravity repulsor beam cone
	var beam_sh := Shader.new()
	beam_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;
void fragment() {
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.35);
	float v_fade = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.08, UV.y);
	float wave = 0.62 + 0.38 * sin(UV.y * 22.0 - TIME * 5.2);
	ALBEDO = mix(vec3(0.20, 1.0, 0.84), vec3(1.0, 0.18, 0.48), UV.y * 0.45);
	ALPHA = edge * v_fade * wave * 0.44;
}
"""
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = beam_sh
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.48
	beam_mesh.bottom_radius = 1.48
	beam_mesh.height = 5.0
	beam_mesh.radial_segments = 16
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false

	# 3. Concentric holographic ground anchor ring directly below each hovering monolith
	var grd_sh := Shader.new()
	grd_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float rings = smoothstep(0.08, 0.0, abs(fract(r * 3.0 - TIME * 0.75) - 0.5)) * smoothstep(1.0, 0.20, r);
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * 0.48;
	ALBEDO = mix(vec3(0.20, 1.0, 0.84), vec3(1.0, 0.18, 0.48), smoothstep(0.28, 0.86, r));
	ALPHA = (rings * 0.62 + core) * smoothstep(1.0, 0.82, r);
}
"""
	var grd_mat := ShaderMaterial.new()
	grd_mat.shader = grd_sh
	var grd_mesh := PlaneMesh.new()
	grd_mesh.size = Vector2(4.6, 4.6)

	var holder: Node3D = preload("res://scripts/rkn_monolith_fx.gd").new()
	holder.name = "RknMonolithFX"
	var followers: Array[Node3D] = []
	var upper_rings: Array[Node3D] = []
	var lower_rings: Array[Node3D] = []
	var grounds: Array[Node3D] = []

	for i in specs.size():
		var bp: Vector3 = base_positions[i]
		var flw := Node3D.new()
		flw.name = "MonolithFollower_%d" % i
		flw.transform = Transform3D(Basis(Vector3.UP, base_yaws[i]), bp)

		var ru := MeshInstance3D.new()
		ru.mesh = torus_up
		ru.material_override = ring_mag_mat
		ru.position = Vector3(0.0, 2.70, 0.0)
		ru.rotation.x = 0.42
		ru.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flw.add_child(ru)

		var rl := MeshInstance3D.new()
		rl.mesh = torus_lo
		rl.material_override = ring_cyan_mat
		rl.position = Vector3(0.0, 0.30, 0.0)
		rl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flw.add_child(rl)

		var bm := MeshInstance3D.new()
		bm.mesh = beam_mesh
		bm.material_override = beam_mat
		bm.position = Vector3(0.0, -2.35, 0.0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flw.add_child(bm)

		holder.add_child(flw)
		followers.append(flw)
		upper_rings.append(ru)
		lower_rings.append(rl)

		var grd := MeshInstance3D.new()
		grd.name = "MonolithGround_%d" % i
		grd.mesh = grd_mesh
		grd.material_override = grd_mat
		grd.position = Vector3(bp.x, 0.08, bp.z)
		grd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(grd)
		grounds.append(grd)

	holder.setup_fx(mmi, base_positions, base_yaws, local_xf, followers, upper_rings, lower_rings, grounds, em_mats)
	parent.add_child(holder)


static func _biome_sign_specs(mid: String) -> Array:
	var presets := {
		"arbat": [
			{"cell": Vector2i(15, 19), "yaw": 0.0, "txt": "ЦОЙ ЖИВ,\nА НЕРВЫ НЕТ", "bd": Color("#ff9852")},
			{"cell": Vector2i(20, 15), "yaw": -0.3, "txt": "ТИШИНА ПОСЛЕ 23:00\nШТРАФ: ПЕРЦОВКА", "bd": Color("#ff6f52")}
		],
		"moscow_city": [
			{"cell": Vector2i(18, 18), "yaw": 0.0, "txt": "КРИПТА УПАЛА\nСТАВКА ВЫРОСЛА", "bd": Color("#4fe8ff")},
			{"cell": Vector2i(30, 18), "yaw": 0.35, "txt": "КОУЧИНГ-ЦЕНТР\nУСПЕШНЫЙ УСПЕХ 24/7", "bd": Color("#5cb8ff")}
		],
		"zil_factory": [
			{"cell": Vector2i(19, 16), "yaw": 0.0, "txt": "ЖК СЧАСТЬЕ У МКАДА\nСДАЧА В 202... Г.", "bd": Color("#f5a342")},
			{"cell": Vector2i(27, 24), "yaw": 0.4, "txt": "КАСКИ НАДЕТЬ!\nИПОТЕКА СДАНА", "bd": Color("#ff6f52")}
		],
		"mkad_highway": [
			{"cell": Vector2i(18, 11), "yaw": 0.0, "txt": "ИКЕА · ВРЕМЕННО\nНАВСЕГДА", "bd": Color("#4aa8ff")},
			{"cell": Vector2i(28, 27), "yaw": -0.25, "txt": "МКАД 14 КМ\nДАЛЬШЕ ЖИЗНИ НЕТ", "bd": Color("#ffd166")}
		],
		"vdnh_park": [
			{"cell": Vector2i(20, 20), "yaw": 0.0, "txt": "ФОНТАН ДРУЖБЫ\nТАРИФОВ ЖКХ", "bd": Color("#f2b844")},
			{"cell": Vector2i(28, 15), "yaw": -0.35, "txt": "УЛЕТЕТЬ ИЗ ИПОТЕКИ\nНЕ ПОЛУЧИТСЯ", "bd": Color("#ff9852")}
		],
		"ostankino": [
			{"cell": Vector2i(20, 15), "yaw": 0.0, "txt": "ШОУ «ПУСТЬ ПОДОЖДУТ»\nОШИБКА СОГЛАСОВАНИЯ", "bd": Color("#66f2a1")},
			{"cell": Vector2i(26, 28), "yaw": 0.2, "txt": "СЕТЕВОЙ СБОЙ\nВСЕ ПОДКЛЮЧЕНЫ", "bd": Color("#78d6ff")}
		],
		"msu_hills": [
			{"cell": Vector2i(20, 27), "yaw": 0.0, "txt": "КРАСИВЫЙ ВИД\nНА ВЕЧНУЮ ПРОБКУ", "bd": Color("#8fa9ff")},
			{"cell": Vector2i(18, 20), "yaw": -0.25, "txt": "СЧЁТ ЗА КАПРЕМОНТ:\n999 ТРЛН РУБ.", "bd": Color("#a8f26b")}
		],
		"kremlin_finale": [
			{"cell": Vector2i(15, 25), "yaw": 0.0, "txt": "ОБЩЕЕ ПЕРЕМИРИЕ\nДО КОНЦА РЕМОНТА", "bd": Color("#ffd166")},
			{"cell": Vector2i(32, 25), "yaw": 0.25, "txt": "ВНИМАНИЕ!\nДОСТУП ЗАБЛОКИРОВАН", "bd": Color("#a8f26b")}
		]
	}
	return presets.get(mid, [])


static func _spawn_biome_signs(parent: Node3D, grid: Node, mid: String) -> void:
	var holder := HumorProps.ensure_holder(parent)
	var s_list: Array = _biome_sign_specs(mid)
	for s: Dictionary in s_list:
		var pos: Vector3 = grid.cell_center(s.cell)
		HumorProps._make_sign(holder, pos, float(s.yaw), str(s.txt), Color("#131a21"), s.bd, Color("#f6eed9"), 2.10, 0.76, 48, 0.85)
