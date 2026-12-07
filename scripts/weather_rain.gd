extends Node3D

# Dynamic Moscow weather: cycles between clear sky and light atmospheric rain showers,
# rendering 3D falling rain streaks around the camera and driving wet-pavement sheen.
# On Ostankino, drives a full thunderstorm with heavy rain, purple 3D lightning bolts & thunder.

const DROP_COUNT := 150
const STORM_DROP_COUNT := 340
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

# Ostankino purple thunderstorm state
var purple_storm := false
var _storm_light: OmniLight3D
var _bolt_outer_mat: StandardMaterial3D
var _bolt_core_mat: StandardMaterial3D
var _bolt_box: BoxMesh
var _bolts: Array[Dictionary] = []
var _bolt_cd := 1.4
var _flash_energy := 0.0
var _flash_sub_cd := 0.0
var _thunder_cd := -1.0
var _tower_pos := Vector3(0.0, 0.0, -17.0)
var _tower_surge_t := -1.0
var _tower_surge_ring: MeshInstance3D
var _tower_spire_orb: MeshInstance3D
var _brownout_t := 0.0
var _sun_node: DirectionalLight3D
var _sun_base_energy := -1.0


func _max_drops_for_mode() -> int:
	return STORM_DROP_COUNT if purple_storm else DROP_COUNT


func set_quality(q: int) -> void:
	quality_scale = 0.35 if q <= 0 else (0.75 if q == 1 else 1.0)
	var cap := _max_drops_for_mode()
	active_drops = clampi(roundi(float(cap) * quality_scale), 1, STORM_DROP_COUNT)
	if is_instance_valid(rain_mesh) and rain_mesh.multimesh != null:
		rain_mesh.multimesh.visible_instance_count = active_drops


func apply_biome_weather(map_id: String) -> void:
	purple_storm = (map_id == "ostankino")
	match map_id:
		"ostankino":
			forced_rain = 1.0
			rain_amount = 1.0
			wetness = 0.85
			_bolt_cd = 1.2
			_thunder_cd = -1.0
		"msu_hills":
			forced_rain = 0.65
		"kremlin_finale":
			forced_rain = 0.75
		_:
			forced_rain = -1.0
	var cap := _max_drops_for_mode()
	active_drops = clampi(roundi(float(cap) * quality_scale), 1, STORM_DROP_COUNT)
	if is_instance_valid(rain_mesh) and rain_mesh.multimesh != null:
		rain_mesh.multimesh.visible_instance_count = active_drops
	_tower_surge_t = -1.0
	_brownout_t = 0.0
	_sun_base_energy = -1.0
	if is_instance_valid(_tower_surge_ring):
		_tower_surge_ring.visible = false
	if is_instance_valid(_tower_spire_orb):
		_tower_spire_orb.visible = false
	if not purple_storm and is_instance_valid(_storm_light):
		_storm_light.light_energy = 0.0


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
	box.size = Vector3(0.042, 1.65, 0.042)
	rain_mat = StandardMaterial3D.new()
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rain_mat.albedo_color = Color(0.68, 0.82, 0.96, 0.0)
	box.material = rain_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = STORM_DROP_COUNT
	mm.visible_instance_count = active_drops
	drops.clear()
	for i in STORM_DROP_COUNT:
		drops.append(Vector4(
			_rng.randf_range(-24.0, 24.0),
			_rng.randf_range(0.0, 18.0),
			_rng.randf_range(-20.0, 20.0),
			_rng.randf_range(21.0, 31.0)
		))
	rain_mesh = MultiMeshInstance3D.new()
	rain_mesh.name = "MoscowRain"
	rain_mesh.multimesh = mm
	rain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_mesh.visible = false
	add_child(rain_mesh)

	# Purple lightning storm flash light & reusable bolt mesh/materials
	_storm_light = OmniLight3D.new()
	_storm_light.name = "OstankinoPurpleFlash"
	_storm_light.light_color = Color("#c86bff")
	_storm_light.omni_range = 95.0
	_storm_light.omni_attenuation = 0.65
	_storm_light.light_energy = 0.0
	_storm_light.shadow_enabled = false
	_storm_light.position = Vector3(0.0, 24.0, 0.0)
	add_child(_storm_light)

	_bolt_box = BoxMesh.new()
	_bolt_box.size = Vector3.ONE
	_bolt_outer_mat = StandardMaterial3D.new()
	_bolt_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_outer_mat.albedo_color = Color(0.76, 0.30, 1.0, 0.92)
	_bolt_core_mat = StandardMaterial3D.new()
	_bolt_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_core_mat.albedo_color = Color(0.97, 0.86, 1.0, 1.0)

	# Ostankino TV Tower descending purple electrical surge ring & spire corona orb
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 1.05
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 8
	_tower_surge_ring = MeshInstance3D.new()
	_tower_surge_ring.name = "OstankinoSurgeRing"
	_tower_surge_ring.mesh = ring_mesh
	_tower_surge_ring.material_override = _bolt_outer_mat
	_tower_surge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tower_surge_ring.visible = false
	add_child(_tower_surge_ring)

	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.75
	orb_mesh.height = 1.5
	_tower_spire_orb = MeshInstance3D.new()
	_tower_spire_orb.name = "OstankinoSpireOrb"
	_tower_spire_orb.mesh = orb_mesh
	_tower_spire_orb.material_override = _bolt_core_mat
	_tower_spire_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tower_spire_orb.visible = false
	add_child(_tower_spire_orb)


func _spawn_purple_bolt(start_pos: Vector3, end_pos: Vector3, width: float, life: float, fork: bool) -> void:
	var holder := Node3D.new()
	holder.name = "PurpleLightningBolt"
	add_child(holder)
	var segs := 8 if fork else 5
	var pts: Array[Vector3] = [start_pos]
	for i in range(1, segs):
		var t := float(i) / float(segs)
		var pt := start_pos.lerp(end_pos, t)
		var amp := (1.0 - absf(t * 2.0 - 1.0)) * (2.6 if fork else 1.4)
		pt.x += _rng.randf_range(-amp, amp)
		pt.z += _rng.randf_range(-amp, amp)
		pts.append(pt)
	pts.append(end_pos)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var diff := b - a
		var seg_len := diff.length()
		if seg_len < 0.05:
			continue
		var mid_p := (a + b) * 0.5
		var up_v := diff / seg_len
		var ref := Vector3.RIGHT if absf(up_v.x) < 0.9 else Vector3.FORWARD
		var right_v := up_v.cross(ref).normalized()
		var fwd_v := right_v.cross(up_v).normalized()
		var basis := Basis(right_v, up_v, fwd_v)

		var outer := MeshInstance3D.new()
		outer.mesh = _bolt_box
		outer.material_override = _bolt_outer_mat
		outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outer.transform = Transform3D(basis.scaled_local(Vector3(width * 2.5, seg_len + 0.14, width * 2.5)), mid_p)
		holder.add_child(outer)

		var core := MeshInstance3D.new()
		core.mesh = _bolt_box
		core.material_override = _bolt_core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.transform = Transform3D(basis.scaled_local(Vector3(width, seg_len + 0.10, width)), mid_p)
		holder.add_child(core)

	# Ground impact violet flare
	var flare := MeshInstance3D.new()
	flare.mesh = _bolt_box
	flare.material_override = _bolt_outer_mat
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.position = end_pos + Vector3(0.0, 0.25, 0.0)
	flare.scale = Vector3(width * 10.0, 0.5, width * 10.0)
	holder.add_child(flare)

	_bolts.append({"node": holder, "life": life, "max_life": life})

	if fork and pts.size() >= 5:
		var br_idx := _rng.randi_range(2, pts.size() - 3)
		var br_start := pts[br_idx]
		var br_end := br_start + Vector3(_rng.randf_range(-6.5, 6.5), -_rng.randf_range(5.0, 11.0), _rng.randf_range(-6.5, 6.5))
		br_end.y = maxf(0.2, br_end.y)
		_spawn_purple_bolt(br_start, br_end, width * 0.58, life * 0.82, false)


func _tick_purple_storm(delta: float) -> void:
	# Decay active lightning bolts
	var bi := _bolts.size() - 1
	while bi >= 0:
		var b: Dictionary = _bolts[bi]
		b.life = float(b.life) - delta
		var n: Node3D = b.node
		if float(b.life) <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			_bolts.remove_at(bi)
		else:
			var frac := clampf(float(b.life) / maxf(0.01, float(b.max_life)), 0.0, 1.0)
			# Crisp flicker while fading
			n.visible = frac > 0.35 or (int(float(b.life) * 45.0) % 2 == 0)
		bi -= 1

	# Decay purple storm flash light with realistic secondary flicker
	if _flash_sub_cd > 0.0:
		_flash_sub_cd -= delta
		if _flash_sub_cd <= 0.0:
			_flash_energy = maxf(_flash_energy, 3.8)
	_flash_energy = maxf(0.0, _flash_energy - delta * 14.0)
	if is_instance_valid(_storm_light):
		_storm_light.light_energy = _flash_energy

	# Delayed rolling thunder SFX
	if _thunder_cd > 0.0:
		_thunder_cd -= delta
		if _thunder_cd <= 0.0:
			_thunder_cd = -1.0
			var parent_n := get_parent()
			var snd: Variant = parent_n.get("sound") if parent_n != null else null
			if snd != null and is_instance_valid(snd) and snd.has_method("play"):
				snd.play("thunder", _rng.randf_range(-9.5, -5.5), _rng.randf_range(0.72, 0.98))

	# Animate descending purple surge ring down the Ostankino TV Tower shaft
	if _tower_surge_t >= 0.0:
		_tower_surge_t += delta
		var dur := 0.92
		if _tower_surge_t >= dur:
			_tower_surge_t = -1.0
			if is_instance_valid(_tower_surge_ring):
				_tower_surge_ring.visible = false
			if is_instance_valid(_tower_spire_orb):
				_tower_spire_orb.visible = false
		else:
			var u := _tower_surge_t / dur
			if is_instance_valid(_tower_surge_ring):
				_tower_surge_ring.visible = true
				var ry := lerpf(19.6, 0.45, u * u * 0.55 + u * 0.45)
				var rsc := lerpf(0.65, 3.85, pow(u, 1.35))
				_tower_surge_ring.position = Vector3(_tower_pos.x, ry, _tower_pos.z)
				_tower_surge_ring.scale = Vector3(rsc, 0.9 + (1.0 - u) * 0.8, rsc)
			if is_instance_valid(_tower_spire_orb):
				_tower_spire_orb.visible = (u < 0.42)
				var osc := (1.0 - u / 0.42) * 1.65
				_tower_spire_orb.position = Vector3(_tower_pos.x, 19.6, _tower_pos.z)
				_tower_spire_orb.scale = Vector3.ONE * maxf(0.1, osc)

	# Brief district power brownout flicker after a direct TV Tower strike
	if _brownout_t > 0.0:
		_brownout_t = maxf(0.0, _brownout_t - delta)
		if not is_instance_valid(_sun_node) and get_parent() != null:
			_sun_node = get_parent().get_node_or_null("Sun") as DirectionalLight3D
		if is_instance_valid(_sun_node):
			if _sun_base_energy < 0.0:
				_sun_base_energy = _sun_node.light_energy
			if _brownout_t <= 0.0:
				_sun_node.light_energy = _sun_base_energy
				_sun_base_energy = -1.0
			else:
				var flick := 0.36 if int(_brownout_t * 28.0) % 3 != 0 else 0.72
				_sun_node.light_energy = _sun_base_energy * flick

	if not purple_storm or underground or not is_instance_valid(rig):
		return
	_bolt_cd -= delta
	if _bolt_cd <= 0.0:
		_bolt_cd = _rng.randf_range(2.4, 5.2)
		var focus: Vector2 = rig.focus
		var hit_tower := _rng.randf() < 0.46
		if hit_tower:
			var spire := Vector3(_tower_pos.x, 19.6, _tower_pos.z)
			var sky_p := spire + Vector3(_rng.randf_range(-5.0, 5.0), _rng.randf_range(12.0, 17.0), _rng.randf_range(-5.0, 5.0))
			_spawn_purple_bolt(sky_p, spire, 0.20, 0.34, true)
			# Corona arcs branching outward from the spire tip
			for _ca in 2:
				var arc_end := spire + Vector3(_rng.randf_range(-6.0, 6.0), -_rng.randf_range(4.0, 9.0), _rng.randf_range(-6.0, 6.0))
				_spawn_purple_bolt(spire, arc_end, 0.09, 0.26, false)
			_tower_surge_t = 0.0
			_brownout_t = 0.68
			if is_instance_valid(_storm_light):
				_storm_light.position = Vector3(_tower_pos.x, 22.0, _tower_pos.z)
			_flash_energy = 7.8
			_flash_sub_cd = 0.14
			_thunder_cd = 0.12
		else:
			var end_p := Vector3(
				focus.x + _rng.randf_range(-17.0, 17.0),
				0.15,
				focus.y + _rng.randf_range(-14.0, 14.0)
			)
			var start_p := Vector3(
				end_p.x + _rng.randf_range(-4.5, 4.5),
				_rng.randf_range(24.0, 31.0),
				end_p.z + _rng.randf_range(-4.5, 4.5)
			)
			_spawn_purple_bolt(start_p, end_p, 0.14, 0.28, true)
			if is_instance_valid(_storm_light):
				_storm_light.position = Vector3(end_p.x, 22.0, end_p.z)
			_flash_energy = 6.2
			_flash_sub_cd = _rng.randf_range(0.09, 0.17)
			_thunder_cd = _rng.randf_range(0.16, 0.48)


func _process(delta: float) -> void:
	_tick_purple_storm(delta)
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
		var ws := 1.0 + rain_amount * (1.35 if purple_storm else 0.85)
		for vm: ShaderMaterial in veg_wind_mats:
			if vm != null:
				vm.set_shader_parameter("wind_strength", ws)

	if not is_instance_valid(rain_mesh) or not is_instance_valid(rig):
		return
	if rain_amount < 0.02:
		rain_mesh.visible = false
		return
	rain_mesh.visible = true
	if purple_storm:
		var flash_tint := clampf(_flash_energy * 0.12, 0.0, 0.55)
		rain_mat.albedo_color = Color(0.76 + flash_tint * 0.22, 0.72, 1.0, (0.42 + flash_tint * 0.25) * rain_amount)
	else:
		rain_mat.albedo_color = Color(0.72, 0.84, 0.98, 0.24 * rain_amount)
	var focus: Vector2 = rig.focus
	var wind_slant := 0.24 if purple_storm else 0.14
	var wind_drift := 5.2 if purple_storm else 2.4
	var spd_mult := 1.35 if purple_storm else 1.0
	var tilt := Basis.from_euler(Vector3(0.0, 0.0, wind_slant))
	var mm := rain_mesh.multimesh
	for i in active_drops:
		var d := drops[i]
		d.y -= d.w * spd_mult * delta
		d.x -= wind_drift * delta
		if d.y < 0.2:
			d.y = 18.0 + _rng.randf_range(0.0, 3.0)
			d.x = _rng.randf_range(-24.0, 24.0)
			d.z = _rng.randf_range(-20.0, 20.0)
		drops[i] = d
		mm.set_instance_transform(i, Transform3D(tilt, Vector3(focus.x + d.x, d.y, focus.y + d.z)))
