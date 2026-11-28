extends SceneTree

var _frames := 0
var _g_z2: Node
var _g_m2: Node
var _g_c: Node


func _init() -> void:
	var dist := load("res://scenes/district.tscn") as PackedScene

	_g_z2 = dist.instantiate()
	_g_z2.faction = 0
	_g_z2.difficulty = 1
	_g_z2.campaign_mission_id = "z2"
	root.add_child(_g_z2)

	_g_m2 = dist.instantiate()
	_g_m2.faction = 1
	_g_m2.difficulty = 1
	_g_m2.campaign_mission_id = "m2"
	root.add_child(_g_m2)

	_g_c = dist.instantiate()
	_g_c.faction = 0
	_g_c.difficulty = 1
	root.add_child(_g_c)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		for g: Node in [_g_z2, _g_m2]:
			assert(g.grid.is_underground, "Expected underground grid")
			assert(g.grid.blast_doors.size() == 2, "Expected 2 blast doors")
			var d0: Dictionary = g.grid.blast_doors[0]
			var c0: Vector2i = d0.cells[0]
			assert(not g.grid.is_walkable(c0), "Door 0 should start locked")
			g.grid.unlock_doors_for_terminal(int(d0.terminal_idx))
			assert(g.grid.is_walkable(c0), "Door 0 should unlock when terminal captured")
			var path: PackedVector3Array = g.grid.find_path(g.grid.cell_center(Vector2i(5, 5)), g.grid.cell_center(Vector2i(24, 21)))
			assert(path.size() >= 5, "Expected valid path to central station hall")
			assert(g.economy.buildings.size() >= 2, "Expected both yards spawned")
			assert(g.combat.units.size() >= 8, "Expected starting squads spawned")
		assert(not _g_c.grid.is_underground, "Center map should not be underground")
		assert(_g_c.economy.buildings.size() >= 2, "Center yards missing")
	if _frames >= 6:
		print("SMOKE_METRO_OK")
		return true
	return false
