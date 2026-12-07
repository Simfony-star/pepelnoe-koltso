extends RefCounted

# These miniatures face their own streets. Their axes match the authored plots.
const ContactAO := preload("res://scripts/contact_ao.gdshader")

const MONUMENTS := {
	"kremlin": preload("res://assets/models/center_kremlin.glb"),
	"basil": preload("res://assets/models/kremlin_basil.glb"),
	"gum": preload("res://assets/models/center_gum.glb"),
	"mausoleum": preload("res://assets/models/center_mausoleum.glb"),
	"vysotka": preload("res://assets/models/center_vysotka.glb"),
}

static var _polished: Dictionary = {}
static var _ao_mat: ShaderMaterial


static func _polish_landmark(node: Node3D) -> void:
	var queue: Array[Node] = [node]
	while not queue.is_empty():
		var cur: Node = queue.pop_back()
		for ch in cur.get_children():
			queue.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var mesh: Mesh = mi.mesh
			if mesh == null or _polished.has(mesh):
				continue
			_polished[mesh] = true
			for s in mesh.get_surface_count():
				var smat := mesh.surface_get_material(s) as StandardMaterial3D
				if smat == null:
					continue
				if smat.albedo_texture != null:
					smat.roughness = clampf(smat.roughness * 0.82, 0.36, 0.72)
					smat.metallic_specular = maxf(smat.metallic_specular, 0.52)
					continue
				var c: Color = smat.albedo_color
				if c.r > 0.78 and c.g < 0.16 and c.b < 0.18:
					smat.emission_enabled = true
					smat.emission = Color("#ff2a1e")
					smat.emission_energy_multiplier = 1.35
				elif c.r > 0.55 and c.g > 0.42 and c.b < 0.28:
					smat.metallic = 0.78
					smat.roughness = 0.24
					smat.metallic_specular = 0.85
				elif c.b > c.r * 1.12 and c.get_luminance() < 0.32:
					smat.roughness = 0.14
					smat.metallic = 0.55
					smat.metallic_specular = 0.88
				elif c.b >= c.r * 0.98 and c.get_luminance() < 0.48:
					smat.roughness = 0.36
					smat.metallic = 0.36
					smat.metallic_specular = 0.72
				else:
					smat.albedo_color = c.darkened(0.08)
					smat.roughness = 0.78
					smat.metallic_specular = 0.38


static func populate(parent: Node3D, grid: Node) -> void:
	if _ao_mat == null:
		_ao_mat = ShaderMaterial.new()
		_ao_mat.shader = ContactAO
		_ao_mat.set_shader_parameter("rect_shape", true)
		_ao_mat.set_shader_parameter("darkness", 0.60)
	var ensemble := Node3D.new()
	ensemble.name = "MoscowLandmarks"
	parent.add_child(ensemble)
	for id: String in grid.landmark_plots:
		if not MONUMENTS.has(id):
			continue
		var plot: Rect2i = grid.landmark_plots[id]
		var monument := (MONUMENTS[id] as PackedScene).instantiate() as Node3D
		_polish_landmark(monument)
		var center: Vector3 = (grid.cell_center(plot.position) + grid.cell_center(plot.end - Vector2i.ONE)) * 0.5
		monument.position = center
		if id == "basil":
			monument.scale = Vector3.ONE * 0.90
		ensemble.add_child(monument)
		var ao_mesh := PlaneMesh.new()
		ao_mesh.size = Vector2(float(plot.size.x) * float(grid.STEP) * 1.16, float(plot.size.y) * float(grid.STEP) * 1.16)
		var ao := MeshInstance3D.new()
		ao.name = id + "_AO"
		ao.mesh = ao_mesh
		ao.material_override = _ao_mat
		ao.position = Vector3(center.x, 0.025, center.z)
		ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ensemble.add_child(ao)
