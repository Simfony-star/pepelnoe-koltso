extends Node

# Global online leaderboard HTTP client for https://amvfeed.com/games/pepelnoe-koltso/leaderboard.php
# Uses native browser fetch() on WebGL (avoids Godot HTTPRequest double-gunzip on proxied gzip/br responses)
# and HTTPRequest (accept_gzip=false) on Windows, Linux, and macOS.

signal boards_loaded(data: Dictionary)
signal score_submitted(board: String, rank: int, data: Dictionary)
signal request_failed(msg: String)

const DEFAULT_API_URL := "https://amvfeed.com/games/pepelnoe-koltso/leaderboard.php"
const StatsStore := preload("res://scripts/stats_store.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const Achievements := preload("res://scripts/achievements.gd")
const DailyOps := preload("res://scripts/daily_ops.gd")

var _get_req: HTTPRequest
var _post_req: HTTPRequest
var _get_busy := false
var _post_busy := false
var _web_get_pending := false
var _web_post_pending := false
var _post_queue: Array[Dictionary] = []
var _active_board := ""
var last_data: Dictionary = {}


func _ready() -> void:
	set_process(false)
	_get_req = HTTPRequest.new()
	_get_req.name = "LeaderboardGet"
	_get_req.timeout = 8.0
	_get_req.accept_gzip = false
	add_child(_get_req)
	_get_req.request_completed.connect(_on_get_completed)

	_post_req = HTTPRequest.new()
	_post_req.name = "LeaderboardPost"
	_post_req.timeout = 8.0
	_post_req.accept_gzip = false
	add_child(_post_req)
	_post_req.request_completed.connect(_on_post_completed)


func _resolve_api_url() -> String:
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(location.hostname==='amvfeed.com'||location.hostname==='www.amvfeed.com')?(location.origin+'/games/pepelnoe-koltso/leaderboard.php'):''")
		if v is String and not (v as String).is_empty():
			return v as String
	return DEFAULT_API_URL


static func make_signature(board: String, player_id: String, faction: int, waves: int, time_s: int, stars: int, completed: int) -> String:
	var raw := "pk_v13_%s|%s|%d|%d|%d|%d|%d" % [board, player_id, faction, waves, time_s, stars, completed]
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw.to_utf8_buffer())
	return ctx.finish().hex_encode()


func fetch_boards(player_id: String = "") -> void:
	var pid := player_id
	if pid.is_empty():
		pid = str(StatsStore.load_settings().get("player_id", ""))
	var url := _resolve_api_url()
	if not pid.is_empty():
		url += "?player_id=" + pid.uri_encode()
	if OS.has_feature("web"):
		var js := "window.__pkLbGet=null;fetch(%s,{method:'GET',cache:'no-store',headers:{'Accept':'application/json'}}).then(function(r){return r.text().then(function(t){window.__pkLbGet={ok:r.ok,code:r.status,body:t};});}).catch(function(e){window.__pkLbGet={ok:false,code:0,body:String(e)};});" % JSON.stringify(url)
		JavaScriptBridge.eval(js)
		_web_get_pending = true
		set_process(true)
		return
	if not is_instance_valid(_get_req):
		return
	if _get_busy:
		_get_req.cancel_request()
		_get_busy = false
	var err := _get_req.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		request_failed.emit("Не удалось подключиться к серверу рейтингов")
		return
	_get_busy = true


func submit_score(payload: Dictionary) -> void:
	var cfg := StatsStore.load_settings()
	var board := str(payload.get("board", ""))
	if not (board in ["daily", "survival", "campaign", "skirmish"]):
		return
	var pid := str(payload.get("player_id", cfg.get("player_id", "")))
	var pname := str(payload.get("name", cfg.get("player_name", "")))
	var fac := clampi(int(payload.get("faction", 0)), 0, 2)
	var diff := clampi(int(payload.get("difficulty", 1)), 0, 2)
	var waves := maxi(0, int(payload.get("waves", 0)))
	var time_s := maxi(0, int(payload.get("time_s", 0)))
	var stars := maxi(0, int(payload.get("stars", 0)))
	var completed := maxi(0, int(payload.get("completed", 0)))
	var kills := maxi(0, int(payload.get("kills", 0)))
	var sig := make_signature(board, pid, fac, waves, time_s, stars, completed)
	var clean := {
		"board": board,
		"player_id": pid,
		"name": pname,
		"faction": fac,
		"difficulty": diff,
		"waves": waves,
		"time_s": time_s,
		"stars": stars,
		"completed": completed,
		"kills": kills,
		"sig": sig
	}
	_post_queue.append(clean)
	_pump_posts()


func submit_campaign_progress(preferred_faction: int = -1) -> bool:
	var prog := CampaignStore.load_progress()
	var comp_count := CampaignStore.completed_count(prog)
	if comp_count < 1:
		return false
	var stars := clampi(Achievements.total_campaign_stars(prog), comp_count, 39)
	var times_dict: Dictionary = prog.get("best_times", {})
	var total_t := 0
	for tv: Variant in times_dict.values():
		total_t += maxi(0, int(tv))
	if total_t < 10:
		total_t = comp_count * 120
	var fac := clampi(preferred_faction if preferred_faction >= 0 else int(prog.get("last_faction", 0)), 0, 2)
	submit_score({
		"board": "campaign",
		"faction": fac,
		"difficulty": 1,
		"waves": 0,
		"time_s": clampi(total_t, 10, 172800),
		"stars": stars,
		"completed": clampi(comp_count, 1, 13),
		"kills": 0
	})
	return true


func sync_local_best() -> int:
	var st := StatsStore.load_stats()
	var queued := 0
	var w0 := int(st.get("wins_0", 0))
	var w1 := int(st.get("wins_1", 0))
	var w2 := int(st.get("wins_2", 0))
	var best_fac := 0
	if w1 > w0 and w1 >= w2:
		best_fac = 1
	elif w2 > w0 and w2 > w1:
		best_fac = 2
	var best_wave := int(st.get("best_survival_wave", 0))
	if best_wave >= 1:
		submit_score({
			"board": "survival",
			"faction": best_fac,
			"difficulty": 1,
			"waves": clampi(best_wave, 1, 999),
			"time_s": clampi(best_wave * 40, 30, 86400),
			"stars": 0,
			"completed": 0,
			"kills": 0
		})
		queued += 1
	var best_t := int(st.get("best_time_s", 0))
	if best_t >= 15:
		submit_score({
			"board": "skirmish",
			"faction": best_fac,
			"difficulty": 1,
			"waves": 0,
			"time_s": clampi(best_t, 15, 14400),
			"stars": 0,
			"completed": 0,
			"kills": 0
		})
		queued += 1
	if submit_campaign_progress():
		queued += 1
	var today_key := DailyOps.today_utc_key()
	var daily_best := StatsStore.get_daily_best(today_key)
	if daily_best >= 15:
		var dspec := DailyOps.spec_for_date(today_key)
		submit_score({
			"board": "daily",
			"faction": int(dspec.get("player_faction", 0)),
			"difficulty": int(dspec.get("difficulty", 1)),
			"waves": 0,
			"time_s": clampi(daily_best, 15, 14400),
			"stars": 0,
			"completed": 0,
			"kills": 0
		})
		queued += 1
	return queued


func _pump_posts() -> void:
	if _post_busy or _web_post_pending or _post_queue.is_empty():
		return
	var item: Dictionary = _post_queue.pop_front()
	_active_board = str(item.get("board", ""))
	var body := JSON.stringify(item)
	if OS.has_feature("web"):
		var js := "window.__pkLbPost=null;fetch(%s,{method:'POST',cache:'no-store',headers:{'Content-Type':'application/json','Accept':'application/json'},body:%s}).then(function(r){return r.text().then(function(t){window.__pkLbPost={ok:r.ok,code:r.status,body:t};});}).catch(function(e){window.__pkLbPost={ok:false,code:0,body:String(e)};});" % [JSON.stringify(_resolve_api_url()), JSON.stringify(body)]
		JavaScriptBridge.eval(js)
		_web_post_pending = true
		set_process(true)
		return
	if not is_instance_valid(_post_req):
		_active_board = ""
		return
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var err := _post_req.request(_resolve_api_url(), headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_active_board = ""
		request_failed.emit("Не удалось отправить рекорд на сервер")
		_pump_posts()
		return
	_post_busy = true


func _process(_delta: float) -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	if _web_get_pending:
		var raw_g: Variant = JavaScriptBridge.eval("window.__pkLbGet?(function(){var r=JSON.stringify(window.__pkLbGet);window.__pkLbGet=null;return r;})():''")
		if raw_g is String and not (raw_g as String).is_empty():
			_web_get_pending = false
			var parsed: Variant = JSON.parse_string(raw_g as String)
			if parsed is Dictionary:
				var pd := parsed as Dictionary
				_handle_get_text(bool(pd.get("ok", false)), int(pd.get("code", 0)), str(pd.get("body", "")))
			else:
				request_failed.emit("Ошибка ответа сервера рейтингов")
	if _web_post_pending:
		var raw_p: Variant = JavaScriptBridge.eval("window.__pkLbPost?(function(){var r=JSON.stringify(window.__pkLbPost);window.__pkLbPost=null;return r;})():''")
		if raw_p is String and not (raw_p as String).is_empty():
			_web_post_pending = false
			var parsed_p: Variant = JSON.parse_string(raw_p as String)
			if parsed_p is Dictionary:
				var pp := parsed_p as Dictionary
				_handle_post_text(bool(pp.get("ok", false)), int(pp.get("code", 0)), str(pp.get("body", "")))
			else:
				_active_board = ""
				request_failed.emit("Не удалось сохранить рекорд")
				_pump_posts()
	if not _web_get_pending and not _web_post_pending:
		set_process(false)


func _handle_get_text(ok: bool, response_code: int, text: String) -> void:
	if not ok or response_code < 200 or response_code >= 300:
		request_failed.emit("Сервер рейтингов временно недоступен")
		return
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and bool((parsed as Dictionary).get("ok", false)):
		last_data = parsed as Dictionary
		boards_loaded.emit(last_data)
	else:
		request_failed.emit("Ошибка ответа сервера рейтингов")


func _handle_post_text(ok: bool, response_code: int, text: String) -> void:
	var board := _active_board
	_active_board = ""
	if ok and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary and bool((parsed as Dictionary).get("ok", false)):
			var pd := parsed as Dictionary
			last_data = pd
			var rank := int(pd.get("submitted_rank", 0))
			score_submitted.emit(board, rank, pd)
			boards_loaded.emit(pd)
		else:
			request_failed.emit("Не удалось сохранить рекорд")
	else:
		request_failed.emit("Сервер рейтингов временно недоступен")
	_pump_posts()


func _on_get_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_get_busy = false
	_handle_get_text(result == HTTPRequest.RESULT_SUCCESS, response_code, body.get_string_from_utf8())


func _on_post_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_post_busy = false
	_handle_post_text(result == HTTPRequest.RESULT_SUCCESS, response_code, body.get_string_from_utf8())
