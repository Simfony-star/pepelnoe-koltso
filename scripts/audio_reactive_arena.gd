extends Node3D

# Audio-reactive Kremlin Citadel & Storm environment for F7.
# Reads real-time FFT spectrum magnitudes from the "Music" bus and drives
# glowing perimeter rings, energy pylons, storm lighting, lightning flashes,
# and feeds (bass, mid, high, beat) into CombatWorld for the final boss aura.

var env_node: WorldEnvironment
var sun_node: DirectionalLight3D
var bounce_node: DirectionalLight3D
var troops_node: Node
var rig_node: Node

var current_energy := Vector4.ZERO
var boss_phase := false
var overdrive := false

var _rings: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _pylons: Array[MeshInstance3D] = []
var _pylon_mats: Array[StandardMaterial3D] = []
var _lightning: OmniLight3D
var _city_lamp_mat: ShaderMaterial

const BAKED_SPECTRUM_PATH := "res://assets/music/f7_boss_spectrum.bin"
var _music_player: AudioStreamPlayer
var _spec_bytes: PackedByteArray = PackedByteArray()
var _spec_fps: float = 20.0
var _spec_frames: int = 0
var _prev_bass := 0.0
var _beat := 0.0
var _flash := 0.0
var _flash_cd := 0.0
var _time := 0.0


func setup(env: WorldEnvironment, sun: DirectionalLight3D, bounce: DirectionalLight3D, grid: Node, troops: Node, rig: Node) -> void:
	env_node = env
	sun_node = sun
	bounce_node = bounce
	troops_node = troops
	rig_node = rig

	var center := Vector3(12.0, 0.0, -2.0)
	if is_instance_valid(grid) and (grid.landmark_plots as Dictionary).has("ai_citadel"):
		var plot: Rect2i = grid.landmark_plots["ai_citadel"]
		center = (grid.cell_center(plot.position) + grid.cell_center(plot.end - Vector2i.ONE)) * 0.5
	position = center

	for i in 3:
		var tmesh := TorusMesh.new()
		var rad := 4.3 + float(i) * 1.35
		tmesh.inner_radius = rad - 0.08
		tmesh.outer_radius = rad + 0.08
		tmesh.rings = 48
		tmesh.ring_segments = 8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#34f5d8")
		mat.emission_enabled = true
		mat.emission = Color("#34f5d8")
		mat.emission_energy_multiplier = 1.4
		var mi := MeshInstance3D.new()
		mi.name = "CitadelRing_%d" % i
		mi.mesh = tmesh
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.14 + float(i) * 0.10, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_rings.append(mi)
		_ring_mats.append(mat)

	for i in 6:
		var ang := float(i) * TAU / 6.0 + PI / 6.0
		var obelisk := CylinderMesh.new()
		obelisk.top_radius = 0.06
		obelisk.bottom_radius = 0.24
		obelisk.height = 3.2
		obelisk.radial_segments = 6
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color("#182436")
		pmat.metallic = 0.78
		pmat.roughness = 0.22
		pmat.emission_enabled = true
		pmat.emission = Color("#2ce8d0")
		pmat.emission_energy_multiplier = 1.1
		var pmi := MeshInstance3D.new()
		pmi.name = "CitadelPylon_%d" % i
		pmi.mesh = obelisk
		pmi.material_override = pmat
		pmi.position = Vector3(cos(ang) * 5.6, 1.6, sin(ang) * 5.6)
		pmi.rotation.y = -ang
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pmi)
		_pylons.append(pmi)
		_pylon_mats.append(pmat)

	_lightning = OmniLight3D.new()
	_lightning.name = "StormLightning"
	_lightning.light_color = Color("#c8f0ff")
	_lightning.omni_range = 65.0
	_lightning.light_energy = 0.0
	_lightning.position = Vector3(0.0, 22.0, 0.0)
	add_child(_lightning)

	_load_baked_spectrum()
	_bind_city_windows()


func set_music_player(player: AudioStreamPlayer) -> void:
	_music_player = player


func _load_baked_spectrum() -> void:
	if _spec_frames > 0:
		return
	if not FileAccess.file_exists(BAKED_SPECTRUM_PATH):
		return
	var f := FileAccess.open(BAKED_SPECTRUM_PATH, FileAccess.READ)
	if f == null:
		return
	var magic := f.get_buffer(4)
	if magic.size() == 4 and magic.get_string_from_ascii() == "SPEC":
		_spec_fps = float(maxi(1, f.get_16()))
		_spec_frames = int(f.get_32())
		_spec_bytes = f.get_buffer(_spec_frames * 4)
		if _spec_bytes.size() < _spec_frames * 4:
			_spec_frames = _spec_bytes.size() / 4
	f.close()


func _sample_baked(pos_s: float) -> Vector4:
	if _spec_frames <= 1 or _spec_bytes.size() < 8:
		return Vector4.ZERO
	var dur := float(_spec_frames) / _spec_fps
	var t := fposmod(maxf(0.0, pos_s), dur)
	var fidx := t * _spec_fps
	var i0 := clampi(int(floor(fidx)), 0, _spec_frames - 1)
	var i1 := (i0 + 1) % _spec_frames
	var frac := fidx - float(i0)
	var o0 := i0 * 4
	var o1 := i1 * 4
	var inv := 1.0 / 255.0
	return Vector4(
		lerpf(float(_spec_bytes[o0]) * inv, float(_spec_bytes[o1]) * inv, frac),
		lerpf(float(_spec_bytes[o0 + 1]) * inv, float(_spec_bytes[o1 + 1]) * inv, frac),
		lerpf(float(_spec_bytes[o0 + 2]) * inv, float(_spec_bytes[o1 + 2]) * inv, frac),
		lerpf(float(_spec_bytes[o0 + 3]) * inv, float(_spec_bytes[o1 + 3]) * inv, frac)
	)


func _bind_city_windows() -> void:
	if _city_lamp_mat != null:
		return
	var p := get_parent()
	if not is_instance_valid(p):
		return
	var lm := p.get_node_or_null("Scenery/District_city_lamp") as MultiMeshInstance3D
	if lm == null:
		return
	var mat: Material = lm.material_override
	if not (mat is ShaderMaterial) and lm.multimesh != null and lm.multimesh.mesh != null:
		var msh := lm.multimesh.mesh
		if msh is PrimitiveMesh and (msh as PrimitiveMesh).material is ShaderMaterial:
			mat = (msh as PrimitiveMesh).material
		elif msh.get_surface_count() > 0 and msh.surface_get_material(0) is ShaderMaterial:
			mat = msh.surface_get_material(0)
	if mat is ShaderMaterial:
		_city_lamp_mat = mat as ShaderMaterial
		_city_lamp_mat.set_shader_parameter("audio_origin", position)


func set_boss_phase(active: bool) -> void:
	boss_phase = active
	if not active:
		overdrive = false


func set_overdrive(active: bool) -> void:
	overdrive = active
	if active and is_instance_valid(_lightning):
		_lightning.light_color = Color("#ff88c8")
		_flash = 1.0
	elif is_instance_valid(_lightning):
		_lightning.light_color = Color("#c8f0ff")


func _exit_tree() -> void:
	if _city_lamp_mat != null:
		_city_lamp_mat.set_shader_parameter("audio_react", 0.0)
		_city_lamp_mat.set_shader_parameter("audio_spectrum", Vector4.ZERO)
		_city_lamp_mat.set_shader_parameter("audio_overdrive", 0.0)
		_city_lamp_mat = null
	_music_player = null


func _process(delta: float) -> void:
	_time += delta
	_flash_cd = maxf(0.0, _flash_cd - delta)
	_flash = maxf(0.0, _flash - delta * 4.5)
	_beat = maxf(0.0, _beat - delta * 3.8)

	var bass := 0.0
	var mid := 0.0
	var high := 0.0
	var used_baked := false
	if boss_phase and _spec_frames > 1 and is_instance_valid(_music_player) and _music_player.playing and _music_player.volume_db > -40.0:
		var smp := _sample_baked(_music_player.get_playback_position())
		bass = smp.x * 1.15
		mid = smp.y * 1.15
		high = smp.z * 1.15
		if smp.w > 0.72:
			_beat = maxf(_beat, smp.w)
		used_baked = true

	if not used_baked:
		# Smooth storm pulse during Phase 1 or when muted/headless (zero WebAudio FFT overhead)
		var p_mult := 1.0 if boss_phase else 0.48
		bass = (0.35 + 0.32 * absf(sin(_time * 4.4))) * p_mult
		mid = (0.30 + 0.26 * absf(sin(_time * 2.1 + 0.8))) * p_mult
		high = (0.20 + 0.22 * pow(maxf(0.0, sin(_time * 6.2)), 4.0)) * p_mult
		if bass - _prev_bass > 0.22 and bass > 0.48:
			_beat = 1.0
	_prev_bass = lerpf(_prev_bass, bass, clampf(delta * 10.0, 0.0, 1.0))

	if high > (0.58 if overdrive else 0.72) and _flash_cd <= 0.0:
		_flash = 1.0
		_flash_cd = 0.75 if overdrive else (1.4 if boss_phase else 3.8)

	current_energy = Vector4(
		lerpf(current_energy.x, clampf(bass, 0.0, 1.2), clampf(delta * 14.0, 0.0, 1.0)),
		lerpf(current_energy.y, clampf(mid, 0.0, 1.2), clampf(delta * 11.0, 0.0, 1.0)),
		lerpf(current_energy.z, clampf(high, 0.0, 1.2), clampf(delta * 15.0, 0.0, 1.0)),
		_beat
	)

	if is_instance_valid(troops_node) and troops_node.has_method("set_boss_audio_energy"):
		troops_node.set_boss_audio_energy(current_energy)
	if _city_lamp_mat == null:
		_bind_city_windows()
	if _city_lamp_mat != null:
		_city_lamp_mat.set_shader_parameter("audio_spectrum", current_energy)
		_city_lamp_mat.set_shader_parameter("audio_react", 1.5 if overdrive else (1.0 if boss_phase else 0.45))
		_city_lamp_mat.set_shader_parameter("audio_overdrive", 1.0 if overdrive else 0.0)

	var react := 1.45 if overdrive else (1.0 if boss_phase else 0.55)
	var base_col := Color("#ff1e42").lerp(Color("#d926ff"), 0.45 + 0.45 * sin(_time * 3.6)) if overdrive else (Color("#ff3558").lerp(Color("#34f5d8"), 0.45 + 0.35 * sin(_time * 1.4)) if boss_phase else Color("#34f5d8"))

	for i in _rings.size():
		var ring: MeshInstance3D = _rings[i]
		var mat: StandardMaterial3D = _ring_mats[i]
		var band := current_energy.x if i == 0 else (current_energy.y if i == 1 else current_energy.z)
		var sc := 1.0 + band * (0.12 if overdrive else (0.09 if boss_phase else 0.04)) + _beat * 0.055
		ring.scale = Vector3(sc, 1.0, sc)
		var spin_s := (0.65 if i % 2 == 0 else -0.82) if overdrive else (0.25 if i % 2 == 0 else -0.32)
		ring.rotation.y = _time * spin_s
		mat.emission = base_col
		mat.emission_energy_multiplier = 1.1 + band * 2.8 * react + _beat * 1.2

	for i in _pylons.size():
		var pyl: MeshInstance3D = _pylons[i]
		var pmat: StandardMaterial3D = _pylon_mats[i]
		var ph := 0.85 + current_energy.x * 0.42 * react + current_energy.y * 0.28 * react
		pyl.scale = Vector3(1.0, ph, 1.0)
		pyl.position.y = 2.2 * ph
		pmat.emission = base_col if (i % 2 == 0 or not boss_phase) else Color("#34f5d8")
		pmat.emission_energy_multiplier = 1.0 + current_energy.y * 2.4 * react + _beat * 1.1

	if is_instance_valid(_lightning):
		_lightning.light_energy = _flash * (4.5 if boss_phase else 2.4)

	if is_instance_valid(env_node) and env_node.environment != null:
		var env := env_node.environment
		env.glow_intensity = 0.62 + current_energy.y * 0.48 * react + _beat * 0.22
		env.glow_bloom = 0.095 + current_energy.x * 0.08 * react

	if is_instance_valid(bounce_node):
		var target_bc := Color("#ff4c70").lerp(Color("#46d8ff"), clampf(current_energy.z, 0.0, 1.0)) if boss_phase else Color("#4a88d8")
		bounce_node.light_color = bounce_node.light_color.lerp(target_bc, clampf(delta * 8.0, 0.0, 1.0))
		bounce_node.light_energy = 0.34 + current_energy.y * (0.55 if boss_phase else 0.22) + _flash * 0.65
