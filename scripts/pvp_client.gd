extends Node

# WebSocket client for the PvP relay on amvfeed.com.

signal connected()
signal disconnected(reason: String)
signal waiting(mode: String, code: String)
signal matched(info: Dictionary)
signal room_error(msg: String)
signal peer_left()
signal cmd_received(cmd: Dictionary)
signal snap_received(snap: Dictionary)
signal ev_received(ev: Dictionary)
signal chat_received(from_team: int, text: String)

const DEFAULT_URL := "wss://amvfeed.com/games/pepelnoe-koltso/ws"
const BUFFER := 524288

var ws_url: String = DEFAULT_URL
var _peer: WebSocketPeer
var _pending: Dictionary = {}
var _was_open := false
var _closing := false
var _ping_cd := 12.0
var room_code := ""
var team := -1


func _ready() -> void:
	set_process(false)


func _resolve_url() -> String:
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("(location.hostname==='amvfeed.com'||location.hostname==='www.amvfeed.com')?((location.protocol==='https:'?'wss://':'ws://')+location.host+'/games/pepelnoe-koltso/ws'):''")
		if v is String and not (v as String).is_empty():
			return v as String
	return ws_url


func is_open() -> bool:
	return _peer != null and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func _ensure_connection() -> void:
	if _peer != null:
		var st: int = _peer.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
			return
	_peer = WebSocketPeer.new()
	_peer.outbound_buffer_size = BUFFER
	_peer.inbound_buffer_size = BUFFER
	_peer.max_queued_packets = 4096
	_was_open = false
	_closing = false
	var err: int = _peer.connect_to_url(_resolve_url())
	if err != OK:
		_peer = null
		disconnected.emit("Не удалось подключиться к серверу PvP")
		return
	set_process(true)


func _queue(action: Dictionary) -> void:
	_pending = action
	_ensure_connection()
	if is_open():
		_flush_pending()


func _flush_pending() -> void:
	if _pending.is_empty():
		return
	var act: Dictionary = _pending
	_pending = {}
	_send(act)


func request_quick(faction: int, pname: String = "") -> void:
	_queue({"t": "quick", "faction": faction, "name": pname})


func request_create(faction: int, pname: String = "") -> void:
	_queue({"t": "create", "faction": faction, "name": pname})


func request_join(code: String, faction: int, pname: String = "") -> void:
	_queue({"t": "join", "code": code, "faction": faction, "name": pname})


func leave_room() -> void:
	_pending = {}
	room_code = ""
	team = -1
	if is_open():
		_send({"t": "leave"})


func disconnect_peer() -> void:
	_pending = {}
	_closing = true
	room_code = ""
	team = -1
	if _peer != null:
		_peer.close()
	set_process(false)
	_peer = null


func send_cmd(cmd: Dictionary) -> void:
	var d: Dictionary = cmd.duplicate()
	d["t"] = "cmd"
	_send(d)


func send_snap(snap: Dictionary) -> void:
	var d: Dictionary = snap.duplicate()
	d["t"] = "snap"
	_send(d)


func send_ev(ev: Dictionary) -> void:
	var d: Dictionary = ev.duplicate()
	d["t"] = "ev"
	_send(d)


func send_chat(text: String) -> void:
	_send({"t": "chat", "text": text})


func _send(obj: Dictionary) -> void:
	if not is_open():
		return
	_peer.send_text(JSON.stringify(obj))


func _process(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	var st: int = _peer.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			_ping_cd = 12.0
			connected.emit()
			_flush_pending()
		_ping_cd -= delta
		if _ping_cd <= 0.0:
			_ping_cd = 12.0
			_send({"t": "ping"})
		while _peer != null and _peer.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _peer.get_packet()
			_handle(pkt.get_string_from_utf8())
			if _peer == null:
				return
	elif st == WebSocketPeer.STATE_CLOSED:
		var was: bool = _was_open
		_peer = null
		set_process(false)
		if not _closing:
			disconnected.emit("Соединение с сервером потеряно" if was else "Сервер PvP недоступен")
		_closing = false


func _handle(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var t: String = str(msg.get("t", ""))
	match t:
		"created":
			room_code = str(msg.get("code", ""))
			team = int(msg.get("team", 0))
			waiting.emit("room", room_code)
		"waiting":
			waiting.emit(str(msg.get("mode", "quick")), "")
		"matched":
			room_code = str(msg.get("code", ""))
			team = int(msg.get("team", 0))
			matched.emit(msg)
		"error":
			room_error.emit(str(msg.get("msg", "Ошибка")))
		"peer_left":
			peer_left.emit()
		"chat":
			chat_received.emit(int(msg.get("from", 0)), str(msg.get("text", "")))
		"cmd":
			cmd_received.emit(msg)
		"snap":
			snap_received.emit(msg)
		"ev":
			ev_received.emit(msg)
		_:
			pass
