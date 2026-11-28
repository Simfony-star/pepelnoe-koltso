extends SceneTree

func _avg_hue_color(node: Node3D) -> Color:
	var best := Color.BLACK
	var best_s := 0.0
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null: continue
		for s in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(s)
			if arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] != null:
				for c: Color in (arr[Mesh.ARRAY_COLOR] as PackedColorArray):
					var sc: Color = c.linear_to_srgb()
					if sc.s > best_s:
						best_s = sc.s
						best = sc
	return best

func _init() -> void:
	var grid: Node = preload("res://scripts/district_grid.gd").new()
	root.add_child(grid)
	grid.setup()
	var eco: Node = preload("res://scripts/base_economy.gd").new()
	root.add_child(eco)
	var ok := true
	for pair: Array in [[0,0], [1,1], [0,1], [1,0]]:
		eco.setup(grid, pair[0], pair[1], 0)
		var c0: int = eco.color_for(0)
		var c1: int = eco.color_for(1)
		print("match ", pair, " -> colors=", c0, ",", c1)
		if c0 + c1 != 1: ok = false
	var Models: GDScript = preload("res://scripts/base_models.gd")
	var UModels: GDScript = preload("res://scripts/unit_models.gd")
	var z_blue: Node3D = Models.building("yard", 0, Vector2i(3,3), 0)
	var z_red: Node3D = Models.building("yard", 0, Vector2i(3,3), 1)
	var m_blue: Node3D = Models.building("yard", 1, Vector2i(3,3), 0)
	var m_red: Node3D = Models.building("yard", 1, Vector2i(3,3), 1)
	var czb := _avg_hue_color(z_blue)
	var czr := _avg_hue_color(z_red)
	var cmb := _avg_hue_color(m_blue)
	var cmr := _avg_hue_color(m_red)
	print("yard hue z0=", snappedf(czb.h, 0.01), " z1=", snappedf(czr.h, 0.01), " m0=", snappedf(cmb.h, 0.01), " m1=", snappedf(cmr.h, 0.01))
	if czb.b <= czb.r or czr.r <= czr.b or cmb.b <= cmb.r or cmr.r <= cmr.b:
		ok = false
	var bug_red: Node3D = UModels.make("buggy", 0, 1)
	var apc_blue: Node3D = UModels.make("apc", 1, 0)
	var cb := _avg_hue_color(bug_red)
	var ca := _avg_hue_color(apc_blue)
	print("unit buggy_red=", cb, " apc_blue=", ca)
	if cb.r <= cb.b or ca.b <= ca.r:
		ok = false
	print("SMOKE_COLORS_OK" if ok else "SMOKE_COLORS_FAIL")
	quit(0 if ok else 1)