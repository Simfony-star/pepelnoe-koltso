extends RefCounted

# Lightweight baked-2D Moscow wall posters, shopfront fascias, street plaques,
# spray graffiti, gable murals, and road/sidewalk decals synced to building ruins.

const WALL_ATLAS_PATH := "res://assets/textures/moscow_wall_art.png"
const GROUND_ATLAS_PATH := "res://assets/textures/moscow_ground_decals.png"
const WallShader := preload("res://scripts/wall_decal.gdshader")
const GroundShader := preload("res://scripts/ground_decal.gdshader")

static var _wall_tex: Texture2D
static var _ground_tex: Texture2D
static var _wall_mat: ShaderMaterial
static var _ground_mat: ShaderMaterial

const W_TEX := 1024.0
const H_TEX := 1024.0
const G_TEX_W := 1024.0
const G_TEX_H := 512.0
const PAD := 4.0

const WALL_UVS := {
	"shop_coffee": Rect2(PAD / W_TEX, PAD / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"shop_apteka": Rect2((512.0 + PAD) / W_TEX, PAD / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"shop_bakery": Rect2(PAD / W_TEX, (128.0 + PAD) / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"shop_shaurma": Rect2((512.0 + PAD) / W_TEX, (128.0 + PAD) / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"shop_books": Rect2(PAD / W_TEX, (256.0 + PAD) / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"shop_barber": Rect2((512.0 + PAD) / W_TEX, (256.0 + PAD) / H_TEX, (512.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"plaque_bronnaya": Rect2(PAD / W_TEX, (384.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"plaque_spiridonovka": Rect2((256.0 + PAD) / W_TEX, (384.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"plaque_kozikha": Rect2((512.0 + PAD) / W_TEX, (384.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"plaque_tszh": Rect2((768.0 + PAD) / W_TEX, (384.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (128.0 - PAD * 2.0) / H_TEX),
	"poster_tszh": Rect2(PAD / W_TEX, (512.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"poster_sprint": Rect2((256.0 + PAD) / W_TEX, (512.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"poster_flyers": Rect2((512.0 + PAD) / W_TEX, (512.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"poster_concert": Rect2((768.0 + PAD) / W_TEX, (512.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"graffiti_tsoi": Rect2(PAD / W_TEX, (768.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"graffiti_vibe": Rect2((256.0 + PAD) / W_TEX, (768.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"mural_soviet": Rect2((512.0 + PAD) / W_TEX, (768.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
	"graffiti_nopark": Rect2((768.0 + PAD) / W_TEX, (768.0 + PAD) / H_TEX, (256.0 - PAD * 2.0) / W_TEX, (256.0 - PAD * 2.0) / H_TEX),
}

const GROUND_UVS := {
	"road_arrow": Rect2(PAD / G_TEX_W, PAD / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"road_bus_a": Rect2((256.0 + PAD) / G_TEX_W, PAD / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"road_manhole": Rect2((512.0 + PAD) / G_TEX_W, PAD / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"road_drain": Rect2((768.0 + PAD) / G_TEX_W, PAD / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"walk_hopscotch": Rect2(PAD / G_TEX_W, (256.0 + PAD) / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"walk_leaves": Rect2((256.0 + PAD) / G_TEX_W, (256.0 + PAD) / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"walk_papers": Rect2((512.0 + PAD) / G_TEX_W, (256.0 + PAD) / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
	"walk_scooter_zone": Rect2((768.0 + PAD) / G_TEX_W, (256.0 + PAD) / G_TEX_H, (256.0 - PAD * 2.0) / G_TEX_W, (256.0 - PAD * 2.0) / G_TEX_H),
}

const SHOP_KEYS := ["shop_coffee", "shop_apteka", "shop_bakery", "shop_shaurma", "shop_books", "shop_barber"]
const PLAQUE_KEYS := ["plaque_bronnaya", "plaque_spiridonovka", "plaque_kozikha", "plaque_tszh"]
const POSTER_KEYS := ["poster_tszh", "poster_sprint", "poster_flyers", "poster_concert"]
const HERO_GABLE_KEYS := [
	"mural_soviet", "graffiti_tsoi", "poster_tszh", "graffiti_vibe",
	"poster_sprint", "poster_concert", "poster_flyers", "graffiti_nopark"
]


static func clear_cache() -> void:
	_wall_tex = null
	_ground_tex = null
	_wall_mat = null
	_ground_mat = null


static func _get_wall_mat() -> ShaderMaterial:
	if _wall_tex == null and ResourceLoader.exists(WALL_ATLAS_PATH):
		_wall_tex = load(WALL_ATLAS_PATH) as Texture2D
	if _wall_mat == null:
		_wall_mat = ShaderMaterial.new()
		_wall_mat.shader = WallShader
		if _wall_tex != null:
			_wall_mat.set_shader_parameter("albedo_tex", _wall_tex)
	return _wall_mat


static func _get_ground_mat() -> ShaderMaterial:
	if _ground_tex == null and ResourceLoader.exists(GROUND_ATLAS_PATH):
		_ground_tex = load(GROUND_ATLAS_PATH) as Texture2D
	if _ground_mat == null:
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = GroundShader
		if _ground_tex != null:
			_ground_mat.set_shader_parameter("albedo_tex", _ground_tex)
	return _ground_mat


static func _add_wall_quad(
	st: SurfaceTool,
	center: Vector3,
	normal: Vector3,
	width: float,
	height: float,
	uv_rect: Rect2,
	glow: float = 0.0,
	tint: Color = Color.WHITE
) -> void:
	var n := normal.normalized()
	# On South (+Z): right = (+1, 0, 0); on East (+X): right = (0, 0, -1).
	# Facing camera at (+30, +52, +42), both read left-to-right!
	var right := Vector3.UP.cross(n).normalized()
	var up := Vector3.UP
	var hw := width * 0.5
	var hh := height * 0.5
	var tl := center - right * hw + up * hh
	var tr := center + right * hw + up * hh
	var br := center + right * hw - up * hh
	var bl := center - right * hw - up * hh

	var u0 := uv_rect.position.x
	var v0 := uv_rect.position.y
	var u1 := uv_rect.end.x
	var v1 := uv_rect.end.y
	var vcol := Color(tint.r, tint.g, tint.b, clampf(glow, 0.0, 1.0))

	st.set_normal(n)
	st.set_color(vcol)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(tl)
	st.set_uv(Vector2(u1, v0))
	st.add_vertex(tr)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(br)

	st.set_uv(Vector2(u0, v0))
	st.add_vertex(tl)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(br)
	st.set_uv(Vector2(u0, v1))
	st.add_vertex(bl)


static func _add_ground_quad(
	st: SurfaceTool,
	pos: Vector3,
	width: float,
	depth: float,
	yaw: float,
	uv_rect: Rect2,
	alpha: float = 0.90,
	tint: Color = Color.WHITE
) -> void:
	var right := Vector3(cos(yaw), 0.0, sin(yaw))
	var down := Vector3(-sin(yaw), 0.0, cos(yaw))
	var hw := width * 0.5
	var hd := depth * 0.5
	var tl := pos - right * hw - down * hd
	var tr := pos + right * hw - down * hd
	var br := pos + right * hw + down * hd
	var bl := pos - right * hw + down * hd

	var u0 := uv_rect.position.x
	var v0 := uv_rect.position.y
	var u1 := uv_rect.end.x
	var v1 := uv_rect.end.y
	var vcol := Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0))

	st.set_normal(Vector3.UP)
	st.set_color(vcol)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(tl)
	st.set_uv(Vector2(u1, v0))
	st.add_vertex(tr)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(br)

	st.set_uv(Vector2(u0, v0))
	st.add_vertex(tl)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(br)
	st.set_uv(Vector2(u0, v1))
	st.add_vertex(bl)


static func _make_mesh_node(node_name: String, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func populate(parent: Node3D, grid: Node, map_kind: String = "center") -> void:
	var DistrictArt := preload("res://scripts/district_art.gd")
	var old := parent.get_node_or_null("WallArtDecals")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	DistrictArt.ruin_decal_nodes.clear()

	var holder := Node3D.new()
	holder.name = "WallArtDecals"
	parent.add_child(holder)

	var wall_mat := _get_wall_mat()
	var ground_mat := _get_ground_mat()
	var step: float = grid.STEP
	var mid := str(grid.get("map_id"))

	# 1. Per-Ruin wall art meshes (hidden cleanly when a ruin is demolished)
	for idx in grid.ruins.size():
		var plot: Rect2i = grid.ruins[idx]
		var rotated := plot.size.y > plot.size.x
		var scale_w := 0.86 if map_kind == "biome" else 0.87
		var scale_d := 0.82 if map_kind == "biome" else 0.83
		var w := maxf(float(plot.size.x), float(plot.size.y)) * step * scale_w
		var d := minf(float(plot.size.x), float(plot.size.y)) * step * scale_d
		var wx := d if rotated else w
		var wz := w if rotated else d
		var center: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
		var seed_v := plot.position.x * 5 + plot.position.y * 11 if map_kind == "center" else plot.position.x * 7 + plot.position.y * 13

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count_quads := 0

		if map_kind == "patriki" and idx < 3:
			# Street barricade gets bold weathered TSZH/scooter stencil sign on front
			var bkey: String = ["graffiti_nopark", "poster_tszh", "poster_flyers"][idx % 3]
			_add_wall_quad(st, center + Vector3(0.0, 0.54, d * 0.24 + 0.27), Vector3(0.0, 0.0, 1.0), 0.92, 0.92, WALL_UVS[bkey], 0.0)
			count_quads += 1
		else:
			var south := (plot.position.y > 26) if map_kind == "patriki" else ((center.z > 3.0) if map_kind == "center" else ((seed_v % 2) == 0))
			var is_panel := (map_kind == "center" and center.x > 8.0 and center.z < 1.0)
			var is_clean_facade := (map_kind == "biome" and mid in ["mkad_highway", "msu_hills"])
			var is_factory := (map_kind == "center" and center.z > 3.0 and center.x < 6.0 and posmod(seed_v, 5) != 0) or (map_kind == "biome" and mid == "zil_factory")
			var is_cyber := (map_kind == "biome" and mid in ["moscow_city", "ostankino", "kremlin_finale"])
			var design := posmod(int(hash(seed_v)), 6)
			var floors := 2 if (south or w < 5.2) and design not in [2, 3] else 3
			var eaves := 0.34 + floors * 0.94

			var has_front_led: bool = ("led_facade_ruins" in grid) and (grid.led_facade_ruins as Dictionary).has(idx)
			if is_clean_facade:
				# Modern corrugated MKAD warehouses & Stalinist MSU faculty wings stay crisp without Patriki shop decals
				continue
			elif is_cyber:
				var cyber_h := 3.6
				if not has_front_led:
					var pkey: String = ["poster_sprint", "graffiti_vibe", "poster_concert"][posmod(seed_v, 3)]
					_add_wall_quad(st, center + Vector3(0.0, cyber_h * 0.42, wz * 0.5 + 0.16), Vector3(0.0, 0.0, 1.0), minf(1.55, wx * 0.45), 1.35, WALL_UVS[pkey], 0.55)
					count_quads += 1
				_add_wall_quad(st, center + Vector3(wx * 0.5 + 0.16, cyber_h * 0.44, 0.0), Vector3(1.0, 0.0, 0.0), minf(1.55, wz * 0.45), 1.35, WALL_UVS["graffiti_vibe"], 0.65)
				count_quads += 1
			elif is_panel:
				# Multi-story panel blocks: ground-floor shop fascias + huge gable murals/graffiti!
				var bframe := Transform3D(Basis(Vector3.UP, PI * 0.5 if rotated else 0.0), center)
				var f_norm := (bframe.basis * Vector3(0.0, 0.0, 1.0)).normalized()
				var g_local_dir := Vector3(-1.0 if rotated else 1.0, 0.0, 0.0)
				var g_norm := (bframe.basis * g_local_dir).normalized()
				if not has_front_led:
					var skey: String = SHOP_KEYS[posmod(seed_v + idx, SHOP_KEYS.size())]
					_add_wall_quad(st, bframe * Vector3(w * 0.16, 1.18, d * 0.5 + 0.18), f_norm, minf(2.45, w * 0.46), 0.52, WALL_UVS[skey], 0.65)
					count_quads += 1
				var gkey: String = HERO_GABLE_KEYS[posmod(seed_v * 3 + idx, HERO_GABLE_KEYS.size())]
				_add_wall_quad(st, bframe * Vector3(g_local_dir.x * (w * 0.5 + 0.16), 2.05, 0.0), g_norm, minf(2.35, d * 0.60), 1.85, WALL_UVS[gkey], 0.0)
				count_quads += 1
			elif is_factory:
				var fframe := Transform3D(Basis(Vector3.UP, PI * 0.5 if rotated else 0.0), center)
				var f_norm := (fframe.basis * Vector3(0.0, 0.0, 1.0)).normalized()
				var g_local_dir := Vector3(-1.0 if rotated else 1.0, 0.0, 0.0)
				var g_norm := (fframe.basis * g_local_dir).normalized()
				if not has_front_led:
					var fkey: String = ["mural_soviet", "graffiti_tsoi", "poster_tszh", "graffiti_nopark"][posmod(seed_v + idx, 4)]
					_add_wall_quad(st, fframe * Vector3(0.0, 1.12, d * 0.5 + 0.20), f_norm, minf(1.95, w * 0.48), 1.28, WALL_UVS[fkey], 0.0)
					count_quads += 1
				_add_wall_quad(st, fframe * Vector3(g_local_dir.x * (w * 0.5 + 0.18), 1.08, d * 0.18), g_norm, 1.25, 1.25, WALL_UVS["poster_flyers"], 0.0)
				count_quads += 1
			else:
				# Standard / Patriki / Townhouse 6-archetype blocks (local space transformed cleanly for rotated blocks)
				var bframe := Transform3D(Basis(Vector3.UP, PI * 0.5 if rotated else 0.0), center)
				var front_norm := (bframe.basis * Vector3(0.0, 0.0, 1.0)).normalized()
				var gable_sign := -1.0 if rotated else 1.0
				var gable_norm := (bframe.basis * Vector3(gable_sign, 0.0, 0.0)).normalized()

				var front_x_shift := 0.0
				var front_avail_w := w
				if design == 1:
					front_x_shift = -w * 0.18
					front_avail_w = w * 0.60
				elif design == 5:
					front_x_shift = -w * 0.16
					front_avail_w = w * 0.64
				elif design == 0:
					front_x_shift = -w * 0.30 if rotated else w * 0.30
					front_avail_w = w * 0.36

				var front_z := d * 0.5 + 0.165

				# Shopfront fascia or street poster on local +Z facade (skipped if facade LED screen is mounted!)
				if not has_front_led:
					var wall_roll := posmod(seed_v + idx, 5)
					if wall_roll in [1, 2] and front_avail_w >= 2.0:
						var skey: String = SHOP_KEYS[posmod(seed_v + idx, SHOP_KEYS.size())]
						var fw := clampf(front_avail_w * 0.70, 1.45, 2.45)
						var fy := 1.28 if design != 3 else 1.46
						_add_wall_quad(st, bframe * Vector3(front_x_shift, fy, front_z), front_norm, fw, 0.50, WALL_UVS[skey], 0.58)
						count_quads += 1
					elif wall_roll == 3:
						var pkey: String = POSTER_KEYS[posmod(seed_v + idx, POSTER_KEYS.size())]
						var px := front_x_shift + (0.0 if design == 0 else -front_avail_w * 0.22)
						_add_wall_quad(st, bframe * Vector3(px, 0.94, front_z), front_norm, 1.02, 1.02, WALL_UVS[pkey], 0.0)
						count_quads += 1

					# Enamel Moscow street plaque on corner of local +Z facade
					if posmod(seed_v + idx * 2, 5) == 0 and front_avail_w >= 2.2:
						var qkey: String = PLAQUE_KEYS[posmod(seed_v + idx, PLAQUE_KEYS.size())]
						var qx := front_x_shift + front_avail_w * 0.34
						var qy := 2.02 if eaves > 2.3 else 1.66
						if design == 0:
							qx = w * 0.36 if rotated else -w * 0.36
						_add_wall_quad(st, bframe * Vector3(qx, qy, front_z), front_norm, 0.90, 0.44, WALL_UVS[qkey], 0.08)
						count_quads += 1

				# Occasional camera-facing gable mural on blank side walls
				if posmod(seed_v * 5 + idx, 5) == 0:
					var gable_z_shift := 0.0
					var gable_h := eaves
					var gable_x := gable_sign * (w * 0.5 + 0.165)
					if not rotated and design == 1:
						gable_z_shift = -d * 0.06
						gable_h = eaves * 0.72
					elif not rotated and design == 5:
						gable_h = 0.34 + 0.94 * 1.45

					var gkey: String = HERO_GABLE_KEYS[posmod(seed_v + idx * 3, HERO_GABLE_KEYS.size())]
					var is_wide_mural := (gkey == "mural_soviet" or gkey == "graffiti_tsoi" or gkey == "graffiti_vibe")
					var gw := clampf(d * (0.58 if is_wide_mural else 0.44), 1.15, 2.20)
					var gh := minf(gable_h * 0.68, 1.72 if is_wide_mural else 1.32)
					var gy := clampf(gable_h * 0.54, 0.85, gable_h - gh * 0.5 - 0.14)
					_add_wall_quad(st, bframe * Vector3(gable_x, gy, gable_z_shift), gable_norm, gw, gh, WALL_UVS[gkey], 0.0)
					count_quads += 1

		if count_quads > 0:
			var mi := _make_mesh_node("RuinDecal_%d" % idx, st, wall_mat)
			holder.add_child(mi)
			DistrictArt.ruin_decal_nodes[idx] = mi

	# 2. Hero Landmark Wall Art (Patriki Bistro / Pavilion & Biome Landmarks)
	var lm_st := SurfaceTool.new()
	lm_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lm_count := 0
	if map_kind == "patriki" and grid.landmark_plots.has("cafe_row"):
		var cafe_p: Rect2i = grid.landmark_plots["cafe_row"]
		var cafe: Vector3 = (grid.cell_center(cafe_p.position) + grid.cell_center(cafe_p.end - Vector2i.ONE)) * 0.5
		_add_wall_quad(lm_st, cafe + Vector3(0.0, 2.02, 0.76), Vector3(0.0, 0.0, 1.0), 3.65, 0.68, WALL_UVS["shop_coffee"], 0.78)
		_add_wall_quad(lm_st, cafe + Vector3(3.72, 1.56, -0.45), Vector3(1.0, 0.0, 0.0), 1.15, 0.56, WALL_UVS["plaque_bronnaya"], 0.12)
		_add_wall_quad(lm_st, cafe + Vector3(-2.72, 1.05, 0.76), Vector3(0.0, 0.0, 1.0), 0.92, 0.92, WALL_UVS["poster_concert"], 0.0)
		lm_count += 3
	if map_kind == "patriki" and grid.landmark_plots.has("pavilion"):
		var pav_p: Rect2i = grid.landmark_plots["pavilion"]
		var pav: Vector3 = (grid.cell_center(pav_p.position) + grid.cell_center(pav_p.end - Vector2i.ONE)) * 0.5
		_add_wall_quad(lm_st, pav + Vector3(2.38, 1.58, -0.35), Vector3(1.0, 0.0, 0.0), 1.05, 0.52, WALL_UVS["plaque_tszh"], 0.12)
		_add_wall_quad(lm_st, pav + Vector3(2.38, 0.96, 0.55), Vector3(1.0, 0.0, 0.0), 0.96, 0.96, WALL_UVS["poster_tszh"], 0.0)
		lm_count += 2
	if map_kind == "biome":
		for lname: String in grid.landmark_plots:
			var lp: Rect2i = grid.landmark_plots[lname]
			var lc: Vector3 = (grid.cell_center(lp.position) + grid.cell_center(lp.end - Vector2i.ONE)) * 0.5
			if lname == "arbat_stage":
				_add_wall_quad(lm_st, lc + Vector3(0.0, 2.05, -0.95), Vector3(0.0, 0.0, 1.0), 2.1, 2.1, WALL_UVS["graffiti_tsoi"], 0.25)
				lm_count += 1
			elif lname == "mkad_warehouse":
				_add_wall_quad(lm_st, lc + Vector3(0.0, 2.15, float(lp.size.y) * step * 0.42), Vector3(0.0, 0.0, 1.0), 2.8, 1.85, WALL_UVS["mural_soviet"], 0.10)
				lm_count += 1
			elif lname == "city_datacenter":
				_add_wall_quad(lm_st, lc + Vector3(0.0, 1.85, float(lp.size.y) * step * 0.44), Vector3(0.0, 0.0, 1.0), 2.3, 1.8, WALL_UVS["graffiti_vibe"], 0.62)
				lm_count += 1
	if lm_count > 0:
		holder.add_child(_make_mesh_node("LandmarkDecals", lm_st, wall_mat))

	# 3. Ground & Street Decals (single batched transparent mesh at y = 0.034m)
	var g_st := SurfaceTool.new()
	g_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g_count := 0
	var sidewalk_decal_cells: Array[Vector2i] = []
	var TILE_ASH := 0
	var TILE_ROAD := 1
	var spawn0: Vector2i = grid.SPAWN_CELLS[0]
	var spawn1: Vector2i = grid.SPAWN_CELLS[1]

	var cells_n: int = int(grid.CELLS)
	for z in range(2, cells_n - 2):
		for x in range(2, cells_n - 2):
			var c := Vector2i(x, z)
			if c.distance_to(spawn0) < 4.2 or c.distance_to(spawn1) < 4.2:
				continue
			var k: int = int(grid.kind_at(c))
			var pos: Vector3 = grid.cell_center(c) + Vector3(0.0, 0.034, 0.0)
			var h := posmod(x * 73 + z * 137 + x * z * 19, 997)

			if k == TILE_ROAD:
				var in_patriki_promenade: bool = (map_kind == "patriki" and (grid.park_rect as Rect2i).has_point(c))
				var horiz: bool = (int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD and int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD)
				var vert: bool = (int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD and int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD)
				var is_city_map: bool = str(grid.map_id) == "moscow_city"
				if horiz and vert:
					if not is_city_map and h % 113 == 3 and not in_patriki_promenade:
						_add_ground_quad(g_st, pos, 0.82, 0.82, 0.0, GROUND_UVS["road_manhole"], 0.78)
						g_count += 1
					continue
				if not horiz and not vert:
					continue
				if in_patriki_promenade:
					continue
				var yaw := 0.0 if horiz else PI * 0.5
				var clear_lane := false
				if (horiz and z % 2 == 1 and x % 9 == 4) or (vert and x % 2 == 1 and z % 9 == 4):
					var step_dir := Vector2i.RIGHT if horiz else Vector2i.DOWN
					var perp_dir := Vector2i.DOWN if horiz else Vector2i.RIGHT
					clear_lane = true
					for off: int in [-2, -1, 1, 2]:
						var nc: Vector2i = c + step_dir * off
						if not grid.is_inside(nc) or int(grid.kind_at(nc)) != TILE_ROAD:
							clear_lane = false
							break
						if int(grid.kind_at(nc + perp_dir)) == TILE_ROAD and int(grid.kind_at(nc - perp_dir)) == TILE_ROAD:
							clear_lane = false
							break
				if not is_city_map and h % 131 == 5:
					_add_ground_quad(g_st, pos + Vector3(0.25, 0.0, -0.25), 0.84, 0.84, yaw, GROUND_UVS["road_manhole"], 0.80)
					g_count += 1
				elif clear_lane:
					_add_ground_quad(g_st, pos, 1.08, 1.08, yaw, GROUND_UVS["road_arrow"], 0.80)
					g_count += 1
				elif h % 23 == 7:
					var touch_curb := false
					var d_off := Vector3.ZERO
					if horiz:
						if grid.kind_at(c + Vector2i.DOWN) == TILE_ASH:
							touch_curb = true
							d_off = Vector3(0.0, 0.0, 0.58)
						elif grid.kind_at(c + Vector2i.UP) == TILE_ASH:
							touch_curb = true
							d_off = Vector3(0.0, 0.0, -0.58)
					else:
						if grid.kind_at(c + Vector2i.RIGHT) == TILE_ASH:
							touch_curb = true
							d_off = Vector3(0.58, 0.0, 0.0)
						elif grid.kind_at(c + Vector2i.LEFT) == TILE_ASH:
							touch_curb = true
							d_off = Vector3(-0.58, 0.0, 0.0)
					if touch_curb:
						_add_ground_quad(g_st, pos + d_off, 0.78, 0.56, yaw, GROUND_UVS["road_drain"], 0.90)
						g_count += 1
			elif k == TILE_ASH and not grid.is_square(c):
				if ("prop_cells" in grid) and (grid.prop_cells as Dictionary).has(c):
					continue
				var near_metro := false
				for mc: Vector2i in grid.metro_cells:
					if c.distance_to(mc) < 2.2:
						near_metro = true
						break
				if near_metro:
					continue
				var near_road := false
				for dvec: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if grid.kind_at(c + dvec) == TILE_ROAD:
						near_road = true
						break
				if grid.is_park(c) and h % 11 == 2:
					_add_ground_quad(g_st, pos, 1.88, 1.88, float(h % 7) * 0.9, GROUND_UVS["walk_leaves"], 0.90)
					sidewalk_decal_cells.append(c)
					g_count += 1
				elif near_road and h % 31 == 9:
					_add_ground_quad(g_st, pos, 1.52, 1.52, 0.0, GROUND_UVS["walk_scooter_zone"], 0.85)
					sidewalk_decal_cells.append(c)
					g_count += 1
				elif not grid.is_park(c) and near_road and h % 37 == 14:
					_add_ground_quad(g_st, pos, 1.55, 1.55, 0.08 if h % 2 == 0 else -0.08, GROUND_UVS["walk_hopscotch"], 0.84)
					sidewalk_decal_cells.append(c)
					g_count += 1
				elif near_road and h % 27 == 19:
					_add_ground_quad(g_st, pos, 1.28, 1.28, float(h % 5) * 1.1, GROUND_UVS["walk_papers"], 0.82)
					sidewalk_decal_cells.append(c)
					g_count += 1

	# Extra golden autumn leaf clusters around Patriki pond promenade benches
	if map_kind == "patriki":
		for lc_cell: Vector2 in [
			Vector2(17.5, 17.5), Vector2(30.5, 17.5), Vector2(17.5, 30.5),
			Vector2(30.5, 30.5), Vector2(22.0, 17.4), Vector2(26.0, 30.6),
			Vector2(39.0, 37.2), Vector2(41.5, 39.2)
		]:
			var lpos := Vector3(lc_cell.x * 2.0 - 48.0, 0.036, lc_cell.y * 2.0 - 48.0)
			var lc_grid: Vector2i = grid.world_to_cell(lpos)
			if ("prop_cells" in grid) and (grid.prop_cells as Dictionary).has(lc_grid):
				continue
			_add_ground_quad(g_st, lpos, 1.95, 1.95, lc_cell.x * 0.7, GROUND_UVS["walk_leaves"], 0.92)
			sidewalk_decal_cells.append(lc_grid)
			g_count += 1

	if g_count > 0:
		var g_node := _make_mesh_node("GroundDecals", g_st, ground_mat)
		g_node.set_meta("sidewalk_decal_cells", sidewalk_decal_cells)
		holder.add_child(g_node)
