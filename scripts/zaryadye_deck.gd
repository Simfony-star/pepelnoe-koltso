extends RefCounted

# «Парящий мост» Зарядья: гладкая бетонно-деревянная дуга-бумеранг.
# Оба пандуса стоят на сплошных бетонных стенках прямо в парке, а консоль
# уходит над рекой между двумя скульптурными опорами. Координаты в клетках
# плана 48x48, как у набережной и дорожек парка.
const TIMBER := [Color("#ac805e"), Color("#ba9271"), Color("#b58a66"), Color("#c29970")]
const TRIM := Color("#dcd5cb")
const FASCIA := Color("#c9c1b6")
const HAUNCH := Color("#a8a096")
const SOFFIT := Color("#8a827b")
const WALL := Color("#9c958d")
const PLINTH := Color("#615c57")
const GRANITE := Color("#bfb8ae")
const CURB := Color("#6f6a64")
const METAL := Color("#a6b0b5")
const STEEL := Color("#4d565c")
const RAIL_HEIGHT := 0.46
const GROUND := -0.08
const STEPS := [18, 26, 26, 18]

var spine := PackedVector3Array()
var _west_pier := 0
var _apex := 0
var _east_pier := 0

func _init(grid: Node) -> void:
	var segments: Array = [
		[Vector3(31.05, 0.04, 21.40), Vector3(31.45, 0.62, 22.05), Vector3(31.85, 2.08, 22.70), Vector3(32.20, 2.38, 23.25)],
		[Vector3(32.20, 2.38, 23.25), Vector3(32.72, 2.54, 24.45), Vector3(32.92, 2.58, 26.55), Vector3(33.75, 2.58, 26.30)],
		[Vector3(33.75, 2.58, 26.30), Vector3(34.58, 2.58, 26.05), Vector3(35.15, 2.54, 23.55), Vector3(35.05, 2.38, 21.70)],
		[Vector3(35.05, 2.38, 21.70), Vector3(34.98, 2.08, 20.95), Vector3(34.72, 0.62, 20.20), Vector3(34.55, 0.04, 19.55)]
	]
	for s in segments.size():
		var seg: Array = segments[s]
		var steps: int = STEPS[s]
		for j in range(0 if s == 0 else 1, steps + 1):
			var p: Vector3 = _bez(seg[0], seg[1], seg[2], seg[3], float(j) / steps)
			var wx: float = p.x * grid.STEP - grid.HALF_WORLD
			var wz: float = p.z * grid.STEP - grid.HALF_WORLD
			spine.append(Vector3(wx, p.y, wz))
	_west_pier = STEPS[0]
	_apex = STEPS[0] + STEPS[1]
	_east_pier = STEPS[0] + STEPS[1] + STEPS[2]

func near_landing(p: Vector3) -> bool:
	var xz := Vector2(p.x, p.z)
	for i in range(1, spine.size()):
		var a := Vector2(spine[i - 1].x, spine[i - 1].z)
		var b := Vector2(spine[i].x, spine[i].z)
		if Geometry2D.get_closest_point_to_segment(xz, a, b).distance_squared_to(xz) < 2.40:
			return true
	return false

func _bez(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var u: float = 1.0 - t
	return a * (u * u * u) + b * (3.0 * u * u * t) + c * (3.0 * u * t * t) + d * (t * t * t)

func _profile(i: int, vals: Array) -> float:
	var keys: Array = [0, _west_pier, _apex, _east_pier, spine.size() - 1]
	for k in range(keys.size() - 1):
		if i <= int(keys[k + 1]):
			var t: float = inverse_lerp(float(keys[k]), float(keys[k + 1]), float(i))
			return lerpf(float(vals[k]), float(vals[k + 1]), smoothstep(0.0, 1.0, t))
	return float(vals[vals.size() - 1])

func _is_ramp(i: int) -> bool:
	return i <= _west_pier or i >= _east_pier

func add_to(parent: Node3D) -> void:
	var solid := SurfaceTool.new()
	var glass := SurfaceTool.new()
	var glow := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = spine.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var left_in := PackedVector3Array()
	var right_in := PackedVector3Array()
	var left_fascia := PackedVector3Array()
	var right_fascia := PackedVector3Array()
	var left_soffit := PackedVector3Array()
	var right_soffit := PackedVector3Array()
	var sides: Array[Vector3] = []
	var tangents: Array[Vector3] = []
	var depths: Array[float] = []
	var width_keys: Array = [1.28, 1.42, 1.78, 1.42, 1.28]
	var depth_keys: Array = [0.18, 0.54, 0.22, 0.54, 0.18]
	for i in n:
		var dir: Vector3 = spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]
		var flat := Vector3(dir.x, 0.0, dir.z).normalized()
		var side := Vector3(-flat.z, 0.0, flat.x)
		var hw: float = _profile(i, width_keys) * 0.5
		var depth: float = _profile(i, depth_keys)
		var c: Vector3 = spine[i]
		sides.append(side)
		tangents.append(flat)
		depths.append(depth)
		left.append(c + side * hw)
		right.append(c - side * hw)
		left_in.append(c + side * (hw - 0.11))
		right_in.append(c - side * (hw - 0.11))
		left_fascia.append(c + side * hw + Vector3.DOWN * depth * 0.34)
		right_fascia.append(c - side * hw + Vector3.DOWN * depth * 0.34)
		left_soffit.append(c + side * hw * 0.60 + Vector3.DOWN * depth)
		right_soffit.append(c - side * hw * 0.60 + Vector3.DOWN * depth)
	for i in range(1, n):
		var timber: Color = TIMBER[i % TIMBER.size()]
		_quad(solid, left_in[i - 1], left_in[i], right_in[i], right_in[i - 1], timber, Vector3.UP)
		_quad(solid, left[i - 1], left[i], left_in[i], left_in[i - 1], TRIM, Vector3.UP)
		_quad(solid, right_in[i - 1], right_in[i], right[i], right[i - 1], TRIM, Vector3.UP)
		_quad(solid, left[i - 1], left[i], left_fascia[i], left_fascia[i - 1], FASCIA, sides[i])
		_quad(solid, right[i - 1], right[i], right_fascia[i], right_fascia[i - 1], FASCIA, -sides[i])
		_quad(solid, left_fascia[i - 1], left_fascia[i], left_soffit[i], left_soffit[i - 1], HAUNCH, sides[i] * 0.5 + Vector3.DOWN)
		_quad(solid, right_fascia[i - 1], right_fascia[i], right_soffit[i], right_soffit[i - 1], HAUNCH, -sides[i] * 0.5 + Vector3.DOWN)
		_quad(solid, left_soffit[i - 1], left_soffit[i], right_soffit[i], right_soffit[i - 1], SOFFIT, Vector3.DOWN)
		# Сплошные бетонные стенки пандусов: никакой пустоты под мостом.
		if _is_ramp(i) and _is_ramp(i - 1):
			for sd in [1.0, -1.0]:
				var edge: PackedVector3Array = left_fascia if sd > 0.0 else right_fascia
				var a: Vector3 = edge[i - 1]
				var b: Vector3 = edge[i]
				var ag := Vector3(a.x, GROUND, a.z)
				var bg := Vector3(b.x, GROUND, b.z)
				_quad(solid, a, b, bg, ag, WALL, sides[i] * sd)
				var out: Vector3 = sides[i] * sd * 0.03
				var ta: float = maxf(GROUND + 0.03, minf(0.22, a.y - 0.02))
				var tb: float = maxf(GROUND + 0.03, minf(0.22, b.y - 0.02))
				_quad(solid, Vector3(a.x, GROUND, a.z) + out, Vector3(b.x, GROUND, b.z) + out, Vector3(b.x, tb, b.z) + out, Vector3(a.x, ta, a.z) + out, PLINTH, sides[i] * sd)
		# Стеклянное ограждение, поручень и стойки.
		for sd in [1.0, -1.0]:
			var edge2: PackedVector3Array = left if sd > 0.0 else right
			var ea: Vector3 = edge2[i - 1]
			var eb: Vector3 = edge2[i]
			var rail := Vector3.UP * RAIL_HEIGHT
			_quad(glass, ea + Vector3.UP * 0.04, eb + Vector3.UP * 0.04, eb + rail, ea + rail, Color.WHITE, sides[i] * sd)
			_beam(solid, ea + Vector3.UP * 0.035, eb + Vector3.UP * 0.035, 0.05, STEEL)
			_beam(solid, ea + rail, eb + rail, 0.05, METAL)
		# Тёплая светодиодная лента по консоли над рекой.
		if i > _west_pier and i <= _east_pier:
			for sd in [1.0, -1.0]:
				var fe: PackedVector3Array = left if sd > 0.0 else right
				var la: Vector3 = fe[i - 1] + sides[i] * sd * 0.008 + Vector3.DOWN * depths[i - 1] * 0.12
				var lb: Vector3 = fe[i] + sides[i] * sd * 0.008 + Vector3.DOWN * depths[i] * 0.12
				_quad(glow, la, lb, lb + Vector3.DOWN * 0.05, la + Vector3.DOWN * 0.05, Color.WHITE, sides[i] * sd)
	var run := 0.0
	for i in range(1, n):
		run += spine[i].distance_to(spine[i - 1])
		if i == n - 1 or (run > 0.92 and i < n - 1):
			run = 0.0
			for sd in [1.0, -1.0]:
				var post_edge: PackedVector3Array = left if sd > 0.0 else right
				_beam(solid, post_edge[i], post_edge[i] + Vector3.UP * RAIL_HEIGHT, 0.04, METAL)
	# Торцы и гранитные площадки на обоих входах.
	for end_i in [0, n - 1]:
		var e: int = end_i
		var outward: Vector3 = -tangents[e] if e == 0 else tangents[e]
		var lg := Vector3(left[e].x, GROUND, left[e].z)
		var rg := Vector3(right[e].x, GROUND, right[e].z)
		_quad(solid, left[e], right[e], rg, lg, FASCIA, outward)
		var mid: Vector3 = spine[e] + outward * 0.5
		_frustum(solid, Vector3(mid.x, GROUND, mid.z), Vector3(mid.x, 0.02, mid.z), 1.20, 0.80, 1.20, 0.80, sides[e], tangents[e], CURB)
		_frustum(solid, Vector3(mid.x, GROUND, mid.z), Vector3(mid.x, 0.032, mid.z), 1.05, 0.66, 1.05, 0.66, sides[e], tangents[e], GRANITE)
	# Две скульптурные опоры на набережной с гранитным цоколем.
	for pier_i in [_west_pier, _east_pier]:
		var pi: int = pier_i
		var pc: Vector3 = spine[pi]
		var top_y: float = pc.y - depths[pi] + 0.05
		_frustum(solid, Vector3(pc.x, GROUND, pc.z), Vector3(pc.x, top_y, pc.z), 0.50, 0.28, 0.62, 0.34, sides[pi], tangents[pi], WALL)
		_frustum(solid, Vector3(pc.x, GROUND, pc.z), Vector3(pc.x, 0.28, pc.z), 0.78, 0.43, 0.74, 0.40, sides[pi], tangents[pi], PLINTH)
	var opaque := StandardMaterial3D.new()
	opaque.vertex_color_use_as_albedo = true
	opaque.vertex_color_is_srgb = true
	opaque.roughness = 0.86
	opaque.cull_mode = BaseMaterial3D.CULL_DISABLED
	solid.set_material(opaque)
	var mesh: ArrayMesh = solid.commit()
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.55, 0.78, 0.88, 0.40)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.roughness = 0.16
	pane.metallic = 0.22
	glass.set_material(pane)
	glass.commit(mesh)
	var led := StandardMaterial3D.new()
	led.albedo_color = Color("#ffdca0")
	led.emission_enabled = true
	led.emission = Color("#ffdca0")
	led.emission_energy_multiplier = 1.35
	led.roughness = 0.35
	led.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.set_material(led)
	glow.commit(mesh)
	var deck := MeshInstance3D.new()
	deck.name = "Парящий мост"
	deck.mesh = mesh
	parent.add_child(deck)

func _frustum(st: SurfaceTool, bc: Vector3, tc: Vector3, bhw: float, bht: float, thw: float, tht: float, s: Vector3, t: Vector3, color: Color) -> void:
	var b0: Vector3 = bc + s * bhw - t * bht
	var b1: Vector3 = bc + s * bhw + t * bht
	var b2: Vector3 = bc - s * bhw + t * bht
	var b3: Vector3 = bc - s * bhw - t * bht
	var t0: Vector3 = tc + s * thw - t * tht
	var t1: Vector3 = tc + s * thw + t * tht
	var t2: Vector3 = tc - s * thw + t * tht
	var t3: Vector3 = tc - s * thw - t * tht
	_quad(st, b0, b1, t1, t0, color, s)
	_quad(st, b1, b2, t2, t1, color, t)
	_quad(st, b2, b3, t3, t2, color, -s)
	_quad(st, b3, b0, t0, t3, color, -t)
	_quad(st, t0, t1, t2, t3, color, Vector3.UP)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, facing: Vector3) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var points: Array = [a, b, c, a, c, d]
	if normal.dot(facing) < 0:
		normal = -normal
		points = [a, c, b, a, d, c]
	for p: Vector3 in points:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(p)

func _beam(st: SurfaceTool, a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var direction: Vector3 = (b - a).normalized()
	var side: Vector3 = direction.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized() * thickness * 0.5
	var span: Vector3 = direction.cross(side)
	var corners: Array = [side + span, side - span, -side - span, -side + span]
	for i in 4:
		var offset: Vector3 = corners[i]
		var next: Vector3 = corners[(i + 1) % 4]
		_quad(st, a + offset, b + offset, b + next, a + next, color, offset + next)
