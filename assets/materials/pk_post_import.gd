@tool
extends EditorScenePostImport

# Привязка материалов моделей «Пепельного кольца» (задача L0 брифа art_src/brief.md).
# Подключение: в файле <модель>.glb.import строка
#     import_script/path="res://assets/materials/pk_post_import.gd"
# после чего модель нужно переимпортировать (--headless --import).
#
# Что делает для каждой поверхности каждого меша:
#   1. если в res://assets/materials/ есть <ИмяМатериала>.tres — подменяет материал
#      общим из библиотеки (PK_Paint, PK_Metal, PK_Glass, PK_Glow*); общий материал
#      сохраняется в импортированной сцене ссылкой, а не копией;
#   2. иначе, если у поверхности есть вершинные цвета (COLOR_0), включает
#      vertex_color_use_as_albedo у её собственного материала (цвета линейные);
#   3. иначе ничего не меняет.
# Имена поверхностей и узлов не трогает (на них опираются игровые скрипты).

const LIBRARY := "res://assets/materials/"

var _cache := {}
var _swapped := 0
var _tinted := 0
var _kept := 0


func _post_import(scene: Node) -> Object:
	_visit(scene)
	print("[pk_post_import] %s: из библиотеки %d, вершинный цвет включён %d, без изменений %d" % [
		get_source_file().get_file(), _swapped, _tinted, _kept])
	return scene


func _visit(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		_bind(node as MeshInstance3D)
	for child in node.get_children():
		_visit(child)


func _library(material_name: String) -> Material:
	if material_name.is_empty():
		return null
	if not _cache.has(material_name):
		var path := LIBRARY + material_name + ".tres"
		_cache[material_name] = load(path) as Material if ResourceLoader.exists(path) else null
	return _cache[material_name]


func _bind(instance: MeshInstance3D) -> void:
	var mesh := instance.mesh
	for s in mesh.get_surface_count():
		var current := mesh.surface_get_material(s)
		var material_name := current.resource_name if current != null else ""
		if material_name.is_empty() and mesh is ArrayMesh:
			material_name = (mesh as ArrayMesh).surface_get_name(s)
		var shared := _library(material_name)
		if shared != null:
			mesh.surface_set_material(s, shared)
			# Переопределение на узле перекрыло бы общий материал.
			if instance.get_surface_override_material(s) != null:
				instance.set_surface_override_material(s, null)
			_swapped += 1
			continue
		var has_color := false
		if mesh is ArrayMesh:
			has_color = ((mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0
		if has_color and current is BaseMaterial3D:
			var own := current as BaseMaterial3D
			own.vertex_color_use_as_albedo = true
			own.vertex_color_is_srgb = false
			_tinted += 1
		else:
			_kept += 1
