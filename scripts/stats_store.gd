extends RefCounted

# Persistent player statistics & records saved to user://pepelnoe_stats.json
# (automatically persisted in browser IndexedDB on Godot Web exports).

const PATH := "user://pepelnoe_stats.json"
const SETTINGS_PATH := "user://pepelnoe_settings.json"
const ALLOWED_SPEEDS := [1.0, 1.5, 2.0]


static func load_stats() -> Dictionary:
	var base := {
		"wins_0": 0, "wins_1": 0, "wins_2": 0, "losses": 0,
		"best_time_s": 0, "best_survival_wave": 0,
		"ruins_cleared": 0, "crates_picked": 0,
		"daily_date": "", "daily_best_s": 0, "daily_wins": 0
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
				if k == "daily_date":
					base[k] = str(parsed[k])
				else:
					base[k] = int(parsed[k])
	return base


static func record_daily_win(date_key: String, elapsed_s: float) -> Dictionary:
	var d := load_stats()
	var sec := maxi(1, roundi(elapsed_s))
	d["daily_wins"] = int(d.get("daily_wins", 0)) + 1
	if str(d.get("daily_date", "")) != date_key or int(d.get("daily_best_s", 0)) <= 0 or sec < int(d.get("daily_best_s", 0)):
		d["daily_date"] = date_key
		d["daily_best_s"] = sec
	save_stats(d)
	return d


static func get_daily_best(date_key: String) -> int:
	var d := load_stats()
	if str(d.get("daily_date", "")) == date_key:
		return int(d.get("daily_best_s", 0))
	return 0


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
		var key := "wins_%d" % clampi(faction, 0, 2)
		d[key] = int(d.get(key, 0)) + 1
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


static func _normalize_speed(raw: Variant) -> float:
	var val := float(raw)
	if not is_finite(val) or val <= 0.0:
		return 1.0
	var best_spd := 1.0
	var best_diff := INF
	for opt: float in ALLOWED_SPEEDS:
		var d_spd := absf(val - opt)
		if d_spd < best_diff:
			best_diff = d_spd
			best_spd = opt
	return best_spd


static func locale_from_tag(tag: String) -> String:
	var t := tag.strip_edges().to_lower()
	if t.is_empty():
		return "ru"
	if t.begins_with("ru") or t.begins_with("be") or t.begins_with("kk") or t.begins_with("ky"):
		return "ru"
	return "en"


static func detect_default_locale() -> String:
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(function(){try{var m=document.cookie.match(/(?:^|;\\s*)amv_lang=(ru|en)/i);if(m)return m[1].toLowerCase();var l=(navigator.languages&&navigator.languages[0])||navigator.language||'';return String(l).toLowerCase();}catch(e){return '';}})()")
		if v is String and not (v as String).is_empty():
			return locale_from_tag(v as String)
	var os_lang := OS.get_locale_language()
	if os_lang.is_empty():
		os_lang = OS.get_locale()
	return locale_from_tag(os_lang)


static func detect_default_graphics_quality() -> int:
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(function(){try{return /Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent||'')?'0':'1';}catch(e){return '1';}})()")
		if v is String and str(v) == "0":
			return 0
		return 1
	return 2


static func _generate_player_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chars := "0123456789abcdef"
	var out := ""
	for _i in 16:
		out += chars.substr(rng.randi_range(0, 15), 1)
	return out


static func _is_valid_player_id(pid: String) -> bool:
	if pid.length() < 8 or pid.length() > 32:
		return false
	for i in pid.length():
		var c := pid.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 45
		if not ok:
			return false
	return true


static func sanitize_player_name(raw_name: String, fallback_locale: String = "ru") -> String:
	var cleaned := raw_name.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
	if cleaned.length() > 18:
		cleaned = cleaned.substr(0, 18).strip_edges()
	if not cleaned.is_empty():
		return cleaned
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var num := rng.randi_range(100, 999)
	return ("Courier %d" if fallback_locale == "en" else "Курьер %d") % num


static func _sanitize_settings(raw: Dictionary) -> Dictionary:
	var loc := detect_default_locale()
	if raw.has("locale"):
		var raw_loc := str(raw["locale"]).to_lower()
		loc = "en" if raw_loc == "en" else "ru"
	var pid := str(raw.get("player_id", "")).strip_edges()
	if not _is_valid_player_id(pid):
		pid = _generate_player_id()
	var pname := sanitize_player_name(str(raw.get("player_name", "")), loc)
	var base := {
		"music_muted": false,
		"music_volume": 0.72,
		"sfx_volume": 1.0,
		"game_speed": 1.0,
		"locale": loc,
		"graphics_quality": detect_default_graphics_quality(),
		"cel_mode": 2,
		"player_id": pid,
		"player_name": pname
	}
	if raw.has("music_muted"):
		base["music_muted"] = bool(raw["music_muted"])
	if raw.has("music_volume"):
		base["music_volume"] = clampf(float(raw["music_volume"]), 0.0, 1.0)
	if raw.has("sfx_volume"):
		base["sfx_volume"] = clampf(float(raw["sfx_volume"]), 0.0, 1.0)
	if raw.has("game_speed"):
		base["game_speed"] = _normalize_speed(raw["game_speed"])
	if raw.has("graphics_quality"):
		base["graphics_quality"] = clampi(int(raw["graphics_quality"]), 0, 2)
	if raw.has("cel_mode"):
		base["cel_mode"] = clampi(int(raw["cel_mode"]), 0, 2)
	return base


static func load_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		var defaults := _sanitize_settings({})
		save_settings(defaults)
		return defaults
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return _sanitize_settings({})
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var pd := parsed as Dictionary
		var clean := _sanitize_settings(pd)
		if not pd.has("player_id") or not pd.has("player_name") or not pd.has("locale"):
			save_settings(clean)
		return clean
	var fallback := _sanitize_settings({})
	save_settings(fallback)
	return fallback


static func save_settings(data: Dictionary) -> void:
	var clean := _sanitize_settings(data)
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(clean))
	f.close()


static func update_settings(patch: Dictionary) -> Dictionary:
	var cur := load_settings()
	for k in patch:
		cur[k] = patch[k]
	var clean := _sanitize_settings(cur)
	save_settings(clean)
	return clean
