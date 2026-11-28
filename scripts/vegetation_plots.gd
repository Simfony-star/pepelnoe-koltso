extends Node

var grid: Node
var cells: Dictionary = {}
var tall_items: Array = []

func track(batch: MultiMesh, index: int, root: Vector3, is_tall: bool = false) -> void:
	var cell: Vector2i = grid.world_to_cell(root)
	if not cells.has(cell):
		cells[cell] = []
	cells[cell].append([batch,index])
	if is_tall:
		tall_items.append([batch, index, root])

func clear_trees_near(world_pos: Vector3, radius: float, sight_offset: Vector3 = Vector3.ZERO, sight_radius: float = 0.0) -> int:
	if grid == null or radius <= 0.0:
		return 0
	var r2 := radius * radius
	var sr2 := sight_radius * sight_radius
	var sight_pos := world_pos + sight_offset
	var cleared := 0
	var hidden := Transform3D(Basis.IDENTITY, Vector3(0.0, -200.0, 0.0))
	for item_v: Variant in tall_items:
		var item := item_v as Array
		var root: Vector3 = item[2]
		var dx := root.x - world_pos.x
		var dz := root.z - world_pos.z
		var sdx := root.x - sight_pos.x
		var sdz := root.z - sight_pos.z
		if dx * dx + dz * dz <= r2 or (sight_radius > 0.0 and sdx * sdx + sdz * sdz <= sr2):
			var batch := item[0] as MultiMesh
			if batch != null:
				batch.set_instance_transform(int(item[1]), hidden)
				cleared += 1
	var kept_roots := PackedVector3Array()
	var old_roots: PackedVector3Array = get_meta("tree_roots", PackedVector3Array())
	for tp: Vector3 in old_roots:
		var tdx := tp.x - world_pos.x
		var tdz := tp.z - world_pos.z
		var tsdx := tp.x - sight_pos.x
		var tsdz := tp.z - sight_pos.z
		if tdx * tdx + tdz * tdz <= r2 or (sight_radius > 0.0 and tsdx * tsdx + tsdz * tsdz <= sr2):
			continue
		kept_roots.append(tp)
	set_meta("tree_roots", kept_roots)
	return cleared

func clear_footprint(rect: Rect2i) -> void:
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var cell := Vector2i(x,z)
			for pair: Array in cells.get(cell,[]):
				var batch: MultiMesh = pair[0]
				batch.set_instance_transform(pair[1],Transform3D(Basis.IDENTITY, Vector3(0,-200,0)))
			cells.erase(cell)


func blast_radius(world_pos: Vector3, radius: float) -> int:
	if grid == null or cells.is_empty() or radius <= 0.0:
		return 0
	var c0: Vector2i = grid.world_to_cell(world_pos)
	var span: int = ceili(radius / float(grid.STEP)) + 1
	var r2 := radius * radius
	var cleared := 0
	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var cell := c0 + Vector2i(dx, dz)
			if not cells.has(cell):
				continue
			var cc: Vector3 = grid.cell_center(cell)
			var dx_w := cc.x - world_pos.x
			var dz_w := cc.z - world_pos.z
			if dx_w * dx_w + dz_w * dz_w <= r2:
				for pair: Array in cells[cell]:
					var batch: MultiMesh = pair[0]
					batch.set_instance_transform(pair[1], Transform3D(Basis.IDENTITY, Vector3(0, -200, 0)))
				cells.erase(cell)
				cleared += 1
	return cleared
