extends RefCounted

# Batched streetscape, yards and post-industrial districts.


const Weather := preload("res://scripts/district_weather.gd")
const ASH := 0
const ROAD := 1
const CRATER := 3
const LITHIUM := 4

const SOIL := Color("#806b57")
const REBAR := Color("#664838")
const IRON := Color("#363d40")
# Lithium reads as lime only; teal belongs to the Syndicate.
const LIME := Color("#b8f752")
const LIME_PALE := Color("#deff9c")
const CONCRETE := Color("#b5aea0")

static var ruin_slices: Dictionary = {}
static var ruin_decal_nodes: Dictionary = {}

# 6 authentic Moscow architectural palettes: [wall, accent_panel, trim_cornice, roof_cap]
const MOSCOW_STYLES := [
	[Color("#e3ad42"), Color("#d4952f"), Color("#f5efe2"), Color("#2c8769")], # Zamoskvorechye ochre & white empire
	[Color("#ebe9e1"), Color("#2663c2"), Color("#ffffff"), Color("#566472")], # P-44 white & cobalt-blue panelka
	[Color("#d15a3b"), Color("#ebd7b7"), Color("#f5efe4"), Color("#6b4b42")], # KOPE / P-44T coral-terracotta & cream
	[Color("#9e382b"), Color("#822c22"), Color("#ede4d3"), Color("#3b4745")], # Red October / brick stalinka
	[Color("#4ea390"), Color("#3c8776"), Color("#f5f0e4"), Color("#6e4f42")], # Pyatnitskaya turquoise mansion
	[Color("#dbb079"), Color("#913d2e"), Color("#f2ead9"), Color("#4d5956")]  # Stalinist prospect sandstone & oxide
]

class Pieces:
	var roof_sites := PackedVector3Array()
	var weeds := PackedVector3Array()
	var glb_batches: Dictionary = {}
	var transforms := {}
	var colors := {}
	var halo_sites: Array[Dictionary] = []
	var frame := Transform3D.IDENTITY
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		rng.seed = 29845279

	func place_glb(glb_name: String, xf: Transform3D) -> void:
		if not glb_batches.has(glb_name):
			glb_batches[glb_name] = []
		glb_batches[glb_name].append(xf)

	func part(shape: String, at: Vector3, size: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> void:
		if not transforms.has(shape):
			transforms[shape] = []
			colors[shape] = PackedColorArray()
		var axes := Basis.from_euler(rotation) * Basis.from_scale(size)
		transforms[shape].append(frame * Transform3D(axes, at))
		colors[shape].append(color)

	func box(p: Vector3, s: Vector3, c: Color, yaw: float = 0.0) -> void:
		part("box", p, s, c, Vector3(0, yaw, 0))

	func beam(a: Vector3, b: Vector3, width: float, depth: float, c: Color, shape: String = "box") -> void:
		var dy := (b - a).normalized()
		var dx := Vector3.UP.cross(dy)
		if dx.length_squared() < 0.001:
			dx = Vector3.RIGHT
		dx = dx.normalized()
		var axes := Basis(dx, dy, dx.cross(dy)).scaled_local(Vector3(width, a.distance_to(b), depth))
		if not transforms.has(shape):
			transforms[shape] = []
			colors[shape] = PackedColorArray()
		transforms[shape].append(frame * Transform3D(axes, (a + b) * 0.5))
		colors[shape].append(c)

	func bake(parent: Node3D) -> void:
		for shape: String in transforms:
			var data: Array = transforms[shape]
			var palette: PackedColorArray = colors[shape]
			var primitive: PrimitiveMesh
			match shape:
				"mansard", "turret_cap":
					var m := CylinderMesh.new()
					m.radial_segments = 4 if shape == "mansard" else 8
					m.rings = 0
					m.bottom_radius = sqrt(0.5) if shape == "mansard" else 0.5
					m.top_radius = 0.43 if shape == "mansard" else 0.025
					m.height = 1.0
					primitive = m
				"lamp_pool", "ore_halo":
					var pm := PlaneMesh.new()
					if shape == "ore_halo":
						var qm := QuadMesh.new()
						qm.size = Vector2.ONE
						primitive = qm
					else:
						pm.size = Vector2.ONE
						primitive = pm
				"round", "shard", "disk":
					var m := CylinderMesh.new()
					m.radial_segments = 6 if shape == "shard" else (12 if shape == "round" else 14)
					m.rings = 0
					m.bottom_radius = 0.5
					m.top_radius = 0.13 if shape == "shard" else 0.5
					m.height = 1.0
					primitive = m
				"slab", "gable", "sawtooth":
					var m := PrismMesh.new()
					m.size = Vector3.ONE
					m.left_to_right = 0.5 if shape == "gable" else (1.0 if shape == "sawtooth" else 0.2)
					primitive = m
				_:
					var m := BoxMesh.new()
					m.size = Vector3.ONE
					primitive = m
			var material := StandardMaterial3D.new()
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			material.roughness = 0.84
			if shape == "glass":
				material.roughness = 0.12
				material.metallic = 0.68
				material.metallic_specular = 0.88
			elif shape == "shelter_glass":
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.albedo_color = Color(1,1,1,0.42)
				material.roughness = 0.22
			if shape == "lamp":
				var emitter := ShaderMaterial.new()
				emitter.shader = preload("res://scripts/salvage_glow.gdshader")
				primitive.material = emitter
			elif shape == "ore_halo":
				var halo_mat := ShaderMaterial.new()
				halo_mat.shader = preload("res://scripts/salvage_halo.gdshader")
				halo_mat.render_priority = 8
				primitive.material = halo_mat
			elif shape == "city_lamp":
				var city_em := ShaderMaterial.new()
				city_em.shader = preload("res://scripts/city_lamp.gdshader")
				primitive.material = city_em
			elif shape == "lamp_pool":
				primitive.material = preload("res://scripts/vehicle_lights.gd").make_pool_material(Color("#ffc468"), Color("#fff2cc"), 7)
			elif shape in ["ground", "asphalt", "box", "slab", "round", "disk", "gable", "mansard", "sawtooth", "turret_cap"]:
				primitive.material = Weather.mineral(Color.WHITE, 2 if shape == "asphalt" else (1 if shape == "ground" else 0))
			else:
				primitive.material = material
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = shape != "lamp_pool"
			multi.mesh = primitive
			multi.instance_count = data.size()
			var audit_on := Engine.has_meta("audit_xforms")
			var baked_xforms: Array[Transform3D] = []
			for i in data.size():
				var placement: Transform3D = data[i]
				if shape == "mansard":
					placement.basis = placement.basis * Basis(Vector3.UP, PI * 0.25)
				multi.set_instance_transform(i, placement)
				if audit_on:
					baked_xforms.append(placement)
				if shape != "lamp_pool":
					multi.set_instance_color(i, palette[i])
			var node := MultiMeshInstance3D.new()
			node.name = "District_" + shape
			node.multimesh = multi
			if audit_on:
				node.set_meta("audit_xforms", baked_xforms)
			if shape in ["lamp", "ore_halo", "city_lamp", "lamp_pool", "paint", "disk", "ground", "asphalt"]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if shape == "ore_halo" and not halo_sites.is_empty():
				node.set_meta("halo_sites", halo_sites)
			parent.add_child(node)

		for glb_name: String in glb_batches:
			var xforms: Array = glb_batches[glb_name]
			if xforms.is_empty(): continue
			var packed := load("res://assets/models/%s.glb" % glb_name) as PackedScene
			if packed == null: continue
			var inst := packed.instantiate()
			var meshes := inst.find_children("*", "MeshInstance3D", true, false)
			if not meshes.is_empty():
				var mi: MeshInstance3D = meshes[0] as MeshInstance3D
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.use_colors = false
				var batch_mesh: Mesh = mi.mesh
				if glb_name == "moscow_metro":
					# Mount the street-facing M separately so every entrance is legible.
					var pavilion := mi.mesh.duplicate() as ArrayMesh
					var old_sign := pavilion.surface_find_by_name("MetroRed")
					if old_sign >= 0:
						pavilion.surface_remove(old_sign)
					batch_mesh = pavilion
				if batch_mesh != null:
					for si in batch_mesh.get_surface_count():
						var smat := batch_mesh.surface_get_material(si) as StandardMaterial3D
						if smat == null:
							continue
						if smat.albedo_texture != null:
							smat.roughness = clampf(smat.roughness, 0.26, 0.68)
						elif smat.emission_enabled:
							var max_em := 2.65 if glb_name == "ostankino_rkn_monolith" else 1.30
							smat.emission_energy_multiplier = clampf(smat.emission_energy_multiplier, 0.15, max_em)
						else:
							var c: Color = smat.albedo_color
							if c.b > c.r * 1.15 and c.get_luminance() < 0.30:
								smat.roughness = minf(smat.roughness, 0.16)
								smat.metallic = maxf(smat.metallic, 0.52)
								smat.metallic_specular = 0.88
							elif smat.metallic >= 0.70:
								smat.roughness = clampf(smat.roughness, 0.18, 0.38)
								smat.metallic_specular = 0.86
				multi.mesh = batch_mesh
				multi.instance_count = xforms.size()
				var local_xf: Transform3D = mi.transform
				var audit_glb := Engine.has_meta("audit_xforms")
				var baked_glb: Array[Transform3D] = []
				for i in xforms.size():
					var ixf: Transform3D = xforms[i] * local_xf
					multi.set_instance_transform(i, ixf)
					if audit_glb:
						baked_glb.append(ixf)
				var node := MultiMeshInstance3D.new()
				node.name = "District_" + glb_name
				node.multimesh = multi
				node.set_meta("local_xf", local_xf)
				if audit_glb:
					node.set_meta("audit_xforms", baked_glb)
				parent.add_child(node)
			inst.free()


static func populate(parent: Node3D, grid: Node) -> Dictionary:
	if bool(grid.get("is_underground")):
		return preload("res://scripts/metro_map.gd").populate(parent, grid)
	if str(grid.get("map_id")) == "patriki":
		return preload("res://scripts/patriki_map.gd").populate(parent, grid)
	if str(grid.get("map_id")) in grid.BIOME_MAPS:
		return preload("res://scripts/biome_maps.gd").populate(parent, grid)
	var art := Pieces.new()
	var lithium_lamps: Dictionary = {}
	var step: float = grid.STEP
	var half: float = grid.HALF_WORLD
	art.part("ground",Vector3(0,-1.86,0),Vector3(1200,0.44,1200),SOIL)
	preload("res://scripts/moscow_ground.gd").populate(parent,grid,art)
	# Pre-register transit stops and roadwork cells so _ash_detail, trees & street_decals never overlap them
	for ts: Dictionary in grid.TRANSIT_STOPS:
		for tk: String in ["station", "shelter", "taxi"]:
			if ts.has(tk):
				grid.prop_cells[ts[tk] as Vector2i] = "transit"
		if ts.has("bus"):
			var bus_r: Rect2i = ts.bus
			if bus_r.has_area():
				for bz in range(bus_r.position.y, bus_r.end.y):
					for bx in range(bus_r.position.x, bus_r.end.x):
						grid.prop_cells[Vector2i(bx, bz)] = "transit"
	for rw_c: Vector2i in [Vector2i(12, 11), Vector2i(13, 11), Vector2i(12, 12)]:
		grid.prop_cells[rw_c] = "roadwork"
	var craters := {}
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x,z)
			var pos: Vector3 = grid.cell_center(cell)
			match grid.kind_at(cell):
				ASH:
					_ash_detail(art,grid,cell,pos)
				CRATER:
					craters[cell] = true
				LITHIUM:
					var first: int = art.transforms.get("lamp",[]).size()
					_salvage(art,pos,step)
					lithium_lamps[cell] = Vector2i(first,art.transforms["lamp"].size()-first)
	ruin_slices.clear()
	for idx in grid.ruins.size():
		var plot: Rect2i = grid.ruins[idx]
		var before := {}
		for shape_k: String in art.transforms:
			before[shape_k] = art.transforms[shape_k].size()
		var center: Vector3 = grid.cell_center(plot.position)+Vector3(plot.size.x-1,0,plot.size.y-1)*step*0.5
		_block(art,center,Vector2(plot.size)*step,plot.position.x*5+plot.position.y*11)
		var slices := {}
		for shape_k: String in art.transforms:
			var start_i: int = int(before.get(shape_k, 0))
			var count_i: int = art.transforms[shape_k].size() - start_i
			if count_i > 0:
				slices[shape_k] = Vector2i(start_i, count_i)
		ruin_slices[idx] = slices
	preload("res://scripts/moscow_landmarks.gd").populate(parent,grid)
	for i in grid.metro_cells.size():
		_metro(art,grid,i)
	_craters(art,grid,craters)
	_periphery(art,grid,half)
	art.bake(parent)
	Weather.plant(parent,art.weeds,art.roof_sites,grid)
	preload("res://scripts/moscow_humor_props.gd").populate(parent, grid)
	preload("res://scripts/street_decals.gd").populate(parent, grid, "center")
	return lithium_lamps


static func hide_ruin(parent: Node3D, ruin_idx: int) -> void:
	if ruin_decal_nodes.has(ruin_idx):
		var dnode = ruin_decal_nodes[ruin_idx]
		if is_instance_valid(dnode):
			dnode.visible = false
		ruin_decal_nodes.erase(ruin_idx)
	if not is_instance_valid(parent) or not ruin_slices.has(ruin_idx):
		return
	var slices: Dictionary = ruin_slices[ruin_idx]
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -50.0, 0.0))
	for shape_k: String in slices:
		var node := parent.get_node_or_null("District_" + shape_k) as MultiMeshInstance3D
		if node == null or node.multimesh == null:
			continue
		var span: Vector2i = slices[shape_k]
		var mm := node.multimesh
		var end_i := mini(mm.instance_count, span.x + span.y)
		for i in range(span.x, end_i):
			mm.set_instance_transform(i, hidden)
	ruin_slices.erase(ruin_idx)


static func _ash_detail(a: Pieces, g: Node, cell: Vector2i, p: Vector3) -> void:
	if g.is_park(cell) or g.is_square(cell) or not _touches_road(g,cell):
		return
	if ("prop_cells" in g) and (g.prop_cells as Dictionary).has(cell):
		return
	for mc: Vector2i in g.metro_cells:
		if cell.distance_to(mc) < 2.2:
			return
	var is_ind := str(g.get("map_id")) in ["mkad_highway", "zil_factory"]
	var index := posmod(cell.x*47+cell.y*73+cell.x*cell.y,113)
	var spawned := false
	if not is_ind and index < 3 and cell.distance_to(g.SPAWN_CELLS[0]) > 5 and cell.distance_to(g.SPAWN_CELLS[1]) > 5:
		_toppled_scooter(a,p)
		spawned = true
	elif not is_ind and index == 11 and cell.distance_to(g.SPAWN_CELLS[0]) > 5:
		var bcol := Color("#f5c618") if posmod(cell.x + cell.y, 2) == 0 else Color("#e64588")
		var byaw := a.rng.randf() * TAU
		a.frame = Transform3D(Basis(Vector3.UP, byaw), p)
		a.part("paint", Vector3(0.0, 0.21, 0.0), Vector3(0.40, 0.40, 0.38), bcol)
		a.part("paint", Vector3(0.0, 0.23, 0.0), Vector3(0.42, 0.06, 0.40), Color("#f2f6fa"))
		a.part("paint", Vector3(-0.11, 0.22, -0.20), Vector3(0.05, 0.34, 0.03), IRON)
		a.part("paint", Vector3(0.11, 0.22, -0.20), Vector3(0.05, 0.34, 0.03), IRON)
		a.frame = Transform3D.IDENTITY
		spawned = true
	elif not is_ind and index == 21:
		_boulevard_lamp(a,p)
		spawned = true
	elif index == 28 and cell.distance_to(g.SPAWN_CELLS[0]) > 5:
		for sx: float in [-0.26, 0.24]:
			a.part("paint", p + Vector3(sx, 0.025, sx * 0.4), Vector3(0.26, 0.05, 0.26), IRON)
			a.part("shard", p + Vector3(sx, 0.21, sx * 0.4), Vector3(0.20, 0.34, 0.20), Color("#ff5b1f"))
		spawned = true
	elif index == 35:
		_rubble(a,p,0.9,3)
		spawned = true
	if spawned and ("prop_cells" in g):
		(g.prop_cells as Dictionary)[cell] = "ash_detail"

static func _toppled_scooter(a: Pieces, p: Vector3) -> void:
	# Grounded parked Moscow rental e-scooter resting on both wheels & kickstand (never floating sideways!)
	var brand: Color = [Color("#9638f2"), Color("#f5c418"), Color("#28dec8")][a.rng.randi_range(0, 2)]
	var yaw := a.rng.randf() * TAU
	a.frame = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, 0.09), p)
	# Front & rear rubber wheels touching y = 0.0
	a.part("round", Vector3(0.0, 0.075, -0.29), Vector3(0.06, 0.15, 0.15), IRON)
	a.part("round", Vector3(0.0, 0.075, 0.29), Vector3(0.06, 0.15, 0.15), IRON)
	# Branded deck + dark non-slip grip mat
	a.part("paint", Vector3(0.0, 0.085, 0.0), Vector3(0.17, 0.045, 0.62), brand)
	a.part("paint", Vector3(0.0, 0.112, -0.02), Vector3(0.13, 0.015, 0.44), IRON)
	# Kickstand touching pavement
	a.beam(Vector3(-0.07, 0.08, -0.08), Vector3(-0.14, 0.01, -0.10), 0.022, 0.022, IRON, "paint")
	# Steering column + handlebar crossbar + front/rear LEDs
	a.beam(Vector3(0.0, 0.09, 0.26), Vector3(0.0, 0.82, 0.18), 0.042, 0.042, brand, "paint")
	a.part("paint", Vector3(0.0, 0.83, 0.18), Vector3(0.36, 0.04, 0.04), IRON)
	a.part("city_lamp", Vector3(0.0, 0.78, 0.21), Vector3(0.05, 0.05, 0.03), Color("#e8fbff"))
	a.part("city_lamp", Vector3(0.0, 0.10, -0.32), Vector3(0.05, 0.035, 0.03), Color("#ff3b30"))
	a.frame = Transform3D.IDENTITY


static func _rubble(a: Pieces, p: Vector3, extent: float, count: int) -> void:
	for i in count:
		var d := a.rng.randf_range(0.13, 0.35) * extent
		var at := p + Vector3(a.rng.randf_range(-0.34, 0.34) * extent, d * 0.16, a.rng.randf_range(-0.34, 0.34) * extent)
		var rubble_color := Color("#a83e30") if i % 3 == 0 else (Color("#dfd3bc") if i % 3 == 1 else CONCRETE.darkened(0.22))
		a.part("slab", at, Vector3(d, d * a.rng.randf_range(0.34, 0.81), d * 0.69), rubble_color,
			Vector3(a.rng.randf_range(-0.21, 0.21), a.rng.randf() * PI, 0))


static func _block(a: Pieces, p: Vector3, foot: Vector2, style_seed: int) -> void:
	var w := maxf(foot.x, foot.y) * 0.87
	var d := minf(foot.x, foot.y) * 0.83
	a.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if foot.y > foot.x else 0.0), p)
	# The core is an older street frontage. Larger panel estates grow toward
	# the north-east, while workshops and merchants' homes share the south bank.
	if p.x > 8.0 and p.z < 1.0:
		if posmod(style_seed, 7) == 1:
			_ruined_slab(a, p, foot, style_seed)
		else:
			_panel_house(a, w, d, style_seed)
	elif p.z > 3.0 and p.x < 6.0 and posmod(style_seed, 5) != 0:
		_factory_hall(a, w, d, style_seed)
	else:
		var rotated := foot.y > foot.x
		_street_house(a, w, d, style_seed, p.z > 3.0, -1 if rotated else 1)
	a.frame = Transform3D.IDENTITY


static func _street_house(a: Pieces, w: float, d: float, seed_value: int, south: bool, blank_side: int = 0) -> void:
	# Six distinct Moscow townhouse/mansion archetypes with rich facades, silhouettes & rooftops.
	var facades := [
		Color("#d69e46"), Color("#5689a3"), Color("#b8584c"), Color("#de9c66"),
		Color("#5a9c8e"), Color("#a67e9c"), Color("#c44d3c"), Color("#e8dbc1")
	]
	var roofs := [
		Color("#2e665c"), Color("#8c3e35"), Color("#3e4d63"), Color("#6b4440"),
		Color("#44575e"), Color("#346370"), Color("#383f47"), Color("#944933")
	]
	var style := posmod(seed_value / 3 + seed_value % 5, facades.size())
	var wall: Color = facades[style]
	var roof: Color = roofs[style]
	var trim := Color("#f5ebda")
	var footing := Color("#8e8378")
	var design := posmod(int(hash(seed_value)), 6)
	var floors := 2 if (south or w < 5.2) and design not in [2, 3] else 3
	var floor_h := 0.94
	var base := 0.34
	var eaves := base + floors * floor_h
	var bays := clampi(roundi(w / 1.05), 3, 7)
	var bay_w := w / bays

	# Base stone plinth & primary mass
	if design == 1:
		# Art Nouveau asymmetrical stepped L-profile (higher left wing, lower right terrace wing)
		var main_w := w * 0.64
		var wing_w := w * 0.36
		var wing_h := eaves * 0.72
		a.box(Vector3(0, base * 0.5, 0), Vector3(w + 0.12, base, d + 0.12), footing)
		a.box(Vector3(-wing_w * 0.5, base + (eaves - base) * 0.5, 0), Vector3(main_w, eaves - base, d), wall)
		a.box(Vector3(main_w * 0.5, wing_h * 0.5 + base * 0.5, -d * 0.06), Vector3(wing_w, wing_h - base, d * 0.88), wall.lightened(0.06))
		a.box(Vector3(main_w * 0.5, wing_h + 0.06, -d * 0.06), Vector3(wing_w + 0.14, 0.12, d * 0.96), trim)
		a.part("paint", Vector3(main_w * 0.5, wing_h + 0.24, d * 0.36), Vector3(wing_w * 0.90, 0.24, 0.07), Color("#26302e"))
	elif design == 5:
		# Modern-classic stepped Patriki residence with wooden pergola roof terrace
		var main_h := eaves + 0.35
		var low_h := base + floor_h * 1.45
		a.box(Vector3(0, base * 0.5, 0), Vector3(w + 0.12, base, d + 0.12), Color("#6d6a65"))
		a.box(Vector3(-w * 0.16, (main_h + base) * 0.5, 0), Vector3(w * 0.68, main_h - base, d), Color("#efe4cd") if style % 2 == 0 else wall)
		a.box(Vector3(w * 0.34, (low_h + base) * 0.5, 0.04), Vector3(w * 0.32, low_h - base, d * 0.92), Color("#cbb99c"))
		a.box(Vector3(w * 0.34, low_h + 0.06, 0.04), Vector3(w * 0.35, 0.12, d * 0.98), Color("#6f4b32"))
		for px_i in 3:
			var px := w * 0.22 + float(px_i) * (w * 0.12)
			a.part("paint", Vector3(px, low_h + 0.36, 0.04), Vector3(0.07, 0.52, d * 0.84), Color("#7a5032"))
		a.part("paint", Vector3(w * 0.34, low_h + 0.62, 0.04), Vector3(w * 0.32, 0.07, d * 0.92), Color("#7a5032"))
		a.part("paint", Vector3(w * 0.34, low_h + 0.20, d * 0.38), Vector3(w * 0.26, 0.18, 0.20), Color("#466e32"))
	else:
		var socle_col := Color("#555250") if design == 3 else (Color("#73423a") if design == 4 else footing)
		a.box(Vector3(0, base * 0.5, 0), Vector3(w + 0.12, base, d + 0.12), socle_col)
		var body_col := Color("#a84032") if design == 4 else (Color("#d9c296") if design == 3 else wall)
		a.box(Vector3(0, base + floors * floor_h * 0.5, 0), Vector3(w, floors * floor_h, d), body_col)
		a.box(Vector3(0, base + floor_h, 0), Vector3(w + 0.09, 0.09, d + 0.11), trim)

	# Facade windows, ground-floor shopfronts / archways & Juliet balconies
	var facade_span := w * 0.64 if design == 1 else (w * 0.68 if design == 5 else w)
	var facade_shift := -w * 0.18 if design == 1 else (-w * 0.16 if design == 5 else 0.0)
	var win_bays := clampi(roundi(facade_span / 1.02), 2, 6)
	var win_bw := facade_span / win_bays
	for s: int in [-1, 1]:
		var front := s * (d * 0.5 + 0.04)
		for i in win_bays:
			var x := facade_shift + (i + 0.5) * win_bw - facade_span * 0.5
			for j in floors:
				var mid_y := base + (j + 0.50) * floor_h
				var is_door := (i == win_bays / 2 and j == 0)
				if design == 2 and is_door and s == 1:
					# Deep dark courtyard arch entry on income houses
					a.part("paint", Vector3(x, mid_y + 0.04, front + 0.02), Vector3(win_bw * 0.88, 0.94, 0.14), trim)
					a.part("paint", Vector3(x, mid_y - 0.02, front + 0.06), Vector3(win_bw * 0.68, 0.82, 0.10), Color("#1e2329"))
					continue
				if design == 3 and j == 0 and s == 1:
					# Stalinist ground-floor shopfront + colorful striped awning
					a.part("city_lamp", Vector3(x, mid_y - 0.02, front + 0.04), Vector3(win_bw * 0.68, 0.68, 0.05), Color(1.0, 0.78, 0.40, 0.0))
					a.part("paint", Vector3(x, mid_y + 0.42, front + 0.18), Vector3(win_bw * 0.84, 0.09, 0.38), Color("#c7382c") if i % 2 == 0 else Color("#f2ecdc"), Vector3(0.28, 0, 0))
					continue
				var wh := 0.80 if is_door else (0.64 if design == 5 else 0.54)
				var ww := win_bw * (0.64 if is_door else 0.48)
				var lit_win := not is_door and (i * 3 + j + seed_value) % 5 == 0
				# Window surround + projecting sill + classical lintel cap
				a.part("paint", Vector3(x, mid_y, front), Vector3(ww + 0.13, wh + 0.12, 0.095), trim)
				if not is_door:
					a.part("paint", Vector3(x, mid_y - wh * 0.52, front + s * 0.065), Vector3(ww + 0.20, 0.06, 0.15), trim.darkened(0.08))
					a.part("paint", Vector3(x, mid_y + wh * 0.54, front + s * 0.06), Vector3(ww + 0.22, 0.075, 0.14), trim)
				if lit_win:
					var warm_tint := Color(1.0, 0.74, 0.36, 0.0) if (i + j) % 2 == 0 else Color(1.0, 0.85, 0.55, 0.0)
					a.part("city_lamp", Vector3(x, mid_y - 0.015, front + s * 0.059), Vector3(ww, wh, 0.04), warm_tint)
				else:
					a.part("glass", Vector3(x, mid_y - 0.015, front + s * 0.059), Vector3(ww, wh, 0.04), Color("#2f4654"))
				# Crisp inner window mullion crossbars
				if not is_door:
					a.part("paint", Vector3(x, mid_y - 0.015, front + s * 0.082), Vector3(0.032, wh * 0.96, 0.025), trim)
					a.part("paint", Vector3(x, mid_y + wh * 0.08, front + s * 0.082), Vector3(ww * 0.96, 0.032, 0.025), trim)
				if not is_door and j > 0 and ((i + j + seed_value) % 4 == 0) and s == 1:
					# Sculpted Juliet balcony: stone slab + wrought-iron railing + planter box
					a.part("paint", Vector3(x, mid_y - wh * 0.54, front + 0.16), Vector3(ww + 0.28, 0.08, 0.30), trim.darkened(0.10))
					a.part("paint", Vector3(x, mid_y - wh * 0.30, front + 0.28), Vector3(ww + 0.24, 0.26, 0.05), Color("#20272a"))
					a.part("paint", Vector3(x, mid_y - wh * 0.42, front + 0.22), Vector3(ww * 0.65, 0.10, 0.10), Color("#3f6e34"))
				elif not is_door and j > 0 and ((i + j * 2 + seed_value) % 7 == 1) and s == 1:
					# Realistic Moscow facade AC outdoor unit under window
					a.part("paint", Vector3(x + ww * 0.52, mid_y - wh * 0.42, front + 0.10), Vector3(0.24, 0.18, 0.14), Color("#d8d6cf"))
				elif is_door and s == 1 and design != 3:
					# Entry canopy + stone steps + warm entry lantern
					a.part("paint", Vector3(x, mid_y + 0.44, front + 0.20), Vector3(ww + 0.34, 0.10, 0.46), roof, Vector3(0.13, 0, 0))
					a.part("paint", Vector3(x, 0.12, front + 0.18), Vector3(ww + 0.36, 0.22, 0.38), footing)
					a.part("city_lamp", Vector3(x + ww * 0.55, mid_y + 0.26, front + 0.08), Vector3(0.10, 0.14, 0.10), Color(1.0, 0.80, 0.42, 0.0))
		for edge: int in [-1, 1]:
			var pil_x := facade_shift + edge * (facade_span * 0.5 - 0.09)
			a.part("paint", Vector3(pil_x, (eaves + base) * 0.5, front), Vector3(0.19, eaves - base, 0.11), trim)
			# Corner metal rain drainpipe running down from eaves to ground
			a.part("round", Vector3(pil_x + edge * 0.11, (eaves + base) * 0.5, front + s * 0.06), Vector3(0.065, eaves - base + 0.15, 0.065), Color("#3a4248"))

	for side: int in [-1, 1]:
		if blank_side != 0 and side == blank_side and design in [0, 2, 3, 4]:
			continue
		for j in floors:
			for k in 2:
				var at := Vector3(facade_shift + side * (facade_span * 0.5 + 0.035), base + (j + 0.50) * floor_h, (k - 0.5) * d * 0.44)
				a.part("paint", at, Vector3(0.085, 0.63, 0.57), trim)
				a.part("glass", at + Vector3(side * 0.048, 0, 0), Vector3(0.04, 0.50, 0.43), Color("#374853"))

	var roof_h := minf(d * 0.32, 1.05)
	if design == 3:
		# Stalinist heavy white corbelled cornice + stone rooftop balustrade parapet & penthouse lantern
		a.box(Vector3(0, eaves + 0.06, 0), Vector3(w + 0.30, 0.18, d + 0.30), trim)
		for z_s: int in [-1, 1]:
			a.box(Vector3(0, eaves + 0.28, z_s * (d * 0.5 + 0.04)), Vector3(w + 0.18, 0.26, 0.12), trim)
		for x_s: int in [-1, 1]:
			a.box(Vector3(x_s * (w * 0.5 + 0.04), eaves + 0.28, 0), Vector3(0.12, 0.26, d + 0.18), trim)
		a.box(Vector3(0, eaves + 0.44, 0), Vector3(w * 0.52, 0.62, d * 0.46), wall.lightened(0.06))
		a.part("mansard", Vector3(0, eaves + 0.90, 0), Vector3(w * 0.56, 0.34, d * 0.50), roof)
	elif design == 5:
		a.box(Vector3(facade_shift, eaves + 0.38, 0), Vector3(facade_span + 0.20, 0.14, d + 0.20), trim)
		a.part("mansard", Vector3(facade_shift, eaves + 0.44 + roof_h * 0.45, 0), Vector3(facade_span + 0.22, roof_h * 0.90, d + 0.22), Color("#8c4e32"))
	else:
		a.box(Vector3(facade_shift, eaves + 0.03, 0), Vector3(facade_span + 0.20, 0.15, d + 0.20), trim)
		if design in [0, 4]:
			_pitched_roof(a, facade_shift, eaves + 0.09, 0.0, facade_span + 0.25, d + 0.25, roof_h, Color("#2f3842") if design == 4 else roof)
		else:
			a.part("mansard", Vector3(facade_shift, eaves + 0.09 + roof_h * 0.5, 0), Vector3(facade_span + 0.25, roof_h, d + 0.25), roof)
			a.part("paint", Vector3(facade_shift, eaves + 0.11 + roof_h, 0), Vector3(facade_span * 0.61, 0.06, d * 0.61), roof.darkened(0.16))

	# Distinct archetype silhouette crown features
	var roof_z := d * 0.25
	if design == 0:
		# Classicist Portico & Columns
		var span := minf(2.45, w * 0.48)
		var porch_z := d * 0.50 + 0.19
		a.part("gable", Vector3(0, eaves + 0.30, porch_z - 0.08), Vector3(span, 0.60, 0.62), trim)
		a.part("gable", Vector3(0, eaves + 0.25, porch_z + 0.24), Vector3(span * 0.75, 0.35, 0.055), wall)
		a.part("paint", Vector3(0, eaves, porch_z), Vector3(span + 0.10, 0.17, 0.51), trim)
		for i in 4:
			var px := (float(i) / 3.0 - 0.5) * (span - 0.29)
			a.part("round", Vector3(px, eaves * 0.51, porch_z + 0.11), Vector3(0.17, eaves * 0.93, 0.17), trim)
		a.part("paint", Vector3(0, 0.12, porch_z + 0.12), Vector3(span + 0.18, 0.24, 0.60), footing)
	elif design == 1:
		# Art Nouveau Corner Turret Spire + Dormers
		var rad := minf(d * 0.24, 0.84)
		var turret_c := Vector3(-w * 0.42, 0.0, d * 0.34)
		var crown := eaves + 0.68
		a.part("round", turret_c + Vector3.UP * (crown * 0.5), Vector3(rad * 2.0, crown, rad * 2.0), wall)
		a.part("round", turret_c + Vector3.UP * crown, Vector3(rad * 2.15, 0.16, rad * 2.15), trim)
		a.part("turret_cap", turret_c + Vector3.UP * (crown + 0.76), Vector3(rad * 2.24, 1.42, rad * 2.24), roof)
	elif design == 2:
		# Twin Projecting Vertical Bay Windows (Erkers) flanking courtyard arch
		for side_e: int in [-1, 1]:
			var ex := float(side_e) * minf(w * 0.31, 1.45)
			a.box(Vector3(ex, base + floor_h * 1.9, d * 0.5 + 0.14), Vector3(0.76, floor_h * 1.85, 0.30), wall.lightened(0.05))
			a.part("glass", Vector3(ex, base + floor_h * 2.0, d * 0.5 + 0.30), Vector3(0.50, floor_h * 1.15, 0.04), Color("#2f4654"))
			a.part("turret_cap", Vector3(ex, eaves + 0.26, d * 0.5 + 0.14), Vector3(0.84, 0.44, 0.42), roof)
	elif design == 4:
		# Red-Brick Stepped End Gables + Central Dormer
		for gx_s: int in [-1, 1]:
			var gx := float(gx_s) * (w * 0.5 - 0.08)
			a.box(Vector3(gx, eaves + 0.28, 0.0), Vector3(0.18, 0.52, d * 0.68), Color("#a84032"))
			a.box(Vector3(gx, eaves + 0.64, 0.0), Vector3(0.18, 0.32, d * 0.38), trim)
		a.box(Vector3(0.0, eaves + 0.48, d * 0.44), Vector3(0.62, 0.58, 0.52), Color("#a84032"))
		a.part("gable", Vector3(0.0, eaves + 0.84, d * 0.44), Vector3(0.76, 0.28, 0.60), Color("#2f3842"))

	if w > 4.0 and design not in [3, 5]:
		for k in 2:
			var cx := facade_shift + facade_span * (0.24 if k == 0 else -0.30)
			var cz := (-1.0 if k == 0 else 1.0) * roof_z * 0.58
			var chimney_y := eaves + roof_h * 0.80 + 0.16
			a.box(Vector3(cx, chimney_y, cz), Vector3(0.27, 0.64, 0.30), Color("#a96350"))
			a.part("paint", Vector3(cx, chimney_y + 0.32, cz), Vector3(0.35, 0.09, 0.36), footing)


static func _pitched_roof(a: Pieces, x: float, y: float, z: float, w: float, d: float, h: float, tint: Color) -> void:
	# The prism closes both gables. Folded standing seams read across the roof in the overhead view.
	a.part("gable", Vector3(x, y + h * 0.5, z), Vector3(d, h, w), tint, Vector3(0.0, PI * 0.5, 0.0))
	a.part("paint", Vector3(x, y + h, z), Vector3(w, 0.07, 0.10), tint.lightened(0.22))
	var count := maxi(2, roundi(w / 1.0))
	var rib := tint.darkened(0.16)
	var slope_h := h + 0.012
	for i in range(1, count):
		var rib_x := x + w * (float(i) / count - 0.5)
		for sign_z: int in [-1, 1]:
			a.beam(Vector3(rib_x, y + 0.016, z + sign_z * d * 0.5), Vector3(rib_x, y + slope_h, z), 0.034, 0.039, rib, "paint")


static func _panel_house(a: Pieces, w: float, d: float, seed_value: int) -> void:
	var accents := [Color("#427e9e"), Color("#b65d48"), Color("#647aa9"), Color("#c29046")]
	var panels := [Color("#d2d3c7"), Color("#dcbea6"), Color("#c3cdd5"), Color("#ccc3b2")]
	var style := posmod(seed_value / 3, accents.size())
	var accent: Color = accents[style]
	var skin: Color = panels[style]
	var rail := Color("#e3ded4")
	var glazing := Color("#334f63")
	var bay_count := clampi(roundi(w / 1.35), 3, 8)
	var bay_w := w / bay_count
	var floors := 4 + posmod(seed_value, 2)
	var floor_h := 0.87
	var edge := d * 0.5
	for i in bay_count:
		var x := (i + 0.5) * bay_w - w * 0.5
		var levels := floors - (1 if i == 0 and seed_value % 3 != 0 else 0)
		var h := levels * floor_h
		var balcony := i == 1 or i == bay_count - 2
		a.box(Vector3(x, h * 0.5, 0), Vector3(bay_w + 0.012, h, d), accent if balcony else skin)
		a.part("paint", Vector3(x, h + 0.075, 0), Vector3(bay_w + 0.02, 0.15, d + 0.12), Color("#77828a"))
		for j in levels:
			var at_y := (j + 0.50) * floor_h
			for s: int in [-1, 1]:
				var z := s * (edge + 0.04)
				if balcony and j > 0:
					a.part("paint", Vector3(x, at_y - 0.20, z + s * 0.16), Vector3(bay_w * 0.91, 0.29, 0.39), accent.lightened(0.12))
					a.part("glass", Vector3(x, at_y + 0.055, z + s * 0.17), Vector3(bay_w * 0.87, 0.28, 0.31), glazing)
					a.part("paint", Vector3(x, at_y + 0.07, z + s * 0.33), Vector3(0.055, 0.29, 0.04), rail)
				else:
					var lit_p := (i + j * 7 + seed_value) % 4 == 0
					if lit_p:
						var p_col := Color(1.0, 0.76, 0.38, 0.0) if (i + j) % 3 != 0 else Color(0.62, 0.88, 1.0, 0.0)
						a.part("city_lamp", Vector3(x - bay_w * 0.16, at_y + 0.03, z), Vector3(bay_w * 0.29, 0.37, 0.08), p_col)
					else:
						a.part("glass", Vector3(x - bay_w * 0.16, at_y + 0.03, z), Vector3(bay_w * 0.29, 0.37, 0.08), glazing)
					a.part("glass", Vector3(x + bay_w * 0.15, at_y + 0.03, z), Vector3(bay_w * 0.21, 0.37, 0.08), glazing)
		if i == 0 or i == bay_count - 1:
			var cap_x := x + (-bay_w * 0.5 - 0.025 if i == 0 else bay_w * 0.5 + 0.025)
			a.part("paint", Vector3(cap_x, h * 0.50, -d * 0.19), Vector3(0.06, h, d * 0.29), accent)
			for j in levels:
				a.part("glass", Vector3(cap_x, (j + 0.55) * floor_h, d * 0.23), Vector3(0.07, 0.36, 0.45), glazing)
			a.box(Vector3(x, h + 0.34, -d * 0.14), Vector3(bay_w * 0.65, 0.39, d * 0.33), skin)
	a.part("paint", Vector3(0, 0.83, edge + 0.17), Vector3(1.05, 0.11, 0.48), accent)


static func _factory_hall(a: Pieces, w: float, d: float, seed_value: int) -> void:
	var brick_palette := [Color("#b45f46"), Color("#a94f3f"), Color("#bb7957")]
	var brick: Color = brick_palette[posmod(seed_value / 2, brick_palette.size())]
	var lintel := Color("#d0a079")
	var roof := Color("#495e68")
	var glass := Color("#527b87")
	var height := 1.90 + 0.16 * posmod(seed_value, 3)
	var windows := clampi(roundi(w / 1.20), 3, 8)
	var spacing := w / windows
	a.box(Vector3(0, height * 0.5, 0), Vector3(w, height, d), brick)
	a.box(Vector3(0, 0.16, 0), Vector3(w + 0.09, 0.32, d + 0.09), Color("#766763"))
	for s: int in [-1, 1]:
		var z := s * (d * 0.50 + 0.03)
		for i in windows:
			var x := (i + 0.5) * spacing - w * 0.5
			a.part("paint", Vector3(x, 1.02, z), Vector3(spacing * 0.65, 1.03, 0.11), lintel)
			a.part("glass", Vector3(x, 1.0, z + s * 0.063), Vector3(spacing * 0.53, 0.86, 0.055), Color("#344f59"))
			a.part("paint", Vector3(x, 1.07, z + s * 0.096), Vector3(spacing * 0.54, 0.065, 0.035), lintel)
			a.box(Vector3(x - spacing * 0.46, height * 0.48, z), Vector3(0.17, height * 0.96, 0.24), brick.lightened(0.1))
		a.part("paint", Vector3(0, height - 0.12, z), Vector3(w + 0.12, 0.105, 0.17), lintel)
	if posmod(hash(seed_value), 3) == 1:
		var sheet := Color("#805548")
		_pitched_roof(a, 0.0, height, 0.0, w + 0.14, d + 0.14, 0.68, sheet)
		a.part("paint", Vector3(w * 0.10, height + 0.76, 0), Vector3(w * 0.61, 0.48, d * 0.32), glass)
		_pitched_roof(a, w * 0.10, height + 0.99, 0.0, w * 0.65, d * 0.37, 0.26, roof)
	else:
		var teeth := clampi(roundi(w / 1.90), 2, 5)
		var tooth_width := w / teeth
		var rise := 0.78
		for i in teeth:
			var x := (i + 0.5) * tooth_width - w * 0.5
			if i == teeth / 2 and posmod(hash(seed_value), 2) == 0:
				# Broken glazing opens a bay onto the blackened slab and roof trusses.
				a.part("paint", Vector3(x, height + 0.02, 0), Vector3(tooth_width, 0.045, d), Color("#393b41"))
				for k in 3:
					var z := (k - 1) * d * 0.43
					var low := Vector3(x - tooth_width * 0.47, height + 0.07, z)
					var high := Vector3(x + tooth_width * 0.45, height + rise, z)
					a.beam(low, high, 0.10, 0.10, Color("#6a4e42"), "paint")
					a.beam(high, Vector3(high.x, low.y, z), 0.09, 0.09, Color("#514b48"), "paint")
				a.part("paint", Vector3(x - tooth_width * 0.13, height + 0.15, d * 0.14), Vector3(tooth_width * 0.65, 0.065, d * 0.33), Color("#966d59"), Vector3(0.13, 0.28, 0.10))
				a.roof_sites.append(a.frame * Vector3(x, height + 0.08, -d * 0.20))
				continue
			a.part("sawtooth", Vector3(x, height + rise * 0.5, 0), Vector3(tooth_width, rise, d + 0.08), roof)
			# An upright strip of glazing faces east on every north-light roof tooth.
			var sky_x := x + tooth_width * 0.5 + 0.012
			a.part("paint", Vector3(sky_x, height + rise * 0.48, 0), Vector3(0.055, rise * 0.78, d * 0.91), glass)
			for k in 3:
				a.part("paint", Vector3(sky_x + 0.028, height + rise * 0.47, (k - 1) * d * 0.32), Vector3(0.035, rise * 0.81, 0.065), roof)
			a.part("paint", Vector3(sky_x, height + rise, 0), Vector3(0.12, 0.08, d + 0.11), lintel)
	var door_x := w * 0.5 + 0.035
	a.part("paint", Vector3(door_x, 0.73, 0), Vector3(0.09, 1.38, d * 0.55), Color("#394f59"))
	for i in 4:
		a.part("paint", Vector3(door_x + 0.055, 0.31 + 0.23 * i, 0), Vector3(0.04, 0.03, d * 0.52), Color("#83959a"))
	for i in 2:
		var at := Vector3(-door_x, height * 0.55, (i - 0.5) * d * 0.40)
		a.part("paint", at, Vector3(0.09, 0.99, d * 0.25), lintel)
		a.part("glass", at - Vector3.RIGHT * 0.052, Vector3(0.04, 0.79, d * 0.19), Color("#40535a"))
	if seed_value % 3 != 0:
		var stack := Vector3(-w * 0.33, 0, -d * 0.30)
		var stack_h := height + 1.85 + 0.46 * posmod(seed_value / 2, 3)
		a.box(stack + Vector3.UP * (height * 0.48), Vector3(0.75, height, 0.75), brick)
		a.part("round", stack + Vector3.UP * (stack_h * 0.5), Vector3(0.49, stack_h, 0.49), brick.darkened(0.09))
		a.part("round", stack + Vector3.UP * (stack_h - 0.14), Vector3(0.61, 0.29, 0.61), lintel)
		a.part("disk", stack + Vector3.UP * (stack_h + 0.014), Vector3(0.35, 0.03, 0.35), Color("#393232"))


static func _ruined_slab(a: Pieces, p: Vector3, foot: Vector2, style_seed: int) -> void:
	var width := maxf(foot.x, foot.y)
	var depth := minf(foot.x, foot.y)
	a.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if foot.y > foot.x else 0.0), p)
	var w := width * 0.84
	var d := depth * 0.78
	var bays := maxi(2, roundi(w / 1.50))
	var pitch := w / bays
	var storey := a.rng.randf_range(1.02, 1.18)
	var tallest := clampi(floori(depth * 0.52) + a.rng.randi_range(2, 3), 2, 5)

	var style: Array = MOSCOW_STYLES[posmod(style_seed, MOSCOW_STYLES.size())]
	var finish: Color = style[0]
	var accent_panel: Color = style[1]
	var trim_white: Color = style[2]
	var roof_tint: Color = style[3]
	var plate := Color("#8c877e")

	var heights: Array[int] = []
	var standing_end := a.rng.randi_range(0, 1)
	var shear := a.rng.randf_range(0.22, 0.50)
	for i in bays:
		var progress := float(i) / maxf(1.0, bays - 1)
		if standing_end == 1: progress = 1.0 - progress
		var h := roundi(tallest * (1.0 - smoothstep(shear, 1.15, progress) * 0.88)) + a.rng.randi_range(-1, 0)
		heights.append(clampi(h, 1, tallest))

	# Granite ground socle + iconic yellow Moscow gas pipe along facade!
	a.box(Vector3(0, 0.11, 0), Vector3(w + 0.16, 0.22, d + 0.16), Color("#6e4a44"))
	a.part("paint", Vector3(0, 0.62, d * 0.5 + 0.03), Vector3(w * 0.92, 0.045, 0.045), Color("#f5c418"))

	for i in bays:
		var x: float = (i + 0.5) * pitch - w * 0.5
		var height: int = heights[i]
		if i == bays / 2:
			a.roof_sites.append(a.frame * Vector3(x, (height - 1) * storey + 0.30, -d * 0.25))
		for level in height:
			var floor_y := level * storey + 0.20
			var depth_left := d * (a.rng.randf_range(0.60, 0.92) if level == height - 1 else 0.98)
			a.box(Vector3(x, floor_y, -d * 0.5 + depth_left * 0.5), Vector3(pitch + 0.01, 0.145, depth_left), plate)
			for side: int in [-1, 1]:
				if side == 1 and level == height - 1 and (i + level) % 3 == 0: continue
				var z := side * (d * 0.5 - 0.09)
				var panel := accent_panel if (i % 2 == 1) else finish
				a.box(Vector3(x, floor_y + 0.22, z), Vector3(pitch - 0.03, 0.42, 0.15), panel)
				a.box(Vector3(x - pitch * 0.38, floor_y + storey * 0.59, z), Vector3(pitch * 0.22, storey * 0.74, 0.18), panel)
				# Crisp white Moscow window architrave & cornice band!
				a.part("paint", Vector3(x + pitch * 0.02, floor_y + storey - 0.06, z + side * 0.01), Vector3(pitch * 0.96, 0.12, 0.18), trim_white)
				# Colorful glazed balconies (cobalt, red wood, mint)
				if i % 3 == 1 and side == 1 and level > 0:
					a.box(Vector3(x, floor_y + 0.03, z + 0.22), Vector3(pitch * 0.92, 0.10, 0.46), trim_white)
					a.part("paint", Vector3(x, floor_y + 0.23, z + 0.43), Vector3(pitch * 0.88, 0.36, 0.07), accent_panel)
				elif level > 0 and (i * 5 + level + side) % 9 == 0:
					# Warm survivor candle/lamp window!
					a.part("lamp", Vector3(x + pitch * 0.10, floor_y + 0.56, z), Vector3(pitch * 0.36, 0.38, 0.06), Color("#ffad3b"))
			if level == height - 1:
				a.part("paint", Vector3(x, floor_y + storey + 0.04, 0), Vector3(pitch * 0.98, 0.10, d * 0.92), roof_tint)

		if i == 0 or ((i + 1) < bays and heights[i + 1] < height):
			for k in 3:
				var r := Vector3(x - pitch * 0.35 + k * 0.14, height * storey + 0.15, -d * 0.40)
				a.beam(r, r + Vector3(a.rng.randf_range(-0.10, 0.10), a.rng.randf_range(0.25, 0.62), 0.07), 0.044, 0.044, REBAR)
		_rubble(a, Vector3(x, 0.24, d * 0.22), minf(pitch * 1.35, d * 0.65), a.rng.randi_range(4, 7))

	# Glowing retro Moscow ground-floor shop sign (АПТЕКА green / ПРОДУКТЫ red / БУЛОЧНАЯ amber / КОФЕ magenta)
	if style_seed % 2 == 0:
		var neon_col: Color = [Color("#28f068"), Color("#ff3838"), Color("#ffae28"), Color("#e838c8")][posmod(style_seed / 2, 4)]
		a.part("lamp", Vector3(0, 1.18, d * 0.5 + 0.06), Vector3(minf(1.65, w * 0.42), 0.14, 0.06), neon_col)

	# Colorful Soviet Mosaic mural on intact gable end-wall!
	if heights[0] >= 3:
		var mx := -w * 0.5 - 0.03
		a.part("paint", Vector3(mx, 1.85, 0), Vector3(0.05, 1.55, d * 0.62), Color("#f5e8c8"))
		a.part("paint", Vector3(mx - 0.02, 2.05, -0.18), Vector3(0.04, 0.62, 0.52), Color("#d93629"))
		a.part("paint", Vector3(mx - 0.02, 1.52, 0.22), Vector3(0.04, 0.54, 0.56), Color("#1f5ec4"))
		a.part("paint", Vector3(mx - 0.03, 2.18, 0.24), Vector3(0.04, 0.36, 0.36), Color("#f5b818"))

	# Classic colorful Soviet courtyard ЖКХ playground arch beside some blocks
	if style_seed % 3 == 1:
		var gz := -d * 0.5 - 0.65
		a.part("paint", Vector3(0.6, 0.06, gz), Vector3(1.15, 0.12, 0.85), Color("#ebbf22"))
		a.beam(Vector3(0.2, 0.08, gz), Vector3(0.4, 0.95, gz), 0.07, 0.07, Color("#e03428"), "paint")
		a.beam(Vector3(1.0, 0.08, gz), Vector3(0.8, 0.95, gz), 0.07, 0.07, Color("#1f68d9"), "paint")
		a.part("paint", Vector3(0.6, 0.98, gz), Vector3(0.55, 0.14, 0.14), Color("#f5bc18"))

	a.frame = Transform3D.IDENTITY


static func place_metro_station_at(a: Pieces, station: Vector3, yaw: float = 0.0) -> void:
	a.place_glb("moscow_metro", Transform3D(Basis(Vector3.UP, yaw), station + Vector3.UP * 0.09))
	a.frame = Transform3D(Basis(Vector3.UP, yaw + 0.48), station + Vector3.UP * 0.74)
	var stem := Color("#3d535a")
	a.part("paint", Vector3(0, 1.65, 0), Vector3(0.085, 0.58, 0.09), stem)
	var red := Color(1.0, 0.14, 0.20, 1.0)
	var m := [Vector3(-0.57, 1.86, 0), Vector3(-0.35, 2.52, 0), Vector3(0, 2.04, 0), Vector3(0.35, 2.52, 0), Vector3(0.57, 1.86, 0)]
	for i in range(1, m.size()):
		a.beam(m[i - 1], m[i], 0.17, 0.13, red, "city_lamp")
	for side: int in [-1, 1]:
		a.part("city_lamp", Vector3(side * 0.55, 1.87, 0), Vector3(0.30, 0.13, 0.14), red)
	a.frame = Transform3D.IDENTITY
	a.part("lamp_pool", station + Vector3(0, 0.035, 0), Vector3(4.2, 0.02, 4.2), Color.WHITE)


static func _metro(a: Pieces, grid: Node, idx: int) -> void:
	var stop: Dictionary = grid.TRANSIT_STOPS[idx]
	var station: Vector3 = grid.cell_center(stop.station)
	a.place_glb("moscow_metro", Transform3D(Basis(Vector3.UP, idx * PI * 0.5), station + Vector3.UP * 0.09))
	var shelter: Vector3 = grid.cell_center(stop.shelter)
	var bay: Rect2i = stop.bus
	var bus_south: bool = bay.has_area() and bay.position.y >= (stop.station as Vector2i).y
	var sh_dir := signf(shelter.x - station.x)
	var shelter_z_off := (-0.22 if bus_south else 0.22) if bay.has_area() else 0.0
	var shelter_pos := shelter + Vector3(sh_dir * 0.22, 0.0, shelter_z_off)
	var shelter_yaw := 0.0 if (bus_south or not bay.has_area()) else PI
	a.frame = Transform3D(Basis(Vector3.UP, shelter_yaw), shelter_pos)
	var rail := Color("#234658")
	var blue := Color("#15629b")
	a.part("paint", Vector3(0,0.055,0), Vector3(1.72,0.11,1.16), Color("#81878a"))
	for side: int in [-1,1]:
		a.part("paint", Vector3(side * 0.74,0.68,-0.42), Vector3(0.075,1.25,0.085), rail)
		a.part("paint", Vector3(side * 0.74,0.68,0.34), Vector3(0.075,1.25,0.085), rail)
	a.part("shelter_glass", Vector3(0.0,0.75,-0.41), Vector3(1.42,1.03,0.045), Color("#6aabba"))
	a.part("shelter_glass", Vector3(0.74,0.73,-0.04), Vector3(0.045,1.06,0.72), Color("#6aabba"))
	a.part("paint", Vector3(-0.30,0.46,-0.18), Vector3(0.72,0.10,0.30), Color("#af7757"))
	a.part("paint", Vector3(-0.30,0.27,-0.18), Vector3(0.38,0.36,0.14), rail)
	a.part("paint", Vector3(0.45,0.74,-0.36), Vector3(0.42,0.79,0.07), Color("#f0d483"))
	a.part("paint", Vector3(0.44,0.76,-0.31), Vector3(0.34,0.18,0.025), Color("#b14c37"), Vector3(0,0,-0.38))
	a.part("paint", Vector3(0,1.34,-0.02), Vector3(1.72,0.17,1.12), blue)
	a.part("paint", Vector3(0,1.40,0.53), Vector3(1.68,0.07,0.055), Color("#72d0db"))
	# Blue bus-stop plate with a white bus symbol on both sides.
	a.part("paint", Vector3(-0.62,1.56,0.36), Vector3(0.35,0.36,0.12), blue)
	for s: int in [-1,1]:
		var panel_z := 0.36 + s * 0.064
		a.part("paint", Vector3(-0.62,1.58,panel_z), Vector3(0.25,0.15,0.022), Color("#eee8d7"))
		a.part("paint", Vector3(-0.62,1.60,panel_z + s * 0.016), Vector3(0.17,0.045,0.015), blue)
		for side: int in [-1,1]:
			a.part("paint", Vector3(-0.62 + side * 0.075,1.49,panel_z), Vector3(0.042,0.07,0.024), Color("#eee8d7"))
	a.frame = Transform3D(Basis(Vector3.UP,0.48), station + Vector3.UP * 0.74)
	var stem := Color("#3d535a")
	a.part("paint", Vector3(0,1.65,0), Vector3(0.085,0.58,0.09), stem)
	var red := Color(1.0, 0.14, 0.20, 1.0)
	var m := [Vector3(-0.57,1.86,0), Vector3(-0.35,2.52,0), Vector3(0,2.04,0), Vector3(0.35,2.52,0), Vector3(0.57,1.86,0)]
	for i in range(1,m.size()):
		a.beam(m[i-1],m[i],0.17,0.13,red,"city_lamp")
	for side: int in [-1,1]:
		a.part("city_lamp",Vector3(side*0.55,1.87,0),Vector3(0.30,0.13,0.14),red)
	a.frame = Transform3D.IDENTITY
	a.part("lamp_pool", station + Vector3(0, 0.035, 0), Vector3(4.2, 0.02, 4.2), Color.WHITE)
	var taxi: Vector3 = grid.cell_center(stop.taxi)
	var taxi_yaw := PI * 0.5 + (0.04 if idx % 2 == 0 else -0.04)
	_park_vehicle(a, taxi, taxi_yaw, false)
	var af_off := Vector3(-0.75, 0.0, -1.05) if idx == 0 else (Vector3(0.0, 0.0, 0.0) if idx == 1 else Vector3(0.85, 0.0, 0.85))
	if idx == 1:
		for ac: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
			var cand: Vector2i = stop.station + ac
			if grid.is_inside(cand) and int(grid.kind_at(cand)) == ASH:
				af_off = grid.cell_center(cand) - station
				break
	_afisha_pillar(a, station + af_off)
	if bay.has_area():
		var parking: Vector3 = (grid.cell_center(bay.position) + grid.cell_center(bay.end-Vector2i.ONE)) * 0.5
		var bus_z_off := 0.48 if bus_south else -0.48
		_park_vehicle(a, parking + Vector3(0.0, 0.0, bus_z_off), PI * 0.5 + (0.02 if idx == 0 else -0.03), true)


static func _afisha_pillar(a: Pieces, p: Vector3) -> void:
	# Iconic Moscow cylindrical theatre poster column («АФИША / ТЕАТР»)
	a.frame = Transform3D.IDENTITY
	a.part("round", p + Vector3(0, 0.12, 0), Vector3(0.66, 0.24, 0.66), IRON)
	a.part("paint", p + Vector3(0, 0.88, 0), Vector3(0.54, 1.32, 0.54), Color("#f5edd8"))
	a.part("paint", p + Vector3(0, 1.05, 0), Vector3(0.56, 0.42, 0.56), Color("#d9362b"))
	a.part("paint", p + Vector3(0, 0.58, 0), Vector3(0.56, 0.34, 0.56), Color("#1e62cc"))
	a.part("round", p + Vector3(0, 1.64, 0), Vector3(0.68, 0.22, 0.68), Color("#2b8769"))


static func _park_vehicle(a: Pieces, p: Vector3, yaw: float, is_bus: bool) -> void:
	var scale_ := 0.96 if is_bus else 0.78
	var tilt := -0.024 if is_bus else 0.016
	var axes := Basis.from_euler(Vector3(tilt,yaw,0.012)).scaled_local(Vector3.ONE * scale_)
	var lift := (0.36 if is_bus else 0.34) * scale_
	var place := Transform3D(axes, p + Vector3.UP * lift)
	a.place_glb("moscow_electrobus" if is_bus else "moscow_taxi", place)
	if is_bus:
		# A patched, ochre battery cover breaks up the sun-faded blue roof.
		a.frame = place
		a.part("paint",Vector3(0,1.05,0.55),Vector3(0.61,0.065,0.67),Color("#8b725c"),Vector3(0,0.07,0))
		a.frame = Transform3D.IDENTITY


static func _salvage(a: Pieces, p: Vector3, s: float) -> void:
	# Industrial urban lithium battery pallets aligned neatly to the city block grid
	var quad := float(posmod(roundi(p.x * 0.37 + p.z * 0.53), 4)) * (PI * 0.5)
	var yaw := quad + a.rng.randf_range(-0.12, 0.12)
	var scale_ := s * 0.50
	a.frame = Transform3D(Basis(Vector3.UP, yaw), p)
	a.place_glb("lithium_node", Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(scale_, scale_, scale_)), p))
	# Top beacon dome on controller cabinet collar + prismatic pack charge bar + visible front/side strips
	a.part("lamp", Vector3(0.36, 0.86, -0.30) * scale_, Vector3(0.17, 0.16, 0.17) * scale_, LIME_PALE)
	a.part("lamp", Vector3(-0.45, 0.89, 0.0) * scale_, Vector3(0.15, 0.06, 0.54) * scale_, LIME)
	a.part("lamp", Vector3(0.36, 0.61, -0.538) * scale_, Vector3(0.38, 0.075, 0.04) * scale_, LIME)
	a.part("lamp", Vector3(0.642, 0.61, -0.30) * scale_, Vector3(0.04, 0.075, 0.28) * scale_, LIME)
	for row: int in 2:
		for col: int in 3:
			a.part("lamp", Vector3((0.20 + float(col) * 0.16) * scale_, 0.845 * scale_, (0.15 + float(row) * 0.22) * scale_), Vector3(0.072, 0.052, 0.072) * scale_, LIME_PALE)
	# Additive luminous aura flares above the beacon, battery bar, and cylindrical cells
	var h_first: int = a.transforms.get("ore_halo", []).size()
	a.part("ore_halo", Vector3(0.36, 0.88, -0.30) * scale_, Vector3(1.18, 1.18, 1.0) * scale_, Color(0.76, 1.0, 0.34, 0.94))
	a.part("ore_halo", Vector3(-0.45, 0.90, 0.0) * scale_, Vector3(0.95, 0.95, 1.0) * scale_, Color(0.68, 1.0, 0.28, 0.68))
	a.part("ore_halo", Vector3(0.36, 0.86, 0.26) * scale_, Vector3(0.88, 0.88, 1.0) * scale_, Color(0.72, 1.0, 0.32, 0.58))
	a.halo_sites.append({"pos": p, "start": h_first, "count": a.transforms.get("ore_halo", []).size() - h_first})
	a.frame = Transform3D.IDENTITY


static func _craters(a: Pieces, g: Node, remaining: Dictionary) -> void:
	var s: float = g.STEP
	while not remaining.is_empty():
		var first: Vector2i = remaining.keys()[0]
		var cells: Array[Vector2i] = [first]
		remaining.erase(first)
		var low := first
		var high := first
		var index := 0
		while index < cells.size():
			var cell := cells[index]
			index += 1
			low = low.min(cell)
			high = high.max(cell)
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var pos := cell + direction
				if remaining.erase(pos):
					cells.append(pos)
		var center: Vector3 = (g.cell_center(low) + g.cell_center(high)) * 0.5
		var extents := Vector2(high - low + Vector2i.ONE) * s * 0.48
		var extent := minf(extents.x,extents.y)
		# Overlapping, off-centre bowls leave a torn lip around the impact.
		for k in 6:
			var ang := k * TAU / 6.0
			var shift := Vector3(cos(ang)*extents.x*0.19,0.015,sin(ang)*extents.y*0.18)
			var tint := Color("#73594c").darkened(a.rng.randf()*0.13)
			a.part("disk",center+shift,Vector3(extents.x*1.59,0.04,extents.y*1.54),tint,Vector3(0,ang,0))
		a.part("disk",center+Vector3.UP*0.043,Vector3(extents.x*1.55,0.035,extents.y*1.35),Color("#443c3a"),Vector3(0,0.21,0))
		a.part("disk",center+Vector3(-extent*0.13,0.067,extent*0.1),Vector3(extent*0.96,0.028,extent*0.78),Color("#312f32"))
		for k in 7:
			var t := a.rng.randf()*TAU
			var dir := Vector3(cos(t),0,sin(t))
			var at := center + dir*extent*a.rng.randf_range(0.42,0.76)
			var end := at + dir*extent*a.rng.randf_range(0.27,0.55)
			a.beam(at+Vector3.UP*0.09,end+Vector3.UP*0.09,0.055,0.015,Color("#332f30"),"paint")
			if k % 3 == 0:
				a.beam(at+Vector3.UP*0.09,at+dir*0.37+Vector3.UP*a.rng.randf_range(0.38,0.62),0.05,0.05,REBAR)
		var chunks := clampi(ceili((extents.x + extents.y) * 1.8), 6, 24)
		for j in chunks:
			var t := TAU * (j + a.rng.randf_range(-0.25, 0.25)) / chunks
			var ring := a.rng.randf_range(0.64, 1.06)
			var pos := center + Vector3(cos(t) * extents.x * ring, 0.12, sin(t) * extents.y * ring)
			var d := a.rng.randf_range(0.15, 0.56)
			var c := Color("#9e6954") if j % 3 == 0 else Color("#6a645e")
			a.part("slab", pos, Vector3(d * 1.60, d * 0.70, d), c, Vector3(0, -t, 0))


static func _boulevard_lamp(a: Pieces, p: Vector3) -> void:
	# Wrought-iron Pushkin Boulevard streetlamp with warm glowing lantern globe & night pavement pool
	var post_top := p + Vector3(0, 2.05, 0)
	a.beam(p, post_top, 0.09, 0.09, IRON, "paint")
	a.beam(post_top + Vector3(-0.28, -0.08, 0), post_top + Vector3(0.28, -0.08, 0), 0.05, 0.05, IRON, "paint")
	a.part("city_lamp", post_top + Vector3(-0.28, 0.04, 0), Vector3(0.18, 0.22, 0.18), Color(1.0, 0.80, 0.42, 0.0))
	a.part("city_lamp", post_top + Vector3(0.28, 0.04, 0), Vector3(0.18, 0.22, 0.18), Color(1.0, 0.80, 0.42, 0.0))
	a.part("lamp_pool", p + Vector3(0, 0.032, 0), Vector3(3.8, 0.02, 3.8), Color.WHITE)


static func _touches_road(g: Node, cell: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n := cell + d
		if g.is_inside(n) and g.kind_at(n) == ROAD:
			return true
	return false


static func _periphery(a: Pieces, _g: Node, half: float) -> void:
	# Polychrome Moscow outer districts (glass skyscrapers for City, modern Zamkadye panel slabs & hangars for MKAD/ZIL!)
	var is_city := is_instance_valid(_g) and str(_g.map_id) == "moscow_city"
	var is_ind := is_instance_valid(_g) and str(_g.map_id) in ["mkad_highway", "zil_factory"]
	for side in 4:
		for layer in 2:
			for i in 8:
				var along: float = -half * 1.28 + i * (half * 2.56 / 7.0) + a.rng.randf_range(-2.8, 2.8)
				var out: float = half + 19.5 + layer * 22.0 + a.rng.randf_range(0.0, 4.0)
				var p := Vector3(along, 0, -out).rotated(Vector3.UP, side * PI * 0.5)
				var w := a.rng.randf_range(5.5, 9.5)
				var d := a.rng.randf_range(4.2, 6.2)
				var height := (a.rng.randf_range(12.0, 22.0) + layer * a.rng.randf_range(4.0, 10.0)) if is_city else ((a.rng.randf_range(9.5, 16.5) if (i + layer) % 3 != 0 else 4.6) if is_ind else (a.rng.randf_range(3.6, 8.2) + layer * a.rng.randf_range(2.5, 7.0)))
				a.frame = Transform3D(Basis(Vector3.UP, side * PI * 0.5), p)
				if is_city:
					var c_glass: Color = [Color("#286a94"), Color("#2c8480"), Color("#b8823c"), Color("#3e5c8c")][(side + i + layer) % 4]
					var c_neon: Color = [Color("#4fe8ff"), Color("#5effc8"), Color("#ffd27d"), Color("#78c8ff")][(side + i + layer) % 4]
					a.part("paint", Vector3(0, height * 0.5, 0), Vector3(w * 0.86, height, d * 0.86), Color("#18222e"))
					a.part("glass", Vector3(0, height * 0.52, 0), Vector3(w * 0.90, height * 0.92, d * 0.78), c_glass)
					a.part("city_lamp", Vector3(0, height + 0.14, 0), Vector3(w * 0.88, 0.22, d * 0.88), c_neon)
					a.part("paint", Vector3(0, height + 1.1, 0), Vector3(w * 0.45, 1.8, d * 0.45), Color("#1e2936"))
					continue
				if is_ind:
					# Modern Zamkadye panel high-rises (flat roof) & corrugated logistics hangars
					var ind_wall: Color = [Color("#cfd4d9"), Color("#566473"), Color("#b5bcc4"), Color("#365678")][(side + i + layer) % 4]
					var ind_acc: Color = [Color("#d97e2b"), Color("#f2c629"), Color("#2b72b8"), Color("#8e98a2")][(side + i + layer) % 4]
					a.part("paint", Vector3(0, height * 0.5, 0), Vector3(w, height, d), ind_wall)
					a.part("paint", Vector3(0, height - 0.55, 0), Vector3(w + 0.16, 0.52, d + 0.16), ind_acc)
					a.part("paint", Vector3(0, height + 0.16, 0), Vector3(w + 0.20, 0.28, d + 0.20), Color("#30363d"))
					if height > 6.0:
						for h in range(2, floori(height) - 1, 2):
							for j in 4:
								if (j + h + i) % 5 == 0: continue
								var x: float = -w * 0.34 + j * w * 0.22
								var lit := (j + h + side) % 6 == 0
								a.part("city_lamp" if lit else "glass", Vector3(x, h, d * 0.5 + 0.05), Vector3(w * 0.11, 0.54, 0.05),
									Color(1.0, 0.76, 0.36, 0.0) if lit else Color("#243646"))
					continue
				var st: Array = MOSCOW_STYLES[(side * 3 + i + layer) % MOSCOW_STYLES.size()]
				var wall: Color = st[0]
				var accent: Color = st[1]
				a.part("paint", Vector3(0, 0.45, 0), Vector3(w + 0.16, 0.9, d + 0.16), Color("#6d6862"))
				a.part("paint", Vector3(0, height * 0.5, 0), Vector3(w, height, d), wall)
				a.part("paint", Vector3(0, height * 0.5, d * 0.5 + 0.03), Vector3(w * 0.28, height * 0.96, 0.08), accent)
				a.part("paint", Vector3(0, height + 0.18, 0), Vector3(w + 0.28, 0.32, d + 0.28), st[2])
				a.part("mansard", Vector3(0, height + 0.95, 0), Vector3(w * 0.94, 1.25, d * 0.94), st[3])
				for h in range(1, floori(height), 2):
					for j in 4:
						if (j + h + i) % 6 == 0: continue
						var x: float = -w * 0.33 + j * w * 0.22
						var lit := (j + h + side) % 7 == 0
						a.part("city_lamp" if lit else "glass", Vector3(x, h, d * 0.5 + 0.05), Vector3(w * 0.10, 0.48, 0.05),
							Color(1.0, 0.72, 0.30, 0.0) if lit else Color("#1c3542"))
	a.frame = Transform3D.IDENTITY

	# 1. NORTH SKYLINE: Ostankino TV Tower (42m tall needle + observation rings + red aviation beacons!) + Grand Vysotka
	var ost := Vector3(-half * 0.35, 0, -half - 52.0)
	for leg in 4:
		var la := leg * PI * 0.5 + PI * 0.25
		a.beam(ost + Vector3(cos(la) * 3.8, 0, sin(la) * 3.8), ost + Vector3(0, 7.5, 0), 0.75, 0.75, Color("#d8d2c5"), "paint")
	a.part("shard", ost + Vector3(0, 19.5, 0), Vector3(3.2, 26.0, 3.2), Color("#e3ddd0"))
	a.part("round", ost + Vector3(0, 24.5, 0), Vector3(4.6, 1.35, 4.6), Color("#2668c9"))
	a.part("round", ost + Vector3(0, 26.0, 0), Vector3(3.8, 0.95, 3.8), Color("#f2ece0"))
	a.beam(ost + Vector3(0, 32.0, 0), ost + Vector3(0, 42.0, 0), 0.34, 0.34, Color("#ebe6dc"), "paint")
	for bh in [25.2, 33.5, 42.2]:
		a.part("lamp", ost + Vector3(0, bh, 0), Vector3(0.65, 0.65, 0.65), Color("#ff2424"))
	a.place_glb("moscow_vysotka", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.4), Vector3(half * 0.42, 0, -half - 46.0)))

	# 2. WEST SKYLINE: Moscow-City (ММДЦ) — Sapphire-Cyan Glass Towers + Golden Mercury Tower!
	var city_base := Vector3(-half - 50.0, 0, -half * 0.20)
	var city_specs := [
		[Vector3(0, 0, -9), Vector3(5.6, 29.0, 5.6), Color("#1e78d6"), 0.22],
		[Vector3(4, 0, -1), Vector3(5.0, 34.0, 5.0), Color("#2ca8db"), -0.18],
		[Vector3(-3, 0, 7), Vector3(5.4, 26.5, 5.4), Color("#e88d1e"), 0.08], # Golden Mercury City Tower!
		[Vector3(3, 0, 14), Vector3(4.4, 22.0, 6.2), Color("#225eb8"), 0.35]
	]
	for spec: Array in city_specs:
		var cp: Vector3 = city_base + Vector3(spec[0])
		var csz: Vector3 = spec[1]
		a.part("glass", cp + Vector3(0, csz.y * 0.5, 0), csz, spec[2], Vector3(0, float(spec[3]), 0))
		a.part("lamp", cp + Vector3(0, csz.y * 0.72, 0), Vector3(csz.x * 1.02, 0.42, csz.z * 1.02), Color("#ffe082") if csz.y < 27.0 else Color("#5ce8ff"))

	# 3. EAST SKYLINE: Classic Moscow ТЭЦ (Hyperboloid Cooling Towers + Red-and-White Striped Smokestacks!)
	for i in 2:
		var cool := Vector3(half + 36.0 + i * 11.0, 0, -half * 0.48 + i * 7.0)
		a.part("round", cool + Vector3(0, 6.5, 0), Vector3(7.2, 13.0, 7.2), Color("#cfc8ba"))
		var stack := cool + Vector3(-4.0, 0, -5.5)
		for seg in 8:
			var sc := Color("#d93226") if seg % 2 == 0 else Color("#f5f0e6")
			a.part("paint", stack + Vector3(0, 1.8 + seg * 3.2, 0), Vector3(1.65 - seg * 0.08, 3.2, 1.65 - seg * 0.08), sc)

	# 4. SOUTH SKYLINE: Distant Kremlin Wall & Tower + Orthodox Domes (omitted outside MKAD/ZIL industrial belt)
	if not is_ind:
		a.place_glb("moscow_kremlin_ruin", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 2.2), Vector3(-half * 0.22, 0, half + 44.0)))
		a.place_glb("moscow_church", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 2.0), Vector3(half * 0.35, 0, half + 42.0)))
