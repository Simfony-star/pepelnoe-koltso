extends SceneTree

func _init() -> void:
	var grid: Node = preload("res://scripts/district_grid.gd").new()
	root.add_child(grid)
	grid.setup()
	var eco = preload("res://scripts/base_economy.gd").new()
	if eco is Node:
		root.add_child(eco)
	var bw: Node3D = preload("res://scripts/base_world.gd").new()
	root.add_child(bw)
	bw.grid = grid
	bw.economy = eco
	bw.green = bw._ghost_material(Color(0.16, 0.82, 0.48, 0.42))
	bw.red = bw._ghost_material(Color(0.88, 0.22, 0.18, 0.44))
	bw.green_edge = bw._edge_material(Color("#45f29c"))
	bw.red_edge = bw._edge_material(Color("#ff5247"))
	var ok := true
	print("depth_mode green=", bw.green.depth_draw_mode, " red=", bw.red.depth_draw_mode)
	if bw.green.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_ALWAYS or bw.red.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_ALWAYS:
		ok = false
	for kind in ["generator", "factory", "slab", "refinery", "barracks", "turret"]:
		bw.begin_preview(kind)
		var haze: int = bw.ghost.find_children("HeatHaze", "", true, false).size()
		var parts: int = bw.ghost.find_children("*", "GPUParticles3D", true, false).size()
		print(kind, " haze=", haze, " particles=", parts, " bars=", bw.ghost_border_bars.size())
		if haze != 0 or parts != 0 or bw.ghost_border_bars.size() != 4:
			ok = false
		bw.show_preview(Vector2i(10, 10), true, true)
		bw.show_preview(Vector2i(10, 10), false, true)
		bw.end_preview()
	print("SMOKE_GHOST_OK" if ok else "SMOKE_GHOST_FAIL")
	quit(0 if ok else 1)