extends RefCounted

# Coordinates are in cells, with the origin at the north-west corner.
# The sim, ground artwork, embankments and survey chart share these curves.
const BRIDGES := [8.5, 28.5, 40.5]
const BRIDGE_WIDTH := [2.65, 3.0, 2.45]
const SQUARE := Rect2(21.8, 13.35, 4.65, 11.6)
const PLOTS := {
	"kremlin": Rect2i(16, 16, 6, 7), "basil": Rect2i(24, 22, 3, 3),
	"mausoleum": Rect2i(22, 17, 1, 3), "gum": Rect2i(26, 14, 2, 7), "vysotka": Rect2i(5, 10, 5, 3)
}
const GARDENS := [
	[Vector2(12,15), Vector2(15.7,15), Vector2(15.7,22.9), Vector2(21.3,23.5), Vector2(21.7,25.9), Vector2(15.7,25.1), Vector2(12,22.5)],
	[Vector2(29,18.3), Vector2(34.5,18.3), Vector2(37.1,19.5), Vector2(36.2,22.4), Vector2(30,24.3), Vector2(29,22)]
]
const GARDEN_WALKS := [
	[Vector2(12.5,15), Vector2(14.5,17), Vector2(14.5,22.7), Vector2(17,24.3), Vector2(21.3,25.1)],
	[Vector2(29,20.2), Vector2(31,21.7), Vector2(33.4,21.5), Vector2(36.8,19.7)],
	[Vector2(33.4,21.5), Vector2(34.55,19.55)]
]

var streets: Array[Dictionary] = []
var river := PackedVector2Array()
var north := PackedVector2Array()
var south := PackedVector2Array()

func _init() -> void:
	for i in range(-4, 101):
		var x := i * 0.5
		river.append(Vector2(x, river_z(x)))
		north.append(Vector2(x, bank_z(x, -1)))
		south.append(Vector2(x, bank_z(x, 1)))
	for side: int in [-1, 1]:
		var quay := PackedVector2Array()
		for p in river:
			quay.append(Vector2(p.x, bank_z(p.x, side) + side * 0.85))
		streets.append({"line": quay, "width": 1.1, "type": "quay"})

	# Tverskaya and the Boulevard Ring define the north bank fan.
	_street([Vector2(-2,6.2), Vector2(5,7.4), Vector2(11.5,8.8), Vector2(17,11.1), Vector2(23.6,14.4)], 2.0)
	_street([Vector2(0,16.9), Vector2(3.2,12.2), Vector2(6.1,8.8), Vector2(11.4,6), Vector2(18,4.7), Vector2(25.5,5.1), Vector2(32.4,7.3), Vector2(37.4,11.4), Vector2(40,15.4), Vector2(40.5,19)], 1.8, "ring")
	_street([Vector2(12.8,-2), Vector2(12.2,3), Vector2(11.4,6), Vector2(10.3,9.3)], 0.9)
	_street([Vector2(22.5,-2), Vector2(23.1,5), Vector2(22.8,10), Vector2(23.6,14.4)], 1.2)
	_street([Vector2(39,-2), Vector2(34,5.5), Vector2(30,9.2), Vector2(23.6,14.4)], 1.2)
	_street([Vector2(50,5), Vector2(39.2,8.2), Vector2(34,11.4), Vector2(30.5,14.1), Vector2(28.6,17), Vector2(28.5,25)], 1.1)
	_street([Vector2(50,13), Vector2(43,14.2), Vector2(39.5,15), Vector2(35.6,16.6), Vector2(28.6,17)], 0.85)
	_street([Vector2(-2,7.2), Vector2(2.6,9.2), Vector2(4,12.7), Vector2(5.2,15), Vector2(8.5,18.2), Vector2(8.5,22)], 0.95)
	_street([Vector2(0,15.4), Vector2(6.1,14.65), Vector2(11.2,14.4), Vector2(15.1,13), Vector2(17,11.1)], 0.95)
	_street([Vector2(11.2,14.4), Vector2(10.65,17.1), Vector2(11.3,21.8)], 0.80)
	_street([Vector2(21.4,25.8), Vector2(23.0,24), Vector2(24,20.8)], 0.8)

	# Across the river, factory yards give way to the long merchant streets.
	_street([Vector2(8.5,26), Vector2(8.5,30.5), Vector2(12,36), Vector2(14.1,42), Vector2(15,50)], 1.5)
	_street([Vector2(28.5,32), Vector2(28.5,35.8), Vector2(29.8,40.5), Vector2(28.4,50)], 1.65)
	_street([Vector2(40.5,24), Vector2(40.5,29.3), Vector2(38.8,34.0), Vector2(38.0,40.8), Vector2(38.0,50.0)], 1.6)
	_street([Vector2(-2,37.4), Vector2(8.4,36.8), Vector2(16.7,35.8), Vector2(22.3,35.1), Vector2(28.5,35.8), Vector2(35,34.7), Vector2(38.8,34.0), Vector2(50,30.5)], 1.35)
	_street([Vector2(-2,45), Vector2(7.5,42.4), Vector2(14.1,42), Vector2(21.7,42.7), Vector2(29.8,40.5), Vector2(35.3,40.2), Vector2(38.0,40.8)], 1.0)
	_street([Vector2(1.7,24), Vector2(3,30.5), Vector2(4.1,37.1)], 0.8)
	_street([Vector2(18.9,32), Vector2(17.7,37.8), Vector2(18.7,42.4)], 0.85)
	_street([Vector2(33.7,31), Vector2(35,34.7), Vector2(35.3,40.2)], 0.9)
	for i in BRIDGES.size():
		var x: float = BRIDGES[i]
		var line := PackedVector2Array([Vector2(x, bank_z(x,-1)-1.0), Vector2(x, bank_z(x,1)+1.0)])
		streets.append({"line": line, "width": BRIDGE_WIDTH[i], "type": "bridge"})

func _street(knots: PackedVector2Array, width: float, type: String = "street") -> void:
	var line := PackedVector2Array([knots[0]])
	for i in range(1,knots.size()-1):
		var entry := knots[i].lerp(knots[i-1],0.2)
		var exit := knots[i].lerp(knots[i+1],0.2)
		for j in 6:
			var t := j / 5.0
			line.append(entry.lerp(knots[i],t).lerp(knots[i].lerp(exit,t),t))
	line.append(knots[-1])
	streets.append({"line":line, "width":width, "type":type})

static func river_z(x: float) -> float:
	return 24.7 + 4.95 * cos((x-23.7)*0.132) + 1.0 * sin((x+4.0)*0.165)

static func bank_z(x: float, side: int) -> float:
	return river_z(x) + side * (2.05 + 0.36 * cos((x-14.0)*0.16))

static func bridge_index(p: Vector2) -> int:
	if p.y < bank_z(p.x,-1)-0.25 or p.y > bank_z(p.x,1)+0.25:
		return -1
	for i in BRIDGES.size():
		if absf(p.x - float(BRIDGES[i])) < float(BRIDGE_WIDTH[i])*0.5:
			return i
	return -1

static func park(p: Vector2) -> bool:
	for polygon: Array in GARDENS:
		if Geometry2D.is_point_in_polygon(p, PackedVector2Array(polygon)):
			return true
	return false

static func by_garden_walk(p: Vector2) -> bool:
	for walk: Array in GARDEN_WALKS:
		for i in range(1, walk.size()):
			if Geometry2D.get_closest_point_to_segment(p, walk[i-1], walk[i]).distance_squared_to(p) < 0.21:
				return true
	return false

func draw_road_mask(tiles: PackedByteArray, cells: int, road_kind: int) -> void:
	for street in streets:
		var line: PackedVector2Array = street.line
		var radius: float = street.width * 0.5 + 0.12
		for i in range(1,line.size()):
			var a := line[i-1]
			var b := line[i]
			var low := (a.min(b) - Vector2.ONE*(radius+0.5)).floor()
			var high := (a.max(b) + Vector2.ONE*radius).ceil()
			for y in range(maxi(0,int(low.y)),mini(cells,int(high.y)+1)):
				for x in range(maxi(0,int(low.x)),mini(cells,int(high.x)+1)):
					var p := Vector2(x+0.5,y+0.5)
					if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) <= radius:
						tiles[y*cells+x] = road_kind

func near_street(p: Vector2, pad: float = 0.42) -> bool:
	for street in streets:
		var line: PackedVector2Array = street.line
		var radius: float = float(street.width) * 0.5 + pad
		for i in range(1, line.size()):
			if Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i]).distance_to(p) <= radius:
				return true
	return false

func rect_near_street(rect: Rect2i, pad: float = 0.24, inset: float = 0.04) -> bool:
	var x0 := float(rect.position.x) + inset
	var y0 := float(rect.position.y) + inset
	var w := maxf(0.1, float(rect.size.x) - inset * 2.0)
	var h := maxf(0.1, float(rect.size.y) - inset * 2.0)
	for sy in 5:
		for sx in 5:
			var p := Vector2(x0 + w * (float(sx) / 4.0), y0 + h * (float(sy) / 4.0))
			if near_street(p, pad):
				return true
	return false
