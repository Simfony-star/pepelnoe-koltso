extends Node3D

var mmi: MultiMeshInstance3D
var base_positions: Array[Vector3] = []
var base_yaws: PackedFloat32Array = PackedFloat32Array()
var local_xf: Transform3D = Transform3D.IDENTITY
var followers: Array[Node3D] = []
var upper_rings: Array[Node3D] = []
var lower_rings: Array[Node3D] = []
var grounds: Array[Node3D] = []
var em_mats: Array[StandardMaterial3D] = []
var t := 0.0


func setup_fx(
	p_mmi: MultiMeshInstance3D,
	p_pos: Array[Vector3],
	p_yaws: PackedFloat32Array,
	p_lxf: Transform3D,
	p_flw: Array[Node3D],
	p_ru: Array[Node3D],
	p_rl: Array[Node3D],
	p_grd: Array[Node3D],
	p_em: Array[StandardMaterial3D]
) -> void:
	mmi = p_mmi
	base_positions = p_pos
	base_yaws = p_yaws
	local_xf = p_lxf
	followers = p_flw
	upper_rings = p_ru
	lower_rings = p_rl
	grounds = p_grd
	em_mats = p_em


func _process(dt: float) -> void:
	t += dt
	var em_e := 1.95 + 0.90 * (0.5 + 0.5 * sin(t * 2.6))
	for sm: StandardMaterial3D in em_mats:
		if is_instance_valid(sm):
			sm.emission_energy_multiplier = em_e
	var cnt := mini(base_positions.size(), mmi.multimesh.instance_count if (is_instance_valid(mmi) and mmi.multimesh != null) else 0)
	for i in cnt:
		var phase := float(i) * 2.0944
		var bob := sin(t * 1.45 + phase)
		var dy := bob * 0.65
		var yaw := base_yaws[i] + sin(t * 0.52 + phase) * 0.42
		var pitch := cos(t * 0.78 + phase) * 0.055
		var roll := sin(t * 0.95 + phase * 1.3) * 0.075
		var xf := Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), base_positions[i] + Vector3(0.0, dy, 0.0))
		mmi.multimesh.set_instance_transform(i, xf * local_xf)
		if i < followers.size() and is_instance_valid(followers[i]):
			followers[i].transform = xf
		if i < upper_rings.size() and is_instance_valid(upper_rings[i]):
			upper_rings[i].rotation.y = t * 1.25 + phase
			upper_rings[i].rotation.x = 0.42 + sin(t * 0.85 + phase) * 0.16
		if i < lower_rings.size() and is_instance_valid(lower_rings[i]):
			lower_rings[i].rotation.y = -t * 1.85 - phase
		if i < grounds.size() and is_instance_valid(grounds[i]):
			var gs := 0.92 + 0.14 * (0.5 - 0.5 * bob)
			grounds[i].scale = Vector3(gs, 1.0, gs)
