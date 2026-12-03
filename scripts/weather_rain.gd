extends Node3D

# Dynamic Moscow weather: cycles between clear sky and light atmospheric rain showers,
# rendering 3D falling rain streaks around the camera and driving wet-pavement sheen.

const DROP_COUNT := 150
const CYCLE_SECONDS := 540.0 # 9 minutes per weather cycle
const RAIN_START_S := 450.0  # 7.5 minutes clear before a brief gentle shower
const RAIN_END_S := 502.0    # ~52s shower including smooth fade in/out

var rig: Node
var paving_mat: ShaderMaterial
var veg_wind_mats: Array[ShaderMaterial] = []
var rain_mesh: MultiMeshInstance3D
var rain_mat: StandardMaterial3D
var drops: Array[Vector4] = []
var cycle_time := 0.0
var rain_amount := 0.0
var wetness := 0.0
var underground := false
var forced_rain := -1.0
var quality_scale := 1.0
var active_drops := DROP_COUNT
var _last_wind_rain := -1.0
var _rng := RandomNumberGenerator.new()


func set_quality(q: int) -> void:
	quality_scale = 0.35 if q <= 0 else (0.75 if q == 1 else 1.0)
	active_drops = clampi(roundi(float(DROP_COUNT) * quality_scale), 1, DROP_COUNT)
	if is_instance_valid(rain_mesh) and rain_mesh.multimesh != null:
		rain_mesh.multimesh.visible_instance_count = active_drops


func apply_biome_weather(map_id: String) -> void:
	match map_id:
		"ostankino": forced_rain = 0.80
		"msu_hills": forced_rain = 0.65
		"kremlin_finale": forced_rain = 0.75
		_: forced_rain = -1.0


func setup(camera_rig: Node, scenery: Node3D) -> void:
	rig = camera_rig
	_rng.seed = 77193
	veg_wind_mats.clear()
	_last_wind_rain = -1.0
	if is_instance_valid(scenery):
		var ground := scenery.get_node_or_null("Улицы и площади") as MeshInstance3D
		if ground != null:
			paving_mat = ground.material_override as ShaderMaterial
		var canopies := scenery.get_node_or_null("Canopies") as MultiMeshInstance3D
		if canopies != null and canopies.multimesh != null and canopies.multimesh.mesh != null and canopies.multimesh.mesh.get_surface_count() > 0:
			var cmat := canopies.multimesh.mesh.surface_get_material(0) as ShaderMaterial
			if cmat != null:
				veg_wind_mats.append(cmat)
		for vname: String in ["RoadsideWeeds", "Wildflowers"]:
			var vnode := scenery.get_node_or_null(vname) as MultiMeshInstance3D
			if vnode != null and vnode.material_override is ShaderMaterial:
				veg_wind_mats.append(vnode.material_override as ShaderMaterial)
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 1.35, 0.035)
	rain_mat = StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rain_mat.albedo_color = Color(0.68, 0.82, 0.96, 0.0)
	box.material = rain_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = DROP_COUNT
	mm.visible_instance_count = active_drops
	drops.clear()
	for i in DROP_COUNT:
		drops.append(Vector4(
			_rng.randf_range(-24.0, 24.0),
			_rng.randf_range(0.0, 18.0),
			_rng.randf_range(-20.0, 20.0),
			_rng.randf_range(19.0, 27.0)
		))
	rain_mesh = MultiMeshInstance3D.new()
	rain_mesh.name = "MoscowRain"
	rain_mesh.multimesh = mm
	rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_mesh.visible = false
	add_child(rain_mesh)


func _process(delta: float) -> void:
	if underground:
		rain_amount = 0.0
		wetness = 0.0
		if is_instance_valid(rain_mesh):
			rain_mesh.visible = false
		return
	cycle_time = fmod(cycle_time + delta, CYCLE_SECONDS)
	# Clear for 7.5 minutes, brief gentle rain shower, smooth fade in/out
	var target_rain := forced_rain if forced_rain >= 0.0 else 0.0
	if forced_rain < 0.0 and cycle_time >= RAIN_START_S and cycle_time <= RAIN_END_S:
		target_rain = smoothstep(RAIN_START_S, RAIN_START_S + 10.0, cycle_time) * (1.0 - smoothstep(RAIN_END_S - 12.0, RAIN_END_S, cycle_time)) * 0.65
	rain_amount = lerpf(rain_amount, target_rain, clampf(delta * 0.65, 0.0, 1.0))
	var wet_rate := 0.18 if rain_amount > wetness else 0.06
	wetness = lerpf(wetness, rain_amount, clampf(delta * wet_rate, 0.0, 1.0))

	if paving_mat != null:
		paving_mat.set_shader_parameter("wetness", wetness)
	if absf(rain_amount - _last_wind_rain) > 0.025:
		_last_wind_rain = rain_amount
		var ws := 1.0 + rain_amount * 0.85
		for vm: ShaderMaterial in veg_wind_mats:
			if vm != null:
				vm.set_shader_parameter("wind_strength", ws)

	if not is_instance_valid(rain_mesh) or not is_instance_valid(rig):
		return
	if rain_amount < 0.02:
		rain_mesh.visible = false
		return
	rain_mesh.visible = true
	rain_mat.albedo_color = Color(0.72, 0.84, 0.98, 0.24 * rain_amount)
	var focus: Vector2 = rig.focus
	var tilt := Basis.from_euler(Vector3(0.0, 0.0, 0.14))
	var mm := rain_mesh.multimesh
	for i in active_drops:
		var d := drops[i]
		d.y -= d.w * delta
		d.x -= 2.4 * delta
		if d.y < 0.2:
			d.y = 18.0 + _rng.randf_range(0.0, 3.0)
			d.x = _rng.randf_range(-24.0, 24.0)
			d.z = _rng.randf_range(-20.0, 20.0)
		drops[i] = d
		mm.set_instance_transform(i, Transform3D(tilt, Vector3(focus.x + d.x, d.y, focus.y + d.z)))
