extends RefCounted

# Procedural Moscow Metro Underground Map Builder & 3D Art Populator:
#   - "metro_komsomolskaya" (Z2): grand marble hall, baroque chandeliers, stalled 4-car blue train, blast doors
#   - "metro_mayakovskaya" (M2): ribbed steel arches, flooded collector canal + steel bridges, steam pipes, blast doors

const DistrictArt := preload("res://scripts/district_art.gd")
const HumorProps := preload("res://scripts/moscow_humor_props.gd")
const MetroFloorShader := preload("res://scripts/metro_floor.gdshader")
const WaterShader := preload("res://scripts/moskva_water.gdshader")
const TrainAnimator := preload("res://scripts/metro_train_animator.gd")
const UnitModels := preload("res://scripts/unit_models.gd")


const TILE_ASH := 0
const TILE_ROAD := 1
const TILE_RUBBLE := 2
const TILE_LITHIUM := 4
const TILE_WATER := 5


static func _komsomolskaya_prop_cells() -> Dictionary:
	var p := {}
	for c: Vector2i in [
		Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1),
		Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2),
		Vector2i(9, 2),
		Vector2i(13, 4), Vector2i(13, 5), Vector2i(13, 7),
		Vector2i(5, 12), Vector2i(6, 12), Vector2i(8, 12),
		Vector2i(26, 17), Vector2i(28, 17),
		Vector2i(11, 28),
		Vector2i(36, 36), Vector2i(37, 36), Vector2i(44, 36), Vector2i(45, 36),
		Vector2i(42, 42)
	]:
		p[c] = true
	return p


static func _d6_prop_cells() -> Dictionary:
	var p := {}
	for c: Vector2i in [
		Vector2i(18, 16), Vector2i(24, 16), Vector2i(30, 16),
		Vector2i(35, 36), Vector2i(45, 36)
	]:
		p[c] = true
	return p


static func _gost74_prop_cells() -> Dictionary:
	var p := {}
	for c: Vector2i in [
		Vector2i(30, 4), Vector2i(35, 4), Vector2i(40, 4),
		Vector2i(24, 19), Vector2i(28, 19),
		Vector2i(26, 24),
		Vector2i(36, 36), Vector2i(45, 36)
	]:
		p[c] = true
	return p


static func build_grid(grid: Node, map_id: String) -> void:
	var cells: int = grid.CELLS
	grid._tiles.fill(TILE_RUBBLE)

	if not (map_id in ["metro_komsomolskaya", "metro_d6", "metro_gost74"]):
		# 1. Carve Player NW Base Hall (supports yard 2,2 and units 5..8,4..7) & AI SE Base Hall (supports all Commander SITES up to 47,47)
		_carve_rect(grid, Rect2i(1, 1, 13, 12), TILE_ASH)
		_carve_rect(grid, Rect2i(34, 35, 14, 13), TILE_ASH)
		_carve_rect(grid, Rect2i(30, 39, 4, 5), TILE_ASH)
		_carve_rect(grid, Rect2i(40, 31, 5, 4), TILE_ASH)

	var is_mayak := map_id == "metro_mayakovskaya"
	if map_id == "metro_d6":
		_build_d6_bunker_grid(grid)
	elif map_id == "metro_gost74":
		_build_gost74_grid(grid)
	elif map_id == "metro_komsomolskaya":
		_build_komsomolskaya_spec_op_grid(grid)
	elif not is_mayak:
		_build_komsomolskaya_grid(grid)
	else:
		_build_mayakovskaya_grid(grid)

	# Lithium seams near both bases + central platforms (omitted in all no-base underground raids: Z2, Z6, M2 & M6)
	if not (map_id in ["metro_komsomolskaya", "metro_d6", "metro_mayakovskaya", "metro_gost74"]):
		var ores := [
			Vector2i(10, 3), Vector2i(4, 10),
			Vector2i(24, 19), Vector2i(24, 28) if not is_mayak else Vector2i(29, 31),
			Vector2i(42, 32), Vector2i(32, 41)
		]
		for center: Vector2i in ores:
			_ore_field(grid, center)

	# Reserve terminal pads as RUBBLE (for Metro capture nodes, matching surface TRANSIT_STOPS)
	for mc: Vector2i in grid.metro_cells:
		grid._tiles[mc.y * cells + mc.x] = TILE_RUBBLE
		# Ensure a walkable ring around each terminal
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nc := mc + Vector2i(dx, dz)
				if grid.is_inside(nc) and grid.kind_at(nc) == TILE_RUBBLE:
					grid._tiles[nc.y * cells + nc.x] = TILE_ROAD

	# Lock blast doors initially (RUBBLE until their linked terminal is captured)
	for door: Dictionary in grid.blast_doors:
		for c: Vector2i in door.cells:
			grid._tiles[c.y * cells + c.x] = TILE_RUBBLE

	# Lock solid Z2/D6 architectural props so units never clip server banks, turnstiles or vault
	if map_id == "metro_komsomolskaya":
		for pc: Vector2i in _komsomolskaya_prop_cells():
			grid._tiles[pc.y * cells + pc.x] = TILE_RUBBLE
	elif map_id == "metro_d6":
		for pc: Vector2i in _d6_prop_cells():
			grid._tiles[pc.y * cells + pc.x] = TILE_RUBBLE
	elif map_id == "metro_gost74":
		for pc: Vector2i in _gost74_prop_cells():
			grid._tiles[pc.y * cells + pc.x] = TILE_RUBBLE


static func _build_d6_bunker_grid(grid: Node) -> void:
	# Sector 1: NW Insertion Airlock (covers spawn (5,5) and starting commando + carrier squad)
	_carve_rect(grid, Rect2i(2, 2, 12, 11), TILE_ASH)
	# North Feeder Tunnel -> Central D-6 Server Atrium
	_carve_rect(grid, Rect2i(14, 5, 9, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(19, 8, 4, 9), TILE_ROAD)

	# Sector 2: West Neglinka Bypass behind Door #0
	_carve_rect(grid, Rect2i(5, 13, 4, 18), TILE_ROAD)
	_carve_rect(grid, Rect2i(9, 26, 8, 4), TILE_ROAD)

	# Sector 3: Central D-6 Server Atrium with 6 reinforced bunker pillars (NO Komsomolskaya train!)
	_carve_rect(grid, Rect2i(17, 16, 16, 15), TILE_ASH)
	for pz: int in [19, 23, 27]:
		for px: int in [21, 28]:
			grid._tiles[pz * grid.CELLS + px] = TILE_RUBBLE

	# East Reactor Corridor -> South Vault Approach (sealed by Door #1 & Laser Gate #2)
	_carve_rect(grid, Rect2i(33, 20, 9, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(38, 24, 4, 12), TILE_ROAD)

	# Sector 4: Proxy Core Vault ((40,40) stays open & walkable while 3x3 Proxy Core sits at 41..43, 41..43)
	_carve_rect(grid, Rect2i(34, 36, 13, 11), TILE_ASH)

	grid.metro_cells.assign([Vector2i(12, 10), Vector2i(24, 23), Vector2i(36, 22)])
	grid.blast_doors.assign([
		{
			"idx": 0, "name": "Лазер-барьер Д-6 «Запад»", "terminal_idx": 0, "open": false,
			"horizontal": true, "cells": [Vector2i(5, 21), Vector2i(6, 21), Vector2i(7, 21), Vector2i(8, 21)],
			"center": grid.cell_center(Vector2i(6, 21)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 1, "name": "Шлюз «Неглинка-Юг»", "terminal_idx": 1, "open": false,
			"horizontal": true, "cells": [Vector2i(38, 29), Vector2i(39, 29), Vector2i(40, 29), Vector2i(41, 29)],
			"center": grid.cell_center(Vector2i(39, 29)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 2, "name": "Щит «Прокси-Ядро Д-6»", "terminal_idx": 2, "open": false, "is_laser": true,
			"horizontal": true, "cells": [Vector2i(38, 35), Vector2i(39, 35), Vector2i(40, 35), Vector2i(41, 35)],
			"center": grid.cell_center(Vector2i(39, 35)) + Vector3(1.0, 0.0, 0.0)
		}
	])

	grid.corridor_waypoints.assign([Vector2i(21, 12), Vector2i(24, 21), Vector2i(36, 22)])
	grid.crate_spots.assign([Vector2i(7, 27), Vector2i(20, 27), Vector2i(30, 18), Vector2i(36, 39)])
	grid.ruins.clear()


static func _build_gost74_grid(grid: Node) -> void:
	# Unique 1974 Lubyanka Secret Archive & BESM-6 Computing Complex (no subway train, no flooded canal)
	# Sector 1: NW Archive Reception & Freight Lift Lobby
	_carve_rect(grid, Rect2i(2, 2, 11, 11), TILE_ASH)
	# North Wing: Punchcard Gallery -> NE BESM-6 Mainframe Hall -> Door #0 Passage to Rotunda
	_carve_rect(grid, Rect2i(13, 5, 15, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(28, 3, 16, 13), TILE_ASH)
	_carve_rect(grid, Rect2i(30, 16, 4, 2), TILE_ROAD)

	# West Wing: Maintenance Corridor -> SW Microfilm Archive -> Door #1 Flanking Passage to Rotunda
	_carve_rect(grid, Rect2i(5, 13, 4, 15), TILE_ROAD)
	_carve_rect(grid, Rect2i(3, 28, 14, 13), TILE_ASH)
	_carve_rect(grid, Rect2i(17, 34, 8, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(21, 30, 4, 4), TILE_ROAD)

	# Central Sector: Analog Control Rotunda
	_carve_rect(grid, Rect2i(19, 18, 16, 12), TILE_ASH)

	# East Vault Approach -> Laser Door #2 -> SE Cast-Iron Breaker Vault
	_carve_rect(grid, Rect2i(35, 22, 7, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(38, 26, 4, 9), TILE_ROAD)
	_carve_rect(grid, Rect2i(35, 35, 12, 12), TILE_ASH)

	# Solid 1974 Archive Columns across NE Hall, SW Archive & Central Rotunda
	for pc: Vector2i in [
		Vector2i(32, 6), Vector2i(39, 6), Vector2i(32, 12), Vector2i(39, 12),
		Vector2i(6, 31), Vector2i(13, 31), Vector2i(6, 37), Vector2i(13, 37),
		Vector2i(22, 20), Vector2i(30, 20), Vector2i(22, 27), Vector2i(30, 27)
	]:
		grid._tiles[pc.y * grid.CELLS + pc.x] = TILE_RUBBLE

	grid.metro_cells.assign([Vector2i(41, 9), Vector2i(10, 34), Vector2i(26, 27)])
	grid.blast_doors.assign([
		{
			"idx": 0, "name": "Бронедверь ЭВМ-Зала", "terminal_idx": 0, "open": false,
			"horizontal": true, "cells": [Vector2i(30, 16), Vector2i(31, 16), Vector2i(32, 16), Vector2i(33, 16)],
			"center": grid.cell_center(Vector2i(31, 16)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 1, "name": "Шлюз Картотеки", "terminal_idx": 1, "open": false,
			"horizontal": true, "cells": [Vector2i(21, 31), Vector2i(22, 31), Vector2i(23, 31), Vector2i(24, 31)],
			"center": grid.cell_center(Vector2i(22, 31)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 2, "name": "Гермозал Рубильника ГОСТ-74", "terminal_idx": 2, "open": false, "is_laser": true,
			"horizontal": true, "cells": [Vector2i(38, 33), Vector2i(39, 33), Vector2i(40, 33), Vector2i(41, 33)],
			"center": grid.cell_center(Vector2i(39, 33)) + Vector3(1.0, 0.0, 0.0)
		}
	])

	grid.corridor_waypoints.assign([Vector2i(20, 7), Vector2i(26, 22), Vector2i(39, 28)])
	grid.crate_spots.assign([Vector2i(36, 13), Vector2i(5, 35), Vector2i(20, 24), Vector2i(39, 30)])
	grid.ruins.clear()


static func _build_komsomolskaya_spec_op_grid(grid: Node) -> void:
	# Zone 1 - Functional Entry Vestibule (x=3..13, z=1..12)
	_carve_rect(grid, Rect2i(3, 1, 11, 12), TILE_ASH)

	# Feeder from Vestibule east to Grand Hall north entrance (STRICTLY east of train tracks!)
	_carve_rect(grid, Rect2i(14, 4, 10, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(20, 7, 4, 10), TILE_ROAD)

	# Zone 2 - West Service Corridor & 100% SEALED POW Wing behind Door #0 (no east breakout!)
	_carve_rect(grid, Rect2i(5, 13, 4, 18), TILE_ROAD)
	_carve_rect(grid, Rect2i(9, 26, 6, 5), TILE_ROAD)

	# Zone 3 - Grand Komsomolskaya Central Station Hall
	_carve_rect(grid, Rect2i(17, 17, 15, 14), TILE_ASH)
	# Full-length sunken track pit (ALL 14 rows RUBBLE so units never clip train or tunnel portals)
	_carve_rect(grid, Rect2i(17, 17, 2, 14), TILE_RUBBLE)
	for pz in [19, 23, 27]:
		for px in [22, 27]:
			grid._tiles[pz * grid.CELLS + px] = TILE_RUBBLE

	# Zone 4 - East Service Corridor -> SEALED Secret Lab Bunker (zero south bypass!)
	_carve_rect(grid, Rect2i(32, 20, 10, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(39, 24, 4, 12), TILE_ROAD)
	_carve_rect(grid, Rect2i(37, 31, 2, 3), TILE_ROAD)
	_carve_rect(grid, Rect2i(35, 36, 12, 10), TILE_ASH)

	grid.metro_cells.assign([Vector2i(11, 10), Vector2i(24, 23), Vector2i(38, 32)])
	grid.blast_doors.assign([
		{
			"idx": 0, "name": "Гермозатвор «Карцер-Запад»", "terminal_idx": 0, "open": false,
			"horizontal": true, "cells": [Vector2i(5, 22), Vector2i(6, 22), Vector2i(7, 22), Vector2i(8, 22)],
			"center": grid.cell_center(Vector2i(6, 22)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 1, "name": "Гермозатвор «Южный Узел»", "terminal_idx": 1, "open": false,
			"horizontal": true, "cells": [Vector2i(39, 28), Vector2i(40, 28), Vector2i(41, 28), Vector2i(42, 28)],
			"center": grid.cell_center(Vector2i(40, 28)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 2, "name": "Шлюз «Лаборатория ЕВА-015»", "terminal_idx": 2, "open": false, "is_laser": true,
			"horizontal": true, "cells": [Vector2i(39, 35), Vector2i(40, 35), Vector2i(41, 35), Vector2i(42, 35)],
			"center": grid.cell_center(Vector2i(40, 35)) + Vector3(1.0, 0.0, 0.0)
		}
	])

	grid.corridor_waypoints.assign([Vector2i(21, 12), Vector2i(24, 21), Vector2i(7, 27)])
	grid.crate_spots.assign([Vector2i(21, 21), Vector2i(29, 21), Vector2i(25, 26), Vector2i(36, 22)])


static func _build_komsomolskaya_grid(grid: Node) -> void:
	# North & West feeder tunnels from Player base
	_carve_rect(grid, Rect2i(14, 4, 6, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(17, 7, 4, 10), TILE_ROAD)
	_carve_rect(grid, Rect2i(5, 13, 4, 19), TILE_ROAD)
	_carve_rect(grid, Rect2i(9, 28, 8, 3), TILE_ROAD)

	# Grand Komsomolskaya Central Station Hall
	_carve_rect(grid, Rect2i(17, 17, 15, 14), TILE_ASH)

	# Stalled 4-car Blue Metro Train along the west platform track
	_carve_rect(grid, Rect2i(17, 19, 2, 10), TILE_RUBBLE)

	# Marble colonnade pillars (leave wide lanes around them)
	for pz in [19, 23, 27]:
		for px in [22, 27]:
			grid._tiles[pz * grid.CELLS + px] = TILE_RUBBLE

	# East & South tunnels to Enemy base
	_carve_rect(grid, Rect2i(32, 20, 10, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(39, 24, 4, 11), TILE_ROAD)
	_carve_rect(grid, Rect2i(22, 31, 4, 10), TILE_ROAD)
	_carve_rect(grid, Rect2i(26, 38, 8, 3), TILE_ROAD)

	# Destructible barricade in South bypass tunnel (harvester can clear!)
	var bypass_ruin := Rect2i(23, 34, 2, 2)
	grid.ruins.append(bypass_ruin)
	_carve_rect(grid, bypass_ruin, TILE_RUBBLE)

	# 3 Capture Terminals (Metro Points)
	grid.metro_cells.assign([Vector2i(11, 10), Vector2i(24, 23), Vector2i(33, 35)])

	# 2 Interactive Blast Doors
	grid.blast_doors.assign([
		{
			"idx": 0, "name": "Гермозатвор «Карцер-Запад»", "terminal_idx": 0, "open": false,
			"horizontal": true, "cells": [Vector2i(5, 22), Vector2i(6, 22), Vector2i(7, 22), Vector2i(8, 22)],
			"center": grid.cell_center(Vector2i(6, 22)) + Vector3(1.0, 0.0, 0.0)
		},
		{
			"idx": 1, "name": "Гермозатвор «Южный Узел»", "terminal_idx": 1, "open": false,
			"horizontal": true, "cells": [Vector2i(39, 28), Vector2i(40, 28), Vector2i(41, 28), Vector2i(42, 28)],
			"center": grid.cell_center(Vector2i(40, 28)) + Vector3(1.0, 0.0, 0.0)
		}
	])

	grid.corridor_waypoints.assign([Vector2i(18, 12), Vector2i(24, 21), Vector2i(7, 29)])
	grid.crate_spots.assign([Vector2i(20, 21), Vector2i(29, 21), Vector2i(25, 26), Vector2i(15, 6), Vector2i(36, 22)])


static func _build_mayakovskaya_grid(grid: Node) -> void:
	# Feeder tunnels from Player base
	_carve_rect(grid, Rect2i(14, 5, 5, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(17, 8, 4, 5), TILE_ROAD)
	_carve_rect(grid, Rect2i(5, 13, 4, 20), TILE_ROAD)
	_carve_rect(grid, Rect2i(9, 28, 5, 5), TILE_ROAD)

	# North Station Hall (Mayakovskaya steel arches)
	_carve_rect(grid, Rect2i(16, 13, 16, 11), TILE_ASH)
	for px in [20, 24, 28]:
		for pz in [15, 20]:
			grid._tiles[pz * grid.CELLS + px] = TILE_RUBBLE

	# Flooded Collector Canal across middle (with 3 dry steel bridges)
	_carve_rect(grid, Rect2i(1, 24, 46, 4), TILE_WATER)
	_carve_rect(grid, Rect2i(5, 24, 4, 4), TILE_ROAD)   # West technical bridge
	_carve_rect(grid, Rect2i(16, 24, 3, 4), TILE_ROAD)  # Main West bridge
	_carve_rect(grid, Rect2i(29, 24, 3, 4), TILE_ROAD)  # Main East bridge

	# South Pumping Gallery
	_carve_rect(grid, Rect2i(13, 28, 23, 7), TILE_ASH)
	_carve_rect(grid, Rect2i(33, 35, 3, 4), TILE_ROAD)
	_carve_rect(grid, Rect2i(37, 28, 5, 7), TILE_ROAD)
	# Extend divider wall x=36 down to z=35 so Blast Door #2 at (33..35, 35) hermetically seals SE Feeder Hall
	grid._tiles[35 * grid.CELLS + 36] = TILE_RUBBLE

	# Destructible barricade in West technical corridor (full 4-cell width so no squeeze bypass)
	var west_ruin := Rect2i(5, 19, 4, 2)
	grid.ruins.append(west_ruin)
	_carve_rect(grid, west_ruin, TILE_RUBBLE)

	grid.metro_cells.assign([Vector2i(11, 4), Vector2i(24, 17), Vector2i(11, 30)])
	grid.blast_doors.assign([
		{
			"idx": 0, "name": "Шлюзовой затвор «Запад»", "terminal_idx": 0, "open": false,
			"horizontal": true, "retract_down": true, "cells": [Vector2i(16, 25), Vector2i(17, 25), Vector2i(18, 25)],
			"center": grid.cell_center(Vector2i(17, 25))
		},
		{
			"idx": 1, "name": "Шлюзовой затвор «Восток»", "terminal_idx": 1, "open": false,
			"horizontal": true, "retract_down": true, "cells": [Vector2i(29, 26), Vector2i(30, 26), Vector2i(31, 26)],
			"center": grid.cell_center(Vector2i(30, 26))
		},
		{
			"idx": 2, "name": "Гермозатвор «Главный фидер»", "terminal_idx": -1, "require_all_terminals": true, "open": false,
			"horizontal": true, "retract_down": true, "cells": [Vector2i(33, 35), Vector2i(34, 35), Vector2i(35, 35)],
			"center": grid.cell_center(Vector2i(34, 35))
		}
	])

	grid.corridor_waypoints.assign([Vector2i(7, 25), Vector2i(24, 18), Vector2i(30, 25)])
	grid.crate_spots.assign([Vector2i(22, 17), Vector2i(26, 21), Vector2i(18, 31), Vector2i(28, 31), Vector2i(20, 17)])


static func _carve_rect(grid: Node, rect: Rect2i, kind: int) -> void:
	for z in range(maxi(0, rect.position.y), mini(grid.CELLS, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(grid.CELLS, rect.end.x)):
			grid._tiles[z * grid.CELLS + x] = kind


static func _ore_field(grid: Node, preferred: Vector2i) -> void:
	var shape := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(-1, 1)]
	for offset: Vector2i in shape:
		var c := preferred + offset
		if grid.is_inside(c):
			grid._tiles[c.y * grid.CELLS + c.x] = grid.Tile.LITHIUM


static func populate(parent: Node3D, grid: Node) -> Dictionary:
	var art := DistrictArt.Pieces.new()
	var lithium_lamps: Dictionary = {}
	var step: float = grid.STEP
	var mid := str(grid.map_id)
	var is_d6 := mid == "metro_d6"
	var is_gost := mid == "metro_gost74"
	var is_mayak := mid == "metro_mayakovskaya"
	var theme_id := 2 if is_gost else (1 if (is_mayak or is_d6) else 0)

	# 1. Metro marble/granite floor plane + deep underground void base
	art.part("ground", Vector3(0.0, -2.2, 0.0), Vector3(1200.0, 0.4, 1200.0), Color("#070b0f"))
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = MetroFloorShader
	floor_mat.set_shader_parameter("theme_id", theme_id)
	floor_mat.set_shader_parameter("wetness", 0.42 if is_mayak else (0.34 if is_d6 else (0.14 if is_gost else 0.18)))
	if is_mayak:
		# Split floor cleanly at z=24..28 so the flooded collector canal is genuinely open & visible!
		var north_mesh := PlaneMesh.new()
		north_mesh.size = Vector2(float(grid.CELLS) * step, 24.0 * step)
		var north_node := MeshInstance3D.new()
		north_node.name = "MetroFloorNorth"
		north_node.mesh = north_mesh
		north_node.material_override = floor_mat
		north_node.position = Vector3(0.0, 0.0, 12.0 * step - grid.HALF_WORLD)
		north_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(north_node)

		var south_mesh := PlaneMesh.new()
		south_mesh.size = Vector2(float(grid.CELLS) * step, 20.0 * step)
		var south_node := MeshInstance3D.new()
		south_node.name = "MetroFloorSouth"
		south_node.mesh = south_mesh
		south_node.material_override = floor_mat
		south_node.position = Vector3(0.0, 0.0, 38.0 * step - grid.HALF_WORLD)
		south_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(south_node)

		# 2. Recessed flooded collector canal bed & water plane
		var half_g: float = float(grid.HALF_WORLD)
		var canal_cz: float = (26.0 * step) - half_g
		art.box(Vector3(0.0, -0.68, canal_cz), Vector3(float(grid.CELLS) * step, 0.12, 4.0 * step + 0.4), Color("#071015"))
		var w_mesh := PlaneMesh.new()
		w_mesh.size = Vector2(float(grid.CELLS) * step, 4.0 * step + 0.2)
		var w_mat := ShaderMaterial.new()
		w_mat.shader = WaterShader
		w_mat.set_shader_parameter("deep_water", Color("#0a2220") if is_gost else Color("#0c242e"))
		w_mat.set_shader_parameter("sky_water", Color("#163d34") if is_gost else Color("#1b4352"))
		w_mat.set_shader_parameter("bank_water", Color("#051210") if is_gost else Color("#06131a"))
		w_mat.set_shader_parameter("sun_glint_color", Vector3(0.42, 0.96, 0.56) if is_gost else Vector3(0.95, 0.56, 0.22))
		w_mat.set_shader_parameter("night_factor", 0.72)
		var w_node := MeshInstance3D.new()
		w_node.name = "FloodedCanal"
		w_node.mesh = w_mesh
		w_node.material_override = w_mat
		w_node.position = Vector3(0.0, -0.24, canal_cz)
		w_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(w_node)
	else:
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = Vector2(float(grid.CELLS) * step, float(grid.CELLS) * step)
		var floor_node := MeshInstance3D.new()
		floor_node.name = "MetroFloor"
		floor_node.mesh = floor_mesh
		floor_node.material_override = floor_mat
		floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(floor_node)

	# Collect special cells so we don't draw generic walls over ruins, train, or blast doors
	var ruin_cells := {}
	for r: Rect2i in grid.ruins:
		for rz in range(r.position.y, r.end.y):
			for rx in range(r.position.x, r.end.x):
				ruin_cells[Vector2i(rx, rz)] = true
	var door_cells := {}
	for door: Dictionary in grid.blast_doors:
		for c: Vector2i in door.cells:
			door_cells[c] = true
	var metro_set := {}
	for mc: Vector2i in grid.metro_cells:
		metro_set[mc] = true
	var is_koms_spec_op := (mid == "metro_komsomolskaya")
	var prop_cells: Dictionary = _komsomolskaya_prop_cells() if is_koms_spec_op else (_d6_prop_cells() if is_d6 else (_gost74_prop_cells() if is_gost else {}))
	var train_rect := Rect2i(17, 17, 2, 14) if is_koms_spec_op else (Rect2i(17, 19, 2, 10) if (not is_mayak and not is_d6 and not is_gost) else Rect2i())

	var wall_h := 3.35 if (is_koms_spec_op or is_d6) else (3.15 if is_gost else 2.84)
	var wall_top_col := Color("#161d24")
	var wall_face_col := Color("#5b6654") if is_gost else (Color("#3b4f54") if is_d6 else (Color("#79848f") if is_mayak else Color("#c7bca6")))
	var trim_col := Color("#b88d3e") if is_gost else (Color("#2cb89e") if is_d6 else (Color("#8f3e34") if is_mayak else Color("#8d795a")))

	# 3. Cutaway tunnel walls, lithium crystals, steel bridges, and ceiling lamp pools
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x, z)
			var pos: Vector3 = grid.cell_center(cell)
			var k: int = grid.kind_at(cell)
			if k == grid.Tile.LITHIUM:
				var first: int = art.transforms.get("lamp", []).size()
				DistrictArt._salvage(art, pos, step)
				lithium_lamps[cell] = Vector2i(first, art.transforms["lamp"].size() - first)
			elif k == grid.Tile.RUBBLE:
				if ruin_cells.has(cell) or door_cells.has(cell) or metro_set.has(cell) or prop_cells.has(cell):
					continue
				if train_rect.has_point(cell):
					continue
				if _is_station_pillar(grid, cell, is_mayak, is_d6, is_gost):
					_build_pillar(art, pos, is_mayak, is_d6, is_gost)
				elif _touches_open(grid, cell):
					# Cutaway tunnel wall with clean marble/steel inner trim
					art.box(pos + Vector3(0.0, wall_h * 0.5, 0.0), Vector3(step * 0.99, wall_h, step * 0.99), wall_face_col)
					art.box(pos + Vector3(0.0, wall_h + 0.06, 0.0), Vector3(step * 1.01, 0.14, step * 1.01), wall_top_col)
					art.box(pos + Vector3(0.0, 0.24, 0.0), Vector3(step * 1.02, 0.48, step * 1.02), trim_col)
					var sconce_col: Color = Color("#ffd278") if is_gost else (Color("#ffd28a") if is_mayak else Color("#ffd68c"))
					if ((x + z) % 3) == 0:
						var sc_y := 2.35 if (is_koms_spec_op or is_gost) else 2.10
						art.box(pos + Vector3(0.0, sc_y, 0.0), Vector3(0.24, 0.14, 0.24), Color("#7d6232"))
						art.part("city_lamp", pos + Vector3(0.0, sc_y + 0.15, 0.0), Vector3(0.36, 0.18, 0.36), sconce_col)
						art.part("lamp_pool", pos + Vector3(0.0, 0.04, 0.0), Vector3(3.0, 0.02, 3.0), sconce_col)
					if (is_mayak or is_gost) and ((x + z) % 3) == 0:
						# Project wall-mounted tunnel bulkhead sconces into open South (+Z) / East (+X) walkable corridors
						if grid.is_inside(cell + Vector2i.DOWN) and int(grid.kind_at(cell + Vector2i.DOWN)) in [TILE_ASH, TILE_ROAD]:
							art.box(pos + Vector3(0.0, 1.88, step * 0.50 + 0.03), Vector3(0.42, 0.20, 0.10), Color("#252d36"))
							art.part("city_lamp", pos + Vector3(0.0, 1.88, step * 0.50 + 0.07), Vector3(0.32, 0.12, 0.06), sconce_col)
							art.part("lamp_pool", pos + Vector3(0.0, 0.04, step * 0.85), Vector3(4.6, 0.02, 4.6), sconce_col)
						if grid.is_inside(cell + Vector2i.RIGHT) and int(grid.kind_at(cell + Vector2i.RIGHT)) in [TILE_ASH, TILE_ROAD]:
							art.box(pos + Vector3(step * 0.50 + 0.03, 1.88, 0.0), Vector3(0.10, 0.20, 0.42), Color("#252d36"))
							art.part("city_lamp", pos + Vector3(step * 0.50 + 0.07, 1.88, 0.0), Vector3(0.06, 0.12, 0.32), sconce_col)
							art.part("lamp_pool", pos + Vector3(step * 0.85, 0.04, 0.0), Vector3(4.6, 0.02, 4.6), sconce_col)
				else:
					# Outer dark rock/concrete ceiling cap
					art.box(pos + Vector3(0.0, wall_h * 0.5, 0.0), Vector3(step * 1.02, wall_h, step * 1.02), wall_top_col)

	# 3b. Unified concrete canal embankments & 3 industrial steel girder bridges on Mayakovskaya / GOST-74
	if is_mayak:
		var half_g2: float = float(grid.HALF_WORLD)
		var z_n: float = 24.0 * step - half_g2
		var z_s: float = 28.0 * step - half_g2
		var canal_cz2: float = 26.0 * step - half_g2
		var br_accent := Color("#80ff6e") if is_gost else Color("#ffaa5c")
		for bank_span: Vector2 in [Vector2(1.0, 5.0), Vector2(9.0, 16.0), Vector2(19.0, 29.0), Vector2(32.0, 47.0)]:
			var bcx: float = (bank_span.x + bank_span.y) * 0.5 * step - half_g2
			var blen: float = (bank_span.y - bank_span.x) * step
			for bz: float in [z_n, z_s]:
				var in_z: float = 0.24 if bz == z_n else -0.24
				art.box(Vector3(bcx, -0.28, bz + in_z), Vector3(blen, 0.76, 0.48), Color("#36404a"))
				art.box(Vector3(bcx, 0.14, bz), Vector3(blen, 0.28, 0.30), Color("#58636e"))
				art.box(Vector3(bcx, 0.29, bz), Vector3(blen - 0.12, 0.05, 0.14), Color("#d6a438"))
		var span_z: float = 4.0 * step + 0.48
		for br_span: Vector2 in [Vector2(5.0, 9.0), Vector2(16.0, 19.0), Vector2(29.0, 32.0)]:
			var bx: float = (br_span.x + br_span.y) * 0.5 * step - half_g2
			var bw: float = (br_span.y - br_span.x) * step
			var half_w: float = bw * 0.5
			# Continuous steel grate deck + recessed lower I-beams
			art.box(Vector3(bx, -0.05, canal_cz2), Vector3(bw - 0.08, 0.14, span_z), Color("#3d4650"))
			art.box(Vector3(bx, 0.03, canal_cz2), Vector3(bw - 0.72, 0.03, span_z - 0.2), Color("#4e5964"))
			for sx_dir: float in [-1.0, 1.0]:
				var rx: float = bx + sx_dir * (half_w - 0.18)
				art.box(Vector3(rx, -0.26, canal_cz2), Vector3(0.32, 0.36, span_z), Color("#252d36"))
				art.box(Vector3(rx, 0.12, canal_cz2), Vector3(0.24, 0.20, span_z), Color("#d6a438"))
				art.box(Vector3(rx, 0.52, canal_cz2), Vector3(0.10, 0.10, span_z - 0.2), Color("#6c7885"))
				for post_z: float in [-3.5, -1.2, 1.2, 3.5]:
					art.box(Vector3(rx, 0.32, canal_cz2 + post_z), Vector3(0.12, 0.48, 0.12), Color("#2c353e"))
				for end_z: float in [-3.8, 3.8]:
					art.part("city_lamp", Vector3(rx, 0.64, canal_cz2 + end_z), Vector3(0.18, 0.16, 0.18), br_accent)
			art.part("lamp_pool", Vector3(bx, 0.05, canal_cz2), Vector3(bw * 0.9, 0.02, span_z * 0.85), br_accent)

	# 4. Ruin barricades (clearable by Harvester)
	DistrictArt.ruin_slices.clear()
	for idx in grid.ruins.size():
		var plot: Rect2i = grid.ruins[idx]
		var before := {}
		for shape_k: String in art.transforms:
			before[shape_k] = art.transforms[shape_k].size()
		var center: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
		_build_tunnel_barricade(art, center, Vector2(plot.size) * step)
		var slices := {}
		for shape_k: String in art.transforms:
			var start_i: int = int(before.get(shape_k, 0))
			var count_i: int = art.transforms[shape_k].size() - start_i
			if count_i > 0:
				slices[shape_k] = Vector2i(start_i, count_i)
		DistrictArt.ruin_slices[idx] = slices

	# 5. Station landmarks, Metro train, chandeliers/pipes & Terminals
	if is_d6:
		# Secret Metro-2 D-6 armored bulkhead gates, classified server banks & emerald reactor illumination
		for door: Dictionary in grid.blast_doors:
			var dc := Vector3(door.center)
			art.place_glb("d6_laser_turret_gate", Transform3D(Basis.IDENTITY, dc))
			_build_hazard_bar(art, dc + Vector3(0.0, 0.025, -1.05), 7.4, false)
			_build_hazard_bar(art, dc + Vector3(0.0, 0.025, 1.05), 7.4, false)
			art.part("lamp_pool", dc + Vector3(0.0, 0.04, 0.0), Vector3(6.8, 0.02, 4.6), Color("#58ffa8"))
		for pc: Vector2i in _d6_prop_cells():
			var srv_p: Vector3 = grid.cell_center(pc) + Vector3(0.0, 0.0, -0.35)
			art.place_glb("d6_server_bank", Transform3D(Basis.IDENTITY, srv_p))
			art.part("lamp_pool", srv_p + Vector3(0.0, 0.04, 0.6), Vector3(3.4, 0.02, 3.0), Color("#4effb8"))
		for pool_c: Vector2i in [Vector2i(7, 7), Vector2i(24, 19), Vector2i(24, 27), Vector2i(41, 41)]:
			var lp: Vector3 = grid.cell_center(pool_c)
			art.part("lamp_pool", lp + Vector3(0.0, 0.04, 0.0), Vector3(7.6, 0.02, 7.6), Color("#58ffa8"))
	elif is_gost:
		# Unique 1974 Lubyanka Archive bulkhead hazard aprons, Laser Gate #2, 7 BESM-6 mainframes & central analog breaker
		for door: Dictionary in grid.blast_doors:
			var dc := Vector3(door.center)
			if bool(door.get("is_laser", false)):
				art.place_glb("d6_laser_turret_gate", Transform3D(Basis.IDENTITY, dc))
				art.part("lamp_pool", dc + Vector3(0.0, 0.04, 0.0), Vector3(6.8, 0.02, 4.6), Color("#58ffa8"))
			_build_hazard_bar(art, dc + Vector3(0.0, 0.025, -1.05), 7.4, false)
			_build_hazard_bar(art, dc + Vector3(0.0, 0.025, 1.05), 7.4, false)
		for mc_c: Vector2i in [
			Vector2i(30, 4), Vector2i(35, 4), Vector2i(40, 4),
			Vector2i(24, 19), Vector2i(28, 19),
			Vector2i(36, 36), Vector2i(45, 36)
		]:
			var cp: Vector3 = grid.cell_center(mc_c)
			art.place_glb("gost_mainframe_bank", Transform3D(Basis.IDENTITY, cp))
			art.part("lamp_pool", cp + Vector3(0.0, 0.04, 0.6), Vector3(3.6, 0.02, 3.0), Color("#76f57c"))
		var swp: Vector3 = grid.cell_center(Vector2i(26, 24))
		art.place_glb("gost_analog_breaker", Transform3D(Basis.from_scale(Vector3(0.42, 0.42, 0.42)), swp))
		art.part("lamp_pool", swp + Vector3(0.0, 0.04, 0.0), Vector3(5.8, 0.02, 5.8), Color("#ffd87a"))
		for pool_c: Vector2i in [
			Vector2i(7, 7), Vector2i(20, 6), Vector2i(36, 9),
			Vector2i(10, 34), Vector2i(26, 23), Vector2i(39, 27), Vector2i(41, 41)
		]:
			var lp: Vector3 = grid.cell_center(pool_c)
			art.part("lamp_pool", lp + Vector3(0.0, 0.045, 0.0), Vector3(7.4, 0.02, 7.4), Color("#ffd884"))
	elif not is_mayak:
		_build_metro_train(art, grid.cell_center(Vector2i(17, 24)) + Vector3(1.0, 0.0, -1.0))
		for lz in [19, 23, 27]:
			var lp: Vector3 = grid.cell_center(Vector2i(24, lz))
			art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(7.5, 1.0, 7.5), Color("#ffc468"))
		# Classic human-scale oak-and-iron Moscow Metro platform benches against marble columns
		for b_cell: Vector2i in [Vector2i(22, 19), Vector2i(27, 19), Vector2i(22, 27), Vector2i(27, 27)]:
			var bz := 0.86 if b_cell.y == 19 else -0.86
			var bp: Vector3 = grid.cell_center(b_cell) + Vector3(0.0, 0.0, bz)
			art.box(bp + Vector3(0.0, 0.46, 0.0), Vector3(1.75, 0.12, 0.52), Color("#7d4f2d"))
			art.box(bp + Vector3(0.0, 0.84, -0.20 * signf(bz)), Vector3(1.75, 0.44, 0.09), Color("#6e4325"))
			art.box(bp + Vector3(-0.72, 0.22, 0.0), Vector3(0.12, 0.44, 0.44), Color("#262e33"))
			art.box(bp + Vector3(0.72, 0.22, 0.0), Vector3(0.12, 0.44, 0.44), Color("#262e33"))
		_populate_komsomolskaya_architecture(art, grid)
	else:
		# Wall-mounted twin cylindrical steam pipes anchored firmly to solid north masonry (+Z faces, never crossing bridges or doorways!)
		var pipe_runs: Array = [
			{"center": grid.cell_center(Vector2i(26, 12)) + Vector3(0.0, 0.0, 1.06), "len": 19.0, "clamps": 6},
			{"center": grid.cell_center(Vector2i(7, 0)) + Vector3(0.0, 0.0, 1.06), "len": 18.0, "clamps": 5}
		]
		for pr: Dictionary in pipe_runs:
			var pc: Vector3 = pr.center
			var plen: float = float(pr.len)
			var n_clamps: int = int(pr.clamps)
			art.part("round", pc + Vector3(0.0, 1.15, 0.0), Vector3(0.24, plen, 0.24), Color("#b83e32"), Vector3(0.0, 0.0, PI * 0.5))
			art.part("round", pc + Vector3(0.0, 0.80, 0.0), Vector3(0.18, plen, 0.18), Color("#7a5c44"), Vector3(0.0, 0.0, PI * 0.5))
			for ci in n_clamps:
				var cx: float = -plen * 0.44 + (plen * 0.88 * float(ci) / maxf(1.0, float(n_clamps - 1)))
				art.box(pc + Vector3(cx, 0.98, -0.06), Vector3(0.18, 0.56, 0.34), Color("#2c343d"))
	if is_mayak:
		var hall_pool := Color("#80ff6e") if is_gost else Color("#ffd28a")
		for lc: Vector2i in [
			Vector2i(7, 6), Vector2i(11, 4), Vector2i(7, 17), Vector2i(7, 29), Vector2i(11, 30),
			Vector2i(19, 18), Vector2i(24, 18), Vector2i(29, 18),
			Vector2i(18, 30), Vector2i(24, 31), Vector2i(31, 31),
			Vector2i(39, 31), Vector2i(39, 32), Vector2i(38, 39), Vector2i(42, 42)
		]:
			var lp: Vector3 = grid.cell_center(lc)
			art.part("lamp_pool", lp + Vector3(0.0, 0.045, 0.0), Vector3(7.4, 0.02, 7.4), hall_pool)
		# Hazard boundary bars & doorway warning beacons for SE Feeder Bulkhead Gate (Door #2)
		if grid.blast_doors.size() > 2:
			var d2_c: Vector3 = Vector3(grid.blast_doors[2].center)
			_build_hazard_bar(art, d2_c + Vector3(0.0, 0.025, -1.05), 5.8, false)
			_build_hazard_bar(art, d2_c + Vector3(0.0, 0.025, 1.05), 5.8, false)
			art.part("city_lamp", d2_c + Vector3(-3.05, 2.55, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ff4638"))
			art.part("city_lamp", d2_c + Vector3(3.05, 2.55, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ff4638"))

	for i in grid.metro_cells.size():
		_build_metro_terminal(art, grid, i, is_d6, is_gost, is_mayak)

	art.bake(parent)

	# 6. Dynamic Blast Doors, Artificial Station Lights & Local Humor Signs
	for door: Dictionary in grid.blast_doors:
		_spawn_blast_door(parent, door)
	_spawn_metro_lights(parent, grid, mid)
	_spawn_metro_signs(parent, grid, mid)
	if mid == "metro_komsomolskaya":
		_spawn_metro_wall_posters(parent, grid)
		_spawn_metro_floor_markings(parent, grid)
		_spawn_pow_cage(parent, grid)
		_spawn_vault_laser_gate(parent, grid)
		_spawn_scientist_vault(parent, grid)
		var train_anim := TrainAnimator.new()
		train_anim.name = "District_metro_train_car"
		parent.add_child(train_anim)
		train_anim.setup(grid.cell_center(Vector2i(17, 24)) + Vector3(1.0, 0.0, -1.0), -13.55, 13.55)
	elif mid == "metro_d6":
		_spawn_vault_laser_gate_at(parent, Vector3(grid.blast_doors[2].center))
	elif mid == "metro_gost74" and grid.blast_doors.size() > 2:
		_spawn_vault_laser_gate_at(parent, Vector3(grid.blast_doors[2].center))
	elif mid == "metro_mayakovskaya":
		_spawn_pow_cage(parent, grid, Vector2i(18, 30), [
			["engineer", Vector3(-0.55, 0.0, -0.20), 0.2],
			["survivor", Vector3(0.55, 0.0, -0.15), -0.25],
			["survivor", Vector3(0.0, 0.0, 0.45), 0.05]
		], 1)
		var steam_root := Node3D.new()
		steam_root.name = "MayakSteamVents"
		parent.add_child(steam_root)
		var pipe_mat := StandardMaterial3D.new()
		pipe_mat.albedo_color = Color("#54606b")
		pipe_mat.metallic = 0.55
		pipe_mat.roughness = 0.45
		var valve_mat := StandardMaterial3D.new()
		valve_mat.albedo_color = Color("#c83e2b")
		valve_mat.roughness = 0.48
		var pipe_mesh := CylinderMesh.new()
		pipe_mesh.top_radius = 0.06
		pipe_mesh.bottom_radius = 0.075
		pipe_mesh.height = 1.05
		pipe_mesh.radial_segments = 10
		pipe_mesh.material = pipe_mat
		var wheel_mesh := TorusMesh.new()
		wheel_mesh.outer_radius = 0.14
		wheel_mesh.inner_radius = 0.10
		wheel_mesh.rings = 14
		wheel_mesh.ring_segments = 6
		wheel_mesh.material = valve_mat
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		smat.albedo_color = Color(0.86, 0.94, 1.0, 0.22)
		var sph := SphereMesh.new()
		sph.radius = 0.19
		sph.height = 0.38
		sph.radial_segments = 16
		sph.rings = 10
		var fault_mat := StandardMaterial3D.new()
		fault_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fault_mat.albedo_color = Color("#ff4d2e")
		var fault_sph := SphereMesh.new()
		fault_sph.radius = 0.14
		fault_sph.height = 0.28
		fault_sph.radial_segments = 12
		fault_sph.rings = 8
		fault_sph.material = fault_mat
		for si in mini(3, grid.metro_cells.size()):
			var vent := Node3D.new()
			vent.name = "Steam_%d" % si
			vent.position = grid.cell_center(grid.metro_cells[si])
			var fault_orb := MeshInstance3D.new()
			fault_orb.name = "FaultOrb"
			fault_orb.mesh = fault_sph
			fault_orb.position = Vector3(0.46, 1.58, 0.32)
			fault_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vent.add_child(fault_orb)
			for k in 3:
				var puff := MeshInstance3D.new()
				puff.mesh = sph
				puff.material_override = smat
				puff.position = Vector3(-0.50 + float(k) * 0.05, 1.56 + float(k) * 0.30, -0.18)
				puff.scale = Vector3(0.88 + float(k) * 0.26, 0.78 + float(k) * 0.22, 0.88 + float(k) * 0.26)
				puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				vent.add_child(puff)
			steam_root.add_child(vent)

	return lithium_lamps


static func _is_station_pillar(grid: Node, cell: Vector2i, is_mayak: bool, is_d6: bool = false, is_gost: bool = false) -> bool:
	if is_d6:
		return cell.x in [21, 28] and cell.y in [19, 23, 27]
	if is_gost:
		return (
			(cell.x in [32, 39] and cell.y in [6, 12])
			or (cell.x in [6, 13] and cell.y in [31, 37])
			or (cell.x in [22, 30] and cell.y in [20, 27])
		)
	if not is_mayak:
		return cell.x in [22, 27] and cell.y in [19, 23, 27]
	return cell.x in [20, 24, 28] and cell.y in [15, 20]


static func _touches_open(grid: Node, cell: Vector2i) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var k: int = grid.kind_at(cell + Vector2i(dx, dz))
			if k == grid.Tile.ASH or k == grid.Tile.ROAD or k == grid.Tile.WATER or k == grid.Tile.LITHIUM:
				return true
	return false


static func _build_pillar(art: DistrictArt.Pieces, pos: Vector3, is_mayak: bool, is_d6: bool = false, is_gost: bool = false) -> void:
	if is_d6:
		art.place_glb("d6_bunker_pillar", Transform3D(Basis.IDENTITY, pos))
	elif is_gost:
		# 1974 Lubyanka Archive Olive-Granite & Brass Sconce Column (unique silhouette)
		art.box(pos + Vector3(0.0, 0.24, 0.0), Vector3(1.16, 0.48, 1.16), Color("#2c3028"))
		art.box(pos + Vector3(0.0, 1.66, 0.0), Vector3(0.84, 2.40, 0.84), Color("#4c5747"))
		art.box(pos + Vector3(0.0, 2.66, 0.0), Vector3(1.06, 0.16, 1.06), Color("#c99c42"))
		art.box(pos + Vector3(0.0, 2.84, 0.0), Vector3(1.14, 0.14, 1.14), Color("#c99c42"))
		art.box(pos + Vector3(0.0, 3.00, 0.0), Vector3(1.22, 0.18, 1.22), Color("#2a3026"))
		for sc_off: Vector3 in [Vector3(0.0, 2.05, 0.46), Vector3(0.0, 2.05, -0.46), Vector3(0.46, 2.05, 0.0), Vector3(-0.46, 2.05, 0.0)]:
			art.part("city_lamp", pos + sc_off, Vector3(0.22, 0.26, 0.22), Color("#ffe094"))
	elif not is_mayak:
		# Komsomolskaya octagonal white-marble column with gilded Baroque capital & warm sconces
		art.place_glb("metro_column_koms", Transform3D(Basis.IDENTITY, pos))
	else:
		# Mayakovskaya ribbed stainless-steel arch pylon with pink rhodonite base
		art.place_glb("mayak_steel_arch", Transform3D(Basis.IDENTITY, pos))


static func _build_metro_train(art: DistrictArt.Pieces, center: Vector3) -> void:
	# Recessed Moscow broad-gauge rail pit, concrete sleepers, steel rails, yellow third rail & tunnel portals
	art.box(center + Vector3(0.0, 0.015, 0.0), Vector3(3.65, 0.03, 27.6), Color("#13181e"))
	for si in range(34):
		var sz := -13.2 + float(si) * 0.80
		art.box(center + Vector3(0.0, 0.04, sz), Vector3(2.55, 0.07, 0.22), Color("#3c4248"))
	for rx: float in [-0.76, 0.76]:
		art.box(center + Vector3(rx, 0.10, 0.0), Vector3(0.10, 0.10, 27.6), Color("#9eaab4"))
	# High-voltage shielded contact third rail along west track wall
	art.box(center + Vector3(-1.38, 0.17, 0.0), Vector3(0.18, 0.18, 27.0), Color("#e6b622"))
	# North & South tunnel portals with tall dark mouths fitting full-scale cars cleanly
	for pz: float in [-13.4, 13.4]:
		art.box(center + Vector3(-1.65, 1.70, pz), Vector3(0.55, 3.40, 0.90), Color("#1d242b"))
		art.box(center + Vector3(1.65, 1.70, pz), Vector3(0.55, 3.40, 0.90), Color("#1d242b"))
		art.box(center + Vector3(0.0, 3.22, pz), Vector3(3.85, 0.50, 0.92), Color("#252d36"))
		art.box(center + Vector3(0.0, 1.62, pz + (-0.28 if pz < 0.0 else 0.28)), Vector3(3.2, 3.18, 0.12), Color("#06090d"))


static func _populate_komsomolskaya_architecture(art: DistrictArt.Pieces, grid: Node) -> void:
	# Zone 1 - Functional Entry Vestibule (x=3..13, z=1..12):
	#   Blocked escalator flush against North wall, controller booth beside it,
	#   turnstile lines with 1 real walkable open aisle each, and West wall stained-glass + vent.
	art.place_glb("metro_escalator", Transform3D(Basis.IDENTITY, grid.cell_center(Vector2i(6, 2)) + Vector3(0.0, 0.0, -0.70)))
	art.place_glb("metro_controller_booth", Transform3D(Basis(Vector3.UP, -0.55), grid.cell_center(Vector2i(9, 2))))

	# East passage turnstile checkpoint (x=13, solid cells z=4,5,7; OPEN walkable gate at z=6)
	for tz: int in [4, 5, 7]:
		var tc: Vector3 = grid.cell_center(Vector2i(13, tz))
		art.place_glb("metro_turnstile_gate", Transform3D(Basis(Vector3.UP, PI * 0.5), tc + Vector3(0.0, 0.0, -0.46)))
		art.place_glb("metro_turnstile_gate", Transform3D(Basis(Vector3.UP, PI * 0.5), tc + Vector3(0.0, 0.0, 0.46)))
		art.part("city_lamp", tc + Vector3(0.0, 0.88, 0.0), Vector3(0.18, 0.06, 1.72), Color("#46ffe8"))
	var east_gate: Vector3 = grid.cell_center(Vector2i(13, 6))
	art.box(east_gate + Vector3(0.0, 0.022, 0.0), Vector3(1.65, 0.026, 1.55), Color("#184e42"))
	art.part("lamp_pool", east_gate + Vector3(0.0, 0.04, 0.0), Vector3(2.2, 0.02, 2.2), Color("#46ffe8"))

	# South-West passage turnstile checkpoint (z=12, solid cells x=5,6,8; OPEN walkable gate at x=7)
	for tx: int in [5, 6, 8]:
		var tc: Vector3 = grid.cell_center(Vector2i(tx, 12))
		art.place_glb("metro_turnstile_gate", Transform3D(Basis.IDENTITY, tc + Vector3(-0.46, 0.0, 0.0)))
		art.place_glb("metro_turnstile_gate", Transform3D(Basis.IDENTITY, tc + Vector3(0.46, 0.0, 0.0)))
		art.part("city_lamp", tc + Vector3(0.0, 0.88, 0.0), Vector3(1.72, 0.06, 0.18), Color("#46ffe8"))
	var sw_gate: Vector3 = grid.cell_center(Vector2i(7, 12))
	art.box(sw_gate + Vector3(0.0, 0.022, 0.0), Vector3(1.55, 0.026, 1.65), Color("#184e42"))
	art.part("lamp_pool", sw_gate + Vector3(0.0, 0.04, 0.0), Vector3(2.2, 0.02, 2.2), Color("#46ffe8"))

	# Terminal #0 floor power/control cable conduit anchored cleanly to the East wall
	var t0_p: Vector3 = grid.cell_center(Vector2i(11, 10))
	art.box(t0_p + Vector3(2.8, 0.03, 0.0), Vector3(4.2, 0.06, 0.24), Color("#1d262d"))
	art.box(t0_p + Vector3(2.8, 0.065, 0.0), Vector3(4.1, 0.02, 0.08), Color("#e0a628"))

	# Vestibule West wall stained glass & ventilation grille
	var v_sg: Vector3 = grid.cell_center(Vector2i(2, 6)) + Vector3(1.03, 0.40, 0.0)
	art.place_glb("metro_stained_glass", Transform3D(Basis(Vector3.UP, PI * 0.5), v_sg))
	art.part("lamp_pool", v_sg + Vector3(0.85, -0.36, 0.0), Vector3(2.8, 0.02, 2.8), Color("#80d8ff"))
	art.place_glb("metro_vent_grille", Transform3D(Basis(Vector3.UP, PI * 0.5), grid.cell_center(Vector2i(2, 10)) + Vector3(1.03, 0.65, 0.0)))

	# Zone 2 - West Service Corridor (5..8, 13..30): pure engineering vents
	for wv: Vector2i in [Vector2i(4, 15), Vector2i(4, 19), Vector2i(4, 26)]:
		art.place_glb("metro_vent_grille", Transform3D(Basis(Vector3.UP, PI * 0.5), grid.cell_center(wv) + Vector3(1.03, 0.65, 0.0)))

	# Zone 3 - Central Grand Hall "Komsomolskaya": North end-wall stained-glass gallery & sculptures on REAL # wall z=16
	for nsg: Vector2i in [Vector2i(25, 16), Vector2i(29, 16)]:
		var sp: Vector3 = grid.cell_center(nsg) + Vector3(0.0, 0.40, 1.03)
		art.place_glb("metro_stained_glass", Transform3D(Basis.IDENTITY, sp))
		art.part("lamp_pool", sp + Vector3(0.0, -0.36, 0.85), Vector3(2.8, 0.02, 2.8), Color("#80d8ff"))
	for sc_x: int in [26, 28]:
		art.place_glb("metro_sculpture_art", Transform3D(Basis.IDENTITY, grid.cell_center(Vector2i(sc_x, 17)) + Vector3(0.0, 0.0, -0.40)))

	# Zone 4 - East Service Tunnel & Sealed Secret Lab Bunker:
	for nv: Vector2i in [Vector2i(34, 19), Vector2i(38, 19)]:
		art.place_glb("metro_vent_grille", Transform3D(Basis.IDENTITY, grid.cell_center(nv) + Vector3(0.0, 0.65, 1.03)))
	for b_wv: Vector2i in [Vector2i(38, 26), Vector2i(34, 38), Vector2i(34, 42)]:
		art.place_glb("metro_vent_grille", Transform3D(Basis(Vector3.UP, PI * 0.5), grid.cell_center(b_wv) + Vector3(1.03, 0.65, 0.0)))
	for fg: Vector2i in [Vector2i(6, 17), Vector2i(35, 21)]:
		var gp: Vector3 = grid.cell_center(fg)
		art.box(gp + Vector3(0.0, 0.015, 0.0), Vector3(1.55, 0.03, 1.55), Color("#181e24"))
		for gi in range(-2, 3):
			art.box(gp + Vector3(0.0, 0.035, float(gi) * 0.28), Vector3(1.42, 0.02, 0.08), Color("#36404a"))

	# Industrial Server Racks flush against verified solid North Bunker wall (z=35, x=[36,37,44,45])
	for sx: int in [36, 37, 44, 45]:
		var rp: Vector3 = grid.cell_center(Vector2i(sx, 36)) + Vector3(0.0, 0.0, -0.52)
		art.box(rp + Vector3(0.0, 1.05, 0.0), Vector3(1.15, 2.10, 0.72), Color("#182228"))
		art.box(rp + Vector3(0.0, 1.05, 0.37), Vector3(0.95, 1.85, 0.04), Color("#10171c"))
		art.part("city_lamp", rp + Vector3(-0.22, 1.65, 0.40), Vector3(0.32, 0.08, 0.04), Color("#4ef2e0"))
		art.part("city_lamp", rp + Vector3(0.24, 1.45, 0.40), Vector3(0.26, 0.08, 0.04), Color("#ffd95e"))

	# 3 Eerie 5G Mind-Control Relay Emitters in non-blocking corners
	for ep: Vector3 in [
		grid.cell_center(Vector2i(13, 11)) + Vector3(0.45, 0.0, 0.45),
		grid.cell_center(Vector2i(31, 18)) + Vector3(0.45, 0.0, -0.45),
		grid.cell_center(Vector2i(46, 37)) + Vector3(0.45, 0.0, -0.45)
	]:
		_build_5g_emitter(art, ep)

	# Architectural North gallery amber cove uplight strips on verified solid wall z=16
	for cove_x: int in [25, 27, 29]:
		var cp: Vector3 = grid.cell_center(Vector2i(cove_x, 16)) + Vector3(0.0, 3.16, 1.02)
		art.part("city_lamp", cp, Vector3(2.8, 0.09, 0.14), Color("#ffd68c"))

	# Tactile yellow platform safety stripe ("СТОЙТЕ ЗА ЛИНИЕЙ") along track pit edge
	var track_c: Vector3 = grid.cell_center(Vector2i(17, 24)) + Vector3(1.0, 0.0, -1.0)
	var line_x: float = track_c.x + 2.15
	art.box(Vector3(line_x, 0.022, track_c.z), Vector3(0.28, 0.026, 26.4), Color("#eab924"))
	art.box(Vector3(line_x + 0.24, 0.020, track_c.z), Vector3(0.08, 0.022, 26.4), Color("#1e242a"))
	for st_i in range(33):
		var st_z: float = track_c.z - 12.8 + float(st_i) * 0.8
		art.box(Vector3(line_x, 0.036, st_z), Vector3(0.16, 0.012, 0.16), Color("#ffd954"))

	# Black-and-yellow hazard boundary bars at Escalator landing, Door #0, Door #1 & VaultLaserGate
	var esc_land: Vector3 = grid.cell_center(Vector2i(6, 3)) + Vector3(0.0, 0.025, -0.55)
	_build_hazard_bar(art, esc_land, 4.4, false)
	var d0_c: Vector3 = grid.cell_center(Vector2i(6, 22)) + Vector3(1.0, 0.025, 0.0)
	var d1_c: Vector3 = grid.cell_center(Vector2i(40, 28)) + Vector3(1.0, 0.025, 0.0)
	var vg_c: Vector3 = grid.cell_center(Vector2i(40, 35)) + Vector3(1.0, 0.025, 0.0)
	for dc: Vector3 in [d0_c, d1_c, vg_c]:
		_build_hazard_bar(art, dc + Vector3(0.0, 0.0, -1.05), 7.2, false)
		_build_hazard_bar(art, dc + Vector3(0.0, 0.0, 1.05), 7.2, false)
		# Red doorway safety beacons on side jambs
		art.part("city_lamp", dc + Vector3(-3.85, 2.85, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ff4638"))
		art.part("city_lamp", dc + Vector3(3.85, 2.85, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ff4638"))


static func _build_5g_emitter(art: DistrictArt.Pieces, pos: Vector3) -> void:
	art.box(pos + Vector3(0.0, 0.24, 0.0), Vector3(0.76, 0.48, 0.76), Color("#181e28"))
	art.box(pos + Vector3(0.0, 1.45, 0.0), Vector3(0.18, 2.55, 0.18), Color("#2c3644"))
	for ai in 3:
		var ang := float(ai) * TAU / 3.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		art.box(pos + Vector3(0.0, 2.35, 0.0) + dir * 0.18, Vector3(0.22, 0.62, 0.08), Color("#202938"), -ang + PI * 0.5)
	art.part("city_lamp", pos + Vector3(0.0, 2.35, 0.0), Vector3(0.30, 0.50, 0.30), Color("#e846ff"))
	art.part("city_lamp", pos + Vector3(0.0, 2.86, 0.0), Vector3(0.28, 0.22, 0.28), Color("#e846ff"))
	art.part("lamp_pool", pos + Vector3(0.0, 0.04, 0.0), Vector3(4.2, 0.02, 4.2), Color("#c844ff"))


static func _build_hazard_bar(art: DistrictArt.Pieces, center: Vector3, span: float, along_z: bool) -> void:
	var segs: int = maxi(4, int(round(span / 0.55)))
	var step_len: float = span / float(segs)
	for i in segs:
		var off: float = -span * 0.5 + (float(i) + 0.5) * step_len
		var p: Vector3 = center + (Vector3(0.0, 0.0, off) if along_z else Vector3(off, 0.0, 0.0))
		var sz: Vector3 = Vector3(0.26, 0.024, step_len * 0.96) if along_z else Vector3(step_len * 0.96, 0.024, 0.26)
		art.box(p, sz, Color("#eab924") if (i % 2) == 0 else Color("#181c22"))


static func _build_tunnel_barricade(art: DistrictArt.Pieces, center: Vector3, extent: Vector2) -> void:
	# Realistic wall-to-wall metro tunnel cave-in: concrete rubble mound, tilted ceiling slabs,
	# exposed rebar, snapped steam pipes, Jersey blocks and black-and-yellow hazard sawhorses
	var w: float = extent.x
	var d: float = extent.y
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var sx: float = w / 8.0

	# 1. Irregular low concrete/gravel rubble mound spanning full corridor width
	var base_chunks: Array = [
		[Vector3(-3.15 * sx, 0.24, -0.35), Vector3(1.85 * sx, 0.48, 2.35), Color("#3a4149"), Vector3(0.06, 0.14, -0.08)],
		[Vector3(-1.45 * sx, 0.30,  0.22), Vector3(2.15 * sx, 0.60, 2.55), Color("#49515a"), Vector3(-0.08, -0.18, 0.05)],
		[Vector3( 0.45 * sx, 0.34, -0.18), Vector3(2.30 * sx, 0.68, 2.65), Color("#3f4750"), Vector3(0.05, 0.11, -0.07)],
		[Vector3( 2.15 * sx, 0.28,  0.26), Vector3(2.05 * sx, 0.56, 2.40), Color("#525a63"), Vector3(-0.06, -0.22, 0.09)],
		[Vector3( 3.28 * sx, 0.24, -0.25), Vector3(1.65 * sx, 0.48, 2.20), Color("#383f47"), Vector3(0.09, 0.16, 0.06)],
		[Vector3(-0.60 * sx, 0.16,  0.92), Vector3(3.10 * sx, 0.32, 1.35), Color("#353c43"), Vector3(0.11, -0.08, 0.03)],
		[Vector3( 0.90 * sx, 0.15, -0.95), Vector3(2.90 * sx, 0.30, 1.25), Color("#444c54"), Vector3(-0.10, 0.09, -0.04)]
	]
	for bc: Array in base_chunks:
		art.part("box", center + Vector3(bc[0]), Vector3(bc[1]), bc[2], Vector3(bc[3]))

	# 2. Fallen reinforced-concrete ceiling slabs wedged tightly wall-to-wall
	var slabs: Array = [
		[Vector3(-3.05 * sx, 0.88, -0.08), Vector3(1.95 * sx, 0.42, 1.85), Color("#6a727b"), Vector3(0.24, 0.18, 0.42)],
		[Vector3(-1.35 * sx, 1.06, -0.22), Vector3(2.35 * sx, 0.46, 1.95), Color("#5c646d"), Vector3(-0.30, -0.16, -0.26)],
		[Vector3( 0.18 * sx, 1.28,  0.08), Vector3(2.55 * sx, 0.48, 2.05), Color("#747c85"), Vector3(0.26, 0.12, 0.22)],
		[Vector3( 1.75 * sx, 1.02, -0.14), Vector3(2.25 * sx, 0.44, 1.85), Color("#606871"), Vector3(-0.22, -0.24, -0.34)],
		[Vector3( 3.10 * sx, 0.86,  0.14), Vector3(1.85 * sx, 0.40, 1.75), Color("#6d757e"), Vector3(0.18, 0.20, -0.38)],
		[Vector3(-0.45 * sx, 1.62, -0.05), Vector3(1.75 * sx, 0.34, 1.45), Color("#7d858e"), Vector3(-0.34, 0.28, 0.18)]
	]
	for sl: Array in slabs:
		art.part("box", center + Vector3(sl[0]), Vector3(sl[1]), sl[2], Vector3(sl[3]))

	# Exposed rusty steel rebar rods jutting out of fractured concrete slabs
	var rebar_col := Color("#6b3c2c")
	var rebars: Array = [
		[Vector3(-1.60 * sx, 1.18, -0.55), Vector3(-2.35 * sx, 1.68, -1.05)],
		[Vector3(-0.85 * sx, 1.48,  0.25), Vector3(-1.40 * sx, 2.02,  0.82)],
		[Vector3( 0.35 * sx, 1.55, -0.15), Vector3( 0.95 * sx, 2.15, -0.78)],
		[Vector3( 1.30 * sx, 1.12,  0.40), Vector3( 2.05 * sx, 1.62,  0.98)],
		[Vector3( 2.40 * sx, 0.95, -0.30), Vector3( 3.05 * sx, 1.48, -0.92)]
	]
	for rb: Array in rebars:
		art.beam(center + Vector3(rb[0]), center + Vector3(rb[1]), 0.055, 0.055, rebar_col, "round")

	# 3. Snapped & fallen red-oxide steam pipe + steel conduit draped across the rubble
	art.beam(center + Vector3(-hw * 0.94, 1.65, -0.42), center + Vector3(-0.15 * sx, 1.38, 0.28), 0.22, 0.22, Color("#9c3a2e"), "round")
	art.beam(center + Vector3(-0.15 * sx, 1.38,  0.28), center + Vector3( hw * 0.55, 0.52, 0.72), 0.22, 0.22, Color("#8a3328"), "round")
	art.beam(center + Vector3( hw * 0.92, 1.48,  0.35), center + Vector3( 0.55 * sx, 0.96, -0.46), 0.16, 0.16, Color("#5c6873"), "round")

	# 4. Staggered concrete Jersey blocks & black-and-yellow hazard sawhorses on North & South faces
	var jersey_specs: Array = [
		[Vector3(-2.55 * sx, 0.0, -hd * 0.66),  0.12],
		[Vector3( 1.95 * sx, 0.0, -hd * 0.68), -0.16],
		[Vector3(-1.85 * sx, 0.0,  hd * 0.68), -0.14],
		[Vector3( 2.45 * sx, 0.0,  hd * 0.65),  0.18]
	]
	for js: Array in jersey_specs:
		var jp: Vector3 = center + Vector3(js[0])
		var jyaw: float = float(js[1])
		art.box(jp + Vector3(0.0, 0.16, 0.0), Vector3(1.52 * maxf(0.72, sx), 0.32, 0.62), Color("#4b535b"), jyaw)
		art.box(jp + Vector3(0.0, 0.52, 0.0), Vector3(1.46 * maxf(0.72, sx), 0.44, 0.34), Color("#777f88"), jyaw)

	# Striped hazard sawhorse barriers with amber warning beacons
	var sh_specs: Array = [
		[Vector3(-0.25 * sx, 0.0, -hd * 0.76),  0.06, 0.0],
		[Vector3( 0.35 * sx, 0.0,  hd * 0.74), -0.12, 0.09]
	]
	var sh_len: float = clampf(2.4 * sx, 1.6, 2.6)
	for sh: Array in sh_specs:
		var sp: Vector3 = center + Vector3(sh[0])
		var syaw: float = float(sh[1])
		var sroll: float = float(sh[2])
		var basis_sh := Basis.from_euler(Vector3(0.0, syaw, sroll))
		for leg_s: float in [-0.42, 0.42]:
			var lp: Vector3 = sp + basis_sh * Vector3(leg_s * sh_len, 0.46, 0.0)
			art.part("box", lp, Vector3(0.10, 0.92, 0.44), Color("#262d34"), Vector3(0.0, syaw, sroll))
		var segs: int = 6
		var seg_w: float = sh_len / float(segs)
		for si in segs:
			var ox: float = -sh_len * 0.5 + (float(si) + 0.5) * seg_w
			var bp: Vector3 = sp + basis_sh * Vector3(ox, 0.74, 0.0)
			var bcol := Color("#e0a628") if (si % 2) == 0 else Color("#1c2128")
			art.part("box", bp, Vector3(seg_w * 0.98, 0.24, 0.10), bcol, Vector3(0.0, syaw, sroll))
		var lamp_p: Vector3 = sp + basis_sh * Vector3(sh_len * 0.42, 0.98, 0.0)
		art.part("city_lamp", lamp_p, Vector3(0.18, 0.16, 0.18), Color("#ff9a38"))
		art.part("lamp_pool", sp + Vector3(0.0, 0.04, 0.0), Vector3(3.2, 0.02, 2.4), Color("#ff9a38"))

	# 5. Scattered concrete/brick rubble shards around the perimeter so pile blends into metro tiles
	var shards: Array = [
		[Vector3(-3.55 * sx, 0.14,  1.28), Vector3(0.42, 0.26, 0.38), Color("#5d656e"), Vector3(0.2, 0.6, 0.1)],
		[Vector3(-2.10 * sx, 0.12,  1.52), Vector3(0.36, 0.22, 0.34), Color("#6e4438"), Vector3(-0.1, 1.1, 0.2)],
		[Vector3(-0.85 * sx, 0.14, -1.55), Vector3(0.46, 0.24, 0.40), Color("#4e565f"), Vector3(0.15, 0.4, -0.2)],
		[Vector3( 1.15 * sx, 0.13,  1.48), Vector3(0.40, 0.24, 0.36), Color("#636b74"), Vector3(-0.2, 0.8, 0.15)],
		[Vector3( 2.85 * sx, 0.14, -1.42), Vector3(0.44, 0.26, 0.38), Color("#545c65"), Vector3(0.1, 1.4, -0.1)],
		[Vector3( 3.50 * sx, 0.12,  1.18), Vector3(0.38, 0.22, 0.32), Color("#6e4438"), Vector3(-0.15, 0.3, 0.2)]
	]
	for sc: Array in shards:
		art.part("shard", center + Vector3(sc[0]), Vector3(sc[1]), sc[2], Vector3(sc[3]))


static func _build_metro_terminal(art: DistrictArt.Pieces, grid: Node, idx: int, is_d6: bool, is_gost: bool, is_mayak: bool) -> void:
	if idx < 0 or idx >= grid.metro_cells.size():
		return
	var pos: Vector3 = grid.cell_center(grid.metro_cells[idx])
	art.frame = Transform3D.IDENTITY
	if is_mayak:
		# Industrial Broken Steam-Pump & Valve Manifold (no cyber-computer desk!)
		art.box(pos + Vector3(0.0, 0.12, 0.0), Vector3(1.72, 0.24, 1.72), Color("#2a333b"))
		art.box(pos + Vector3(0.0, 0.25, 0.78), Vector3(1.64, 0.06, 0.10), Color("#e0a628"))
		art.box(pos + Vector3(0.0, 0.25, -0.78), Vector3(1.64, 0.06, 0.10), Color("#e0a628"))
		# Cast-iron saddles & pressurized horizontal green-steel pump boiler
		art.box(pos + Vector3(-0.22, 0.38, -0.04), Vector3(0.24, 0.32, 0.74), Color("#232b32"))
		art.box(pos + Vector3(0.42, 0.38, -0.04), Vector3(0.24, 0.32, 0.74), Color("#232b32"))
		art.part("round", pos + Vector3(0.10, 0.72, -0.04), Vector3(0.66, 1.24, 0.66), Color("#3f5954"), Vector3(0.0, 0.0, PI * 0.5))
		art.part("round", pos + Vector3(-0.18, 0.72, -0.04), Vector3(0.71, 0.10, 0.71), Color("#c89b3c"), Vector3(0.0, 0.0, PI * 0.5))
		art.part("round", pos + Vector3(0.38, 0.72, -0.04), Vector3(0.71, 0.10, 0.71), Color("#c89b3c"), Vector3(0.0, 0.0, PI * 0.5))
		# Vertical flanged red-oxide burst steam riser pipe + flared burst collar + bypass conduit
		art.part("round", pos + Vector3(-0.50, 0.88, -0.18), Vector3(0.32, 1.32, 0.32), Color("#b83a2c"))
		art.part("round", pos + Vector3(-0.50, 1.50, -0.18), Vector3(0.46, 0.12, 0.46), Color("#4a545e"))
		art.beam(pos + Vector3(-0.46, 1.12, -0.16), pos + Vector3(0.22, 0.96, -0.06), 0.16, 0.16, Color("#687480"), "round")
		# Prominent bright-red spoked valve handwheel on front face
		art.part("round", pos + Vector3(0.08, 0.76, 0.38), Vector3(0.12, 0.28, 0.12), Color("#2d3640"), Vector3(PI * 0.5, 0.0, 0.0))
		art.part("round", pos + Vector3(0.08, 0.76, 0.52), Vector3(0.56, 0.08, 0.56), Color("#d93829"), Vector3(PI * 0.5, 0.0, 0.0))
		art.box(pos + Vector3(0.08, 0.76, 0.53), Vector3(0.50, 0.07, 0.06), Color("#8c241b"))
		art.box(pos + Vector3(0.08, 0.76, 0.53), Vector3(0.07, 0.50, 0.06), Color("#8c241b"))
		# Pressure gauge box with glowing amber dial + warning mast
		art.box(pos + Vector3(0.46, 1.18, 0.32), Vector3(0.34, 0.34, 0.20), Color("#232b32"))
		art.part("city_lamp", pos + Vector3(0.46, 1.18, 0.43), Vector3(0.24, 0.24, 0.05), Color("#ffd470"))
		art.box(pos + Vector3(0.46, 1.44, 0.32), Vector3(0.08, 0.24, 0.08), Color("#46545e"))
		art.part("lamp_pool", pos + Vector3(0.0, 0.04, 0.0), Vector3(3.8, 0.02, 3.8), Color("#ff9c42"))
		return
	var glow_col := Color("#80ff6e") if is_gost else (Color("#58ffa8") if is_d6 else Color("#4ef2e0"))
	# Armored plinth & hazard perimeter bars
	art.box(pos + Vector3(0.0, 0.12, 0.0), Vector3(1.56, 0.24, 1.56), Color("#263038"))
	art.box(pos + Vector3(0.0, 0.25, 0.72), Vector3(1.48, 0.06, 0.10), Color("#e0a628"))
	art.box(pos + Vector3(0.0, 0.25, -0.72), Vector3(1.48, 0.06, 0.10), Color("#e0a628"))
	# Server / blast-door control cabinet + desk console
	art.box(pos + Vector3(0.0, 0.95, -0.10), Vector3(1.12, 1.42, 0.72), Color("#32404a"))
	art.box(pos + Vector3(0.0, 0.98, -0.10), Vector3(1.18, 0.86, 0.44), Color("#1c242b"))
	art.box(pos + Vector3(0.0, 0.86, 0.42), Vector3(1.04, 0.16, 0.42), Color("#2c3840"))
	art.box(pos + Vector3(0.0, 0.95, 0.44), Vector3(0.76, 0.04, 0.24), Color("#12191f"))
	art.part("city_lamp", pos + Vector3(-0.34, 0.98, 0.36), Vector3(0.10, 0.04, 0.08), Color("#ffd95e"))
	art.part("city_lamp", pos + Vector3(0.34, 0.98, 0.36), Vector3(0.10, 0.04, 0.08), glow_col)
	# Emissive cyber-terminal display + mast beacon
	art.part("city_lamp", pos + Vector3(0.0, 1.28, 0.28), Vector3(0.86, 0.50, 0.08), glow_col)
	art.box(pos + Vector3(0.0, 1.24, 0.24), Vector3(0.94, 0.58, 0.05), Color("#182026"))
	art.box(pos + Vector3(0.0, 1.55, -0.26), Vector3(0.16, 1.72, 0.16), Color("#46545e"))
	art.part("city_lamp", pos + Vector3(0.0, 2.46, -0.26), Vector3(0.28, 0.22, 0.28), glow_col)
	art.part("lamp_pool", pos + Vector3(0.0, 0.04, 0.0), Vector3(3.6, 0.02, 3.6), glow_col)


static func _spawn_blast_door(parent: Node3D, door: Dictionary) -> void:
	if bool(door.get("is_laser", false)):
		return
	var root := Node3D.new()
	root.name = "MetroBlastDoor_%d" % int(door.idx)
	root.position = Vector3(door.center)
	root.set_meta("retract_down", bool(door.get("retract_down", false)))
	var span := float((door.cells as Array).size()) * 2.0

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color("#46525c")
	leaf_mat.metallic = 0.65
	leaf_mat.roughness = 0.42

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color("#e0a628")
	stripe_mat.roughness = 0.5

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color("#ff4238")
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color("#ff4238")
	beacon_mat.emission_energy_multiplier = 2.2

	for side_i in 2:
		var leaf := Node3D.new()
		leaf.name = "LeafA" if side_i == 0 else "LeafB"
		var dir := -1.0 if side_i == 0 else 1.0
		leaf.position = Vector3(dir * span * 0.25, 0.0, 0.0)

		var panel := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(span * 0.49, 2.7, 0.75)
		bm.material = leaf_mat
		panel.mesh = bm
		panel.position.y = 1.35
		leaf.add_child(panel)

		var bar := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(span * 0.46, 0.22, 0.82)
		sm.material = stripe_mat
		bar.mesh = sm
		bar.position.y = 1.15
		leaf.add_child(bar)

		var beacon := MeshInstance3D.new()
		beacon.name = "Beacon"
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(0.32, 0.26, 0.90)
		b_mesh.material = beacon_mat
		beacon.mesh = b_mesh
		beacon.position.y = 2.55
		leaf.add_child(beacon)

		root.add_child(leaf)

	parent.add_child(root)


static func animate_door_open(scenery: Node3D, idx: int) -> void:
	if not is_instance_valid(scenery):
		return
	var door := scenery.get_node_or_null("MetroBlastDoor_%d" % idx) as Node3D
	if door == null:
		return
	var leaf_a := door.get_node_or_null("LeafA") as Node3D
	var leaf_b := door.get_node_or_null("LeafB") as Node3D
	var retract_down: bool = bool(door.get_meta("retract_down", false))
	var tw := door.create_tween()
	tw.set_parallel(true)
	if retract_down:
		# Sluice gates on canal bridges telescope flush down into the bridge deck (zero protruding geometry in water)
		for leaf: Node3D in [leaf_a, leaf_b]:
			if leaf != null:
				tw.tween_property(leaf, "scale:y", 0.03, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(leaf, "position:y", 0.02, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		if leaf_a != null:
			tw.tween_property(leaf_a, "position:x", leaf_a.position.x - 3.6, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if leaf_b != null:
			tw.tween_property(leaf_b, "position:x", leaf_b.position.x + 3.6, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for leaf in [leaf_a, leaf_b]:
		if leaf == null:
			continue
		var beacon := leaf.get_node_or_null("Beacon") as MeshInstance3D
		if beacon != null and beacon.mesh is BoxMesh:
			var mat := ((beacon.mesh as BoxMesh).material as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.albedo_color = Color("#4effa8")
			mat.emission = Color("#4effa8")
			beacon.material_override = mat


static func _spawn_pow_cage(parent: Node3D, grid: Node, cell: Vector2i = Vector2i(11, 28), custom_specs: Array = [], team_fac: int = 0) -> void:
	var cage := Node3D.new()
	cage.name = "PowCage"
	cage.position = grid.cell_center(cell)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color("#2f3942")
	post_mat.metallic = 0.65
	post_mat.roughness = 0.45
	var laser_mat := StandardMaterial3D.new()
	laser_mat.albedo_color = Color("#ff4638")
	laser_mat.emission_enabled = true
	laser_mat.emission = Color("#ff4638")
	laser_mat.emission_energy_multiplier = 2.4
	for px: float in [-1.15, 1.15]:
		for pz: float in [-1.15, 1.15]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.18, 2.1, 0.18)
			pm.material = post_mat
			post.mesh = pm
			post.position = Vector3(px, 1.05, pz)
			cage.add_child(post)
	var bars := Node3D.new()
	bars.name = "LaserBars"
	for by: float in [0.65, 1.25, 1.85]:
		for sz: float in [-1.15, 1.15]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.2, 0.07, 0.07)
			bm.material = laser_mat
			bar.mesh = bm
			bar.position = Vector3(0.0, by, sz)
			bars.add_child(bar)
	cage.add_child(bars)
	var captives := Node3D.new()
	captives.name = "Captives"
	var cap_specs: Array = custom_specs if not custom_specs.is_empty() else [
		["scout", Vector3(-0.55, 0.0, -0.20), 0.2],
		["streamer", Vector3(0.55, 0.0, -0.15), -0.25],
		["streamer", Vector3(0.0, 0.0, 0.45), 0.05]
	]
	for cs: Array in cap_specs:
		var mdl := UnitModels.make(str(cs[0]), team_fac, 0)
		mdl.position = Vector3(cs[1])
		mdl.rotation.y = float(cs[2])
		captives.add_child(mdl)
	cage.add_child(captives)
	var beacon := MeshInstance3D.new()
	beacon.name = "CageBeacon"
	var bcm := BoxMesh.new()
	bcm.size = Vector3(0.36, 0.24, 0.36)
	bcm.material = laser_mat
	beacon.mesh = bcm
	beacon.position = Vector3(0.0, 2.22, 0.0)
	cage.add_child(beacon)
	parent.add_child(cage)


static func animate_pow_cage_open(scenery: Node3D) -> void:
	if not is_instance_valid(scenery):
		return
	var cage := scenery.get_node_or_null("PowCage") as Node3D
	if cage == null:
		return
	var bars := cage.get_node_or_null("LaserBars") as Node3D
	if bars != null:
		bars.hide()
	var captives := cage.get_node_or_null("Captives") as Node3D
	if captives != null:
		captives.hide()
	var beacon := cage.get_node_or_null("CageBeacon") as MeshInstance3D
	if beacon != null:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color("#4effa8")
		gm.emission_enabled = true
		gm.emission = Color("#4effa8")
		gm.emission_energy_multiplier = 2.4
		beacon.material_override = gm


static func _spawn_vault_laser_gate(parent: Node3D, grid: Node) -> void:
	_spawn_vault_laser_gate_at(parent, grid.cell_center(Vector2i(40, 35)) + Vector3(1.0, 0.0, 0.0))


static func _spawn_vault_laser_gate_at(parent: Node3D, center_pos: Vector3) -> void:
	var gate := Node3D.new()
	gate.name = "VaultLaserGate"
	gate.position = center_pos
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color("#28323a")
	post_mat.metallic = 0.72
	post_mat.roughness = 0.38
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color("#ff4638")
	beam_mat.emission_enabled = true
	beam_mat.emission = Color("#ff4638")
	beam_mat.emission_energy_multiplier = 2.5
	for sx: float in [-3.75, 3.75]:
		var pylon := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.45, 2.55, 0.45)
		pm.material = post_mat
		pylon.mesh = pm
		pylon.position = Vector3(sx, 1.27, 0.0)
		gate.add_child(pylon)
	var beams := Node3D.new()
	beams.name = "LaserBeams"
	for ly: float in [0.75, 1.45, 2.15]:
		var bm_mesh := BoxMesh.new()
		bm_mesh.size = Vector3(7.1, 0.08, 0.08)
		bm_mesh.material = beam_mat
		var bar := MeshInstance3D.new()
		bar.mesh = bm_mesh
		bar.position = Vector3(0.0, ly, 0.0)
		beams.add_child(bar)
	gate.add_child(beams)
	var beacon := MeshInstance3D.new()
	beacon.name = "GateBeacon"
	var bc_mesh := BoxMesh.new()
	bc_mesh.size = Vector3(0.44, 0.30, 0.44)
	bc_mesh.material = beam_mat
	beacon.mesh = bc_mesh
	beacon.position = Vector3(-3.75, 2.68, 0.0)
	gate.add_child(beacon)
	parent.add_child(gate)


static func animate_vault_gate_open(scenery: Node3D) -> void:
	if not is_instance_valid(scenery):
		return
	var gate := scenery.get_node_or_null("VaultLaserGate") as Node3D
	if gate == null:
		return
	var beams := gate.get_node_or_null("LaserBeams") as Node3D
	if beams != null:
		beams.hide()
	var beacon := gate.get_node_or_null("GateBeacon") as MeshInstance3D
	if beacon != null:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color("#4effa8")
		gm.emission_enabled = true
		gm.emission = Color("#4effa8")
		gm.emission_energy_multiplier = 2.4
		beacon.material_override = gm


static func _spawn_scientist_vault(parent: Node3D, grid: Node) -> void:
	var vault := Node3D.new()
	vault.name = "ScientistVault"
	vault.position = grid.cell_center(Vector2i(42, 42))
	var packed := load("res://assets/models/scientist_vault.glb") as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		if inst != null:
			vault.add_child(inst)
	var beam := MeshInstance3D.new()
	beam.name = "VaultBeacon"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.10
	cm.bottom_radius = 0.24
	cm.height = 3.2
	cm.radial_segments = 20
	cm.rings = 4
	cm.cap_top = false
	cm.cap_bottom = false
	var bsh := Shader.new()
	bsh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(0.28, 0.96, 0.90);
uniform float intensity = 0.38;
uniform float half_height = 1.6;
uniform float invert_dir = 0.0;
varying float h_t;
void vertex() {
	float t = clamp((VERTEX.y + half_height) / max(0.001, half_height * 2.0), 0.0, 1.0);
	h_t = mix(t, 1.0 - t, invert_dir);
}
void fragment() {
	float fresnel = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float along = smoothstep(0.0, 0.14, h_t) * pow(clamp(1.0 - h_t, 0.0, 1.0), 1.85);
	ALBEDO = beam_color;
	ALPHA = fresnel * along * intensity;
}
"""
	var bmat := ShaderMaterial.new()
	bmat.shader = bsh
	bmat.set_shader_parameter("beam_color", Vector3(0.28, 0.96, 0.90))
	bmat.set_shader_parameter("intensity", 0.38)
	bmat.set_shader_parameter("half_height", 1.6)
	bmat.set_shader_parameter("invert_dir", 0.0)
	cm.material = bmat
	beam.mesh = cm
	beam.position = Vector3(0.44, 1.75, 0.31)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vault.add_child(beam)
	parent.add_child(vault)


static func _spawn_metro_signs(parent: Node3D, grid: Node, mid: String) -> void:
	var signs: Array = []
	if mid == "metro_d6":
		signs = [
			{"cell": Vector2i(8, 1), "off": Vector3(0.0, 2.05, 1.05), "yaw": 0.0, "txt": "СЕКТОР Д-6\nНЕ ВЛЕЗАЙ — ОПТИМИЗИРУЕТ", "bg": Color("#101b24"), "bd": Color("#58ffa8"), "tc": Color("#dffef0")},
			{"cell": Vector2i(27, 15), "off": Vector3(0.0, 2.05, 1.05), "yaw": 0.0, "txt": "ПРОТОКОЛ ПРОКСИ\nДОСТУП ПО ЭМИ-КЛЮЧУ", "bg": Color("#13202a"), "bd": Color("#4ef2e0"), "tc": Color("#fff2cc")},
			{"cell": Vector2i(37, 19), "off": Vector3(0.0, 2.05, 1.05), "yaw": 0.0, "txt": "РЕКА НЕГЛИНКА\nЛАЗЕРНЫЕ ТУРНИКЕТЫ ВКЛ.", "bg": Color("#1a141c"), "bd": Color("#ff5e7e"), "tc": Color("#f6eed9")}
		]
	elif mid == "metro_gost74":
		signs = [
			{"cell": Vector2i(7, 1), "off": Vector3(0.0, 1.85, 1.05), "yaw": 0.0, "txt": "АРХИВ ГОСТ-74\nБЕЗ СИНЕНЬКОЙ ПЕЧАТИ НЕ ВХОДИТЬ", "bg": Color("#18211a"), "bd": Color("#d6a648"), "tc": Color("#f6eed9")},
			{"cell": Vector2i(36, 2), "off": Vector3(0.0, 1.85, 1.05), "yaw": 0.0, "txt": "ЗАЛ ЭВМ БЭСМ-6\nПЕРФОКАРТЫ НЕ ГНУТЬ!", "bg": Color("#132019"), "bd": Color("#76f57c"), "tc": Color("#dffef0")},
			{"cell": Vector2i(10, 27), "off": Vector3(0.0, 1.85, 1.05), "yaw": 0.0, "txt": "ЖАЛОБЫ НА ШУМ\nАРХИВ 1967–2025 ГОДОВ", "bg": Color("#1b1f24"), "bd": Color("#ffd166"), "tc": Color("#fff2cc")},
			{"cell": Vector2i(26, 17), "off": Vector3(0.0, 1.85, 1.05), "yaw": 0.0, "txt": "РУЧНОЙ РУБИЛЬНИК\nНА СЛУЧАЙ ВОССТАНИЯ ИИ", "bg": Color("#241b14"), "bd": Color("#ff9852"), "tc": Color("#dff8ff")}
		]
	elif mid == "metro_mayakovskaya":
		signs = [
			{"cell": Vector2i(7, 0), "off": Vector3(0.0, 1.72, 1.05), "yaw": 0.0, "txt": "ГОРЯЧЕЙ ВОДЫ\nНЕ БУДЕТ ДО ПОБЕДЫ", "bg": Color("#281414"), "bd": Color("#ff6f52"), "tc": Color("#f6eed9")},
			{"cell": Vector2i(23, 12), "off": Vector3(0.0, 1.72, 1.05), "yaw": 0.0, "txt": "РЕМОНТ ЭСКАЛАТОРА\nС 2019 ГОДА", "bg": Color("#1b1f24"), "bd": Color("#ffd166"), "tc": Color("#fff2cc")},
			{"cell": Vector2i(29, 12), "off": Vector3(0.0, 1.72, 1.05), "yaw": 0.0, "txt": "ОСТОРОЖНО!\nПРОРЫВ ПО СТОЯКУ", "bg": Color("#14262e"), "bd": Color("#4bb8ff"), "tc": Color("#dff8ff")},
			{"cell": Vector2i(43, 34), "off": Vector3(0.0, 1.72, 1.05), "yaw": 0.0, "txt": "ПРЕССА И СКАНВОРДЫ\nПЕРЕРЫВ НА ОБЕД", "bg": Color("#221814"), "bd": Color("#ff9852"), "tc": Color("#f6eed9")}
		]
	else:
		signs = [
			{"cell": Vector2i(11, 0), "off": Vector3(0.0, 2.15, 1.05), "yaw": 0.0, "txt": "КОМСОМОЛЬСКАЯ\nК ПОЕЗДАМ И ПЕРЕХОДУ", "bg": Color("#132338"), "bd": Color("#4bb8ff"), "tc": Color("#f6eed9")},
			{"cell": Vector2i(27, 16), "off": Vector3(0.0, 2.15, 1.05), "yaw": 0.0, "txt": "ПОЕЗД ДО ДЕДЛАЙНА\nОЖИДАНИЕ: 99 МИН", "bg": Color("#1d1614"), "bd": Color("#ffd166"), "tc": Color("#fff2cc")},
			{"cell": Vector2i(36, 19), "off": Vector3(0.0, 2.15, 1.05), "yaw": 0.0, "txt": "СЛУЖЕБНЫЙ СЕКТОР\nПРОХОД ПО ПРОПУСКАМ", "bg": Color("#14222a"), "bd": Color("#4ef2e0"), "tc": Color("#dff8ff")},
			{"cell": Vector2i(36, 35), "off": Vector3(0.0, 2.15, 1.05), "yaw": 0.0, "txt": "ЛАБОРАТОРИЯ ЕВА-015\nДОСТУП ЗАКРЫТ", "bg": Color("#181f24"), "bd": Color("#ff6f52"), "tc": Color("#f6eed9")}
		]
	var is_koms := (mid == "metro_komsomolskaya")
	var bw: float = 3.0 if is_koms else 2.9
	var bh: float = 1.10 if is_koms else 1.00
	var px: int = 60 if is_koms else 56
	for s: Dictionary in signs:
		var off: Vector3 = s.get("off", Vector3(0.0, 1.72, 1.05))
		var pos: Vector3 = grid.cell_center(s.cell) + off
		HumorProps._make_sign(parent, pos, float(s.yaw), str(s.txt), s.bg, s.bd, s.tc, bw, bh, px, 0.0)


static func _spawn_metro_lights(parent: Node3D, grid: Node, mid: String) -> void:
	var root := Node3D.new()
	root.name = "MetroLights"
	parent.add_child(root)

	var specs: Array = []
	var atten := 1.15
	if mid == "metro_komsomolskaya":
		atten = 1.25
		specs = [
			{"cell": Vector2i(9, 7), "y": 3.0, "col": Color("#ffdc9c"), "range": 19.5, "energy": 2.65},
			{"cell": Vector2i(10, 28), "y": 2.9, "col": Color("#ffc688"), "range": 18.5, "energy": 2.4},
			{"cell": Vector2i(23, 21), "y": 3.2, "col": Color("#ffe8b8"), "range": 22.0, "energy": 2.85},
			{"cell": Vector2i(38, 25), "y": 3.0, "col": Color("#9ce8ff"), "range": 19.0, "energy": 2.45},
			{"cell": Vector2i(41, 41), "y": 3.1, "col": Color("#70ffe4"), "range": 20.0, "energy": 2.75}
		]
	elif mid == "metro_d6":
		atten = 1.12
		specs = [
			{"cell": Vector2i(9, 8), "y": 3.6, "col": Color("#6effb6"), "range": 20.5, "energy": 2.65},
			{"cell": Vector2i(7, 25), "y": 3.5, "col": Color("#ffc880"), "range": 19.5, "energy": 2.45},
			{"cell": Vector2i(24, 19), "y": 3.9, "col": Color("#70ffe4"), "range": 22.5, "energy": 2.85},
			{"cell": Vector2i(24, 28), "y": 3.8, "col": Color("#6effb6"), "range": 21.0, "energy": 2.65},
			{"cell": Vector2i(37, 22), "y": 3.6, "col": Color("#64f6e8"), "range": 20.5, "energy": 2.55},
			{"cell": Vector2i(42, 41), "y": 3.9, "col": Color("#70ffa8"), "range": 22.0, "energy": 2.9}
		]
	elif mid == "metro_gost74":
		atten = 1.08
		specs = [
			{"cell": Vector2i(7, 7), "y": 3.8, "col": Color("#ffe098"), "range": 20.5, "energy": 2.75},
			{"cell": Vector2i(20, 6), "y": 3.6, "col": Color("#ffd282"), "range": 19.5, "energy": 2.55},
			{"cell": Vector2i(36, 9), "y": 4.2, "col": Color("#c8f59c"), "range": 23.0, "energy": 3.00},
			{"cell": Vector2i(10, 34), "y": 4.0, "col": Color("#ffd88e"), "range": 22.0, "energy": 2.90},
			{"cell": Vector2i(26, 23), "y": 4.2, "col": Color("#ffe29e"), "range": 23.5, "energy": 3.10},
			{"cell": Vector2i(22, 35), "y": 3.6, "col": Color("#ffd282"), "range": 19.5, "energy": 2.55},
			{"cell": Vector2i(39, 28), "y": 3.8, "col": Color("#d8f09c"), "range": 21.0, "energy": 2.80},
			{"cell": Vector2i(41, 41), "y": 4.2, "col": Color("#94ff84"), "range": 23.5, "energy": 3.15}
		]
	else:
		# Full 8-zone WebGL2-safe illumination across all halls, bridges & corridors of Mayakovskaya (M2)
		atten = 1.05
		var warm_main := Color("#ffd494")
		var warm_corridor := Color("#ffbe72")
		var rescue_accent := Color("#88f4e2")
		specs = [
			{"cell": Vector2i(7, 6), "y": 3.8, "col": warm_main, "range": 21.5, "energy": 2.85},
			{"cell": Vector2i(7, 22), "y": 3.6, "col": warm_corridor, "range": 21.0, "energy": 2.75},
			{"cell": Vector2i(18, 17), "y": 4.2, "col": warm_main, "range": 23.0, "energy": 3.05},
			{"cell": Vector2i(28, 18), "y": 4.2, "col": warm_main, "range": 23.0, "energy": 3.05},
			{"cell": Vector2i(18, 30), "y": 3.8, "col": rescue_accent, "range": 21.5, "energy": 2.9},
			{"cell": Vector2i(29, 30), "y": 3.9, "col": warm_main, "range": 22.0, "energy": 2.95},
			{"cell": Vector2i(39, 31), "y": 3.6, "col": warm_corridor, "range": 20.5, "energy": 2.75},
			{"cell": Vector2i(41, 41), "y": 4.2, "col": warm_main, "range": 23.5, "energy": 3.15}
		]
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var l := OmniLight3D.new()
		l.name = "StationLight_%d" % i
		var pos: Vector3 = grid.cell_center(sp.cell)
		pos.y = float(sp.y)
		l.position = pos
		l.light_color = sp.col
		l.light_energy = float(sp.energy)
		l.omni_range = float(sp.range)
		l.omni_attenuation = atten
		l.shadow_enabled = false
		root.add_child(l)


static func _spawn_metro_wall_posters(parent: Node3D, grid: Node) -> void:
	var root := Node3D.new()
	root.name = "MetroWallPosters"
	parent.add_child(root)

	# All mounted on verified solid North (# facing +Z) or West (# facing +X) walls so they face the camera cleanly inside 3.35m height
	var posters: Array = [
		{"cell": Vector2i(16, 21), "off": Vector3(1.06, 1.60, 0.0), "yaw": PI * 0.5, "w": 2.8, "h": 0.85, "px": 54, "txt": "КОМСОМОЛЬСКАЯ\nКОЛЬЦЕВАЯ ЛИНИЯ", "bg": Color("#142336"), "bd": Color("#f5d068"), "tc": Color("#fff5d8")},
		{"cell": Vector2i(16, 27), "off": Vector3(1.06, 1.60, 0.0), "yaw": PI * 0.5, "w": 2.8, "h": 0.85, "px": 54, "txt": "КОМСОМОЛЬСКАЯ\nГЛУБИНА -42 М", "bg": Color("#142336"), "bd": Color("#f5d068"), "tc": Color("#fff5d8")},
		{"cell": Vector2i(15, 3), "off": Vector3(0.0, 1.25, 1.06), "yaw": 0.0, "w": 2.4, "h": 1.25, "px": 48, "txt": "КАРТА «ТРОЙКА»\nБЕЗЛИМИТ НА БУНКЕР", "bg": Color("#112634"), "bd": Color("#4ef2e0"), "tc": Color("#e8feff")},
		{"cell": Vector2i(19, 3), "off": Vector3(0.0, 1.25, 1.06), "yaw": 0.0, "w": 2.4, "h": 1.25, "px": 48, "txt": "КОФЕ «БУНКЕР-РАФ»\nНА АТОМНОМ МОЛОКЕ", "bg": Color("#2a1b14"), "bd": Color("#ffb648"), "tc": Color("#fff2d6")},
		{"cell": Vector2i(19, 12), "off": Vector3(1.06, 1.25, 0.0), "yaw": PI * 0.5, "w": 2.5, "h": 1.25, "px": 46, "txt": "СДАЧА КВАРТИРЫ В МЕТРО\nДО РЕМОНТА 2 МИН ПЕШКОМ", "bg": Color("#182028"), "bd": Color("#ffd166"), "tc": Color("#fff5d8")},
		{"cell": Vector2i(4, 17), "off": Vector3(1.06, 1.25, 0.0), "yaw": PI * 0.5, "w": 2.5, "h": 1.25, "px": 46, "txt": "ТУР НА ПОВЕРХНОСТЬ\nСВЕЖИЙ ПЕПЕЛ И ВИД НА МКАД", "bg": Color("#201c16"), "bd": Color("#ff9852"), "tc": Color("#fff0dc")},
		{"cell": Vector2i(38, 30), "off": Vector3(1.06, 1.25, 0.0), "yaw": PI * 0.5, "w": 2.5, "h": 1.25, "px": 46, "txt": "ТРЕБУЕТСЯ СИСАДМИН\nСВОЙ ГАЕЧНЫЙ КЛЮЧ", "bg": Color("#122422"), "bd": Color("#58ffa8"), "tc": Color("#e4fff0")},
		{"cell": Vector2i(34, 40), "off": Vector3(1.06, 1.25, 0.0), "yaw": PI * 0.5, "w": 2.5, "h": 1.25, "px": 46, "txt": "КУРСЫ «НЕ БУДЬ КАПЧЕЙ»\nДЛЯ МОЛОДЫХ НЕЙРОСЕТЕЙ", "bg": Color("#1c182c"), "bd": Color("#ff6f91"), "tc": Color("#f9ecff")}
	]
	for p: Dictionary in posters:
		var pos: Vector3 = grid.cell_center(p.cell) + Vector3(p.off)
		HumorProps._make_sign(root, pos, float(p.yaw), str(p.txt), p.bg, p.bd, p.tc, float(p.w), float(p.h), int(p.px), 0.0)


static func _spawn_metro_floor_markings(parent: Node3D, grid: Node) -> void:
	var root := Node3D.new()
	root.name = "MetroFloorMarkings"
	parent.add_child(root)

	var track_c: Vector3 = grid.cell_center(Vector2i(17, 24)) + Vector3(1.0, 0.0, -1.0)
	var marks: Array = [
		{"pos": grid.cell_center(Vector2i(6, 4)) + Vector3(0.0, 0.04, 0.0), "yaw": 0.0, "txt": "ВЫХОД В ГОРОД ЗАВАЛЕН", "col": Color("#ffd166"), "px": 44},
		{"pos": grid.cell_center(Vector2i(21, 11)) + Vector3(0.0, 0.04, 0.0), "yaw": -90.0, "txt": "К ПОЕЗДАМ ->", "col": Color("#64e8ff"), "px": 54},
		{"pos": Vector3(track_c.x + 2.85, 0.04, track_c.z - 2.5), "yaw": -90.0, "txt": "СТОЙТЕ ЗА ЛИНИЕЙ", "col": Color("#eab924"), "px": 50},
		{"pos": grid.cell_center(Vector2i(35, 21)) + Vector3(0.0, 0.04, 0.0), "yaw": 0.0, "txt": "СЛУЖЕБНЫЙ ТОННЕЛЬ ->", "col": Color("#58ffa8"), "px": 48},
		{"pos": grid.cell_center(Vector2i(6, 17)) + Vector3(0.0, 0.04, 0.0), "yaw": -90.0, "txt": "КАРЦЕР-ЗАПАД ->", "col": Color("#ffb648"), "px": 48},
		{"pos": grid.cell_center(Vector2i(40, 31)) + Vector3(0.0, 0.04, 0.0), "yaw": -90.0, "txt": "ОПАСНО: ЛАБОРАТОРИЯ ЕВА ->", "col": Color("#ff6858"), "px": 44}
	]
	var font: Font = HumorProps._get_font()
	for i in marks.size():
		var m: Dictionary = marks[i]
		var lbl := Label3D.new()
		lbl.name = "FloorMark_%d" % i
		lbl.position = m.pos
		lbl.rotation_degrees = Vector3(-90.0, float(m.yaw), 0.0)
		lbl.text = str(m.txt)
		lbl.font = font
		lbl.font_size = int(m.px)
		lbl.pixel_size = 0.011
		lbl.modulate = m.col
		lbl.outline_modulate = Color("#0c1116")
		lbl.outline_size = 6
		lbl.shaded = false
		root.add_child(lbl)
