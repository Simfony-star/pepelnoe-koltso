extends RefCounted

# Rich batched urban, tactical & biome-specific street props for all Moscow biome maps.
# Everything static merges into DistrictArt.Pieces (zero extra draw calls in WebGL2).

const TILE_ASH := 0
const TILE_ROAD := 1
const TILE_RUBBLE := 2
const TILE_WATER := 5


static func populate(art, parent: Node3D, grid: Node, mid: String) -> void:
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var cells: int = int(grid.CELLS)
	var used: Dictionary = grid.prop_cells

	# Helper to keep props cleanly outside bases, AI sites, roads, ruins & capture zones
	var is_safe_sidewalk := func(c: Vector2i) -> bool:
		if not grid.is_inside(c) or used.has(c):
			return false
		if int(grid.kind_at(c)) != TILE_ASH:
			return false
		if c.x <= 10 and c.y <= 10:
			return false
		if c.x >= 34 and c.y >= 34:
			return false
		if mid == "kremlin_finale":
			if c.y <= 21 and c.x >= 14 and c.x <= 34:
				return false
			if c.y >= 37 and (c.x <= 16 or c.x >= 32):
				return false
		for mc: Vector2i in grid.metro_cells:
			if c.distance_to(mc) < 2.6:
				return false
		return true

	# Bulky structures (kiosks, bus stops, cars, cafes, substations, gazebos) must keep 1-cell clearance from walls
	var has_wall_clearance := func(c: Vector2i) -> bool:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nc := c + Vector2i(dx, dz)
				if grid.is_inside(nc) and int(grid.kind_at(nc)) == TILE_RUBBLE:
					return false
		return true

	# 1. Traffic lights on road intersections + parked taxis/cars + bus stops + benches + kiosks
	var light_cnt := 0
	var car_cnt := 0
	var stop_cnt := 0
	var cafe_cnt := 0
	var bench_cnt := 0
	var wreck_cnt := 0

	for z in range(3, cells - 3):
		for x in range(3, cells - 3):
			var c := Vector2i(x, z)
			if not is_safe_sidewalk.call(c):
				continue
			var l_r := int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD
			var r_r := int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD
			var u_r := int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD
			var d_r := int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD
			var road_adj := int(l_r) + int(r_r) + int(u_r) + int(d_r)
			if road_adj == 0:
				continue

			var pos: Vector3 = grid.cell_center(c)
			var h := posmod(x * 89 + z * 151 + x * z * 13, 997)
			var road_yaw := 0.0 if (u_r or d_r) else PI * 0.5
			# Orient sidewalk furniture (+Z front) directly TOWARD the adjacent road instead of into buildings
			var face_road_yaw := 0.0 if d_r else (PI if u_r else (PI * 0.5 if r_r else -PI * 0.5))
			var is_highway := (mid == "mkad_highway")

			# Intersection corner -> Traffic Light (point 2; omitted on 100 km/h MKAD motorway)
			if not is_highway and road_adj >= 2 and light_cnt < 14 and h % 3 == 0:
				_add_traffic_light(art, pos, face_road_yaw - PI * 0.5, (x + z) % 2 == 0)
				used[c] = true
				light_cnt += 1
				continue

			# Sidewalk next to straight road
			if road_adj == 1:
				var clear_wall: bool = has_wall_clearance.call(c)
				if clear_wall and not is_highway and stop_cnt < 4 and h % 47 == 5:
					# "Московский транспорт" bus stop + scooter parking rack facing the street (point 4)
					_add_bus_stop_and_scooters(art, pos, face_road_yaw)
					used[c] = true
					stop_cnt += 1
				elif clear_wall and car_cnt < (3 if is_highway else 10) and not grid.is_park(c) and h % 31 == 7:
					# Parked yellow Moscow taxi (city) or civilian service car (highway shoulders)
					_add_parked_car(art, pos, road_yaw, (not is_highway) and (h % 2 == 0))
					used[c] = true
					car_cnt += 1
				elif clear_wall and cafe_cnt < 5 and mid in ["arbat", "vdnh_park", "msu_hills", "kremlin_finale"] and h % 37 == 11:
					# Street cafe umbrella table OR illuminated coffee/print kiosk (points 6 & 8)
					if cafe_cnt % 2 == 0:
						_add_street_cafe(art, pos, h)
					else:
						_add_kiosk(art, pos, face_road_yaw, h % 3 == 0)
					used[c] = true
					cafe_cnt += 1
				elif not is_highway and bench_cnt < 14 and h % 19 == 3:
					# Sidewalk bench, trash bin & bollards facing the street (point 7)
					_add_bench_and_bollards(art, pos, face_road_yaw)
					used[c] = true
					bench_cnt += 1
				elif clear_wall and wreck_cnt < 5 and h % 53 == 17:
					# Battle-scarred burnt wreck / rubble barricade on neutral curb (point 13)
					_add_battle_wreck(art, pos, road_yaw + 0.35)
					used[c] = true
					wreck_cnt += 1

	# 2. Tactical checkpoints, FBS blocks, sandbags, cable spools & field generators near capture points (points 11, 12, 14)
	for m_i in grid.metro_cells.size():
		var mc: Vector2i = grid.metro_cells[m_i]
		var mp: Vector3 = grid.cell_center(mc)
		# Flagpole on outer plaza corner next to capture station
		art.box(mp + Vector3(1.38, 1.55, -1.38), Vector3(0.08, 3.1, 0.08), Color("#7d8792"))
		art.part("city_lamp", mp + Vector3(1.75, 2.75, -1.38), Vector3(0.72, 0.44, 0.05), Color("#4fe8ff") if m_i % 2 == 0 else Color("#ffd27d"))
		# Sandbag arcs, FBS concrete blocks & field generator/cable spool on adjacent walkable spots
		for off: Vector2i in [Vector2i(-2, 1), Vector2i(2, -1)]:
			var sc := mc + off
			if is_safe_sidewalk.call(sc) and has_wall_clearance.call(sc):
				_add_tactical_post(art, grid.cell_center(sc), off.x > 0)
				used[sc] = true

	# 3. Biome-unique signature props (points 15, 16, 17, 18)
	match mid:
		"arbat":
			_populate_arbat_unique(art, grid, step, half, is_safe_sidewalk, used)
		"moscow_city":
			_populate_moscow_city_unique(art, grid, step, half)
		"zil_factory", "mkad_highway":
			_populate_industrial_unique(art, grid, is_safe_sidewalk, used, mid)
		"vdnh_park", "msu_hills":
			_populate_park_unique(art, grid, step, half, is_safe_sidewalk, used, mid)
		"kremlin_finale":
			_populate_kremlin_unique(art, grid, step, half)

	# 3b. Moscow Inner-Courtyard Props (substations, gazebos, benches, warm yard lamps) in NE/SW/W/E quarters
	_populate_courtyards(art, grid, mid, is_safe_sidewalk, has_wall_clearance, used)

	# 4. Dynamic Sky Searchlights (points 10 & 18) on City, Ostankino & Kremlin
	if mid in ["moscow_city", "ostankino", "kremlin_finale"]:
		_spawn_sky_searchlights(parent, grid, mid)
	if mid == "moscow_city":
		_spawn_city_skyline_fx(parent, grid)
	elif mid == "msu_hills":
		_spawn_msu_panorama_fx(parent, grid)
	elif mid == "kremlin_finale":
		_spawn_kremlin_citadel_fx(parent, grid)

	# 5. Dynamic Street LED Screens, Media Facades & Rooftop Illuminated Billboards (single batched MultiMesh!)
	_spawn_led_media(art, parent, grid, mid, used, is_safe_sidewalk)


static func _add_traffic_light(art, pos: Vector3, yaw: float, green_on: bool) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 1.35, 0), Vector3(0.11, 2.7, 0.11), Color("#252c34"))
	art.box(Vector3(0.35, 2.55, 0), Vector3(0.75, 0.09, 0.09), Color("#252c34"))
	art.box(Vector3(0.62, 2.28, 0), Vector3(0.22, 0.62, 0.20), Color("#181d22"))
	art.part("city_lamp", Vector3(0.62, 2.46, 0.11), Vector3(0.11, 0.11, 0.04), Color("#ff3b30") if not green_on else Color("#4a1818"))
	art.part("city_lamp", Vector3(0.62, 2.28, 0.11), Vector3(0.11, 0.11, 0.04), Color("#ffbe30"))
	art.part("city_lamp", Vector3(0.62, 2.10, 0.11), Vector3(0.11, 0.11, 0.04), Color("#34e878") if green_on else Color("#143822"))
	art.frame = Transform3D.IDENTITY


static func _add_parked_car(art, pos: Vector3, yaw: float, is_taxi: bool) -> void:
	if is_taxi:
		var taxi_scale := 0.88
		var taxi_xf := Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).scaled_local(Vector3.ONE * taxi_scale), pos + Vector3(0.0, 0.34 * taxi_scale, 0.0))
		art.place_glb("moscow_taxi", taxi_xf)
		return
	var civ_cols: Array[Color] = [Color("#d4dce4"), Color("#2c3846"), Color("#8c3232"), Color("#345c76")]
	var col: Color = civ_cols[posmod(int(pos.x * 7 + pos.z * 13), 4)]
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	# Lower sill, bumpers & sculpted sedan body (+X front)
	art.box(Vector3(0, 0.20, 0), Vector3(1.64, 0.14, 0.80), Color("#1c2026"))
	art.box(Vector3(0, 0.37, 0), Vector3(1.58, 0.28, 0.78), col)
	art.box(Vector3(0.46, 0.46, 0), Vector3(0.58, 0.12, 0.74), col)
	art.box(Vector3(-0.56, 0.46, 0), Vector3(0.40, 0.12, 0.74), col)
	# Cabin greenhouse & tinted angled windshield/rear glass
	art.box(Vector3(-0.08, 0.68, 0), Vector3(0.84, 0.30, 0.68), col.darkened(0.06))
	art.part("glass", Vector3(-0.08, 0.69, 0), Vector3(0.82, 0.23, 0.71), Color("#1b3040"))
	art.part("glass", Vector3(0.34, 0.66, 0), Vector3(0.06, 0.24, 0.62), Color("#233c50"), Vector3(0, 0, 0.32))
	art.part("glass", Vector3(-0.50, 0.66, 0), Vector3(0.06, 0.22, 0.62), Color("#233c50"), Vector3(0, 0, -0.28))
	# 4 tires with alloy hubs
	for wx: float in [-0.48, 0.48]:
		for wz: float in [-0.39, 0.39]:
			art.part("round", Vector3(wx, 0.17, wz), Vector3(0.32, 0.14, 0.32), Color("#181b1f"), Vector3(PI * 0.5, 0, 0))
			art.part("disk", Vector3(wx, 0.17, wz + (0.04 if wz > 0 else -0.04)), Vector3(0.18, 0.06, 0.18), Color("#b8c2cc"), Vector3(PI * 0.5, 0, 0))
	# Headlights (+X) & taillights (-X)
	for lz: float in [-0.24, 0.24]:
		art.part("city_lamp", Vector3(0.80, 0.38, lz), Vector3(0.04, 0.10, 0.15), Color("#fff0cc"))
		art.part("city_lamp", Vector3(-0.80, 0.38, lz), Vector3(0.04, 0.09, 0.16), Color("#ff3028"))
	art.frame = Transform3D.IDENTITY


static func _add_bus_stop_and_scooters(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	# Blue "Московский транспорт" shelter
	art.box(Vector3(0, 1.32, 0), Vector3(1.65, 0.12, 0.78), Color("#1b6ec2"))
	art.box(Vector3(-0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.box(Vector3(0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.part("glass", Vector3(0, 0.68, -0.32), Vector3(1.46, 1.12, 0.05), Color("#4688ab"))
	art.part("city_lamp", Vector3(0.68, 0.92, -0.22), Vector3(0.24, 0.42, 0.08), Color("#5ef0ff"))
	# 3 parked e-scooters next to the stop (with wheels, deck, stem & handlebars)
	for si in 3:
		var sx := -0.45 + float(si) * 0.45
		art.part("round", Vector3(sx, 0.065, 0.23), Vector3(0.05, 0.13, 0.13), Color("#1c2128"))
		art.part("round", Vector3(sx, 0.065, 0.61), Vector3(0.05, 0.13, 0.13), Color("#1c2128"))
		art.box(Vector3(sx, 0.075, 0.42), Vector3(0.13, 0.045, 0.46), Color("#2be0c8"))
		art.box(Vector3(sx, 0.36, 0.58), Vector3(0.045, 0.54, 0.045), Color("#222a32"))
		art.box(Vector3(sx, 0.64, 0.58), Vector3(0.30, 0.038, 0.038), Color("#1c2128"))
	art.frame = Transform3D.IDENTITY


static func _add_street_cafe(art, pos: Vector3, seed_v: int) -> void:
	var ucol := Color("#d9483b") if seed_v % 2 == 0 else Color("#2e8a78")
	art.frame = Transform3D(Basis.IDENTITY, pos)
	art.box(Vector3(0, 0.42, 0), Vector3(0.68, 0.06, 0.68), Color("#e6dec8"))
	art.box(Vector3(0, 0.21, 0), Vector3(0.10, 0.42, 0.10), Color("#2a3036"))
	art.box(Vector3(0, 0.85, 0), Vector3(0.06, 1.65, 0.06), Color("#464d54"))
	art.part("mansard", Vector3(0, 1.68, 0), Vector3(1.38, 0.34, 1.38), ucol)
	for cx: float in [-0.55, 0.55]:
		art.box(Vector3(cx, 0.26, 0), Vector3(0.28, 0.06, 0.28), Color("#6b4a34"))
	art.frame = Transform3D.IDENTITY


static func _add_kiosk(art, pos: Vector3, yaw: float, is_coffee: bool) -> void:
	var accent := Color("#e89a38") if is_coffee else Color("#38a8e8")
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.72, 0), Vector3(1.35, 1.44, 0.96), Color("#28323c"))
	art.part("glass", Vector3(0, 0.84, 0.49), Vector3(1.05, 0.62, 0.05), Color("#589ec2"))
	art.box(Vector3(0, 1.50, 0.08), Vector3(1.48, 0.18, 1.15), accent)
	art.part("city_lamp", Vector3(0, 1.50, 0.66), Vector3(1.24, 0.14, 0.05), Color("#fff0cc"))
	art.frame = Transform3D.IDENTITY


static func _add_bench_and_bollards(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.26, 0), Vector3(1.05, 0.08, 0.34), Color("#7a5236"))
	art.box(Vector3(0, 0.44, -0.14), Vector3(1.05, 0.26, 0.06), Color("#7a5236"))
	for bx: float in [-0.78, 0.78]:
		art.part("round", Vector3(bx, 0.28, 0.35), Vector3(0.14, 0.56, 0.14), Color("#363e46"))
	art.frame = Transform3D.IDENTITY


static func _add_battle_wreck(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.28, 0), Vector3(1.42, 0.46, 0.88), Color("#2b2624"), 0.12)
	art.box(Vector3(0.15, 0.54, 0), Vector3(0.68, 0.28, 0.62), Color("#1e1b1a"), -0.22)
	art.box(Vector3(-0.62, 0.14, 0.42), Vector3(0.54, 0.24, 0.38), Color("#5e5a54"), 0.4)
	art.frame = Transform3D.IDENTITY


static func _add_tactical_post(art, pos: Vector3, with_generator: bool) -> void:
	art.frame = Transform3D(Basis.IDENTITY, pos)
	# FBS concrete blocks + sandbag wall
	art.box(Vector3(-0.35, 0.26, 0.35), Vector3(0.85, 0.52, 0.32), Color("#8c8880"))
	art.box(Vector3(0.42, 0.20, 0.28), Vector3(0.68, 0.40, 0.38), Color("#9e8d6c"))
	# Anti-tank Czech hedgehog
	art.box(Vector3(0.45, 0.38, -0.38), Vector3(0.75, 0.09, 0.09), Color("#3c4046"), 0.78)
	art.box(Vector3(0.45, 0.38, -0.38), Vector3(0.09, 0.75, 0.09), Color("#3c4046"), 0.45)
	if with_generator:
		# Portable field generator + cable spool
		art.box(Vector3(-0.38, 0.34, -0.34), Vector3(0.62, 0.54, 0.46), Color("#345448"))
		art.part("city_lamp", Vector3(-0.38, 0.58, -0.10), Vector3(0.16, 0.10, 0.04), Color("#68f29e"))
		art.part("round", Vector3(0.15, 0.26, -0.45), Vector3(0.42, 0.32, 0.42), Color("#7d5a38"), Vector3(PI * 0.5, 0, 0))
	art.frame = Transform3D.IDENTITY


static func _populate_arbat_unique(art, grid: Node, step: float, half: float, is_safe: Callable, used: Dictionary) -> void:
	# Classic Old Arbat ornate twin-globe streetlamps lining horizontal & vertical promenades
	for lz: float in [19.8, 26.2]:
		for lx: float in [15.8, 19.0, 22.8, 26.6, 30.2]:
			var lp := Vector3(lx * step - half, 0.0, lz * step - half)
			art.box(lp + Vector3(0.0, 0.25, 0.0), Vector3(0.34, 0.50, 0.34), Color("#232930"))
			art.box(lp + Vector3(0.0, 1.68, 0.0), Vector3(0.12, 2.80, 0.12), Color("#1d2329"))
			art.box(lp + Vector3(0.0, 3.00, 0.0), Vector3(0.82, 0.09, 0.10), Color("#1d2329"))
			for gx: float in [-0.38, 0.38]:
				art.part("city_lamp", lp + Vector3(gx, 3.18, 0.0), Vector3(0.26, 0.26, 0.26), Color("#ffdc94"))
			art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(4.8, 1.0, 4.8), Color("#ffcf78"))
	for lx_v: float in [20.8, 25.2]:
		for lz_v: float in [16.5, 29.0]:
			var lpv := Vector3(lx_v * step - half, 0.0, lz_v * step - half)
			art.box(lpv + Vector3(0.0, 0.25, 0.0), Vector3(0.32, 0.50, 0.32), Color("#232930"))
			art.box(lpv + Vector3(0.0, 1.65, 0.0), Vector3(0.12, 2.75, 0.12), Color("#1d2329"))
			art.part("city_lamp", lpv + Vector3(0.0, 3.12, 0.0), Vector3(0.28, 0.28, 0.28), Color("#ffdc94"))
			art.part("lamp_pool", lpv + Vector3(0.0, 0.05, 0.0), Vector3(4.4, 1.0, 4.4), Color("#ffcf78"))
	# Overhead Old Arbat glowing warm festoon fairy-light arches high above the pedestrian mall
	for fx: float in [17.4, 23.0, 28.4]:
		var cx := fx * step - half
		var z0 := 19.8 * step - half
		var z1 := 26.2 * step - half
		var span := z1 - z0
		art.box(Vector3(cx, 3.85, (z0 + z1) * 0.5), Vector3(0.06, 0.06, span), Color("#2a3038"))
		for bi in range(7):
			var t := float(bi + 1) / 8.0
			var sag := sin(t * PI) * 0.32
			var bz := lerpf(z0, z1, t)
			art.part("city_lamp", Vector3(cx, 3.82 - sag, bz), Vector3(0.18, 0.18, 0.18), Color("#ffe29a") if bi % 2 == 0 else Color("#ffba6b"))
	# Old Arbat wooden benches & stone flower planters along the promenade edge
	for bz: float in [19.55, 26.45]:
		for bx: float in [17.4, 26.2, 28.4]:
			var bp := Vector3(bx * step - half, 0.0, bz * step - half)
			art.box(bp + Vector3(0.0, 0.24, 0.0), Vector3(1.18, 0.12, 0.44), Color("#7a5032"))
			art.box(bp + Vector3(0.0, 0.44, -0.18 if bz < 23.0 else 0.18), Vector3(1.18, 0.32, 0.09), Color("#6b4429"))
			art.box(bp + Vector3(-0.46, 0.12, 0.0), Vector3(0.10, 0.24, 0.40), Color("#252a30"))
			art.box(bp + Vector3(0.46, 0.12, 0.0), Vector3(0.10, 0.24, 0.40), Color("#252a30"))
	# Granite flowerbed planters at promenade corners
	for pc: Vector2i in [Vector2i(16, 19), Vector2i(29, 19), Vector2i(16, 26), Vector2i(29, 26)]:
		if is_safe.call(pc):
			var pp: Vector3 = grid.cell_center(pc)
			art.box(pp + Vector3(0.0, 0.24, 0.0), Vector3(1.24, 0.48, 1.24), Color("#a89b8b"))
			art.box(pp + Vector3(0.0, 0.56, 0.0), Vector3(0.96, 0.34, 0.96), Color("#427234"))
			art.box(pp + Vector3(-0.24, 0.76, 0.18), Vector3(0.24, 0.16, 0.24), Color("#e86b52"))
			art.box(pp + Vector3(0.24, 0.76, -0.16), Vector3(0.24, 0.16, 0.24), Color("#f2c852"))
			used[pc] = true
	# Iconic Tsoi Wall brick memorial with colorful mural strips & warm candle glow
	for tc: Vector2i in [Vector2i(18, 18), Vector2i(20, 27)]:
		if is_safe.call(tc):
			var tp: Vector3 = grid.cell_center(tc)
			art.box(tp + Vector3(0.0, 0.95, 0.0), Vector3(2.20, 1.90, 0.34), Color("#6b4036"))
			art.box(tp + Vector3(-0.45, 1.15, 0.19), Vector3(0.72, 0.44, 0.04), Color("#f0a838"))
			art.box(tp + Vector3(0.42, 0.85, 0.19), Vector3(0.76, 0.38, 0.04), Color("#58c8e8"))
			art.box(tp + Vector3(0.0, 1.55, 0.19), Vector3(1.50, 0.18, 0.04), Color("#f2ece2"))
			art.part("city_lamp", tp + Vector3(0.0, 0.22, 0.28), Vector3(0.65, 0.14, 0.14), Color("#ffba52"))
			used[tc] = true
			break
	# Street-artist wooden easels & vintage warm-striped cafe awnings on verified safe sidewalk cells
	for ec: Vector2i in [Vector2i(19, 19), Vector2i(26, 26), Vector2i(28, 26)]:
		if is_safe.call(ec):
			var ep: Vector3 = grid.cell_center(ec)
			art.box(ep + Vector3(-0.35, 0.55, 0.0), Vector3(0.10, 1.15, 0.10), Color("#6e4b30"), 0.12)
			art.box(ep + Vector3(0.35, 0.55, 0.0), Vector3(0.10, 1.15, 0.10), Color("#6e4b30"), -0.12)
			art.box(ep + Vector3(0.0, 0.78, 0.06), Vector3(0.76, 0.58, 0.08), Color("#e8dcc4"))
			art.box(ep + Vector3(0.0, 0.78, 0.11), Vector3(0.62, 0.44, 0.04), Color("#d98a42"))
			used[ec] = true
	for cc: Vector2i in [Vector2i(20, 18), Vector2i(25, 27)]:
		if is_safe.call(cc):
			var cp: Vector3 = grid.cell_center(cc)
			art.box(cp + Vector3(0.0, 1.58, 0.0), Vector3(1.90, 0.16, 1.35), Color("#b84434"))
			art.box(cp + Vector3(0.0, 1.67, 0.0), Vector3(0.62, 0.06, 1.37), Color("#f2e6d0"))
			for px: float in [-0.78, 0.78]:
				art.box(cp + Vector3(px, 0.78, -0.52), Vector3(0.10, 1.56, 0.10), Color("#2c3238"))
				art.box(cp + Vector3(px, 0.78, 0.52), Vector3(0.10, 1.56, 0.10), Color("#2c3238"))
			art.part("city_lamp", cp + Vector3(0.0, 1.44, 0.0), Vector3(0.45, 0.12, 0.45), Color("#ffd884"))
			used[cc] = true


static func _populate_moscow_city_unique(art, grid: Node, step: float, half: float) -> void:
	# River electric-tram pier on the North embankment quay edge (strictly over water, zero road overlap)
	var pier := Vector3(18.5 * step - half, 0.0, 22.05 * step - half)
	art.box(pier + Vector3(0, 0.25, 1.15), Vector3(5.2, 0.45, 2.0), Color("#34404e"))
	art.box(pier + Vector3(0, 1.55, 0.95), Vector3(4.6, 0.16, 1.6), Color("#1e78c8"))
	art.part("glass", pier + Vector3(0, 0.92, 0.22), Vector3(4.2, 1.15, 0.08), Color("#58c4e8"))
	art.part("city_lamp", pier + Vector3(0, 1.66, 1.72), Vector3(4.4, 0.10, 0.10), Color("#4fe8ff"))
	# Illuminated media billboards on Federation & Evolution plazas
	for bp: Vector3 in [Vector3(16.5 * step - half, 3.6, 17.5 * step - half), Vector3(31.5 * step - half, 3.6, 17.5 * step - half)]:
		art.box(bp, Vector3(3.4, 1.45, 0.22), Color("#141c26"))
		art.part("city_lamp", bp + Vector3(0, 0, 0.14), Vector3(3.1, 1.15, 0.05), Color("#4fe8ff"))
	# Rooftop helipad rings ('H') on 4 key skyscraper annexes
	for r_i in mini(grid.ruins.size(), 6):
		var rp: Rect2i = grid.ruins[r_i]
		var rc: Vector3 = grid.cell_center(rp.position) + Vector3(rp.size.x - 1, 0, rp.size.y - 1) * step * 0.5
		var top_y := 1.7 + 8.8 + float((rp.position.x * 7 + rp.position.y * 13) % 4) * 1.55 + 1.56
		art.part("city_lamp", Vector3(rc.x, top_y, rc.z), Vector3(2.2, 0.06, 2.2), Color("#ffd27d"))


static func _populate_industrial_unique(art, grid: Node, is_safe: Callable, used: Dictionary, mid: String) -> void:
	# Stacked shipping containers (point 16): organized logistics yards on MKAD, scattered on ZIL factory
	var cont_cols := [Color("#b8382c"), Color("#285c94"), Color("#d48a2e"), Color("#366c4e")]
	if mid == "mkad_highway":
		var yard_spots: Array[Vector2i] = [
			Vector2i(36, 6), Vector2i(40, 6),
			Vector2i(3, 27), Vector2i(6, 27), Vector2i(9, 27),
			Vector2i(36, 27)
		]
		for yi in yard_spots.size():
			var c: Vector2i = yard_spots[yi]
			if not is_safe.call(c):
				continue
			var p: Vector3 = grid.cell_center(c)
			var cc: Color = cont_cols[yi % cont_cols.size()]
			art.box(p + Vector3(0, 0.58, 0), Vector3(1.86, 1.16, 0.92), cc)
			if yi % 2 == 0:
				art.box(p + Vector3(0, 1.74, 0), Vector3(1.86, 1.16, 0.92), cont_cols[(yi + 1) % cont_cols.size()])
			used[c] = true
		# Bright roadside highway gas station ("АЗС") cleanly on the paved MKAD pull-off forecourt (x=4..9, z=15..17)
		var gs: Vector3 = grid.cell_center(Vector2i(7, 15))
		art.box(gs + Vector3(0, 2.65, 0), Vector3(5.4, 0.42, 3.0), Color("#e03c28"))
		art.box(gs + Vector3(0, 2.88, 0), Vector3(5.5, 0.12, 3.1), Color("#f5f2eb"))
		art.part("city_lamp", gs + Vector3(0, 2.40, 0), Vector3(4.9, 0.10, 2.6), Color("#fff2cc"))
		for sx: float in [-2.0, 2.0]:
			art.box(gs + Vector3(sx, 1.3, 0), Vector3(0.30, 2.6, 0.30), Color("#e6e2d8"))
		for px: float in [-0.95, 0.95]:
			art.box(gs + Vector3(px, 0.52, 0), Vector3(0.46, 1.04, 0.36), Color("#d8d4cc"))
			art.part("city_lamp", gs + Vector3(px, 0.72, 0.20), Vector3(0.28, 0.22, 0.04), Color("#4fe8ff"))
		# Small roadside gas-station shop booth behind the canopy at (7, 14)
		var shop_c := Vector2i(7, 14)
		if is_safe.call(shop_c):
			var sp: Vector3 = grid.cell_center(shop_c)
			art.box(sp + Vector3(0, 0.85, 0), Vector3(3.4, 1.70, 1.45), Color("#26303a"))
			art.part("glass", sp + Vector3(0, 0.82, 0.74), Vector3(2.4, 1.05, 0.06), Color("#4f92b8"))
			art.box(sp + Vector3(0, 1.76, 0.04), Vector3(3.55, 0.22, 1.60), Color("#e03c28"))
			art.part("city_lamp", sp + Vector3(0, 1.76, 0.85), Vector3(2.6, 0.12, 0.05), Color("#fff2cc"))
			for ox in [-1, 0, 1]:
				used[Vector2i(7 + ox, 14)] = true
		for gx in range(4, 10):
			for gz in range(14, 18):
				used[Vector2i(gx, gz)] = true
		return
	var placed := 0
	for z in range(4, int(grid.CELLS) - 4, 5):
		for x in range(4, int(grid.CELLS) - 4, 6):
			var c := Vector2i(x, z)
			if placed >= 8 or not is_safe.call(c):
				continue
			var p: Vector3 = grid.cell_center(c)
			var cc: Color = cont_cols[placed % cont_cols.size()]
			art.box(p + Vector3(0, 0.58, 0), Vector3(1.82, 1.16, 0.92), cc)
			if placed % 2 == 0:
				art.box(p + Vector3(0, 1.74, 0), Vector3(1.82, 1.16, 0.92), cont_cols[(placed + 1) % cont_cols.size()], 0.06)
			used[c] = true
			placed += 1
	# ZIL overhead red-oxide industrial steam-pipe gantry spanning the central freight corridor (4.3m clearance)
	if mid == "zil_factory":
		var g_step: float = float(grid.STEP)
		var g_half: float = float(grid.HALF_WORLD)
		var gp := Vector3(24.0 * g_step - g_half, 0.0, 15.5 * g_step - g_half)
		for sx: float in [-4.5, 4.5]:
			art.box(gp + Vector3(sx, 2.25, 0.0), Vector3(0.36, 4.5, 0.42), Color("#464d54"))
		art.box(gp + Vector3(0.0, 4.45, 0.0), Vector3(9.4, 0.36, 0.62), Color("#b84232"))
		art.box(gp + Vector3(0.0, 4.82, -0.18), Vector3(9.4, 0.24, 0.24), Color("#d9a23b"))
		art.part("city_lamp", gp + Vector3(0.0, 4.24, 0.0), Vector3(4.2, 0.08, 0.16), Color("#ffb86c"))
		# Railroad crossing signal posts (светофоры переезда) flanking North (y=12..15) & South (y=30..33) avenues
		for post_spec: Array in [
			[22.85, 11.55, 0.0], [25.15, 11.55, 0.0],
			[22.85, 33.45, PI], [25.15, 33.45, PI]
		]:
			var rp := Vector3(float(post_spec[0]) * g_step - g_half, 0.0, float(post_spec[1]) * g_step - g_half)
			art.frame = Transform3D(Basis(Vector3.UP, float(post_spec[2])), rp)
			art.box(Vector3(0.0, 1.25, 0.0), Vector3(0.11, 2.50, 0.11), Color("#252c34"))
			art.box(Vector3(0.0, 0.14, 0.0), Vector3(0.32, 0.28, 0.32), Color("#6d7278"))
			# St. Andrew's crossbuck (red/white)
			art.part("box", Vector3(0.0, 2.18, 0.07), Vector3(0.68, 0.11, 0.04), Color("#e6e8ec"), Vector3(0.0, 0.0, 0.65))
			art.part("box", Vector3(0.0, 2.18, 0.08), Vector3(0.68, 0.11, 0.04), Color("#d9382c"), Vector3(0.0, 0.0, -0.65))
			# Twin red crossing signal lamps
			art.box(Vector3(0.0, 1.72, 0.06), Vector3(0.56, 0.24, 0.10), Color("#181d22"))
			art.part("city_lamp", Vector3(-0.16, 1.72, 0.12), Vector3(0.13, 0.13, 0.04), Color("#ff3b30"))
			art.part("city_lamp", Vector3(0.16, 1.72, 0.12), Vector3(0.13, 0.13, 0.04), Color("#ff3b30"))
			art.frame = Transform3D.IDENTITY
		# Heavy construction machinery fleet across ZIL industrial zone (excavators, bulldozers, concrete mixers, dump trucks)
		_place_zil_machinery(art, grid, is_safe, used)


static func _populate_park_unique(art, grid: Node, step: float, half: float, is_safe: Callable, used: Dictionary, mid: String) -> void:
	# Ornamental stone flowerbeds & festive park banners strictly on verified TILE_ASH lawn cells
	for pc: Vector2i in [Vector2i(15, 18), Vector2i(30, 27)]:
		if is_safe.call(pc):
			var fp: Vector3 = grid.cell_center(pc)
			art.part("round", fp + Vector3(0, 0.24, 0), Vector3(1.55, 0.48, 1.55), Color("#c9bba3"))
			art.part("round", fp + Vector3(0, 0.56, 0), Vector3(1.18, 0.26, 1.18), Color("#467a38"))
			art.part("city_lamp", fp + Vector3(0, 0.74, 0), Vector3(0.42, 0.20, 0.42), Color("#f5c258"))
			used[pc] = true
	# Festive park banners along alleys
	for bx in [16, 20, 28, 31]:
		var c := Vector2i(bx, 18)
		if is_safe.call(c):
			var bp: Vector3 = grid.cell_center(c)
			art.box(bp + Vector3(0, 1.8, 0), Vector3(0.10, 3.6, 0.10), Color("#d8ccb4"))
			art.part("city_lamp", bp + Vector3(0.38, 2.9, 0), Vector3(0.68, 0.95, 0.06), Color("#f5c258"))
			used[c] = true
	if mid == "vdnh_park":
		# Kosmos-66 Substation telemetry transformer & radar dish on solid south apron of Vostok rocket facing (30, 20)
		var kp := Vector3(30.5 * step - half, 0.0, 18.6 * step - half)
		art.box(kp + Vector3(0.0, 0.72, 0.0), Vector3(1.55, 1.44, 0.92), Color("#26343c"))
		art.box(kp + Vector3(0.0, 1.52, 0.0), Vector3(1.62, 0.16, 0.98), Color("#d9a23b"))
		art.part("city_lamp", kp + Vector3(0.0, 0.96, 0.49), Vector3(1.10, 0.44, 0.06), Color("#4ef2e0"))
		art.box(kp + Vector3(0.42, 2.15, -0.10), Vector3(0.12, 1.15, 0.12), Color("#7a8692"))
		art.part("city_lamp", kp + Vector3(0.42, 2.75, -0.10), Vector3(0.26, 0.26, 0.26), Color("#4ef2e0"))
		var pad_p: Vector3 = grid.cell_center(Vector2i(30, 20))
		art.part("lamp_pool", pad_p + Vector3(0.0, 0.05, 0.0), Vector3(5.2, 1.0, 4.2), Color("#4ef2e0"))
		_populate_vdnh_exhibition(art, grid, is_safe, used)
	elif mid == "msu_hills":
		# Classic cast-iron Moscow twin-globe boulevard lanterns framing University Square & Overlook Promenade
		for lc: Vector2i in [Vector2i(16, 21), Vector2i(19, 21), Vector2i(16, 26), Vector2i(19, 26), Vector2i(27, 26), Vector2i(30, 26)]:
			if not is_safe.call(lc):
				continue
			var lp: Vector3 = grid.cell_center(lc)
			art.part("round", lp + Vector3(0.0, 0.18, 0.0), Vector3(0.26, 0.36, 0.26), Color("#222830"))
			art.part("round", lp + Vector3(0.0, 1.65, 0.0), Vector3(0.09, 2.80, 0.09), Color("#222830"))
			art.box(lp + Vector3(0.0, 2.98, 0.0), Vector3(0.84, 0.07, 0.07), Color("#222830"))
			for ox: float in [-0.36, 0.36]:
				art.part("city_lamp", lp + Vector3(ox, 3.16, 0.0), Vector3(0.22, 0.22, 0.22), Color("#ffd882"))
			art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(3.6, 1.0, 3.6), Color("#ffd278"))
			used[lc] = true



static func _populate_vdnh_exhibition(art, grid: Node, is_safe: Callable, used: Dictionary) -> void:
	# 1. Stalinist Exhibition Colonnade Pergolas / Mini-Pavilions on open park quarters
	for pav_spec: Array in [
		[Vector2i(16, 14), 0.0, Color("#3a6e6a")],
		[Vector2i(15, 29), PI * 0.5, Color("#8e3a34")],
		[Vector2i(29, 30), 0.0, Color("#3a6e6a")],
		[Vector2i(27, 14), 0.0, Color("#8e3a34")],
		[Vector2i(8, 19), PI * 0.5, Color("#3a6e6a")],
		[Vector2i(36, 20), -PI * 0.5, Color("#8e3a34")],
	]:
		var pc: Vector2i = pav_spec[0]
		if not is_safe.call(pc):
			continue
		var pp: Vector3 = grid.cell_center(pc)
		art.frame = Transform3D(Basis(Vector3.UP, float(pav_spec[1])), pp)
		# Cream limestone stepped plinth
		art.box(Vector3(0.0, 0.12, 0.0), Vector3(1.88, 0.24, 1.88), Color("#cfc3ab"))
		art.box(Vector3(0.0, 0.28, 0.0), Vector3(1.66, 0.08, 1.66), Color("#e2d7bf"))
		# 4 classical fluted columns
		for cx: float in [-0.66, 0.66]:
			for cz: float in [-0.66, 0.66]:
				art.part("round", Vector3(cx, 1.24, cz), Vector3(0.18, 1.84, 0.18), Color("#e6dcc6"))
				art.box(Vector3(cx, 2.18, cz), Vector3(0.24, 0.10, 0.24), Color("#d8a844"))
		# Cornice, gilded frieze & stepped pavilion roof
		art.box(Vector3(0.0, 2.34, 0.0), Vector3(1.94, 0.22, 1.94), Color("#ded2b8"))
		art.box(Vector3(0.0, 2.48, 0.0), Vector3(1.98, 0.08, 1.98), Color("#d8a844"))
		art.box(Vector3(0.0, 2.66, 0.0), Vector3(1.56, 0.28, 1.56), pav_spec[2])
		art.part("round", Vector3(0.0, 2.96, 0.0), Vector3(0.22, 0.34, 0.22), Color("#e2b44c"))
		# Warm glowing ceiling lantern + ground pool
		art.part("city_lamp", Vector3(0.0, 2.14, 0.0), Vector3(0.32, 0.18, 0.32), Color("#ffe08a"))
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.0), Vector3(4.2, 1.0, 4.2), Color("#ffd87a"))
		art.frame = Transform3D.IDENTITY
		used[pc] = true
		grid.prop_cells[pc] = "vdnh_pavilion"

	# 2. Sputnik-1 Chrome Monument & "Kosmos" Space Exhibition Stands
	for sp_c: Vector2i in [Vector2i(27, 17), Vector2i(21, 16)]:
		if not is_safe.call(sp_c):
			continue
		var sp: Vector3 = grid.cell_center(sp_c)
		# Dark granite stepped pedestal with brass plaque
		art.box(sp + Vector3(0.0, 0.18, 0.0), Vector3(1.24, 0.36, 1.24), Color("#383e46"))
		art.box(sp + Vector3(0.0, 0.72, 0.0), Vector3(0.76, 0.78, 0.76), Color("#4c5560"))
		art.box(sp + Vector3(0.0, 0.78, 0.40), Vector3(0.46, 0.24, 0.04), Color("#e2b44c"))
		# Swept chrome launch arc + gleaming Sputnik sphere + 4 swept antennas
		art.part("round", sp + Vector3(0.0, 1.52, 0.0), Vector3(0.10, 0.92, 0.10), Color("#b4c0cc"))
		art.part("round", sp + Vector3(0.0, 2.10, 0.0), Vector3(0.62, 0.62, 0.62), Color("#d6e2ec"))
		art.part("city_lamp", sp + Vector3(0.0, 2.10, 0.0), Vector3(0.68, 0.09, 0.68), Color("#52f2e0"))
		for ang_i in 4:
			var a := float(ang_i) * PI * 0.5 + 0.4
			art.part("box", sp + Vector3(cos(a) * 0.42, 1.88, sin(a) * 0.42), Vector3(0.04, 1.05, 0.04), Color("#cfdbe6"), Vector3(sin(a) * 0.72, 0.0, -cos(a) * 0.72))
		art.part("lamp_pool", sp + Vector3(0.0, 0.05, 0.0), Vector3(3.8, 1.0, 3.8), Color("#52f2e0"))
		used[sp_c] = true
		grid.prop_cells[sp_c] = "vdnh_sputnik"

	# Illuminated "Достижения / Космос" Exhibition Info-Stands
	for st_spec: Array in [
		[Vector2i(21, 19), PI * 0.5, Color("#52f2e0")],
		[Vector2i(26, 19), -PI * 0.5, Color("#52f2e0")],
		[Vector2i(21, 27), PI * 0.5, Color("#ffd466")],
		[Vector2i(26, 27), -PI * 0.5, Color("#ffd466")],
		[Vector2i(16, 26), 0.0, Color("#ffd466")],
		[Vector2i(31, 26), 0.0, Color("#52f2e0")],
	]:
		var sc: Vector2i = st_spec[0]
		if not is_safe.call(sc):
			continue
		var stp: Vector3 = grid.cell_center(sc)
		art.frame = Transform3D(Basis(Vector3.UP, float(st_spec[1])), stp)
		art.box(Vector3(0.0, 0.10, 0.0), Vector3(1.52, 0.20, 0.42), Color("#b8ad96"))
		for sx: float in [-0.62, 0.62]:
			art.box(Vector3(sx, 1.05, 0.0), Vector3(0.10, 1.80, 0.12), Color("#2c353e"))
		art.box(Vector3(0.0, 1.18, 0.0), Vector3(1.18, 1.04, 0.09), Color("#1b2530"))
		art.part("city_lamp", Vector3(0.0, 1.18, 0.06), Vector3(1.04, 0.86, 0.03), st_spec[2])
		art.part("city_lamp", Vector3(0.0, 1.18, -0.06), Vector3(1.04, 0.86, 0.03), st_spec[2])
		art.box(Vector3(0.0, 1.98, 0.0), Vector3(1.44, 0.14, 0.22), Color("#d8a844"))
		art.frame = Transform3D.IDENTITY
		used[sc] = true
		grid.prop_cells[sc] = "vdnh_stand"

	# 3. Retro Soviet VDNKh "Мороженое / Пончики" Park Kiosks
	for ks_spec: Array in [
		[Vector2i(18, 26), 0.0, Color("#4ea8c8"), Color("#fff0cc")],
		[Vector2i(29, 26), 0.0, Color("#c94e46"), Color("#ffe08a")],
		[Vector2i(19, 14), 0.0, Color("#4ea8c8"), Color("#fff0cc")],
		[Vector2i(9, 24), PI * 0.5, Color("#c94e46"), Color("#ffe08a")],
		[Vector2i(36, 17), -PI * 0.5, Color("#4ea8c8"), Color("#fff0cc")],
	]:
		var kc: Vector2i = ks_spec[0]
		if not is_safe.call(kc):
			continue
		var kp2: Vector3 = grid.cell_center(kc)
		art.frame = Transform3D(Basis(Vector3.UP, float(ks_spec[1])), kp2)
		art.box(Vector3(0.0, 0.09, 0.0), Vector3(1.68, 0.18, 1.24), Color("#9e9688"))
		art.box(Vector3(0.0, 0.62, 0.0), Vector3(1.48, 0.88, 1.04), ks_spec[2])
		art.box(Vector3(0.0, 1.38, 0.0), Vector3(1.42, 0.66, 0.98), Color("#f2ead8"))
		art.part("glass", Vector3(0.0, 1.36, 0.51), Vector3(1.16, 0.50, 0.04), Color("#7ac4dc"))
		# Striped retro awning & rounded roof cap
		art.box(Vector3(0.0, 1.78, 0.16), Vector3(1.66, 0.16, 1.36), ks_spec[2])
		art.box(Vector3(0.0, 1.92, 0.0), Vector3(1.32, 0.16, 0.94), Color("#e6dcc6"))
		art.part("city_lamp", Vector3(0.0, 1.80, 0.85), Vector3(0.92, 0.16, 0.05), ks_spec[3])
		art.part("lamp_pool", Vector3(0.0, 0.05, 0.45), Vector3(3.4, 1.0, 3.0), ks_spec[3])
		art.frame = Transform3D.IDENTITY
		used[kc] = true
		grid.prop_cells[kc] = "vdnh_kiosk"

	# 4. Grand Stalinist Twin-Globe Boulevard Lanterns lining Central Alley & Fountain Plaza
	for lc: Vector2i in [
		Vector2i(21, 14), Vector2i(26, 14),
		Vector2i(21, 20), Vector2i(26, 20),
		Vector2i(16, 20), Vector2i(31, 20),
		Vector2i(21, 29), Vector2i(26, 29),
		Vector2i(21, 31), Vector2i(26, 31),
		Vector2i(14, 17), Vector2i(14, 27),
		Vector2i(31, 14), Vector2i(31, 28),
	]:
		if not is_safe.call(lc):
			continue
		var lp: Vector3 = grid.cell_center(lc)
		art.part("round", lp + Vector3(0.0, 0.22, 0.0), Vector3(0.32, 0.44, 0.32), Color("#263038"))
		art.part("round", lp + Vector3(0.0, 1.78, 0.0), Vector3(0.10, 2.95, 0.10), Color("#263038"))
		art.box(lp + Vector3(0.0, 3.16, 0.0), Vector3(0.96, 0.08, 0.08), Color("#d8a844"))
		for ox: float in [-0.42, 0.42]:
			art.part("city_lamp", lp + Vector3(ox, 3.36, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ffe08a"))
		art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(3.8, 1.0, 3.8), Color("#ffd678"))
		used[lc] = true
		grid.prop_cells[lc] = "vdnh_lamp"

	# 5. Ornamental Soviet Stone Flower Urns, Lush Flowerbeds & Park Benches across all 4 quadrants
	var flower_cols: Array[Color] = [Color("#d94440"), Color("#f2be3c"), Color("#c85a98"), Color("#f0e6cc")]
	var fi := 0
	for fc: Vector2i in [
		Vector2i(15, 16), Vector2i(15, 19), Vector2i(19, 15), Vector2i(20, 18),
		Vector2i(15, 27), Vector2i(17, 27), Vector2i(19, 29), Vector2i(20, 30),
		Vector2i(27, 15), Vector2i(28, 18), Vector2i(27, 26), Vector2i(30, 28),
		Vector2i(26, 30), Vector2i(30, 31),
		Vector2i(9, 16), Vector2i(9, 28), Vector2i(36, 15), Vector2i(36, 27),
	]:
		if not is_safe.call(fc):
			continue
		var fp: Vector3 = grid.cell_center(fc)
		var fcol: Color = flower_cols[fi % flower_cols.size()]
		fi += 1
		art.part("round", fp + Vector3(0.0, 0.20, 0.0), Vector3(1.52, 0.40, 1.52), Color("#cfc3ab"))
		art.part("round", fp + Vector3(0.0, 0.46, 0.0), Vector3(1.22, 0.20, 1.22), Color("#3e6e34"))
		art.part("round", fp + Vector3(0.0, 0.62, 0.0), Vector3(0.88, 0.18, 0.88), fcol)
		art.part("round", fp + Vector3(0.0, 0.78, 0.0), Vector3(0.36, 0.24, 0.36), Color("#d8a844"))
		used[fc] = true
		grid.prop_cells[fc] = "vdnh_flowerbed"

	# Wooden & cast-iron park benches facing the alleys
	for bn_spec: Array in [
		[Vector2i(21, 15), PI * 0.5], [Vector2i(21, 28), PI * 0.5],
		[Vector2i(26, 16), -PI * 0.5], [Vector2i(26, 26), -PI * 0.5],
		[Vector2i(17, 20), 0.0], [Vector2i(28, 20), 0.0],
		[Vector2i(17, 26), PI], [Vector2i(28, 26), PI],
	]:
		var bc: Vector2i = bn_spec[0]
		if not is_safe.call(bc):
			continue
		var bp2: Vector3 = grid.cell_center(bc)
		art.frame = Transform3D(Basis(Vector3.UP, float(bn_spec[1])), bp2)
		art.box(Vector3(0.0, 0.28, 0.0), Vector3(1.36, 0.09, 0.44), Color("#8c5634"))
		art.box(Vector3(0.0, 0.56, -0.18), Vector3(1.36, 0.36, 0.08), Color("#7a4a2c"))
		for lx: float in [-0.56, 0.56]:
			art.box(Vector3(lx, 0.16, 0.0), Vector3(0.08, 0.32, 0.42), Color("#252c34"))
		art.frame = Transform3D.IDENTITY
		used[bc] = true
		grid.prop_cells[bc] = "vdnh_bench"

	# 6. Lush VDNKh Exhibition Park Trees (linden & golden birch groves) framing outer park lawns
	var tree_cols: Array[Color] = [Color("#3b6b36"), Color("#4b7a3c"), Color("#c49638"), Color("#567e3e")]
	var ti := 0
	for tc: Vector2i in [
		Vector2i(14, 14), Vector2i(14, 19), Vector2i(16, 15), Vector2i(19, 16),
		Vector2i(14, 26), Vector2i(14, 30), Vector2i(16, 30), Vector2i(18, 30),
		Vector2i(28, 14), Vector2i(31, 15), Vector2i(31, 29), Vector2i(27, 31),
		Vector2i(8, 15), Vector2i(9, 18), Vector2i(8, 27), Vector2i(9, 30),
		Vector2i(36, 14), Vector2i(37, 19), Vector2i(36, 26), Vector2i(37, 29),
		Vector2i(18, 9), Vector2i(26, 9), Vector2i(19, 36), Vector2i(28, 36),
	]:
		if not is_safe.call(tc):
			continue
		var tp: Vector3 = grid.cell_center(tc)
		var crown_c: Color = tree_cols[ti % tree_cols.size()]
		var sc: float = 0.92 + float(ti % 3) * 0.14
		ti += 1
		art.part("round", tp + Vector3(0.0, 0.95 * sc, 0.0), Vector3(0.24 * sc, 1.90 * sc, 0.24 * sc), Color("#594332"))
		art.part("round", tp + Vector3(0.0, 2.35 * sc, 0.0), Vector3(1.55 * sc, 1.45 * sc, 1.55 * sc), crown_c)
		art.part("round", tp + Vector3(0.32 * sc, 2.75 * sc, -0.22 * sc), Vector3(1.02 * sc, 0.96 * sc, 1.02 * sc), crown_c.lightened(0.10))
		used[tc] = true
		grid.prop_cells[tc] = "vdnh_tree"

static func _populate_kremlin_unique(art, _grid: Node, step: float, half: float) -> void:
	# Red Square parade grandstands flanking the central cobblestone plaza + holographic RKN shields (point 18)
	for sx: float in [14.6, 33.4]:
		var gp := Vector3(sx * step - half, 0.0, 28.0 * step - half)
		for tier in 3:
			var t_off := (float(tier) * 0.55) * (-1.0 if sx < 24.0 else 1.0)
			art.box(gp + Vector3(t_off, 0.35 + float(tier) * 0.45, 0), Vector3(0.68, 0.70 + float(tier) * 0.90, 9.5), Color("#6e5b54"))
		art.box(gp + Vector3(0, 0.22, 0), Vector3(2.2, 0.44, 10.2), Color("#8f2f25"))
	# Kremlin merlon wall segments guarding the East & West borders of the North Kremlin plaza
	for wx: float in [13.5, 34.5]:
		var wp := Vector3(wx * step - half, 0.0, 4.5 * step - half)
		art.box(wp + Vector3(0, 1.1, 0), Vector3(1.1, 2.2, 8.5), Color("#852e26"))
		for mz in range(-3, 4):
			art.box(wp + Vector3(0, 2.45, float(mz) * 1.2), Vector3(1.15, 0.55, 0.62), Color("#8f2f25"))
	# Holographic RKN warning pylons before the 3 fortification bars
	for hx: float in [16.8, 31.2]:
		var hp := Vector3(hx * step - half, 0.0, 20.5 * step - half)
		art.box(hp + Vector3(0, 0.55, 0), Vector3(0.65, 1.1, 0.65), Color("#26222c"))
		art.part("city_lamp", hp + Vector3(0, 2.15, 0), Vector3(1.65, 1.85, 0.08), Color("#ff3888"))


static func _populate_courtyards(art, grid: Node, mid: String, is_safe: Callable, has_wall_clearance: Callable, used: Dictionary) -> void:
	var is_ind := mid in ["zil_factory", "mkad_highway"]
	# Courtyard Transformer Substations ("ТП Мосэнерго") / Industrial Utility Kiosks in outer quarters
	var sub_spots: Array[Vector2i] = [Vector2i(40, 5), Vector2i(5, 39), Vector2i(23, 8), Vector2i(22, 39)]
	for si in sub_spots.size():
		var sc: Vector2i = sub_spots[si]
		if not is_safe.call(sc) or not has_wall_clearance.call(sc):
			continue
		var p: Vector3 = grid.cell_center(sc)
		art.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if si % 2 == 1 else 0.0), p)
		art.box(Vector3(0.0, 0.78, 0.0), Vector3(1.48, 1.56, 1.12), Color("#a89d8a") if not is_ind else Color("#525a62"))
		art.box(Vector3(0.0, 1.62, 0.0), Vector3(1.58, 0.14, 1.22), Color("#464e56"))
		art.box(Vector3(-0.32, 0.68, 0.57), Vector3(0.46, 1.16, 0.05), Color("#36424a"))
		art.box(Vector3(0.32, 0.68, 0.57), Vector3(0.46, 1.16, 0.05), Color("#36424a"))
		art.part("city_lamp", Vector3(0.0, 1.38, 0.58), Vector3(0.36, 0.14, 0.04), Color("#f2c84b"))
		art.frame = Transform3D.IDENTITY
		used[sc] = true

	# Warm courtyard lamp posts + wooden pergola/benches (residential/park) or pipe-racks (industrial)
	var yard_spots: Array[Vector2i] = [
		Vector2i(41, 6), Vector2i(39, 8), Vector2i(5, 39), Vector2i(8, 39),
		Vector2i(8, 22), Vector2i(40, 21), Vector2i(23, 39)
	]
	if mid == "kremlin_finale":
		yard_spots.append(Vector2i(6, 5))
		yard_spots.append(Vector2i(5, 6))
	for yi in yard_spots.size():
		var yc: Vector2i = yard_spots[yi]
		if not is_safe.call(yc) or not has_wall_clearance.call(yc):
			continue
		var yp: Vector3 = grid.cell_center(yc)
		if is_ind:
			# Industrial cable reel + hazard crate stack + yard floodlight
			art.box(yp + Vector3(-0.35, 0.34, 0.0), Vector3(0.72, 0.68, 0.72), Color("#6d553a"))
			art.part("round", yp + Vector3(0.38, 0.38, 0.18), Vector3(0.62, 0.42, 0.62), Color("#8c6840"), Vector3(PI * 0.5, 0.0, 0.0))
			art.box(yp + Vector3(0.0, 1.55, -0.48), Vector3(0.10, 3.1, 0.10), Color("#384048"))
			art.part("city_lamp", yp + Vector3(0.0, 3.12, -0.32), Vector3(0.42, 0.14, 0.18), Color("#ffcb78"))
			art.part("lamp_pool", yp + Vector3(0.0, 0.05, 0.0), Vector3(4.0, 1.0, 4.0), Color("#ffcb78"))
		else:
			if yi % 2 == 0:
				# Cozy Moscow courtyard wooden gazebo / pergola + bench
				art.frame = Transform3D(Basis.IDENTITY, yp)
				for gx: float in [-0.62, 0.62]:
					for gz: float in [-0.52, 0.52]:
						art.box(Vector3(gx, 0.78, gz), Vector3(0.10, 1.56, 0.10), Color("#5c402c"))
				art.box(Vector3(0.0, 1.62, 0.0), Vector3(1.52, 0.14, 1.32), Color("#36664a"))
				art.box(Vector3(0.0, 0.32, 0.0), Vector3(0.95, 0.10, 0.36), Color("#8a5c3c"))
				art.frame = Transform3D.IDENTITY
			else:
				# Courtyard lantern + planter bed
				art.box(yp + Vector3(-0.38, 1.45, 0.0), Vector3(0.10, 2.9, 0.10), Color("#242c34"))
				art.part("city_lamp", yp + Vector3(-0.38, 2.95, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ffd88a"))
				art.part("lamp_pool", yp + Vector3(0.0, 0.05, 0.0), Vector3(3.8, 1.0, 3.8), Color("#ffd482"))
				art.box(yp + Vector3(0.35, 0.22, 0.18), Vector3(0.82, 0.44, 0.82), Color("#8f887d"))
				art.box(yp + Vector3(0.35, 0.52, 0.18), Vector3(0.64, 0.26, 0.64), Color("#46783a"))
		used[yc] = true


static func _spawn_sky_searchlights(parent: Node3D, grid: Node, mid: String) -> void:
	var holder := Node3D.new()
	holder.name = "SkySearchlights"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var spots: Array = (
		[Vector2(18, 5), Vector2(30, 5), Vector2(10, 21), Vector2(38, 21)] if mid == "kremlin_finale"
		else ([Vector2(16, 15), Vector2(31, 15), Vector2(16, 30), Vector2(31, 30)] if mid == "moscow_city"
		else [Vector2(15, 16), Vector2(31, 16), Vector2(21, 29)])
	)
	var beam_col := Color("#ff5c98") if mid == "kremlin_finale" else (Color("#5ef0ff") if mid == "moscow_city" else Color("#66f2a1"))
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(0.35, 0.92, 1.0);
uniform float intensity = 0.42;
uniform float half_height = 14.0;
uniform float invert_dir = 0.0;
varying float h_t;
void vertex() {
	float t = clamp((VERTEX.y + half_height) / max(0.001, half_height * 2.0), 0.0, 1.0);
	h_t = mix(t, 1.0 - t, invert_dir);
}
void fragment() {
	float edge = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float v_fade = smoothstep(0.0, 0.14, h_t) * pow(clamp(1.0 - h_t, 0.0, 1.0), 1.85);
	ALBEDO = beam_color;
	ALPHA = edge * v_fade * intensity;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("beam_color", Vector3(beam_col.r, beam_col.g, beam_col.b))
	mat.set_shader_parameter("intensity", 0.44 if mid == "kremlin_finale" else (0.24 if mid == "ostankino" else 0.34))
	mat.set_shader_parameter("half_height", 14.0)
	mat.set_shader_parameter("invert_dir", 0.0)
	var cone := CylinderMesh.new()
	cone.top_radius = 1.9
	cone.bottom_radius = 0.16
	cone.height = 28.0
	cone.radial_segments = 24
	cone.rings = 4
	cone.cap_top = false
	cone.cap_bottom = false
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var pivot := Node3D.new()
		pivot.name = "Searchlight_%d" % i
		pivot.position = Vector3(sp.x * step - half, 0.5, sp.y * step - half)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		mi.position = Vector3(0, 14.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		holder.add_child(pivot)
	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var p := get_child(i) as Node3D
		if p != null:
			p.rotation.x = sin(t * (0.45 + float(i) * 0.09) + float(i) * 1.7) * 0.34
			p.rotation.z = cos(t * (0.38 + float(i) * 0.07) + float(i) * 2.3) * 0.34
"""
	scr.reload()
	holder.set_script(scr)
	parent.add_child(holder)


static func _spawn_led_media(art, parent: Node3D, grid: Node, mid: String, used: Dictionary, is_safe_sidewalk: Callable) -> void:
	const LED_ATLAS_PATH := "res://assets/textures/moscow_led_ads.png"
	if not ResourceLoader.exists(LED_ATLAS_PATH):
		return
	var tex := load(LED_ATLAS_PATH) as Texture2D
	if tex == null:
		return

	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var xforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()

	# A. Clean, restrained architectural media facades (only on modern/cyber/industrial tall facades, respecting building rotation!)
	var max_facades := 3 if mid in ["moscow_city", "ostankino"] else (2 if mid in ["kremlin_finale", "mkad_highway"] else (1 if mid == "zil_factory" else 0))
	var added_f := 0
	if max_facades > 0 and not grid.ruins.is_empty():
		for r_i in range(0, grid.ruins.size(), maxi(1, grid.ruins.size() / maxi(1, max_facades))):
			if added_f >= max_facades:
				break
			var plot: Rect2i = grid.ruins[r_i]
			var seed_v := plot.position.x * 7 + plot.position.y * 13
			var rc: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
			var rotated := plot.size.y > plot.size.x
			var w := maxf(float(plot.size.x), float(plot.size.y)) * step * 0.86
			var d := minf(float(plot.size.x), float(plot.size.y)) * step * 0.82
			var wx := d if rotated else w
			var wz := w if rotated else d

			var phase_r := fposmod(float(added_f) * 0.31 + (0.5 if mid == "kremlin_finale" else 0.0), 1.0)
			var phase_g := 0.35 + float(added_f % 3) * 0.22
			if mid == "moscow_city":
				# Flush architectural media screen inset cleanly within South (+Z) glass wall of skyscraper shaft
				var h := 8.8 + float(seed_v % 4) * 1.55
				var fw := wx * 0.62
				var fh := 2.4
				var fy := 1.7 + h * 0.56
				var fz := rc.z + wz * 0.42 + 0.09
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.14, fh + 0.14, 0.08), Color("#10151c"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			elif mid == "zil_factory":
				# Low brick ZIL factory hall (1.9..2.2m tall) — mount compact media board safely below eaves
				var fw := clampf(wx * 0.56, 1.6, 2.6)
				var fh := 0.74
				var fy := 1.25
				var fz := rc.z + wz * 0.50 + 0.10
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.12, fh + 0.12, 0.08), Color("#12171e"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			else:
				# Clean facade media board mounted flush on front (+Z) facade below roofline
				var fw := clampf(wx * 0.62, 1.8, 3.4)
				var fh := 1.18
				var fy := 2.45
				var fz := rc.z + wz * 0.50 + 0.10
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.14, fh + 0.14, 0.08), Color("#12171e"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			if "led_facade_ruins" in grid:
				(grid.led_facade_ruins as Dictionary)[r_i] = true
			added_f += 1

	# B. Signature Moscow-City L-shaped corner 3D media pavilion (like Afimall/City corner LED cube!)
	if mid == "moscow_city":
		var cp := Vector3(18.5 * step - half, 0.0, 13.5 * step - half)
		if "prop_cells" in grid:
			grid.prop_cells[Vector2i(18, 13)] = "media_cube"
		# Glazed ground floor + matte black upper L-corner media cube tucked cleanly inside TILE_ASH cell (18, 13)
		art.box(cp + Vector3(0, 0.85, 0), Vector3(1.68, 1.7, 1.68), Color("#141a22"))
		art.part("glass", cp + Vector3(0, 0.85, 0), Vector3(1.72, 1.45, 1.72), Color("#387ca6"))
		art.box(cp + Vector3(0, 2.85, 0), Vector3(1.76, 2.3, 1.76), Color("#0f141b"))
		# Two seamless perpendicular LED faces wrapping the South (+Z) and East (+X) corner
		var cube_span := clampf((1.62 / 2.08) / 4.0, 0.15, 1.0)
		xforms.append(Transform3D(Basis.from_scale(Vector3(1.62, 2.08, 1.0)), cp + Vector3(0.0, 2.85, 0.90)))
		colors.append(Color(0.0, 0.45, cube_span, 1.0))
		xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(1.62, 2.08, 1.0)), cp + Vector3(0.90, 2.85, 0.0)))
		colors.append(Color(cube_span, 0.45, cube_span, 1.0))

	# C. Sleek freestanding vertical Moscow cityformat LED pylons (max 3 per map, omitted on MKAD motorway)
	var street_added := 0
	if mid != "mkad_highway":
		for z in range(6, int(grid.CELLS) - 6, 7):
			for x in range(6, int(grid.CELLS) - 6, 8):
				if street_added >= 3:
					break
				var c := Vector2i(x, z)
				if not is_safe_sidewalk.call(c):
					continue
				# Guarantee 2-cell clearance from any building/ruin/landmark so a pylon can NEVER clip a wall
				var clear_bldg := true
				for dz in range(-2, 3):
					for dx in range(-2, 3):
						var nc := c + Vector2i(dx, dz)
						if grid.is_inside(nc) and int(grid.kind_at(nc)) == TILE_RUBBLE:
							clear_bldg = false
							break
					if not clear_bldg:
						break
				if not clear_bldg:
					continue
				var adj_road := (
					int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD
					or int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD
				)
				if not adj_road:
					continue
				var p: Vector3 = grid.cell_center(c)
				var syaw := 0.0 if (street_added % 2 == 0) else PI * 0.25
				art.frame = Transform3D(Basis(Vector3.UP, syaw), p)
				# Matte black plinth + sleek vertical bezel (like Moscow-City digital cityformat!)
				art.box(Vector3(0, 0.42, 0), Vector3(1.22, 0.84, 0.36), Color("#10141a"))
				art.box(Vector3(0, 1.78, -0.02), Vector3(1.22, 1.92, 0.20), Color("#0c1015"))
				art.frame = Transform3D.IDENTITY
				var fwd := Vector3(sin(syaw), 0.0, cos(syaw))
				var pylon_span := clampf((1.06 / 1.74) / 4.0, 0.15, 1.0)
				xforms.append(Transform3D(Basis(Vector3.UP, syaw) * Basis.from_scale(Vector3(1.06, 1.74, 1.0)), p + Vector3(0, 1.78, 0) + fwd * 0.10))
				colors.append(Color(fposmod(float(street_added) * 0.33 + 0.15, 1.0), 0.48, pylon_span, 1.0))
				used[c] = true
				street_added += 1

	if xforms.is_empty():
		return

	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/led_screen.gdshader")
	mat.set_shader_parameter("ad_atlas", tex)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = "DynamicLEDScreens"
	node.multimesh = mm
	var spans: Array[float] = []
	for c_i in colors.size():
		spans.append(colors[c_i].b)
	node.set_meta("led_spans", spans)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _place_zil_machinery(art, grid: Node, is_safe: Callable, used: Dictionary) -> void:
	# 1. Tracked yellow excavators (экскаваторы) near tower40, crane & yards
	var exc_spots: Array = [
		[Vector2i(27, 21), 0.55], [Vector2i(15, 22), -0.85], [Vector2i(20, 35), 2.4]
	]
	var exc_n := 0
	for spec: Array in exc_spots:
		var c: Vector2i = spec[0]
		if exc_n >= 2 or not is_safe.call(c):
			continue
		var p: Vector3 = grid.cell_center(c)
		art.frame = Transform3D(Basis(Vector3.UP, float(spec[1])), p)
		for tx: float in [-0.46, 0.46]:
			art.box(Vector3(tx, 0.18, 0.0), Vector3(0.28, 0.36, 1.48), Color("#23282e"))
		art.box(Vector3(0.0, 0.28, 0.0), Vector3(0.76, 0.20, 1.05), Color("#343b42"))
		art.box(Vector3(0.0, 0.64, -0.10), Vector3(1.12, 0.50, 1.18), Color("#e6a61e"))
		art.box(Vector3(0.0, 0.64, -0.68), Vector3(1.10, 0.44, 0.22), Color("#22272c"))
		art.box(Vector3(0.0, 0.72, -0.80), Vector3(1.06, 0.12, 0.04), Color("#f2c830"))
		art.box(Vector3(-0.24, 1.16, 0.08), Vector3(0.56, 0.62, 0.72), Color("#e6a61e"))
		art.part("glass", Vector3(-0.24, 1.18, 0.45), Vector3(0.46, 0.44, 0.05), Color("#588ca8"))
		art.part("glass", Vector3(-0.53, 1.18, 0.08), Vector3(0.05, 0.44, 0.52), Color("#588ca8"))
		art.part("city_lamp", Vector3(-0.24, 1.54, 0.08), Vector3(0.14, 0.14, 0.14), Color("#ffad2e"))
		art.part("box", Vector3(0.26, 1.24, 0.56), Vector3(0.22, 0.24, 1.22), Color("#e6a61e"), Vector3(-0.68, 0.0, 0.0))
		art.part("box", Vector3(0.26, 1.10, 1.14), Vector3(0.18, 0.18, 0.96), Color("#d49518"), Vector3(0.88, 0.0, 0.0))
		art.part("box", Vector3(0.26, 0.46, 1.38), Vector3(0.46, 0.36, 0.42), Color("#30363e"), Vector3(0.35, 0.0, 0.0))
		art.frame = Transform3D.IDENTITY
		used[c] = true
		exc_n += 1

	# 2. Heavy yellow bulldozers (бульдозеры) with wide steel blades
	var doz_spots: Array = [
		[Vector2i(17, 10), 1.57], [Vector2i(8, 22), 0.25], [Vector2i(30, 36), -1.2]
	]
	var doz_n := 0
	for spec: Array in doz_spots:
		var c: Vector2i = spec[0]
		if doz_n >= 2 or not is_safe.call(c):
			continue
		var p: Vector3 = grid.cell_center(c)
		art.frame = Transform3D(Basis(Vector3.UP, float(spec[1])), p)
		for tx: float in [-0.50, 0.50]:
			art.box(Vector3(tx, 0.20, -0.08), Vector3(0.30, 0.40, 1.42), Color("#22262c"))
		art.box(Vector3(0.0, 0.62, 0.05), Vector3(0.86, 0.58, 1.10), Color("#e8a820"))
		art.box(Vector3(0.0, 0.64, 0.61), Vector3(0.74, 0.42, 0.06), Color("#2c3238"))
		art.box(Vector3(0.0, 1.18, -0.34), Vector3(0.84, 0.64, 0.72), Color("#e8a820"))
		art.part("glass", Vector3(0.0, 1.18, 0.03), Vector3(0.68, 0.42, 0.05), Color("#588ca8"))
		art.box(Vector3(0.32, 1.16, 0.34), Vector3(0.09, 0.58, 0.09), Color("#262b30"))
		art.part("city_lamp", Vector3(0.0, 1.56, -0.34), Vector3(0.14, 0.14, 0.14), Color("#ffad2e"))
		for ax: float in [-0.62, 0.62]:
			art.box(Vector3(ax, 0.28, 0.42), Vector3(0.12, 0.14, 0.88), Color("#d49218"))
		art.box(Vector3(0.0, 0.38, 0.90), Vector3(1.64, 0.68, 0.18), Color("#464f58"))
		art.box(Vector3(0.0, 0.08, 0.96), Vector3(1.66, 0.12, 0.10), Color("#aeb6bf"))
		art.frame = Transform3D.IDENTITY
		used[c] = true
		doz_n += 1

	# 3. Concrete mixer trucks (бетономешалки) with angled striped drums
	var mix_spots: Array = [
		[Vector2i(30, 22), -0.6], [Vector2i(20, 10), 0.0], [Vector2i(36, 20), 2.1]
	]
	var mix_n := 0
	for spec: Array in mix_spots:
		var c: Vector2i = spec[0]
		if mix_n >= 2 or not is_safe.call(c):
			continue
		var p: Vector3 = grid.cell_center(c)
		art.frame = Transform3D(Basis(Vector3.UP, float(spec[1])), p)
		art.box(Vector3(0.0, 0.32, -0.05), Vector3(1.06, 0.24, 1.76), Color("#252a30"))
		for wx: float in [-0.52, 0.52]:
			for wz: float in [-0.62, -0.18, 0.58]:
				art.box(Vector3(wx, 0.22, wz), Vector3(0.18, 0.44, 0.40), Color("#181c20"))
		art.box(Vector3(0.0, 0.82, 0.62), Vector3(1.02, 0.78, 0.64), Color("#d95b26"))
		art.part("glass", Vector3(0.0, 0.90, 0.95), Vector3(0.86, 0.36, 0.05), Color("#588ca8"))
		art.part("city_lamp", Vector3(-0.34, 0.56, 0.96), Vector3(0.16, 0.10, 0.04), Color("#fff0b8"))
		art.part("city_lamp", Vector3(0.34, 0.56, 0.96), Vector3(0.16, 0.10, 0.04), Color("#fff0b8"))
		art.part("round", Vector3(0.0, 0.94, -0.26), Vector3(0.92, 1.24, 0.92), Color("#e6e2d8"), Vector3(1.22, 0.0, 0.0))
		art.part("round", Vector3(0.0, 0.94, -0.26), Vector3(0.96, 0.34, 0.96), Color("#e66428"), Vector3(1.22, 0.0, 0.0))
		art.box(Vector3(0.0, 0.66, -0.94), Vector3(0.34, 0.14, 0.42), Color("#4c545e"))
		art.frame = Transform3D.IDENTITY
		used[c] = true
		mix_n += 1

	# 4. Heavy dump trucks (самосвалы) loaded with concrete rubble
	var dmp_spots: Array = [
		[Vector2i(15, 28), 0.9], [Vector2i(27, 10), -1.57], [Vector2i(36, 25), -0.4]
	]
	var dmp_n := 0
	for spec: Array in dmp_spots:
		var c: Vector2i = spec[0]
		if dmp_n >= 2 or not is_safe.call(c):
			continue
		var p: Vector3 = grid.cell_center(c)
		art.frame = Transform3D(Basis(Vector3.UP, float(spec[1])), p)
		art.box(Vector3(0.0, 0.32, -0.04), Vector3(1.06, 0.24, 1.76), Color("#252a30"))
		for wx: float in [-0.52, 0.52]:
			for wz: float in [-0.60, -0.18, 0.58]:
				art.box(Vector3(wx, 0.22, wz), Vector3(0.18, 0.44, 0.40), Color("#181c20"))
		art.box(Vector3(0.0, 0.80, 0.64), Vector3(1.02, 0.76, 0.62), Color("#c94628"))
		art.part("glass", Vector3(0.0, 0.88, 0.96), Vector3(0.86, 0.34, 0.05), Color("#588ca8"))
		art.part("city_lamp", Vector3(0.0, 1.24, 0.64), Vector3(0.16, 0.12, 0.16), Color("#ffad2e"))
		art.box(Vector3(0.0, 0.82, -0.32), Vector3(1.12, 0.68, 1.18), Color("#58626c"))
		art.box(Vector3(0.0, 1.18, -0.32), Vector3(0.92, 0.26, 0.96), Color("#8f877d"))
		art.frame = Transform3D.IDENTITY
		used[c] = true
		dmp_n += 1

	# 5. Concrete slab stacks & safety cones near construction sites
	for sc: Vector2i in [Vector2i(20, 23), Vector2i(27, 29), Vector2i(8, 17), Vector2i(30, 10)]:
		if not is_safe.call(sc):
			continue
		var sp: Vector3 = grid.cell_center(sc)
		art.box(sp + Vector3(0.0, 0.14, 0.0), Vector3(1.55, 0.26, 0.85), Color("#a8a298"))
		art.box(sp + Vector3(0.0, 0.42, 0.0), Vector3(1.50, 0.26, 0.82), Color("#9c968c"))
		art.box(sp + Vector3(0.0, 0.70, 0.0), Vector3(1.42, 0.24, 0.78), Color("#b0aaa0"))
		art.box(sp + Vector3(0.55, 0.24, 0.65), Vector3(0.24, 0.48, 0.24), Color("#f06824"))
		used[sc] = true


static func _spawn_city_skyline_fx(parent: Node3D, grid: Node) -> void:
	var holder := Node3D.new()
	holder.name = "CitySkylineFX"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	# Towers: [plot_name, fallback_center, roof_y, ring_radius, ring_color]
	var towers := [
		["city_fed", Vector2(16.5, 15.5), 16.8, 3.3, Color("#4ef2ff")],
		["city_evo", Vector2(31.5, 15.5), 15.8, 3.1, Color("#6e7cff")],
		["city_mercury", Vector2(16.5, 30.5), 15.2, 3.1, Color("#ffb84d")],
	]
	var bcn_mesh := SphereMesh.new()
	bcn_mesh.radius = 0.28
	bcn_mesh.height = 0.56
	var bcn_mat := StandardMaterial3D.new()
	bcn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bcn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bcn_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bcn_mat.albedo_color = Color("#ff2a3c")
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.90
	ring_mesh.outer_radius = 1.00
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6

	for ti in towers.size():
		var ts: Array = towers[ti]
		var c2: Vector2 = ts[1]
		if grid.landmark_plots.has(str(ts[0])):
			var pl: Rect2i = grid.landmark_plots[str(ts[0])]
			c2 = Vector2(float(pl.position.x) + float(pl.size.x) * 0.5, float(pl.position.y) + float(pl.size.y) * 0.5)
		var wx := c2.x * step - half
		var wz := c2.y * step - half
		var roof_y := float(ts[2])
		var r_rad := float(ts[3])
		var r_col: Color = ts[4]

		# Aviation warning red beacon on tower roof
		var bcn := MeshInstance3D.new()
		bcn.name = "AvBeacon_%d" % ti
		bcn.mesh = bcn_mesh
		bcn.material_override = bcn_mat
		bcn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bcn.position = Vector3(wx, roof_y, wz)
		bcn.set_meta("kind", "beacon")
		bcn.set_meta("phase", float(ti) * 1.1)
		holder.add_child(bcn)

		# Ascending holographic neon scan band around skyscraper facade
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.albedo_color = Color(r_col.r, r_col.g, r_col.b, 0.52)
		var ring := MeshInstance3D.new()
		ring.name = "HoloBand_%d" % ti
		ring.mesh = ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(wx, 3.0, wz)
		ring.scale = Vector3(r_rad, 0.35, r_rad)
		ring.set_meta("kind", "band")
		ring.set_meta("max_y", roof_y - 1.2)
		ring.set_meta("phase", float(ti) * 0.33)
		holder.add_child(ring)

	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var n := get_child(i) as Node3D
		if n == null: continue
		var k := str(n.get_meta("kind", ""))
		var ph := float(n.get_meta("phase", 0.0))
		if k == "beacon":
			var pulse := sin(t * 3.8 + ph)
			n.visible = pulse > -0.15
			n.scale = Vector3.ONE * (0.85 + maxf(0.0, pulse) * 0.75)
		elif k == "band":
			var max_y := float(n.get_meta("max_y", 14.0))
			var u := fmod(t * 0.16 + ph, 1.0)
			n.position.y = lerpf(2.2, max_y, u)
"""
	scr.reload()
	holder.set_script(scr)
	parent.add_child(holder)


static func _spawn_msu_panorama_fx(parent: Node3D, grid: Node) -> void:
	var holder := Node3D.new()
	holder.name = "MsuPanoramaFX"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)

	# 1. Refined golden architectural uplighting & star halo fitted cleanly to MSU Main Building spire
	var msu_c := Vector3(23.5 * step - half, 0.0, 17.0 * step - half)
	if grid.landmark_plots.has("msu_main"):
		var pl: Rect2i = grid.landmark_plots["msu_main"]
		msu_c = Vector3((float(pl.position.x) + float(pl.size.x) * 0.5) * step - half, 0.0, (float(pl.position.y) + float(pl.size.y) * 0.5) * step - half)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.42
	beam_mesh.bottom_radius = 0.09
	beam_mesh.height = 9.2
	beam_mesh.radial_segments = 20
	beam_mesh.rings = 4
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var msu_sh := Shader.new()
	msu_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(1.0, 0.84, 0.46);
uniform float intensity = 0.18;
uniform float half_height = 4.6;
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
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = msu_sh
	beam_mat.set_shader_parameter("beam_color", Vector3(1.0, 0.84, 0.46))
	beam_mat.set_shader_parameter("intensity", 0.18)
	beam_mat.set_shader_parameter("half_height", 4.6)
	beam_mat.set_shader_parameter("invert_dir", 0.0)
	for ox: float in [-2.8, 2.8]:
		for oz: float in [-2.1, 2.1]:
			var upl := MeshInstance3D.new()
			upl.mesh = beam_mesh
			upl.material_override = beam_mat
			upl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			upl.position = msu_c + Vector3(ox, 4.9, oz)
			upl.rotation = Vector3(-oz * 0.075, 0.0, ox * 0.075)
			holder.add_child(upl)
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.46
	star_mesh.height = 0.92
	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	star_mat.albedo_color = Color(1.0, 0.88, 0.52, 0.52)
	var spire_halo := MeshInstance3D.new()
	spire_halo.name = "MsuSpireHalo"
	spire_halo.mesh = star_mesh
	spire_halo.material_override = star_mat
	spire_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spire_halo.position = msu_c + Vector3(0.0, 14.2, 0.0)
	spire_halo.set_meta("kind", "spire")
	holder.add_child(spire_halo)

	# 2. Continuous edge-to-edge Sparrow Hills Cable Car ("Канатная дорога Воробьёвы горы") along z=29.8
	var cz := 29.8 * step - half
	var cable_y := 8.6
	var x_min := -56.0
	var x_max := 56.0
	var span_len := x_max - x_min
	var mid_x := (x_min + x_max) * 0.5

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color("#3a444e")
	steel_mat.metallic = 0.6
	steel_mat.roughness = 0.42
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color("#1e242a")
	cable_mat.roughness = 0.5
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.55, 0.78, 0.92, 0.58)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.14
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#b83a36")
	trim_mat.roughness = 0.45
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color("#ffe08a")

	# 6 steel support pylons spanning cleanly from map edge to map edge (avoiding roads, ruins & billboards)
	var pylon_mesh := CylinderMesh.new()
	pylon_mesh.top_radius = 0.16
	pylon_mesh.bottom_radius = 0.28
	pylon_mesh.height = cable_y + 0.5
	var cross_mesh := BoxMesh.new()
	cross_mesh.size = Vector3(0.32, 0.22, 2.35)
	for px_cell: float in [1.2, 7.6, 14.8, 30.6, 40.2, 46.8]:
		var px := px_cell * step - half
		var py := MeshInstance3D.new()
		py.mesh = pylon_mesh
		py.material_override = steel_mat
		py.position = Vector3(px, (cable_y + 0.5) * 0.5, cz)
		holder.add_child(py)
		var bar := MeshInstance3D.new()
		bar.mesh = cross_mesh
		bar.material_override = steel_mat
		bar.position = Vector3(px, cable_y, cz)
		holder.add_child(bar)

	# Continuous twin steel haul cables extending smoothly past both map borders
	var cable_mesh := BoxMesh.new()
	cable_mesh.size = Vector3(span_len, 0.055, 0.055)
	for oz: float in [-0.92, 0.92]:
		var cab := MeshInstance3D.new()
		cab.mesh = cable_mesh
		cab.material_override = cable_mat
		cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cab.position = Vector3(mid_x, cable_y, cz + oz)
		holder.add_child(cab)

	# 8 animated panoramic cable-car cabins (4 Eastbound, 4 Westbound)
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.08, 1.15, 0.08)
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.18, 0.82, 0.86)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(1.24, 0.20, 0.92)
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.76, 0.14, 0.52)

	for ci in 8:
		var dir := 1.0 if ci < 4 else -1.0
		var oz := -0.92 if ci < 4 else 0.92
		var phase := float(ci % 4) / 4.0 + (0.12 if ci >= 4 else 0.0)
		var car := Node3D.new()
		car.name = "CableCar_%d" % ci
		car.position = Vector3(lerpf(x_min, x_max, phase), cable_y, cz + oz)
		car.set_meta("kind", "car")
		car.set_meta("dir", dir)
		car.set_meta("x_min", x_min)
		car.set_meta("x_max", x_max)
		car.set_meta("phase", float(ci) * 1.3)

		var arm := MeshInstance3D.new()
		arm.mesh = arm_mesh
		arm.material_override = steel_mat
		arm.position = Vector3(0.0, -0.58, 0.0)
		car.add_child(arm)
		var top_c := MeshInstance3D.new()
		top_c.mesh = cap_mesh
		top_c.material_override = trim_mat
		top_c.position = Vector3(0.0, -1.16, 0.0)
		car.add_child(top_c)
		var glass := MeshInstance3D.new()
		glass.mesh = body_mesh
		glass.material_override = glass_mat
		glass.position = Vector3(0.0, -1.62, 0.0)
		car.add_child(glass)
		var bot_c := MeshInstance3D.new()
		bot_c.mesh = cap_mesh
		bot_c.material_override = trim_mat
		bot_c.position = Vector3(0.0, -2.06, 0.0)
		car.add_child(bot_c)
		var lit := MeshInstance3D.new()
		lit.mesh = lamp_mesh
		lit.material_override = glow_mat
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lit.position = Vector3(0.0, -1.42, 0.0)
		car.add_child(lit)
		holder.add_child(car)

	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var n := get_child(i) as Node3D
		if n == null: continue
		var k := str(n.get_meta("kind", ""))
		if k == "spire":
			var sc := 0.92 + 0.16 * sin(t * 2.2)
			n.scale = Vector3.ONE * sc
		elif k == "car":
			var dir := float(n.get_meta("dir", 1.0))
			var x_min := float(n.get_meta("x_min", -56.0))
			var x_max := float(n.get_meta("x_max", 56.0))
			var ph := float(n.get_meta("phase", 0.0))
			n.position.x += dir * 2.4 * dt
			if n.position.x > x_max: n.position.x = x_min
			elif n.position.x < x_min: n.position.x = x_max
			n.rotation.z = sin(t * 1.8 + ph) * 0.045
			n.rotation.x = cos(t * 1.4 + ph) * 0.03
"""
	scr.reload()
	holder.set_script(scr)
	parent.add_child(holder)

static func _spawn_kremlin_citadel_fx(parent: Node3D, grid: Node) -> void:
	var holder := Node3D.new()
	holder.name = "KremlinCitadelFX"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)

	# 1. Converging Anti-Aircraft (PVO) Sky Searchlights locking onto the Kremlin AI Citadel
	var target_sky := Vector3(24.0 * step - half, 22.0, 3.0 * step - half)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 1.65
	beam_mesh.bottom_radius = 0.14
	beam_mesh.height = 42.0
	beam_mesh.radial_segments = 24
	beam_mesh.rings = 4
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var vol_sh := Shader.new()
	vol_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(1.0, 0.88, 0.72);
uniform float intensity = 0.24;
uniform float half_height = 21.0;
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
	var aa_mat := ShaderMaterial.new()
	aa_mat.shader = vol_sh
	aa_mat.set_shader_parameter("beam_color", Vector3(1.0, 0.88, 0.72))
	aa_mat.set_shader_parameter("intensity", 0.24)
	aa_mat.set_shader_parameter("half_height", 21.0)
	aa_mat.set_shader_parameter("invert_dir", 0.0)

	var aa_spots := [
		Vector2(11.5, 19.5), Vector2(36.5, 19.5),
		Vector2(14.5, 31.5), Vector2(33.5, 31.5),
	]
	for ai in aa_spots.size():
		var sp: Vector2 = aa_spots[ai]
		var origin := Vector3(sp.x * step - half, 0.6, sp.y * step - half)
		var pivot := Node3D.new()
		pivot.name = "KremlinAA_%d" % ai
		pivot.position = origin
		pivot.set_meta("kind", "aa")
		pivot.set_meta("target", target_sky)
		pivot.set_meta("phase", float(ai) * 1.6)
		var cone := MeshInstance3D.new()
		cone.mesh = beam_mesh
		cone.material_override = aa_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Align cylinder +Y along -Z so look_at() aims the beam cleanly
		cone.rotation.x = -PI * 0.5
		cone.position = Vector3(0.0, 0.0, -21.0)
		pivot.add_child(cone)
		holder.add_child(pivot)

	# 2. Rotating Red Emergency Alert Beacons along the Kremlin walls & towers
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.26
	orb_mesh.height = 0.52
	var red_orb_mat := StandardMaterial3D.new()
	red_orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red_orb_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	red_orb_mat.albedo_color = Color("#ff2436")
	var strobe_mesh := CylinderMesh.new()
	strobe_mesh.top_radius = 1.05
	strobe_mesh.bottom_radius = 0.08
	strobe_mesh.height = 6.5
	strobe_mesh.radial_segments = 20
	strobe_mesh.rings = 4
	strobe_mesh.cap_top = false
	strobe_mesh.cap_bottom = false
	var strobe_mat := ShaderMaterial.new()
	strobe_mat.shader = vol_sh
	strobe_mat.set_shader_parameter("beam_color", Vector3(1.0, 0.16, 0.24))
	strobe_mat.set_shader_parameter("intensity", 0.32)
	strobe_mat.set_shader_parameter("half_height", 3.25)
	strobe_mat.set_shader_parameter("invert_dir", 0.0)

	var beacon_pts := [
		Vector3(18.5 * step - half, 4.8, 6.2 * step - half),
		Vector3(29.5 * step - half, 4.8, 6.2 * step - half),
		Vector3(13.5 * step - half, 3.6, 12.0 * step - half),
		Vector3(34.5 * step - half, 3.6, 12.0 * step - half),
		Vector3(24.0 * step - half, 6.2, 5.2 * step - half),
	]
	for bi in beacon_pts.size():
		var piv := Node3D.new()
		piv.name = "KremlinBeacon_%d" % bi
		piv.position = beacon_pts[bi]
		piv.set_meta("kind", "red_beacon")
		piv.set_meta("phase", float(bi) * 1.25)
		var orb := MeshInstance3D.new()
		orb.mesh = orb_mesh
		orb.material_override = red_orb_mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(orb)
		for side_s: float in [-1.0, 1.0]:
			var scone := MeshInstance3D.new()
			scone.mesh = strobe_mesh
			scone.material_override = strobe_mat
			scone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			scone.rotation.z = -side_s * PI * 0.5
			scone.position = Vector3(side_s * 3.25, 0.0, 0.0)
			piv.add_child(scone)
		holder.add_child(piv)

	# 3. Golden Spasskaya Tower clock-face aura pulsing majestically
	var spass_pos := Vector3(18.5 * step - half, 7.2, 4.4 * step - half)
	var clk_mesh := SphereMesh.new()
	clk_mesh.radius = 0.82
	clk_mesh.height = 1.64
	var clk_mat := StandardMaterial3D.new()
	clk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clk_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	clk_mat.albedo_color = Color(1.0, 0.84, 0.36, 0.55)
	var clk := MeshInstance3D.new()
	clk.name = "SpasskayaClockGlow"
	clk.mesh = clk_mesh
	clk.material_override = clk_mat
	clk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clk.position = spass_pos
	clk.set_meta("kind", "clock")
	holder.add_child(clk)

	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var n := get_child(i) as Node3D
		if n == null: continue
		var k := str(n.get_meta("kind", ""))
		var ph := float(n.get_meta("phase", 0.0))
		if k == "aa":
			var base_tgt: Vector3 = n.get_meta("target", Vector3.ZERO)
			var sway := Vector3(sin(t * 0.55 + ph) * 5.2, cos(t * 0.38 + ph) * 2.2, cos(t * 0.45 + ph) * 3.6)
			n.look_at(base_tgt + sway, Vector3.UP)
		elif k == "red_beacon":
			n.rotation.y = t * 3.4 + ph
		elif k == "clock":
			var sc := 0.90 + 0.24 * absf(sin(t * 1.4))
			n.scale = Vector3.ONE * sc
"""
	scr.reload()
	holder.set_script(scr)
	parent.add_child(holder)
