extends RefCounted

enum Species { BIRCH, MAPLE, POPLAR, BARE }

const LEAVES := [
	[Color("#5da642"), Color("#78bf4e"), Color("#d6be54")],
	[Color("#4d943c"), Color("#68ab46"), Color("#cf8a3c")],
	[Color("#428c44"), Color("#57a650"), Color("#6ec05e")],
]
const LITTER := [Color("#ac7038"), Color("#c49b4e"), Color("#a2583a")]

static var leaf_atlas: ImageTexture

var rng := RandomNumberGenerator.new()
var transforms: Dictionary = {}
var colors: Dictionary = {}
var roots: Dictionary = {}
var plant_root := Vector3.ZERO

func add(kind: String, xf: Transform3D, tint: Color) -> void:
	if not transforms.has(kind):
		transforms[kind] = []
		colors[kind] = []
		roots[kind] = []
	transforms[kind].append(xf)
	colors[kind].append(tint)
	roots[kind].append(plant_root)

func cluster(p: Vector3, size: Vector3, tint: Color) -> void:
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(size)
	add("Canopies", Transform3D(basis, p), tint)

func wood(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var side := Vector3.FORWARD.cross(axis).normalized()
	var basis := Basis(side, axis, side.cross(axis)).scaled_local(Vector3(radius, a.distance_to(b), radius))
	add("Bark", Transform3D(basis, (a + b) * 0.5), color)

func tree(p: Vector3, h: float, species: Species) -> void:
	plant_root = p
	var bark := Color("#d6cbb7") if species == Species.BIRCH else Color("#67554c")
	var lean := Vector3(rng.randf_range(-0.09, 0.09), 1.0, rng.randf_range(-0.06, 0.06))
	var fork := p + lean * h * 0.40
	var top := p + lean * h * 0.88
	wood(p, fork, h * 0.057, bark)
	wood(fork, top, h * 0.035, bark)
	if species == Species.BIRCH:
		wood(p, p + lean * h * 0.11, h * 0.063, Color("#6a645c"))
		for i in 3:
			var mark := p + lean * h * (0.18 + i * 0.09)
			wood(mark, mark + Vector3.UP * h * 0.012, h * 0.051, Color("#77716a"))
	var phase := rng.randf() * TAU
	var count := 6 if species == Species.BARE else 5
	var color := bark
	if species != Species.BARE:
		color = LEAVES[species][rng.randi_range(0, 2)]
	for i in count:
		var t := float(i) / float(count)
		var heading := phase + i * 2.39996
		var radial := Vector3(cos(heading), 0.0, sin(heading))
		var width := 0.27 if species == Species.MAPLE or species == Species.BARE else 0.155
		var branch := fork.lerp(top, t * 0.82)
		var elbow := branch + (radial * width + Vector3.UP * 0.105) * h * (1.0 - 0.42 * t)
		var tip := elbow + (radial * 0.045 + Vector3.UP * 0.145) * h
		wood(branch, elbow, h * 0.025, bark)
		wood(elbow, tip, h * 0.014, bark)
		if species == Species.BARE:
			var twig := elbow + (radial.rotated(Vector3.UP, 0.78) * 0.12 + Vector3.UP * 0.12) * h
			wood(elbow, twig, h * 0.009, bark)
		else:
			var bank := Vector3(0.54, 0.42, 0.50)
			if species == Species.BIRCH:
				bank = Vector3(0.43, 0.50, 0.40)
			elif species == Species.POPLAR:
				bank = Vector3(0.32, 0.56, 0.32)
			var branch_hue: Color = LEAVES[species][rng.randi_range(0, 2)] if rng.randf() < 0.35 else color
			var foliage := branch_hue.darkened(rng.randf_range(0.0, 0.14))
			cluster(tip, bank * h * (1.0 - 0.16 * t), foliage)
			var mid_spot := elbow.lerp(tip, 0.45) + Vector3(0.0, 0.03 * h, 0.0)
			var mid_col := branch_hue.lightened(0.06) if i % 2 == 0 else foliage.darkened(0.08)
			cluster(mid_spot, bank * h * 0.68, mid_col)
	if species != Species.BARE:
		var top_size := Vector3(0.46, 0.40, 0.43) if species == Species.MAPLE else Vector3(0.32, 0.42, 0.32)
		cluster(top + Vector3(0.03 * h, h * 0.10, -0.02 * h), top_size * h, color.lightened(0.06))
		cluster(top + Vector3(-0.04 * h, h * 0.03, 0.04 * h), top_size * h * 0.78, color.darkened(0.06))

func shrub(p: Vector3) -> void:
	plant_root = p
	var hues := [Color("#3f7a38"), Color("#4f8f42"), Color("#62a34c")]
	var base_hue: Color = hues[rng.randi_range(0, hues.size() - 1)]
	for i in 4:
		var angle := i * 1.7 + rng.randf_range(-0.25, 0.25)
		var width := rng.randf_range(0.36, 0.56)
		var shade := base_hue.lightened(0.05) if i == 3 else base_hue.darkened(0.04 * (i % 2))
		cluster(p + Vector3(cos(angle) * 0.16, width * 0.26 + 0.03 * i, sin(angle) * 0.16), Vector3(width, width * 0.68, width), shade)

func leaves(p: Vector3) -> void:
	plant_root = p
	for i in rng.randi_range(5, 10):
		var angle := rng.randf() * TAU
		var offset := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.12, 0.85)
		var leaf_size := rng.randf_range(0.055, 0.12)
		var size := Vector3(leaf_size, 0.018, leaf_size * 1.75)
		var axes := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(size)
		add("LeafLitter", Transform3D(axes, p + offset + Vector3.UP * 0.028), LITTER[i % LITTER.size()])

static func _build_leaf_atlas() -> ImageTexture:
	var svg := PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">'])
	svg.append('<g stroke="#444c3c" stroke-width="4" stroke-linecap="round">')
	for twig in range(6):
		var a := twig * TAU / 6.0 + 0.35
		svg.append('<line x1="128" y1="128" x2="%.1f" y2="%.1f"/>' % [128.0 + cos(a) * 68.0, 128.0 + sin(a) * 68.0])
	svg.append('</g>')
	var rings := [
		[6, 18.0, "#b8c7a8", 0.92, 0.2],
		[10, 48.0, "#e2ebd8", 1.00, 0.55],
		[12, 76.0, "#ffffff", 1.06, 0.9],
	]
	for ring in rings:
		var n: int = ring[0]
		var rad: float = ring[1]
		var fill: String = ring[2]
		var sc: float = ring[3]
		var phase_r: float = ring[4]
		for i in n:
			var ang := phase_r + TAU * float(i) / float(n) + 0.14 * sin(float(i) * 2.7)
			var r := rad + 7.0 * cos(float(i) * 3.1 + phase_r)
			var cx := 128.0 + cos(ang) * r
			var cy := 128.0 + sin(ang) * r
			var deg := rad_to_deg(ang) + 90.0 + 18.0 * sin(float(i) * 4.3)
			var s := sc * (0.90 + 0.18 * (sin(float(i) * 5.3) * 0.5 + 0.5))
			svg.append('<g transform="translate(%.1f,%.1f) rotate(%.1f) scale(%.2f)">' % [cx, cy, deg, s])
			svg.append('<path d="M0,-29 C17,-13 16,13 0,25 C-16,13 -17,-13 0,-29 Z" fill="%s"/>' % fill)
			svg.append('<line x1="0" y1="20" x2="0" y2="-21" stroke="#7a8c6c" stroke-width="2.1" stroke-linecap="round"/>')
			svg.append('</g>')
	svg.append('</svg>')
	var img := Image.new()
	if img.load_svg_from_string("".join(svg)) != OK:
		push_error("Не удалось создать текстуру листвы.")
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Intersecting 14-card botanical bouquet with smooth outward spherical normals.
func crown_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var az := float(i) * 2.39996
		var cy := lerpf(-0.24, 0.34, float(i) / 13.0)
		var r := lerpf(0.06, 0.30, sin(float(i) * 1.37) * 0.5 + 0.5) * (1.0 - maxf(0.0, cy) * 0.45)
		var center := Vector3(cos(az) * r, cy, sin(az) * r)
		var hs := lerpf(0.36, 0.48, fposmod(float(i) * 0.618, 1.0))
		var tilt := Basis.from_euler(Vector3(0.45 * sin(float(i) * 2.1 + 0.4), az + 0.35 * cos(float(i) * 1.7), 0.38 * cos(float(i) * 1.9)))
		var corners := [
			center + tilt * Vector3(-hs, -hs, 0.0),
			center + tilt * Vector3(hs, -hs, 0.0),
			center + tilt * Vector3(hs, hs, 0.0),
			center + tilt * Vector3(-hs, hs, 0.0),
		]
		var uvs := [Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = corners[idx]
			st.set_uv(uvs[idx])
			st.set_normal((v + Vector3(0.0, 0.28, 0.0)).normalized())
			st.add_vertex(v)
	return st.commit()

func bake(parent: Node3D, plots: Node) -> void:
	for kind: String in transforms:
		var mesh: Mesh
		if kind == "Canopies":
			mesh = crown_mesh()
			if leaf_atlas == null:
				leaf_atlas = _build_leaf_atlas()
			var drawn := ShaderMaterial.new()
			drawn.shader = preload("res://scripts/canopy.gdshader")
			drawn.set_shader_parameter("leaf_tex", leaf_atlas)
			mesh.surface_set_material(0, drawn)
		else:
			var shape := CylinderMesh.new()
			shape.radial_segments = 5
			shape.rings = 0
			shape.height = 1.0
			shape.top_radius = 0.38 if kind == "Bark" else 0.40
			shape.bottom_radius = 0.58 if kind == "Bark" else 0.53
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = 0.92 if kind == "Bark" else 0.94
			shape.material = mat
			mesh = shape
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		batch.instance_count = transforms[kind].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, transforms[kind][i])
			batch.set_instance_color(i, colors[kind][i])
			plots.track(batch, i, roots[kind][i], true)
		var node := MultiMeshInstance3D.new()
		node.name = kind
		node.multimesh = batch
		if kind != "LeafLitter" and Engine.has_meta("audit_xforms"):
			node.set_meta("audit_xforms", transforms[kind].duplicate())
		if kind == "LeafLitter":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
