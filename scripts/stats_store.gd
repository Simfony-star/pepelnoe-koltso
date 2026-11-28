extends RefCounted

# Persistent player statistics & records saved to user://pepelnoe_stats.json
# (automatically persisted in browser IndexedDB on Godot Web exports).

const PATH := "user://pepelnoe_stats.json"


static func load_stats() -> Dictionary:
	var base := {
		"wins_0": 0, "wins_1": 0, "losses": 0,
		"best_time_s": 0, "best_survival_wave": 0,
		"ruins_cleared": 0, "crates_picked": 0
	}
	if not FileAccess.file_exists(PATH):
		return base
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return base
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in base:
			if parsed.has(k):
				base[k] = int(parsed[k])
	return base


static func save_stats(data: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()


static func record_match(won: bool, faction: int, elapsed_s: float, survival: bool, waves: int) -> Dictionary:
	var d := load_stats()
	if survival:
		d["best_survival_wave"] = maxi(int(d.best_survival_wave), waves)
	elif won:
		var key := "wins_0" if faction == 0 else "wins_1"
		d[key] = int(d[key]) + 1
		var sec := maxi(1, roundi(elapsed_s))
		if int(d.best_time_s) == 0 or sec < int(d.best_time_s):
			d["best_time_s"] = sec
	else:
		d["losses"] = int(d.losses) + 1
	save_stats(d)
	return d


static func add_counter(key: String, delta: int = 1) -> void:
	var d := load_stats()
	d[key] = int(d.get(key, 0)) + delta
	save_stats(d)
