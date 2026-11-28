extends RefCounted

# JSON-safe encoding of the Godot types that travel between the PvP peers.

static func enc(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR3:
			var a: Vector3 = v
			return {"$": 3, "v": [snappedf(a.x, 0.001), snappedf(a.y, 0.001), snappedf(a.z, 0.001)]}
		TYPE_VECTOR2:
			var b: Vector2 = v
			return {"$": 2, "v": [b.x, b.y]}
		TYPE_VECTOR2I:
			var c: Vector2i = v
			return {"$": 4, "v": [c.x, c.y]}
		TYPE_RECT2I:
			var r: Rect2i = v
			return {"$": 5, "v": [r.position.x, r.position.y, r.size.x, r.size.y]}
		TYPE_COLOR:
			var col: Color = v
			return {"$": 6, "v": [col.r, col.g, col.b, col.a]}
		TYPE_FLOAT:
			var f: float = v
			return f if is_finite(f) else 0.0
		TYPE_STRING_NAME:
			return str(v)
		TYPE_PACKED_VECTOR3_ARRAY:
			return []
		TYPE_ARRAY:
			var out: Array = []
			for item: Variant in (v as Array):
				out.append(enc(item))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			var src: Dictionary = v
			for k: Variant in src:
				d[str(k)] = enc(src[k])
			return d
		_:
			return v


static func dec(v: Variant) -> Variant:
	if v is Array:
		var out: Array = []
		for item: Variant in (v as Array):
			out.append(dec(item))
		return out
	if v is Dictionary:
		var src: Dictionary = v
		if src.has("$") and src.has("v"):
			var arr: Array = src["v"]
			match int(src["$"]):
				3:
					return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
				2:
					return Vector2(float(arr[0]), float(arr[1]))
				4:
					return Vector2i(int(arr[0]), int(arr[1]))
				5:
					return Rect2i(int(arr[0]), int(arr[1]), int(arr[2]), int(arr[3]))
				6:
					return Color(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))
		var d: Dictionary = {}
		for k: Variant in src:
			d[k] = dec(src[k])
		return d
	return v
