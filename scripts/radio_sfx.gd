extends Node

# Lightweight procedural radio squelch & typewriter synth for briefings and battle comms.

const RATE := 22050
const POOL := 4

var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var cooldowns: Dictionary = {}
var muted := false
var sfx_volume := 0.85
var _next_player := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 739152
	_build_streams()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.name = "RadioSfx_%d" % i
		add_child(p)
		players.append(p)


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	if muted:
		for p in players:
			if is_instance_valid(p):
				p.stop()


func set_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)


func play_open() -> void:
	_play("radio_open", -20.0, 1.0, 0.14)


func play_close() -> void:
	_play("radio_close", -22.0, 1.0, 0.12)


func play_tick(_pitch: float = 1.0) -> void:
	pass


func _play(name_: String, vol_db: float, pitch: float, min_gap: float) -> void:
	if muted or sfx_volume <= 0.01 or not streams.has(name_) or players.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	if now < float(cooldowns.get(name_, 0.0)):
		return
	cooldowns[name_] = now + min_gap
	var p := players[_next_player]
	_next_player = (_next_player + 1) % POOL
	if not is_instance_valid(p):
		return
	p.stream = streams[name_]
	p.volume_db = vol_db + linear_to_db(sfx_volume)
	p.pitch_scale = clampf(pitch * _rng.randf_range(0.95, 1.05), 0.55, 1.85)
	p.play()


func _exit_tree() -> void:
	for p in players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	players.clear()
	streams.clear()


func _build_streams() -> void:
	# Quiet, warm ultra-short soft click on radio open (zero high-pitched beeps)
	streams["radio_open"] = _make_wav(0.07, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(float(st[0]), n, 0.18)
		var env := sin(minf(1.0, u * 8.0) * PI * 0.5) * exp(-u * 14.0)
		var thud := sin(TAU * lerpf(180.0, 95.0, u) * t) * 0.28 * env
		var air := float(st[0]) * 0.12 * exp(-u * 16.0)
		return clampf(thud + air, -1.0, 1.0)
	)
	# Soft muted UI click on radio close
	streams["radio_close"] = _make_wav(0.06, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(float(st[0]), n, 0.15)
		var thud := sin(TAU * lerpf(150.0, 80.0, u) * t) * 0.22 * exp(-u * 16.0)
		return clampf(thud + float(st[0]) * 0.08 * exp(-u * 18.0), -1.0, 1.0)
	)


func _make_wav(duration: float, synth: Callable) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var state := [0.0, 0.0]
	for i in samples:
		var t := float(i) / float(RATE)
		var v: float = clampf(float(synth.call(t, duration, state)), -1.0, 1.0)
		var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
