extends Node3D

const CLIP_SHADER := preload("res://scripts/metro_train_clip.gdshader")
const DUR_ARRIVE := 4.6
const DUR_DWELL := 5.5
const DUR_DEPART := 4.5
const DUR_WAIT := 3.2
const Z_START := -23.5
const Z_END := 23.5

var paused := false
var state := "arrive"
var state_t := 0.0
var train_z := -23.0

var _track_center := Vector3.ZERO
var _clip_min := -13.55
var _clip_max := 13.55
var _train_root: Node3D
var _north_sem_mat: StandardMaterial3D
var _south_sem_mat: StandardMaterial3D


func setup(track_center: Vector3, clip_z_min: float, clip_z_max: float) -> void:
	position = track_center
	_track_center = track_center
	_clip_min = track_center.z + clip_z_min
	_clip_max = track_center.z + clip_z_max

	if _train_root != null:
		_train_root.queue_free()
	_train_root = Node3D.new()
	_train_root.name = "AnimatedTrain"
	add_child(_train_root)

	var car_mesh := _build_clipped_car_mesh()
	if car_mesh != null:
		for i in 2:
			var cz := (float(i) - 0.5) * 9.55
			var mi := MeshInstance3D.new()
			mi.name = "Car_%d" % i
			mi.mesh = car_mesh
			mi.position = Vector3(0.0, 0.14, cz)
			if i == 0:
				mi.rotation.y = PI
			mi.extra_cull_margin = 6.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_train_root.add_child(mi)

	# Soft warm front rail highlight beam ahead of the lead cab
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = CLIP_SHADER
	beam_mat.set_shader_parameter("albedo_col", Color("#ffefba"))
	beam_mat.set_shader_parameter("metal_val", 0.0)
	beam_mat.set_shader_parameter("rough_val", 0.9)
	beam_mat.set_shader_parameter("emissive_col", Color("#ffe08a"))
	beam_mat.set_shader_parameter("emissive_str", 1.35)
	beam_mat.set_shader_parameter("clip_z_min", _clip_min)
	beam_mat.set_shader_parameter("clip_z_max", _clip_max)
	for lx: float in [-0.62, 0.62]:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.025, 2.2)
		bm.material = beam_mat
		var b_inst := MeshInstance3D.new()
		b_inst.name = "HeadlightBeam_%.1f" % lx
		b_inst.mesh = bm
		b_inst.position = Vector3(lx, 0.12, 0.5 * 9.55 + 5.75)
		b_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_train_root.add_child(b_inst)

	_north_sem_mat = _spawn_semaphore("NorthSemaphore", Vector3(1.52, 2.55, -13.90), Color("#4eff98"))
	_south_sem_mat = _spawn_semaphore("SouthSemaphore", Vector3(1.52, 2.55, 13.90), Color("#ff4238"))

	# Start mid-arrival so the player immediately sees active motion entering the hall
	state = "arrive"
	state_t = 1.6
	_apply_motion()
	_sync_semaphores()


func _build_clipped_car_mesh() -> ArrayMesh:
	var packed := load("res://assets/models/metro_train_car.glb") as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	var out_mesh: ArrayMesh = null
	if not meshes.is_empty():
		var src_mi := meshes[0] as MeshInstance3D
		if src_mi != null and src_mi.mesh != null:
			out_mesh = src_mi.mesh.duplicate() as ArrayMesh
			for s_idx in out_mesh.get_surface_count():
				var src_mat := out_mesh.surface_get_material(s_idx)
				var sm := ShaderMaterial.new()
				sm.shader = CLIP_SHADER
				sm.set_shader_parameter("clip_z_min", _clip_min)
				sm.set_shader_parameter("clip_z_max", _clip_max)
				if src_mat is BaseMaterial3D:
					var bm := src_mat as BaseMaterial3D
					sm.set_shader_parameter("albedo_col", bm.albedo_color)
					sm.set_shader_parameter("metal_val", bm.metallic)
					sm.set_shader_parameter("rough_val", bm.roughness)
					if bm.albedo_texture != null:
						sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
					if bm.normal_enabled and bm.normal_texture != null:
						sm.set_shader_parameter("normal_tex", bm.normal_texture)
						sm.set_shader_parameter("use_normal_map", 1.0)
						sm.set_shader_parameter("normal_strength", 0.85)
					else:
						sm.set_shader_parameter("use_normal_map", 0.0)
					if bm.emission_enabled:
						sm.set_shader_parameter("emissive_col", bm.emission)
						sm.set_shader_parameter("emissive_str", bm.emission_energy_multiplier)
					else:
						sm.set_shader_parameter("emissive_col", Color.BLACK)
						sm.set_shader_parameter("emissive_str", 0.0)
				out_mesh.surface_set_material(s_idx, sm)
	inst.free()
	return out_mesh


func _spawn_semaphore(node_name: String, pos: Vector3, col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.22, 0.14)
	bm.material = mat
	var lamp := MeshInstance3D.new()
	lamp.name = node_name
	lamp.mesh = bm
	lamp.position = pos
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamp)
	return mat


func _process(delta: float) -> void:
	if paused:
		return
	advance_train(minf(delta, 0.1))


func advance_train(dt: float) -> void:
	if dt <= 0.0:
		return
	var rem := dt
	var guard := 0
	while rem > 0.0001 and guard < 12:
		guard += 1
		var dur := _state_duration(state)
		var take := minf(rem, maxf(0.0001, dur - state_t))
		state_t += take
		rem -= take
		if state_t >= dur - 0.0001:
			state_t = 0.0
			match state:
				"arrive":
					state = "dwell"
				"dwell":
					state = "depart"
				"depart":
					state = "tunnel_wait"
				_:
					state = "arrive"
	_apply_motion()
	_sync_semaphores()


func _state_duration(s: String) -> float:
	match s:
		"arrive":
			return DUR_ARRIVE
		"dwell":
			return DUR_DWELL
		"depart":
			return DUR_DEPART
		_:
			return DUR_WAIT


func _apply_motion() -> void:
	match state:
		"arrive":
			var t := clampf(state_t / DUR_ARRIVE, 0.0, 1.0)
			var ease_out := 1.0 - pow(1.0 - t, 3.0)
			train_z = lerpf(Z_START, 0.0, ease_out)
			if is_instance_valid(_train_root):
				_train_root.visible = true
		"dwell":
			train_z = 0.0
			if is_instance_valid(_train_root):
				_train_root.visible = true
		"depart":
			var t := clampf(state_t / DUR_DEPART, 0.0, 1.0)
			var ease_in := pow(t, 2.5)
			train_z = lerpf(0.0, Z_END, ease_in)
			if is_instance_valid(_train_root):
				_train_root.visible = true
		_:
			train_z = Z_START
			if is_instance_valid(_train_root):
				_train_root.visible = false
	if is_instance_valid(_train_root):
		_train_root.position.z = train_z


func _sync_semaphores() -> void:
	var n_col := Color("#4eff98")
	var s_col := Color("#ff4238")
	if state == "arrive":
		n_col = Color("#4eff98")
		s_col = Color("#ff4238")
	elif state == "dwell":
		n_col = Color("#ff4238")
		s_col = Color("#ffd84a") if state_t >= DUR_DWELL - 1.1 else Color("#ff4238")
	elif state == "depart":
		n_col = Color("#ff4238")
		s_col = Color("#4eff98")
	else:
		n_col = Color("#4eff98")
		s_col = Color("#ff4238")
	if _north_sem_mat != null:
		_north_sem_mat.albedo_color = n_col
	if _south_sem_mat != null:
		_south_sem_mat.albedo_color = s_col
