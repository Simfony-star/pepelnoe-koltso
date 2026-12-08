extends RefCounted

# Multi-layered 3D vehicle & turret night lighting rig:
#   1. Depth-projected 3D twin automotive spotlight volume (headlight_projector.gdshader)
#      that wraps onto streets, bridges, concrete slabs, craters, walls, and units.
#   2. Physical headlamp lens flares + anamorphic glare streaks + 3D sloped volumetric
#      mist shafts + rear ruby tail-lights anchored to exact Blender .glb sockets.

const ProjShader := preload("res://scripts/headlight_projector.gdshader")
const VolShader := preload("res://scripts/headlight_volumetric.gdshader")

const SPECS := {
	"buggy": {
		"lx": -0.31, "rx": 0.31, "ly": 0.49, "lz": 0.90,
		"tx": 0.33, "ty": 0.48, "tz": -0.93,
		"range": 6.8, "sx": 0.27, "sy": 0.19, "gain": 0.72, "twin": true
	},
	"neuro": {
		"lx": -0.58, "rx": 0.58, "ly": 0.56, "lz": 0.93,
		"tx": 0.62, "ty": 0.48, "tz": -0.93,
		"range": 7.5, "sx": 0.26, "sy": 0.19, "gain": 0.74, "twin": true
	},
	"apc": {
		"lx": -0.48, "rx": 0.48, "ly": 0.55, "lz": 0.94,
		"tx": 0.50, "ty": 0.56, "tz": -0.99,
		"range": 7.2, "sx": 0.28, "sy": 0.20, "gain": 0.74, "twin": true
	},
	"craft": {
		"lx": -0.66, "rx": 0.66, "ly": 0.55, "lz": 0.99,
		"tx": 0.66, "ty": 0.54, "tz": -0.97,
		"range": 7.8, "sx": 0.29, "sy": 0.20, "gain": 0.78, "twin": true
	},
	"carrier": {
		"lx": -0.68, "rx": 0.68, "ly": 0.58, "lz": 1.14,
		"tx": 0.72, "ty": 0.56, "tz": -1.12,
		"range": 8.4, "sx": 0.30, "sy": 0.20, "gain": 0.80, "twin": true
	},
	"howitzer": {
		"lx": -0.72, "rx": 0.72, "ly": 0.60, "lz": 1.18,
		"tx": 0.72, "ty": 0.58, "tz": -1.15,
		"range": 8.8, "sx": 0.30, "sy": 0.21, "gain": 0.82, "twin": true
	},
	"eva_mech": {
		"lx": -0.18, "rx": 0.18, "ly": 2.35, "lz": 0.34,
		"tx": 0.25, "ty": 1.92, "tz": -0.68,
		"range": 10.5, "sx": 0.34, "sy": 0.24, "gain": 0.92, "twin": true
	},
	"gendo_mech": {
		"lx": -0.22, "rx": 0.22, "ly": 3.05, "lz": 0.42,
		"tx": 0.32, "ty": 2.48, "tz": -0.82,
		"range": 11.5, "sx": 0.38, "sy": 0.26, "gain": 0.98, "twin": true
	},
	"mammoth_zhek": {
		"lx": -0.82, "rx": 0.82, "ly": 0.74, "lz": 1.28,
		"tx": 0.82, "ty": 0.68, "tz": -1.26,
		"range": 9.8, "sx": 0.34, "sy": 0.24, "gain": 0.90, "twin": true
	},
	"scout": {
		"lx": 0.0, "rx": 0.0, "ly": 0.63, "lz": 0.54,
		"tx": 0.0, "ty": 0.21, "tz": -0.53,
		"range": 5.3, "sx": 0.24, "sy": 0.18, "gain": 0.52, "twin": false
	},
	"harvester_0": {
		"lx": -0.40, "rx": 0.02, "ly": 0.67, "lz": 0.71,
		"tx": 0.54, "ty": 0.56, "tz": -0.90,
		"range": 6.9, "sx": 0.31, "sy": 0.21, "gain": 0.76, "twin": true
	},
	"harvester_1": {
		"lx": -0.02, "rx": 0.40, "ly": 0.67, "lz": 0.71,
		"tx": 0.54, "ty": 0.56, "tz": -0.90,
		"range": 6.9, "sx": 0.31, "sy": 0.21, "gain": 0.76, "twin": true
	},
	"turret": {
		"lx": 0.0, "rx": 0.0, "ly": 0.24, "lz": 0.42,
		"tx": 0.0, "ty": 0.0, "tz": 0.0,
		"range": 7.8, "sx": 0.23, "sy": 0.22, "gain": 0.56, "twin": false, "turret": true
	},
	"alisa_hero": {
		"lx": 0.16, "rx": 0.16, "ly": 1.15, "lz": 0.35,
		"tx": 0.0, "ty": 0.0, "tz": 0.0,
		"range": 9.8, "sx": 0.22, "sy": 0.20, "gain": 0.85, "twin": false, "no_tail": true
	},
	"streamer": {
		"lx": 0.15, "rx": 0.15, "ly": 1.10, "lz": 0.32,
		"tx": 0.0, "ty": 0.0, "tz": 0.0,
		"range": 8.4, "sx": 0.20, "sy": 0.18, "gain": 0.68, "twin": false, "no_tail": true
	},
	"survivor": {
		"lx": 0.15, "rx": 0.15, "ly": 1.10, "lz": 0.32,
		"tx": 0.0, "ty": 0.0, "tz": 0.0,
		"range": 8.0, "sx": 0.20, "sy": 0.18, "gain": 0.64, "twin": false, "no_tail": true
	},
	"barista": {
		"lx": 0.15, "rx": 0.15, "ly": 1.10, "lz": 0.32,
		"tx": 0.0, "ty": 0.0, "tz": 0.0,
		"range": 8.0, "sx": 0.20, "sy": 0.18, "gain": 0.64, "twin": false, "no_tail": true
	}
}

static var _proj_meshes: Dictionary = {}
static var _vol_meshes: Dictionary = {}
static var _tracked_mats: Array[ShaderMaterial] = []
static var _current_intensity := 0.0


static func set_night(nf: float) -> void:
	var intensity := smoothstep(0.14, 0.72, nf)
	_current_intensity = intensity
	for m: ShaderMaterial in _tracked_mats:
		if is_instance_valid(m):
			m.set_shader_parameter("night_intensity", intensity)


static func make_pool_material(outer_col: Color, core_col: Color, priority: int = 8) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = VolShader
	mat.render_priority = priority
	mat.set_shader_parameter("radial_pool", true)
	mat.set_shader_parameter("outer_tint", outer_col)
	mat.set_shader_parameter("core_tint", core_col)
	mat.set_shader_parameter("night_intensity", _current_intensity)
	_tracked_mats.append(mat)
	return mat


static func _palette(faction: int) -> PackedColorArray:
	if faction == 0:
		# Syndicate: crisp ice-cyan / xenon-white LED
		return PackedColorArray([Color("#72f7e2"), Color("#f2fffc")])
	# Order: warm golden halogen / tungsten-ivory
	return PackedColorArray([Color("#ffc96b"), Color("#fff7e0")])


static func attach_unit(body: Node3D, model: Node3D, kind: String, faction: int, color_slot: int = -1) -> Dictionary:
	var cslot: int = faction if color_slot < 0 else clampi(color_slot, 0, 1)
	var profile_key := kind
	if kind == "harvester":
		profile_key = "harvester_%d" % (1 if faction == 1 else 0)
	if not SPECS.has(profile_key):
		return {}
	var cache_key := "%s_%d" % [profile_key, cslot]
	_ensure_profile(cache_key, SPECS[profile_key], cslot)

	var proj := MeshInstance3D.new()
	proj.name = "HeadlightProjector"
	proj.mesh = _proj_meshes[cache_key]
	proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proj.extra_cull_margin = 4.0
	proj.visible = _current_intensity > 0.01
	body.add_child(proj)

	var vol := MeshInstance3D.new()
	vol.name = "HeadlightVolumetric"
	vol.mesh = _vol_meshes[cache_key]
	vol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vol.extra_cull_margin = 2.0
	vol.visible = _current_intensity > 0.01
	model.add_child(vol)

	return {"proj": proj, "vol": vol}


static func attach_turret(head: Node3D, faction: int) -> Dictionary:
	if not is_instance_valid(head):
		return {}
	return attach_unit(head, head, "turret", faction)


static func _ensure_profile(cache_key: String, spec: Dictionary, faction: int) -> void:
	if _proj_meshes.has(cache_key):
		return
	var cols := _palette(faction)
	var outer_c: Color = cols[0]
	var core_c: Color = cols[1]
	var reach := float(spec.range)
	var sx := float(spec.sx)
	var sy := float(spec.sy)
	var lx := float(spec.lx)
	var rx := float(spec.rx)
	var ly := float(spec.ly)
	var lz := float(spec.lz)
	var is_turret: bool = bool(spec.get("turret", false))

	# 1. Bounding box & ShaderMaterial for 3D depth-projected twin spotlights
	var half_w := maxf(absf(lx), absf(rx)) + reach * sx + 0.65
	var half_h := 1.65 if is_turret else 1.50
	var half_d := reach * 0.5 + 0.25
	var center_y := -0.25 if is_turret else 0.22
	var center_z := lz + reach * 0.5

	var pmat := ShaderMaterial.new()
	pmat.shader = ProjShader
	pmat.render_priority = 12
	pmat.set_shader_parameter("gl_depth", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	pmat.set_shader_parameter("night_intensity", _current_intensity)
	pmat.set_shader_parameter("outer_tint", outer_c)
	pmat.set_shader_parameter("core_tint", core_c)
	pmat.set_shader_parameter("lamp_pos_lr", Vector4(lx, rx, ly, lz))
	pmat.set_shader_parameter("beam_shape", Vector4(reach, sx, sy, float(spec.gain)))
	pmat.set_shader_parameter("box_half", Vector3(half_w, half_h, half_d))
	pmat.set_shader_parameter("box_center", Vector3(0.0, center_y, center_z))
	_tracked_mats.append(pmat)

	var box := BoxMesh.new()
	box.size = Vector3(half_w * 2.0, half_h * 2.0, half_d * 2.0)
	# Shift box vertices into local box_center using ArrayMesh so MeshInstance3D stays at (0,0,0)
	var st_box := SurfaceTool.new()
	st_box.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box_arrays := box.surface_get_arrays(0)
	var bverts: PackedVector3Array = box_arrays[Mesh.ARRAY_VERTEX]
	var binds: PackedInt32Array = box_arrays[Mesh.ARRAY_INDEX]
	var shift := Vector3(0.0, center_y, center_z)
	for idx: int in binds:
		st_box.add_vertex(bverts[idx] + shift)
	st_box.set_material(pmat)
	_proj_meshes[cache_key] = st_box.commit()

	# 2. Volumetric 3D cones + Headlamp Lens Flares + Rear Ruby Tail Lights
	var vmat := ShaderMaterial.new()
	vmat.shader = VolShader
	vmat.render_priority = 14
	vmat.set_shader_parameter("radial_pool", false)
	vmat.set_shader_parameter("night_intensity", _current_intensity)
	vmat.set_shader_parameter("outer_tint", outer_c)
	vmat.set_shader_parameter("core_tint", core_c)
	_tracked_mats.append(vmat)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twin: bool = bool(spec.twin)
	var lamps := PackedVector3Array([Vector3(lx, ly, lz), Vector3(rx, ly, lz)]) if twin else PackedVector3Array([Vector3(lx, ly, lz)])
	var vol_len := reach * (0.48 if is_turret else 0.54)
	var end_y := -0.68 if is_turret else 0.05
	var flare_w := 0.25 if twin else 0.21
	var flare_h := 0.16 if twin else 0.14
	var far_w := 0.72 if twin else 0.56

	for lp: Vector3 in lamps:
		# Front lens core + horizontal glare streak (tilted toward RTS camera + top cross)
		var fc := lp + Vector3(0.0, 0.01, 0.028)
		_add_quad(st, fc, Vector3(flare_w, 0.0, 0.0), Vector3(0.0, 0.88, -0.47) * flare_h, Color(1.0, 1.0, 1.0, 0.70))
		_add_quad(st, fc, Vector3(flare_w * 1.25, 0.0, 0.0), Vector3(0.0, 0.28, 0.96) * flare_h, Color(0.85, 1.0, 1.0, 0.70))

		# Sloped 3D volumetric air cones (horizontal + vertical + crossed diagonals)
		var p0 := lp + Vector3(0.0, 0.0, 0.02)
		var out_x := clampf(lp.x, -1.0, 1.0) * 0.22
		var p1 := Vector3(lp.x + out_x, end_y, lp.z + vol_len)
		_add_ribbon(st, p0, p1, Vector3.RIGHT * 0.09, Vector3.RIGHT * far_w, Color(0.95, 1.0, 1.0, 0.40))
		_add_ribbon(st, p0, p1 + Vector3(0.0, 0.14, 0.0), Vector3.UP * 0.07, Vector3.UP * 0.26, Color(0.78, 1.0, 1.0, 0.40))
		var diag1 := Vector3(0.78, 0.62, 0.0).normalized()
		var diag2 := Vector3(0.78, -0.62, 0.0).normalized()
		_add_ribbon(st, p0, p1 + Vector3(0.0, 0.16, 0.0), diag1 * 0.08, diag1 * (far_w * 0.62), Color(0.55, 1.0, 1.0, 0.40))
		_add_ribbon(st, p0, p1 + Vector3(0.0, 0.16, 0.0), diag2 * 0.08, diag2 * (far_w * 0.62), Color(0.55, 1.0, 1.0, 0.40))

	# Rear ruby tail / brake lights
	if not is_turret and not bool(spec.get("no_tail", false)):
		var tx := float(spec.tx)
		var ty := float(spec.ty)
		var tz := float(spec.tz)
		var tails := PackedVector3Array([Vector3(-tx, ty, tz), Vector3(tx, ty, tz)]) if tx > 0.05 else PackedVector3Array([Vector3(0.0, ty, tz)])
		for tp: Vector3 in tails:
			var tc := tp + Vector3(0.0, 0.0, -0.025)
			_add_quad(st, tc, Vector3(0.16, 0.0, 0.0), Vector3(0.0, 0.86, 0.50) * 0.11, Color(1.0, 1.0, 1.0, 0.95))
			_add_quad(st, tc, Vector3(0.18, 0.0, 0.0), Vector3(0.0, 0.25, -0.96) * 0.11, Color(0.85, 1.0, 1.0, 0.95))

	st.set_material(vmat)
	_vol_meshes[cache_key] = st.commit()


static func _add_quad(st: SurfaceTool, center: Vector3, rx: Vector3, ry: Vector3, col: Color) -> void:
	var v0 := center - rx - ry
	var v1 := center + rx - ry
	var v2 := center + rx + ry
	var v3 := center - rx + ry
	var pts := PackedVector3Array([v0, v1, v2, v0, v2, v3])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	for i in 6:
		st.set_color(col)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


static func _add_ribbon(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: Vector3, r1: Vector3, col: Color) -> void:
	var a := p0 - r0
	var b := p0 + r0
	var c := p1 + r1
	var d := p1 - r1
	var pts := PackedVector3Array([a, b, c, a, c, d])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	for i in 6:
		st.set_color(col)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])
