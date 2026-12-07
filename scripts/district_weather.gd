extends RefCounted

const Grain := preload("res://scripts/district_grain.tres")
const Weathered := preload("res://scripts/weathered.gdshader")
const Wind := preload("res://scripts/weed_wind.gdshader")
const FlowerWind := preload("res://scripts/flower_wind.gdshader")
const ContactAO := preload("res://scripts/contact_ao.gdshader")
static var _pbr_cache: Dictionary = {}

static func _pbr_tex(key: String) -> Texture2D:
	if _pbr_cache.has(key):
		return _pbr_cache[key] as Texture2D
	var p := "res://assets/textures/%s.png" % key
	var tex: Texture2D = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_pbr_cache[key] = tex
	return tex

static func apply_paving_pbr(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	for param: String in ["cobble_nrm", "cobble_orm", "asphalt_nrm", "asphalt_orm"]:
		var tex := _pbr_tex("pbr_%s" % param.replace("_nrm", "_normal"))
		if tex != null:
			mat.set_shader_parameter(param, tex)

static func mineral(tint: Color = Color.WHITE, surface: int = 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Weathered
	mat.set_shader_parameter("grain", Grain)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("surface", surface)
	var fn := _pbr_tex("pbr_facade_normal")
	if fn != null:
		mat.set_shader_parameter("facade_nrm", fn)
	var fo := _pbr_tex("pbr_facade_orm")
	if fo != null:
		mat.set_shader_parameter("facade_orm", fo)
	return mat

static func plant(parent: Node3D, cracks: PackedVector3Array, roofs: PackedVector3Array, grid: Node) -> void:
	var plots := preload("res://scripts/vegetation_plots.gd").new()
	plots.name = "VegetationPlots"
	plots.grid = grid
	parent.add_child(plots)
	var growth := preload("res://scripts/succession.gd").new()
	var is_center: bool = str(grid.get("map_id")) == "center"
	var lookout: RefCounted = null
	if is_center:
		lookout = preload("res://scripts/zaryadye_deck.gd").new(grid)
		lookout.add_to(parent)
	growth.rng.seed = 64145
	var rng := RandomNumberGenerator.new()
	rng.seed = 612195
	var grass_colors := [Color("#4b6928"), Color("#5c782d"), Color("#6b8232"), Color("#3e5922"), Color("#7a8536")]
	var flower_colors := [Color("#f5f0dc"), Color("#f2c842"), Color("#eb9334"), Color("#d64838"), Color("#899ce0")]
	var rock_colors := [Color("#6e685e"), Color("#7e7568"), Color("#5c5852")]
	var grass_sites: Array[Dictionary] = []
	var grass_positions := PackedVector3Array()
	var flower_sites: Array[Dictionary] = []
	var ao_sites: Array[Dictionary] = []
	var rock_sites: Array[Dictionary] = []
	var tree_pit_sites := PackedVector3Array()
	var trunks := PackedVector2Array()
	var tree_roots := PackedVector3Array()
	var _add_grass := func(p: Vector3, sc_min: float, sc_max: float) -> void:
		if not grid.is_grass_pos(p):
			return
		grass_sites.append({"pos": p, "scale": rng.randf_range(sc_min, sc_max), "tint": grass_colors[rng.randi_range(0, grass_colors.size() - 1)]})
		grass_positions.append(p)
	var _add_flower := func(p: Vector3, sc_min: float, sc_max: float, formal: bool = false) -> void:
		if not grid.is_grass_pos(p):
			return
		var max_idx := flower_colors.size() - 1 if formal else 2
		flower_sites.append({"pos": p, "scale": rng.randf_range(sc_min, sc_max), "tint": flower_colors[rng.randi_range(0, max_idx)]})
	var _add_rock := func(p: Vector3, sc_min: float, sc_max: float) -> void:
		if not grid.is_grass_pos(p):
			return
		rock_sites.append({"pos": p, "scale": rng.randf_range(sc_min, sc_max), "tint": rock_colors[rng.randi_range(0, rock_colors.size() - 1)]})
	var _add_diorama := func(p: Vector3, with_flowers: bool, formal: bool = false) -> void:
		if not grid.is_grass_pos(p):
			return
		ao_sites.append({"pos": p, "rad": rng.randf_range(1.10, 1.45)})
		growth.shrub(p)
		for g in 2:
			var ga := rng.randf() * TAU
			_add_grass.call(p + Vector3(cos(ga), 0.0, sin(ga)) * rng.randf_range(0.18, 0.42), 0.72, 1.06)
		if rng.randf() < 0.72:
			var ra := rng.randf() * TAU
			_add_rock.call(p + Vector3(cos(ra), 0.0, sin(ra)) * rng.randf_range(0.26, 0.48), 0.75, 1.25)
		if with_flowers:
			var count_f := 3 if formal else 2
			for f in count_f:
				var fa := rng.randf() * TAU
				var fp := p + Vector3(cos(fa) * rng.randf_range(0.08, 0.26), rng.randf_range(0.08, 0.14), sin(fa) * rng.randf_range(0.08, 0.26))
				_add_flower.call(fp, 0.76, 1.06, formal)
	for roof: Vector3 in roofs:
		if rng.randf() < 0.19:
			growth.shrub(roof)
	for crack in cracks:
		var cell: Vector2i = grid.world_to_cell(crack)
		if cell.distance_to(grid.SPAWN_CELLS[0]) < 2.6 or cell.distance_to(grid.SPAWN_CELLS[1]) < 2.6:
			continue
		if grid.kind_at(cell) == grid.Tile.ASH and not grid.is_square(cell) and rng.randf() < 0.24:
			_add_grass.call(crack, 0.58, 0.90)
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x, z)
			if grid.kind_at(cell) != grid.Tile.ASH or grid.is_square(cell):
				continue
			var prop_map: Dictionary = grid.prop_cells if ("prop_cells" in grid) else {}
			if prop_map.has(cell):
				continue
			if cell.distance_to(grid.SPAWN_CELLS[0]) < 2.6 or cell.distance_to(grid.SPAWN_CELLS[1]) < 2.6:
				continue
			var park: bool = grid.is_park(cell)
			var pos: Vector3 = grid.cell_center(cell)
			var jitter := Vector3(rng.randf_range(-0.49, 0.49), 0.03, rng.randf_range(-0.49, 0.49))
			if park and is_center:
				var plan_pos: Vector2 = Vector2(cell) + Vector2(0.5, 0.5) + Vector2(jitter.x, jitter.z) / grid.STEP
				if grid.plan.by_garden_walk(plan_pos) or (lookout != null and lookout.near_landing(pos + jitter)):
					continue
			var verge: bool = _along_street(grid, cell)
			var courtyard: bool = _near_feature(grid, cell)
			var roll := rng.randf()
			if park:
				for g in 3:
					var g_off := Vector3(rng.randf_range(-0.72, 0.72), 0.03, rng.randf_range(-0.72, 0.72))
					_add_grass.call(pos + g_off, 0.78, 1.18)
				if roll < 0.18:
					_add_diorama.call(pos + jitter, true, false)
				elif roll < 0.34:
					growth.leaves(pos + jitter)
				elif rng.randf() < 0.14:
					_add_rock.call(pos + jitter, 0.80, 1.35)
			elif courtyard:
				if roll < 0.26:
					_add_diorama.call(pos + jitter, true, true)
				elif roll < 0.62:
					_add_grass.call(pos + Vector3(rng.randf_range(-0.62, 0.62), 0.03, rng.randf_range(-0.62, 0.62)), 0.72, 1.08)
			if cell.distance_to(grid.SPAWN_CELLS[0]) < 4.0 or cell.distance_to(grid.SPAWN_CELLS[1]) < 4.0:
				continue
			var near_metro := false
			for st_c: Vector2i in grid.metro_cells:
				if cell.distance_to(st_c) < 2.6:
					near_metro = true
					break
			if near_metro:
				continue
			var corner_roads := int(grid.kind_at(cell + Vector2i.LEFT) == grid.Tile.ROAD) + int(grid.kind_at(cell + Vector2i.RIGHT) == grid.Tile.ROAD) + int(grid.kind_at(cell + Vector2i.UP) == grid.Tile.ROAD) + int(grid.kind_at(cell + Vector2i.DOWN) == grid.Tile.ROAD)
			if corner_roads >= 2:
				continue
			var near_prop_or_wall := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var nc := cell + Vector2i(dx, dz)
					if prop_map.has(nc):
						near_prop_or_wall = true
						break
					if grid.is_inside(nc) and int(grid.kind_at(nc)) in [int(grid.Tile.RUBBLE), int(grid.Tile.WATER)]:
						near_prop_or_wall = true
						break
				if near_prop_or_wall:
					break
			if near_prop_or_wall:
				continue
			var avenue_tree := verge and (x + z) % 3 == 1 and rng.randf() < 0.28
			if not park and not avenue_tree and roll > 0.012:
				continue
			var world_xz := Vector2(pos.x + jitter.x, pos.z + jitter.z)
			if park and rng.randf() > 0.70:
				continue
			var safe: Dictionary = _safe_tree_jitter(grid, cell, jitter, is_center)
			if not bool(safe.ok):
				continue
			var safe_jitter := safe.jitter as Vector3
			var tree_pos := pos + safe_jitter
			world_xz = Vector2(tree_pos.x, tree_pos.z)
			var separation := 3.35 if park else 4.8
			var has_space := true
			for other in trunks:
				if other.distance_squared_to(world_xz) < separation * separation:
					has_space = false
					break
			if not has_space:
				continue
			var species := growth.Species.BIRCH
			var height := rng.randf_range(2.35, 3.45)
			if avenue_tree and not park:
				species = growth.Species.POPLAR
				height = rng.randf_range(2.8, 3.55)
			elif park:
				var grouping := sin(pos.x * 0.15 - pos.z * 0.08) + cos(pos.z * 0.21)
				if grouping < -0.12:
					species = growth.Species.MAPLE
				elif grouping > 1.12:
					species = growth.Species.POPLAR
			elif rng.randf() < 0.28:
				species = growth.Species.BARE
			else:
				species = growth.Species.MAPLE
			var crown_r := (0.48 if species == growth.Species.POPLAR else (0.64 if species == growth.Species.BIRCH else (0.76 if species == growth.Species.MAPLE else 0.48))) * height
			if not _is_crown_clear(grid, tree_pos, crown_r):
				species = growth.Species.POPLAR
				height = minf(height, 2.40)
				if not _is_crown_clear(grid, tree_pos, 1.15):
					continue
			trunks.append(world_xz)
			tree_roots.append(tree_pos)
			growth.tree(tree_pos, height, species)
			if species != growth.Species.BARE:
				growth.leaves(tree_pos)
			ao_sites.append({"pos": tree_pos, "rad": rng.randf_range(1.65, 2.15)})
			if not grid.is_grass_pos(tree_pos):
				tree_pit_sites.append(tree_pos)
			for g in 2:
				var ga := rng.randf() * TAU
				var gp := tree_pos + Vector3(cos(ga), 0.0, sin(ga)) * rng.randf_range(0.30, 0.62)
				if grid.is_grass_pos(gp):
					_add_grass.call(gp, 0.75, 1.12)
			if rng.randf() < 0.65:
				var ra := rng.randf() * TAU
				var rp := tree_pos + Vector3(cos(ra), 0.0, sin(ra)) * rng.randf_range(0.32, 0.56)
				if grid.is_grass_pos(rp):
					_add_rock.call(rp, 0.75, 1.20)
	plots.set_meta("tree_roots", tree_roots)
	plots.set_meta("grass_sites", grass_positions)
	# Formal Moscow flowering shrub dioramas around the Stalinist Vysotka & Metro transit plazas.
	if grid.landmark_plots.has("vysotka"):
		var vysotka: Rect2i = grid.landmark_plots["vysotka"]
		for gz in range(vysotka.position.y - 1, vysotka.end.y + 1):
			for gx in range(vysotka.position.x - 1, vysotka.end.x + 1):
				var c := Vector2i(gx, gz)
				if grid.is_inside(c) and not vysotka.has_point(c) and grid.kind_at(c) == grid.Tile.ASH:
					var cp: Vector3 = grid.cell_center(c)
					if (gx + gz) % 2 == 0:
						_add_diorama.call(cp + Vector3(rng.randf_range(-0.35, 0.35), 0.03, rng.randf_range(-0.35, 0.35)), true, true)
					else:
						for k in 2:
							_add_grass.call(cp + Vector3(rng.randf_range(-0.62, 0.62), 0.03, rng.randf_range(-0.62, 0.62)), 0.72, 1.05)
	for st_cell: Vector2i in grid.metro_cells:
		for off: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(0, 1)]:
			var mc := st_cell + off
			if grid.is_inside(mc) and grid.kind_at(mc) == grid.Tile.ASH:
				var mp: Vector3 = grid.cell_center(mc)
				if (mc.x + mc.y) % 2 == 1:
					_add_diorama.call(mp + Vector3(rng.randf_range(-0.35, 0.35), 0.03, rng.randf_range(-0.35, 0.35)), true, true)
				else:
					_add_grass.call(mp + Vector3(rng.randf_range(-0.55, 0.55), 0.03, rng.randf_range(-0.55, 0.55)), 0.72, 1.02)
	growth.bake(parent, plots)
	_ruin_smoke(parent, roofs, rng)
	var birds := preload("res://scripts/bird_flock.gd").new()
	birds.name = "BirdFlock"
	parent.add_child(birds)
	if not grass_sites.is_empty():
		var blades := SurfaceTool.new()
		blades.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 16:
			var angle := rng.randf_range(0.0, TAU)
			var lean := Vector3(cos(angle), 0.0, sin(angle))
			var base := lean * rng.randf_range(0.04, 0.36)
			var w := rng.randf_range(0.016, 0.028)
			var side := lean.cross(Vector3.UP) * w
			var h := rng.randf_range(0.16, 0.38)
			var mid := base + Vector3.UP * (h * 0.54) + lean * 0.05
			var tip := base + Vector3.UP * h + lean * 0.16
			var nrm := (Vector3.UP + lean * 0.45).normalized()
			var b0 := base - side
			var b1 := base + side
			var m0 := mid - side * 0.65
			var m1 := mid + side * 0.65
			for pt: Vector3 in [b0, b1, m1, b0, m1, m0, m0, m1, tip]:
				blades.set_normal(nrm)
				blades.add_vertex(pt)
		var grass := MultiMeshInstance3D.new()
		grass.name = "RoadsideWeeds"
		var field := MultiMesh.new()
		field.transform_format = MultiMesh.TRANSFORM_3D
		field.use_colors = true
		field.mesh = blades.commit()
		field.instance_count = grass_sites.size()
		for i in grass_sites.size():
			var site: Dictionary = grass_sites[i]
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(site.scale))
			plots.track(field, i, site.pos)
			field.set_instance_transform(i, Transform3D(basis, site.pos))
			field.set_instance_color(i, site.tint)
		var mat := ShaderMaterial.new()
		mat.shader = Wind
		grass.material_override = mat
		grass.multimesh = field
		grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(grass)
	if not flower_sites.is_empty():
		var petals := SurfaceTool.new()
		petals.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in 5:
			var ang := float(s) * TAU / 5.0 + 0.35
			var rad := rng.randf_range(0.06, 0.28)
			var base := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			var lean := Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(0.03, 0.09)
			var fh := rng.randf_range(0.20, 0.36)
			var top := base + lean + Vector3.UP * fh
			var perp := Vector3(-lean.z, 0.0, lean.x)
			if perp.length_squared() < 1e-6:
				perp = Vector3.RIGHT
			perp = perp.normalized() * 0.016
			var stem_pts := [base - perp, base + perp, top + perp * 0.55, base - perp, top + perp * 0.55, top - perp * 0.55]
			var stem_uvs := [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.48), Vector2(0.0, 0.0), Vector2(1.0, 0.48), Vector2(0.0, 0.48)]
			for k in 6:
				petals.set_normal(Vector3.UP)
				petals.set_uv(stem_uvs[k])
				petals.add_vertex(stem_pts[k])
			var fr := rng.randf_range(0.075, 0.115)
			var head_tilt := rng.randf_range(0.0, TAU)
			for p in 4:
				var pa0 := head_tilt + float(p) * TAU / 4.0
				var pa1 := pa0 + TAU / 6.0
				var p0 := top + Vector3(cos(pa0) * fr, fr * 0.35, sin(pa0) * fr)
				var p1 := top + Vector3(cos(pa1) * fr, fr * 0.35, sin(pa1) * fr)
				petals.set_normal(Vector3.UP)
				petals.set_uv(Vector2(0.0, 0.78))
				petals.add_vertex(top)
				petals.set_normal(Vector3(cos(pa0), 1.4, sin(pa0)).normalized())
				petals.set_uv(Vector2(1.0, 0.95))
				petals.add_vertex(p0)
				petals.set_normal(Vector3(cos(pa1), 1.4, sin(pa1)).normalized())
				petals.set_uv(Vector2(1.0, 0.95))
				petals.add_vertex(p1)
		var flowers := MultiMeshInstance3D.new()
		flowers.name = "Wildflowers"
		var fmm := MultiMesh.new()
		fmm.transform_format = MultiMesh.TRANSFORM_3D
		fmm.use_colors = true
		fmm.mesh = petals.commit()
		fmm.instance_count = flower_sites.size()
		for i in flower_sites.size():
			var site: Dictionary = flower_sites[i]
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(site.scale))
			plots.track(fmm, i, site.pos)
			fmm.set_instance_transform(i, Transform3D(basis, site.pos))
			fmm.set_instance_color(i, site.tint)
		var fmat := ShaderMaterial.new()
		fmat.shader = FlowerWind
		flowers.material_override = fmat
		flowers.multimesh = fmm
		flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(flowers)
	if not ao_sites.is_empty():
		var ao_plane := PlaneMesh.new()
		ao_plane.size = Vector2.ONE
		var ao_mat := ShaderMaterial.new()
		ao_mat.shader = ContactAO
		ao_mat.set_shader_parameter("rect_shape", false)
		ao_mat.set_shader_parameter("darkness", 0.46)
		ao_plane.material = ao_mat
		var ao_mm := MultiMesh.new()
		ao_mm.transform_format = MultiMesh.TRANSFORM_3D
		ao_mm.mesh = ao_plane
		ao_mm.instance_count = ao_sites.size()
		for i in ao_sites.size():
			var site: Dictionary = ao_sites[i]
			var rad: float = float(site.rad)
			plots.track(ao_mm, i, site.pos, true)
			ao_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(rad, 1.0, rad)), Vector3(site.pos.x, 0.022, site.pos.z)))
		var ao_node := MultiMeshInstance3D.new()
		ao_node.name = "GroundAO"
		ao_node.multimesh = ao_mm
		ao_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ao_node)
	if not rock_sites.is_empty():
		var rocks_st := SurfaceTool.new()
		rocks_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in 3:
			var ang := float(s) * TAU / 3.0 + rng.randf_range(-0.25, 0.25)
			var off := Vector3(cos(ang), 0.0, sin(ang)) * (0.0 if s == 0 else rng.randf_range(0.08, 0.16))
			var rx := rng.randf_range(0.07, 0.13) * (1.15 if s == 0 else 0.78)
			var ry := rng.randf_range(0.05, 0.10) * (1.15 if s == 0 else 0.75)
			var rz := rng.randf_range(0.07, 0.13) * (1.15 if s == 0 else 0.78)
			var top := off + Vector3(rng.randf_range(-0.02, 0.02), ry, rng.randf_range(-0.02, 0.02))
			var bot := off + Vector3(0.0, -0.02, 0.0)
			var ring := PackedVector3Array()
			for k in 5:
				var a := float(k) * TAU / 5.0 + float(s) * 0.7
				var wobble := rng.randf_range(0.82, 1.18)
				ring.append(off + Vector3(cos(a) * rx * wobble, ry * 0.25, sin(a) * rz * wobble))
			for k in 5:
				var a0: Vector3 = ring[k]
				var a1: Vector3 = ring[(k + 1) % 5]
				var nrm := (a1 - top).cross(a0 - top).normalized()
				if nrm.dot(a0 - bot) < 0.0:
					nrm = -nrm
				for pt: Vector3 in [top, a1, a0]:
					rocks_st.set_normal(nrm)
					rocks_st.add_vertex(pt)
		var rocks_mesh := rocks_st.commit()
		var rocks_mm := MultiMesh.new()
		rocks_mm.transform_format = MultiMesh.TRANSFORM_3D
		rocks_mm.use_colors = true
		rocks_mm.mesh = rocks_mesh
		rocks_mm.instance_count = rock_sites.size()
		for i in rock_sites.size():
			var site: Dictionary = rock_sites[i]
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(site.scale))
			plots.track(rocks_mm, i, site.pos)
			rocks_mm.set_instance_transform(i, Transform3D(basis, Vector3(site.pos.x, 0.0, site.pos.z)))
			rocks_mm.set_instance_color(i, site.tint)
		var rocks_node := MultiMeshInstance3D.new()
		rocks_node.name = "FieldRocks"
		rocks_node.material_override = mineral(Color.WHITE, 1)
		rocks_node.multimesh = rocks_mm
		rocks_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(rocks_node)
	if not tree_pit_sites.is_empty():
		var pit_st := SurfaceTool.new()
		pit_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var _emit_pit_quad := func(y: float, hw: float, col: Color) -> void:
			var a := Vector3(-hw, y, -hw)
			var b := Vector3(hw, y, -hw)
			var c := Vector3(hw, y, hw)
			var d := Vector3(-hw, y, hw)
			for pt: Vector3 in [a, b, c, a, c, d]:
				pit_st.set_normal(Vector3.UP)
				pit_st.set_color(col)
				pit_st.add_vertex(pt)
		_emit_pit_quad.call(0.024, 0.50, Color("#9a9286"))
		_emit_pit_quad.call(0.032, 0.42, Color("#3d2f24"))
		var pit_mat := StandardMaterial3D.new()
		pit_mat.vertex_color_use_as_albedo = true
		pit_mat.vertex_color_is_srgb = true
		pit_mat.roughness = 0.88
		var pit_mm := MultiMesh.new()
		pit_mm.transform_format = MultiMesh.TRANSFORM_3D
		pit_mm.mesh = pit_st.commit()
		pit_mm.instance_count = tree_pit_sites.size()
		for i in tree_pit_sites.size():
			var tp: Vector3 = tree_pit_sites[i]
			plots.track(pit_mm, i, tp)
			pit_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(tp.x, 0.0, tp.z)))
		var pit_node := MultiMeshInstance3D.new()
		pit_node.name = "TreePits"
		pit_node.material_override = pit_mat
		pit_node.multimesh = pit_mm
		pit_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(pit_node)

static func _is_crown_clear(grid: Node, pos: Vector3, rad: float) -> bool:
	var diag := rad * 0.72
	var samples := [
		Vector3(rad, 0.0, 0.0), Vector3(-rad, 0.0, 0.0),
		Vector3(0.0, 0.0, rad), Vector3(0.0, 0.0, -rad),
		Vector3(diag, 0.0, diag), Vector3(-diag, 0.0, diag),
		Vector3(diag, 0.0, -diag), Vector3(-diag, 0.0, -diag)
	]
	for off: Vector3 in samples:
		var c: Vector2i = grid.world_to_cell(pos + off)
		if not grid.is_inside(c):
			return false
		if int(grid.kind_at(c)) in [int(grid.Tile.ROAD), int(grid.Tile.WATER), int(grid.Tile.RUBBLE)]:
			return false
	return true


static func _safe_tree_jitter(grid: Node, cell: Vector2i, raw_jitter: Vector3, is_center: bool) -> Dictionary:
	var j := raw_jitter
	var road_k: int = grid.Tile.ROAD
	var water_k: int = grid.Tile.WATER
	var left_r: bool = grid.is_inside(cell + Vector2i.LEFT) and grid.kind_at(cell + Vector2i.LEFT) == road_k
	var right_r: bool = grid.is_inside(cell + Vector2i.RIGHT) and grid.kind_at(cell + Vector2i.RIGHT) == road_k
	var up_r: bool = grid.is_inside(cell + Vector2i.UP) and grid.kind_at(cell + Vector2i.UP) == road_k
	var down_r: bool = grid.is_inside(cell + Vector2i.DOWN) and grid.kind_at(cell + Vector2i.DOWN) == road_k
	var left_w: bool = grid.is_inside(cell + Vector2i.LEFT) and grid.kind_at(cell + Vector2i.LEFT) == water_k
	var right_w: bool = grid.is_inside(cell + Vector2i.RIGHT) and grid.kind_at(cell + Vector2i.RIGHT) == water_k
	var up_w: bool = grid.is_inside(cell + Vector2i.UP) and grid.kind_at(cell + Vector2i.UP) == water_k
	var down_w: bool = grid.is_inside(cell + Vector2i.DOWN) and grid.kind_at(cell + Vector2i.DOWN) == water_k
	if ((left_r or left_w) and (right_r or right_w)) or ((up_r or up_w) and (down_r or down_w)):
		return {"ok": false, "jitter": Vector3.ZERO}
	var blocked_cardinals := 0
	for off: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var nc := cell + off
		if grid.is_inside(nc) and grid.kind_at(nc) in [road_k, water_k]:
			blocked_cardinals += 1
	if blocked_cardinals >= 3:
		return {"ok": false, "jitter": Vector3.ZERO}
	for dx: int in [-1, 1]:
		for dz: int in [-1, 1]:
			var dc := cell + Vector2i(dx, dz)
			if grid.is_inside(dc) and grid.kind_at(dc) in [road_k, water_k]:
				if float(dx) * j.x > 0.15 and float(dz) * j.z > 0.15:
					j.x = minf(absf(j.x), 0.15) * signf(j.x)
					j.z = minf(absf(j.z), 0.15) * signf(j.z)
	if left_r or left_w:
		j.x = maxf(j.x, 0.54)
	if right_r or right_w:
		j.x = minf(j.x, -0.54)
	if up_r or up_w:
		j.z = maxf(j.z, 0.54)
	if down_r or down_w:
		j.z = minf(j.z, -0.54)
	var final_pos: Vector3 = grid.cell_center(cell) + j
	if grid.world_to_cell(final_pos) != cell:
		return {"ok": false, "jitter": Vector3.ZERO}
	if is_center and grid.plan != null:
		var plan_pos := Vector2(final_pos.x + float(grid.HALF_WORLD), final_pos.z + float(grid.HALF_WORLD)) / float(grid.STEP)
		if grid.plan.near_street(plan_pos, 0.46):
			return {"ok": false, "jitter": Vector3.ZERO}
	return {"ok": true, "jitter": j}

static func _along_street(grid: Node, cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if grid.kind_at(cell + offset) == grid.Tile.ROAD:
			return true
	return false

static func _near_feature(grid: Node, cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if grid.kind_at(cell + offset) == grid.Tile.RUBBLE:
			return true
	return false

static func _ruin_smoke(parent: Node3D, roofs: PackedVector3Array, rng: RandomNumberGenerator) -> void:
	if roofs.is_empty(): return
	var count := mini(2, roofs.size())
	var step := maxi(1, roofs.size() / count)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.55, 0.58, 0.56, 0.0), Color(0.60, 0.63, 0.60, 0.34), Color(0.45, 0.48, 0.46, 0.18), Color(0.35, 0.38, 0.36, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.18, 0.65, 1.0])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.35))
	scale_curve.add_point(Vector2(0.45, 1.15))
	scale_curve.add_point(Vector2(1.0, 2.25))
	var scale_tex := CurveTexture.new()
	scale_tex.curve = scale_curve
	var puff := SphereMesh.new()
	puff.radius = 0.42
	puff.height = 0.84
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	puff.material = mat
	for i in count:
		var site := roofs[(i * step + rng.randi_range(0, step - 1)) % roofs.size()]
		var emitter := GPUParticles3D.new()
		emitter.name = "RuinSmoke_%d" % i
		emitter.position = site + Vector3(0, 0.35, 0)
		emitter.amount = 14
		emitter.lifetime = 5.5
		emitter.preprocess = 3.0
		emitter.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(12, 12, 12))
		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.35
		proc.direction = Vector3(0.45, 1.0, 0.18).normalized()
		proc.spread = 18.0
		proc.initial_velocity_min = 0.75
		proc.initial_velocity_max = 1.35
		proc.gravity = Vector3(0.18, 0.15, 0.08)
		proc.color_ramp = grad_tex
		proc.scale_curve = scale_tex
		emitter.process_material = proc
		emitter.draw_pass_1 = puff
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(emitter)

static func drift(rig: Node3D) -> void:
	for kind: int in 3:
		var motes := GPUParticles3D.new()
		motes.name = ["SunlitDust","PoplarSeeds","FallingLeaves"][kind]
		motes.amount = [28,12,16][kind]
		motes.lifetime = 8.0
		motes.preprocess = 1.0
		motes.local_coords = true
		motes.position.y = 5.0
		motes.visibility_aabb = AABB(Vector3(-29,-9,-26),Vector3(58,18,52))
		var wind := ParticleProcessMaterial.new()
		wind.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		wind.emission_box_extents = Vector3(20,3.5,17)
		wind.direction = Vector3(1,-0.13,0.36)
		wind.spread = 27.0
		wind.initial_velocity_min = 0.45
		wind.initial_velocity_max = 1.15
		wind.gravity = Vector3(0,-0.14 if kind==2 else -0.025,0)
		wind.angular_velocity_min = -48.0
		wind.angular_velocity_max = 68.0
		wind.scale_min = 0.65
		wind.scale_max = 1.3
		motes.process_material = wind
		var fleck := SphereMesh.new()
		fleck.radial_segments = 5
		fleck.rings = 2
		fleck.radius = [0.026,0.048,0.090][kind]
		fleck.height = fleck.radius * (0.45 if kind==2 else 1.7)
		var finish := StandardMaterial3D.new()
		var tint: Color = [Color("#f5d482"),Color("#fff6e0"),Color("#eb6a24")][kind]
		finish.albedo_color = tint
		finish.emission_enabled = true
		finish.emission = tint
		finish.emission_energy_multiplier = 0.42
		fleck.material = finish
		motes.draw_pass_1 = fleck
		motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(motes)
