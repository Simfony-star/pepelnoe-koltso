p = r'C:\Users\Simfony\Desktop\ms\scripts\base_world.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n', '\n')

def rep(o, n):
    global s
    assert o in s, o
    s = s.replace(o, n, 1)

rep('var green: StandardMaterial3D\nvar red: StandardMaterial3D\n',
    'var green: StandardMaterial3D\nvar red: StandardMaterial3D\nvar green_edge: StandardMaterial3D\nvar red_edge: StandardMaterial3D\nvar ghost_border: Node3D\nvar ghost_border_bars: Array[MeshInstance3D] = []\n')
rep('\tgreen = _ghost_material(Color(0.20, 1.0, 0.53, 0.59))\n\tred = _ghost_material(Color(1.0, 0.20, 0.15, 0.60))\n',
    '\tgreen = _ghost_material(Color(0.16, 0.82, 0.48, 0.42))\n\tred = _ghost_material(Color(0.88, 0.22, 0.18, 0.44))\n\tgreen_edge = _edge_material(Color("#45f29c"))\n\tred_edge = _edge_material(Color("#ff5247"))\n')
rep('''func _ghost_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
''', '''func _ghost_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 0.55
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = 0.28
	return mat

func _edge_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
''')

a = s.index('func begin_preview(kind: String) -> void:')
b = s.index('func _make_outline() -> void:')
new = '''func begin_preview(kind: String) -> void:
	end_preview()
	ghost_kind = kind
	var size: Vector2i = Economy.DATA[kind].size
	if kind == "slab":
		ghost = Node3D.new()
		for z in size.y:
			for x in size.x:
				var tile := Models.slab()
				tile.position = Vector3(x-(size.x-1)*0.5, 0, z-(size.y-1)*0.5) * Grid.STEP
				ghost.add_child(tile)
	else:
		ghost = Models.building(kind,economy.faction,size)
		# A preview must not puff smoke or shimmer with heat haze.
		var doomed: Array[Node] = []
		for n: Node in ghost.find_children("*","Node",true,false):
			if n is GPUParticles3D or n.name == "HeatHaze" or n.name == "ChimneySmoke":
				doomed.append(n)
		for n: Node in doomed:
			if is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.free()
	ghost.name = "PlacementPreview"
	add_child(ghost)
	ghost_meshes = ghost.find_children("*","MeshInstance3D",true,false)
	if ghost is MeshInstance3D:
		ghost_meshes.append(ghost)
	for part: MeshInstance3D in ghost_meshes:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = red
	# Crisp footprint frame so the paving underneath stays readable.
	ghost_border = Node3D.new()
	ghost_border.name = "GhostBorder"
	var fw: float = float(size.x) * Grid.STEP - 0.06
	var fd: float = float(size.y) * Grid.STEP - 0.06
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		bar.mesh = bm
		bar.material_override = red_edge
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side: float = -0.5 if i % 2 == 0 else 0.5
		if i < 2:
			bar.position = Vector3(0.0, 0.0, fd * side)
			bar.scale = Vector3(fw, 0.03, 0.065)
		else:
			bar.position = Vector3(fw * side, 0.0, 0.0)
			bar.scale = Vector3(0.065, 0.03, fd)
		ghost_border.add_child(bar)
		ghost_border_bars.append(bar)
	add_child(ghost_border)
	ghost_border.hide()
	ghost_valid = false
	ghost.hide()

func show_preview(anchor: Vector2i, valid: bool, show_model: bool) -> void:
	if ghost == null:
		return
	ghost.visible = show_model
	if is_instance_valid(ghost_border):
		ghost_border.visible = show_model
	if not show_model:
		if is_instance_valid(range_ring): range_ring.hide()
		return
	var center: Vector3 = footprint_center(Rect2i(anchor,Economy.DATA[ghost_kind].size))
	ghost.position = center + Vector3.UP * (0.025 if ghost_kind == "slab" else 0.02)
	if is_instance_valid(ghost_border):
		ghost_border.position = Vector3(center.x, 0.115, center.z)
	if is_instance_valid(range_ring):
		range_ring.visible = ghost_kind == "turret"
		if range_ring.visible:
			range_ring.position = Vector3(ghost.position.x, 0.22, ghost.position.z)
	if valid != ghost_valid:
		for part: MeshInstance3D in ghost_meshes:
			part.material_override = green if valid else red
		for bar: MeshInstance3D in ghost_border_bars:
			bar.material_override = green_edge if valid else red_edge
		ghost_valid = valid

func end_preview() -> void:
	if is_instance_valid(ghost):
		ghost.hide()
		ghost.queue_free()
	if is_instance_valid(ghost_border):
		ghost_border.hide()
		ghost_border.queue_free()
	ghost = null
	ghost_border = null
	ghost_border_bars.clear()
	ghost_kind = ""
	ghost_meshes.clear()
	if is_instance_valid(range_ring):
		range_ring.hide()

'''
s = s[:a] + new + s[b:]
if crlf: s = s.replace('\n', '\r\n')
open(p, 'w', encoding='utf-8', newline='').write(s)
print('ok')
