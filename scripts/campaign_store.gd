extends RefCounted

# Persistent campaign progress saved to user://pepelnoe_campaign.json
# (automatically persisted in browser IndexedDB on Godot Web exports).

const PATH := "user://pepelnoe_campaign.json"


static func load_progress() -> Dictionary:
	var base := {
		"completed": {},
		"best_times": {},
		"stars": {},
		"last_faction": 0,
		"last_mission": "z1"
	}
	if not FileAccess.file_exists(PATH):
		return base
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return base
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		if parsed.get("completed") is Dictionary:
			base["completed"] = (parsed["completed"] as Dictionary).duplicate()
		if parsed.get("best_times") is Dictionary:
			base["best_times"] = (parsed["best_times"] as Dictionary).duplicate()
		if parsed.get("stars") is Dictionary:
			base["stars"] = (parsed["stars"] as Dictionary).duplicate()
		if parsed.has("last_faction"):
			base["last_faction"] = clampi(int(parsed["last_faction"]), 0, 1)
		if parsed.has("last_mission") and str(parsed["last_mission"]) != "":
			base["last_mission"] = str(parsed["last_mission"])
	return base


static func save_progress(data: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


static func is_completed(mission_id: String, progress: Dictionary = {}) -> bool:
	var d: Dictionary = progress if not progress.is_empty() else load_progress()
	var comp: Dictionary = d.get("completed", {})
	return bool(comp.get(mission_id, false))


static func is_rkn_unlocked(progress: Dictionary = {}) -> bool:
	return is_completed("f7", progress)


static func is_unlocked(mission_id: String, faction: int, index: int, progress: Dictionary = {}) -> bool:
	var d: Dictionary = progress if not progress.is_empty() else load_progress()
	if mission_id == "f7" or faction == 2:
		return is_completed("z6", d) or is_completed("m6", d) or is_completed("f7", d)
	if index <= 0:
		return true
	var prefix := "z" if faction == 0 else "m"
	var prev_id := "%s%d" % [prefix, index]
	return is_completed(prev_id, d) or is_completed(mission_id, d)


static func get_stars(mission_id: String, progress: Dictionary = {}) -> int:
	var d: Dictionary = progress if not progress.is_empty() else load_progress()
	var st: Dictionary = d.get("stars", {})
	if st.has(mission_id):
		return clampi(int(st[mission_id]), 0, 3)
	return 1 if is_completed(mission_id, d) else 0


static func mark_completed(mission_id: String, elapsed_s: float, stars: int = 1) -> Dictionary:
	var d := load_progress()
	var comp: Dictionary = d.get("completed", {})
	comp[mission_id] = true
	d["completed"] = comp
	var times: Dictionary = d.get("best_times", {})
	var sec := maxi(1, roundi(elapsed_s))
	var prev := int(times.get(mission_id, 0))
	if prev == 0 or sec < prev:
		times[mission_id] = sec
	d["best_times"] = times
	var st: Dictionary = d.get("stars", {})
	var cur_s := clampi(stars, 1, 3)
	var prev_s := int(st.get(mission_id, 0))
	if cur_s > prev_s:
		st[mission_id] = cur_s
	d["stars"] = st
	save_progress(d)
	return d


static func completed_count(progress: Dictionary = {}) -> int:
	var d: Dictionary = progress if not progress.is_empty() else load_progress()
	var comp: Dictionary = d.get("completed", {})
	var n := 0
	for k: Variant in comp.keys():
		if bool(comp[k]):
			n += 1
	return n


static func set_last(faction: int, mission_id: String) -> void:
	var d := load_progress()
	d["last_faction"] = clampi(faction, 0, 1)
	d["last_mission"] = mission_id
	save_progress(d)
