extends Node

const RATE := 22050
const POOL := 20

var streams: Dictionary = {}
var voice_streams: Dictionary = {}
var voice_player: AudioStreamPlayer
var players: Array[AudioStreamPlayer] = []
var ambient: AudioStreamPlayer
var ambient_rain: AudioStreamPlayer
var ambient_combat: AudioStreamPlayer
var ambient_rhythm: AudioStreamPlayer
var cooldowns: Dictionary = {}
var muted := false
var sfx_volume := 1.0
var music_volume := 0.72
var has_battle_music := false
var _combat_heat := 0.0
var _smooth_heat := 0.0
var _rain_amount := 0.0
var _night_amount := 0.0
var underground := false
var _biome_id := "center"
var camera_focus := Vector2.ZERO
var _amb_timer := 3.5
var _next_player := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 4192837
	_build_streams()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		add_child(p)
		players.append(p)
	ambient = AudioStreamPlayer.new()
	ambient.name = "AmbientCity"
	ambient.stream = streams["wind"]
	ambient.volume_db = -25.5
	add_child(ambient)
	ambient.play()
	ambient_rain = AudioStreamPlayer.new()
	ambient_rain.name = "AmbientRain"
	ambient_rain.stream = streams["rain"]
	ambient_rain.volume_db = -80.0
	add_child(ambient_rain)
	ambient_rain.play()
	ambient_combat = AudioStreamPlayer.new()
	ambient_combat.name = "AmbientCombat"
	ambient_combat.stream = streams["combat_bed"]
	ambient_combat.volume_db = -80.0
	add_child(ambient_combat)
	ambient_combat.play()
	ambient_rhythm = AudioStreamPlayer.new()
	ambient_rhythm.name = "AmbientRhythm"
	ambient_rhythm.stream = streams["battle_rhythm"]
	ambient_rhythm.volume_db = -80.0
	add_child(ambient_rhythm)
	ambient_rhythm.play()
	voice_player = AudioStreamPlayer.new()
	voice_player.name = "VoiceRadioPlayer"
	add_child(voice_player)
	_apply_volumes()

func _process(delta: float) -> void:
	if muted:
		return
	_combat_heat = maxf(0.0, _combat_heat - delta * 0.095)
	_smooth_heat = lerpf(_smooth_heat, _combat_heat, clampf(delta * (2.6 if _combat_heat > _smooth_heat else 0.75), 0.0, 1.0))
	_amb_timer -= delta
	if _amb_timer <= 0.0:
		_amb_timer = _rng.randf_range(3.2, 6.8) if _smooth_heat >= 0.32 else _rng.randf_range(4.5, 9.5)
		if _smooth_heat >= 0.32:
			if not underground and _smooth_heat >= 0.62 and _rng.randf() < 0.35:
				play("siren_far", -16.5, _rng.randf_range(0.95, 1.05), 5.0)
			else:
				play("distant_battle", -14.5 + _smooth_heat * 4.5, _rng.randf_range(0.88, 1.10), 2.5)
		elif underground:
			play("distant_city" if _rng.randf() < 0.58 else "metal_creak", -14.5, _rng.randf_range(0.84, 1.04), 3.0)
		elif _rain_amount >= 0.65 and _rng.randf() < 0.22:
			play("thunder", -18.5, _rng.randf_range(0.84, 1.02), 28.0)
		elif _night_amount >= 0.55:
			play("cricket", -17.0, _rng.randf_range(0.92, 1.08), 2.5)
		elif _rng.randf() < 0.68:
			play("bird_1" if _rng.randf() < 0.55 else "bird_2", -15.0, _rng.randf_range(0.92, 1.12), 2.0)
		else:
			play("distant_city", -18.0, _rng.randf_range(0.90, 1.10), 3.0)
	_apply_volumes()

func set_biome(map_id: String, is_under: bool) -> void:
	_biome_id = map_id
	underground = is_under
	if is_instance_valid(ambient):
		ambient.stream = streams["metro_bed"] if is_under else streams["wind"]
		match map_id:
			"zil_factory": ambient.pitch_scale = 0.88
			"ostankino", "msu_hills": ambient.pitch_scale = 1.08
			"moscow_city": ambient.pitch_scale = 0.94
			_: ambient.pitch_scale = 1.0
		if not muted:
			ambient.play()
	_apply_volumes()

func set_environment(rain: float, night: float) -> void:
	_rain_amount = clampf(rain, 0.0, 1.0)
	_night_amount = clampf(night, 0.0, 1.0)
	_apply_volumes()

func atten_for(world_pos: Vector3) -> float:
	if world_pos == Vector3.ZERO:
		return 0.0
	var dist := Vector2(world_pos.x - camera_focus.x, world_pos.z - camera_focus.y).length()
	return lerpf(0.0, -8.5, clampf((dist - 16.0) / 36.0, 0.0, 1.0))

func notify_combat(weight: float = 0.35) -> void:
	_combat_heat = minf(1.0, _combat_heat + weight)

func play_infantry_scream(world_pos: Vector3 = Vector3.ZERO) -> void:
	var picks := ["scream_1", "scream_2", "scream_3", "scream_4"]
	play(picks[_rng.randi_range(0, 3)], -3.5 + atten_for(world_pos), _rng.randf_range(0.86, 1.18), 0.14)
	notify_combat(0.22)

func play_hit(is_infantry: bool, heavy: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	var att := atten_for(world_pos)
	if is_infantry:
		play("grunt", (-4.5 if heavy else -6.5) + att, _rng.randf_range(0.88, 1.14), 0.11)
	else:
		play("hit_armor", (-5.0 if heavy else -7.5) + att, _rng.randf_range(0.86, 1.16), 0.09)

func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()

func _apply_volumes() -> void:
	var sfx_db := -80.0 if (muted or sfx_volume <= 0.01) else linear_to_db(sfx_volume)
	if is_instance_valid(ambient):
		if muted or sfx_volume <= 0.01:
			ambient.volume_db = -80.0
		else:
			var base_amb := lerpf(-20.0, -24.0, _rain_amount) if underground else lerpf(-25.5, -30.5, _rain_amount)
			ambient.volume_db = base_amb - _smooth_heat * (3.0 if underground else 3.5) + sfx_db
	if is_instance_valid(ambient_rain):
		if muted or sfx_volume <= 0.01 or _rain_amount <= 0.02:
			ambient_rain.volume_db = -80.0
		else:
			ambient_rain.volume_db = lerpf(-42.0, -21.5, _rain_amount) + sfx_db
	if is_instance_valid(ambient_combat):
		if muted or sfx_volume <= 0.01 or _smooth_heat <= 0.04:
			ambient_combat.volume_db = -80.0
		else:
			ambient_combat.volume_db = lerpf(-32.0, -10.5, pow(_smooth_heat, 0.85)) + sfx_db
	if is_instance_valid(ambient_rhythm):
		if muted or has_battle_music or music_volume <= 0.01 or _smooth_heat <= 0.38:
			ambient_rhythm.volume_db = -80.0
		else:
			ambient_rhythm.volume_db = lerpf(-30.0, -13.0, clampf((_smooth_heat - 0.38) / 0.62, 0.0, 1.0)) + linear_to_db(music_volume)

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_apply_volumes()
	if muted:
		for p in players:
			p.stop()
		if is_instance_valid(voice_player):
			voice_player.stop()

func toggle_mute() -> bool:
	set_muted(not muted)
	return muted

# The match is over: silence wind and leftovers before the outcome screen.
# Processing is disabled right after this, so nothing can fade them later.
func silence() -> void:
	for p in players:
		p.stop()
	if is_instance_valid(voice_player):
		voice_player.stop()
	if is_instance_valid(ambient):
		ambient.stop()
	if is_instance_valid(ambient_rain):
		ambient_rain.stop()
	if is_instance_valid(ambient_combat):
		ambient_combat.stop()
	if is_instance_valid(ambient_rhythm):
		ambient_rhythm.stop()

func _exit_tree() -> void:
	# A playing stream keeps its playback alive past the scene teardown and is
	# reported as a leaked ObjectDB instance; release both explicitly on exit.
	silence()
	if is_instance_valid(ambient):
		ambient.stream = null
	if is_instance_valid(ambient_rain):
		ambient_rain.stream = null
	if is_instance_valid(ambient_combat):
		ambient_combat.stream = null
	if is_instance_valid(ambient_rhythm):
		ambient_rhythm.stream = null
	for p in players:
		p.stream = null
	if is_instance_valid(voice_player):
		voice_player.stream = null
		voice_player = null
	players.clear()
	streams.clear()
	voice_streams.clear()
	ambient = null
	ambient_rain = null
	ambient_combat = null
	ambient_rhythm = null

func play(name_: String, vol_db: float = -5.0, pitch: float = 1.0, min_gap: float = 0.045) -> void:
	if muted or sfx_volume <= 0.01 or not streams.has(name_):
		return
	var now := Time.get_ticks_msec() * 0.001
	if now < float(cooldowns.get(name_, 0.0)):
		return
	cooldowns[name_] = now + min_gap
	var p := players[_next_player]
	_next_player = (_next_player + 1) % POOL
	p.stream = streams[name_]
	p.volume_db = vol_db + linear_to_db(sfx_volume)
	p.pitch_scale = clampf(pitch * _rng.randf_range(0.94, 1.06), 0.5, 2.0)
	p.play()

func play_weapon(weapon: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if weapon not in ["repair", "capture"]:
		notify_combat()
	var att := atten_for(world_pos)
	match weapon:
		"shell": play("shell", -3.0 + att, 1.0, 0.08)
		"beam": play("beam", -4.5 + att, 1.0, 0.08)
		"flame": play("flame", -6.5 + att, 1.0, 0.12)
		"pulse": play("pulse", -6.0 + att, 1.0, 0.065)
		"blade": play("blade", -5.2 + att, 1.0, 0.075)
		"repair", "capture": play("repair", -11.0 + att, 1.0, 0.22)
		_: play("rifle", -7.0 + att, 1.0, 0.055)

func play_burst(heavy: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	notify_combat(0.55 if heavy else 0.32)
	var att := atten_for(world_pos)
	if heavy:
		play("burst_heavy", -1.0 + att, 1.0, 0.10)
		play("shock", -4.5 + att, 1.0, 0.10)
	else:
		play("burst_small", -4.0 + att, 1.0, 0.075)
		play("shock", -10.5 + att, 1.18, 0.09)

func play_unit_voice(category: String, faction: int = 0) -> void:
	if muted or sfx_volume <= 0.01 or not is_instance_valid(voice_player) or voice_streams.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	if now < float(cooldowns.get("voice_alert", 0.0)):
		return
	if voice_player.playing and category != "poke":
		return
	if category != "poke" and now < float(cooldowns.get("voice_unit", 0.0)):
		return
	if category in ["select", "ready"] and _rng.randf() > 0.35:
		return
	var pool: Array[String] = []
	if faction == 0:
		match category:
			"select": pool = ["syn_sel_1", "syn_sel_2", "syn_sel_3"]
			"move": pool = ["syn_move_1", "syn_move_2", "syn_move_3"]
			"attack": pool = ["syn_atk_1", "syn_atk_2"]
			"ready": pool = ["syn_ready"]
			"poke": pool = ["syn_poke_1", "syn_poke_2"]
	else:
		match category:
			"select": pool = ["ord_sel_1", "ord_sel_2"]
			"move": pool = ["ord_move_1", "ord_move_2"]
			"attack": pool = ["ord_atk_1", "ord_atk_2"]
			"ready": pool = ["ord_ready"]
			"poke": pool = ["ord_poke_1", "ord_poke_2"]
	var avail: Array[String] = []
	for k: String in pool:
		if voice_streams.has(k):
			avail.append(k)
	if avail.is_empty():
		return
	var pick := avail[_rng.randi_range(0, avail.size() - 1)]
	var cd := 4.5 if category == "poke" else (16.0 if category in ["select", "ready"] else 11.0)
	cooldowns["voice_unit"] = now + cd
	voice_player.stream = voice_streams[pick]
	voice_player.volume_db = (-7.0 if category == "poke" else -8.5) + linear_to_db(sfx_volume)
	voice_player.pitch_scale = 1.0
	voice_player.play()

func play_alert_voice(key: String) -> void:
	if muted or sfx_volume <= 0.01 or not is_instance_valid(voice_player) or voice_streams.is_empty():
		return
	var full_key := key if voice_streams.has(key) else ("alert_" + key)
	if not voice_streams.has(full_key):
		return
	if voice_player.playing:
		return
	var now := Time.get_ticks_msec() * 0.001
	var key_cd := "voice_alert_" + full_key
	if now < float(cooldowns.get("voice_alert", 0.0)) or now < float(cooldowns.get(key_cd, 0.0)):
		return
	cooldowns["voice_alert"] = now + 14.0
	cooldowns[key_cd] = now + 28.0
	cooldowns["voice_unit"] = maxf(float(cooldowns.get("voice_unit", 0.0)), now + 6.0)
	voice_player.stream = voice_streams[full_key]
	voice_player.volume_db = -8.0 + linear_to_db(sfx_volume)
	voice_player.pitch_scale = 1.0
	voice_player.play()

func _build_streams() -> void:
	voice_streams.clear()
	for vk: String in [
		"syn_sel_1", "syn_sel_2", "syn_sel_3", "syn_move_1", "syn_move_2", "syn_move_3", "syn_atk_1", "syn_atk_2", "syn_ready", "syn_poke_1", "syn_poke_2",
		"ord_sel_1", "ord_sel_2", "ord_move_1", "ord_move_2", "ord_atk_1", "ord_atk_2", "ord_ready", "ord_poke_1", "ord_poke_2",
		"alert_attack", "alert_building", "alert_lowpower", "alert_crate"
	]:
		var vp := "res://assets/audio/voices/%s.ogg" % vk
		if ResourceLoader.exists(vp):
			var st := load(vp) as AudioStream
			if st != null:
				voice_streams[vk] = st
	# Snappy 3-round tactical rifle burst with mechanical click & air crack
	streams["rifle"] = _make_wav(0.22, func(t: float, _d: float, st: Array) -> float:
		var pulse_i := int(floor(t / 0.068))
		if pulse_i > 2:
			return 0.0
		var lt := t - float(pulse_i) * 0.068
		var env := exp(-lt * 46.0)
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.52)
		var snap := n * exp(-lt * 130.0) * 0.55
		var body := sin(TAU * lerpf(320.0, 95.0, clampf(lt * 32.0, 0.0, 1.0)) * lt) * 0.45
		return clampf((st[0] * 0.72 + body + snap) * env, -1.0, 1.0)
	)
	# Punchy tank cannon boom + metallic breech ring + rolling tail
	streams["shell"] = _make_wav(0.54, func(t: float, _d: float, st: Array) -> float:
		var sub_env := exp(-t * 6.8)
		var freq := lerpf(145.0, 32.0, clampf(t * 7.5, 0.0, 1.0))
		st[1] += TAU * freq / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, lerpf(0.28, 0.05, clampf(t * 2.5, 0.0, 1.0)))
		var breech := (sin(TAU * 410.0 * t) * 0.25 + sin(TAU * 635.0 * t) * 0.14) * exp(-t * 22.0)
		var crack := n * exp(-t * 58.0) * 0.50
		return clampf(sin(st[1]) * 0.78 * sub_env + st[0] * 0.78 * exp(-t * 5.2) + breech + crack, -1.0, 1.0)
	)
	# Crackling RA3 Tesla / Neuro high-voltage arc discharge
	streams["beam"] = _make_wav(0.32, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(980.0, 210.0, pow(u, 0.7))
		st[0] += TAU * freq / RATE
		var buzz := sin(TAU * 100.0 * t) * 0.40 + sin(TAU * 200.0 * t) * 0.22
		var crackle := _rng.randf_range(-1.0, 1.0) * (0.48 if _rng.randf() < 0.35 else 0.14)
		var sweep := sin(st[0]) * 0.60 + sin(st[0] * 2.03) * 0.30
		var env := sin(minf(1.0, u * 16.0) * PI * 0.5) * exp(-u * 3.4)
		return clampf((sweep + buzz + crackle) * env, -1.0, 1.0)
	)
	# Futuristic rail / pulse energy burst
	streams["pulse"] = _make_wav(0.20, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(640.0, 130.0, pow(u, 0.65))
		st[0] += TAU * freq / RATE
		var punch := sin(TAU * lerpf(210.0, 58.0, u) * t) * 0.45 * exp(-u * 9.0)
		var shimmer := (sin(st[0]) * 0.62 + sin(st[0] * 1.52) * 0.28) * exp(-u * 4.5)
		return clampf(shimmer + punch, -1.0, 1.0)
	)
	# Pressurized napalm jet with turbulent low-mid roar & ember pops
	streams["flame"] = _make_wav(0.38, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var env := sin(minf(1.0, u * 5.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.15) * 2.8)
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.22)
		st[1] = lerpf(st[1], st[0], 0.30)
		var roar: float = float(st[1]) * 1.15 + sin(TAU * 92.0 * t) * 0.20
		var pop := (_rng.randf_range(-1.0, 1.0) * 0.32) if _rng.randf() < 0.04 else 0.0
		return clampf((roar + pop) * env, -1.0, 1.0)
	)
	# Electric shock-baton slash + high-voltage spark snap
	streams["blade"] = _make_wav(0.16, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.68)
		var whoosh: float = float(st[0]) * 0.65 * sin(u * PI)
		var zap := (sin(TAU * lerpf(1500.0, 520.0, u) * t) * 0.35 + n * 0.28) * exp(-u * 8.5)
		var thwack := sin(TAU * lerpf(240.0, 72.0, u) * t) * 0.55 * exp(-u * 10.0)
		return clampf(whoosh * 0.72 + zap * 0.95 + thwack, -1.0, 1.0)
	)
	streams["repair"] = _make_wav(0.22, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		var env := sin(u * PI)
		return (sin(TAU * 580.0 * t) * 0.42 + sin(TAU * 870.0 * t) * 0.28 + _rng.randf_range(-0.12, 0.12)) * env * 0.65
	)
	# Layered small blast: supersonic crack + bass thump + fireball roar
	streams["burst_small"] = _make_wav(0.68, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(125.0, 28.0, pow(u, 0.48))
		st[1] += TAU * freq / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, lerpf(0.36, 0.045, u))
		var crack := n * exp(-t * 55.0) * 0.65
		var debris := (n * 0.30) if (u > 0.12 and u < 0.62 and _rng.randf() < 0.06) else 0.0
		var env := exp(-u * 4.4)
		return clampf((sin(st[1]) * 0.72 + st[0] * 0.95) * env + crack + debris, -1.0, 1.0)
	)
	# Massive RA3 heavy explosion: chest-thump sub + debris clatter + rolling blast
	streams["burst_heavy"] = _make_wav(1.38, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(96.0, 22.0, pow(u, 0.40))
		st[1] += TAU * freq / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, lerpf(0.26, 0.03, u))
		var crack := n * exp(-t * 42.0) * 0.80
		var crackle := (n * 0.42) if (u > 0.08 and u < 0.65 and _rng.randf() < 0.10) else 0.0
		var env := exp(-u * 3.0)
		return clampf((sin(st[1]) * 0.88 + st[0] * 1.10) * env + crack + crackle, -1.0, 1.0)
	)
	# Deep air-compression shockwave thump & pressure whoosh
	streams["shock"] = _make_wav(0.56, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(72.0, 22.0, pow(u, 0.50))
		st[1] += TAU * freq / RATE
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.08)
		var sub := sin(st[1]) * 0.90 * exp(-u * 3.8)
		var air: float = float(st[0]) * 0.55 * sin(minf(1.0, u * 4.0) * PI * 0.5) * exp(-u * 4.6)
		return clampf(sub + air, -1.0, 1.0)
	)
	streams["click"] = _make_wav(0.05, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		return (sin(TAU * 1050.0 * t) * 0.45 + sin(TAU * 525.0 * t) * 0.25) * exp(-u * 14.0)
	)
	streams["order"] = _make_wav(0.14, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		var freq := 560.0 if u < 0.45 else 820.0
		var squelch := _rng.randf_range(-0.18, 0.18) * exp(-u * 18.0)
		return clampf((sin(TAU * freq * t) * 0.42 + sin(TAU * freq * 1.5 * t) * 0.15) * exp(-u * 6.0) + squelch, -1.0, 1.0)
	)
	streams["attack_order"] = _make_wav(0.16, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		var freq := 480.0 if u < 0.45 else 360.0
		var squelch := _rng.randf_range(-0.22, 0.22) * exp(-u * 16.0)
		return clampf((sin(TAU * freq * t) * 0.52 + sin(TAU * freq * 1.5 * t) * 0.24) * exp(-u * 5.0) + squelch, -1.0, 1.0)
	)
	streams["build"] = _make_wav(0.28, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.14)
		var thump := sin(TAU * lerpf(150.0, 48.0, u) * t) * 0.78
		var clank := (sin(TAU * 420.0 * t) * 0.22 + sin(TAU * 690.0 * t) * 0.14) * exp(-u * 14.0)
		return clampf((thump + st[0] * 0.45) * exp(-u * 6.5) + clank, -1.0, 1.0)
	)
	streams["ready"] = _make_wav(0.34, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		var freq := 523.25 if u < 0.42 else 783.99
		var local_u := (u / 0.42) if u < 0.42 else ((u - 0.42) / 0.58)
		return (sin(TAU * freq * t) * 0.46 + sin(TAU * freq * 1.5 * t) * 0.14) * exp(-local_u * 4.2)
	)
	streams["cash"] = _make_wav(0.28, func(t: float, _d: float, _st: Array) -> float:
		var note := 0 if t < 0.085 else 1
		var lt := t if note == 0 else (t - 0.085)
		var freq := 523.25 if note == 0 else 659.25
		var att := sin(minf(1.0, lt / 0.008) * PI * 0.5)
		var dec := exp(-lt * (18.0 if note == 0 else 11.5))
		var body := sin(TAU * freq * lt) * 0.34 + sin(TAU * freq * 2.0 * lt) * 0.08
		return clampf(body * att * dec, -1.0, 1.0)
	)
	streams["alert"] = _make_wav(0.42, func(t: float, d: float, _st: Array) -> float:
		var u := t / d
		var pulse_env := sin(fmod(u * 2.0, 1.0) * PI)
		return (sin(TAU * 680.0 * t) * 0.58 + sin(TAU * 1020.0 * t) * 0.24) * pulse_env * 0.48
	)
	# Soft, warm, click-free 6.4s Moscow city breeze bed with crossfaded seamless loop
	streams["wind"] = _make_soft_wind(6.4)
	# Soft, warm, click-free 7.2s rainfall bed with crossfaded seamless loop
	streams["rain"] = _make_soft_rain(7.2)
	# Daytime park songbird chirps
	# Graceful two-note Patriarch's Pond swan / goose honk
	streams["honk"] = _make_wav(0.38, func(t: float, _d: float, _st: Array) -> float:
		var pulse := 0 if t < 0.14 else (1 if t > 0.17 else -1)
		if pulse < 0:
			return 0.0
		var lt := t if pulse == 0 else (t - 0.17)
		var f := 335.0 if pulse == 0 else 285.0
		var env := sin(minf(1.0, lt / 0.014) * PI * 0.5) * exp(-lt * 13.0)
		var nasal := sin(TAU * f * lt) * 0.45 + sin(TAU * f * 2.0 * lt) * 0.30 + sin(TAU * f * 3.0 * lt) * 0.16
		return clampf(nasal * env, -1.0, 1.0)
	)
	streams["bird_1"] = _make_wav(0.45, func(t: float, _d: float, _st: Array) -> float:
		var note := 0 if t < 0.14 else (1 if t > 0.21 and t < 0.38 else -1)
		if note < 0:
			return 0.0
		var lt := t if note == 0 else (t - 0.21)
		var dur := 0.14 if note == 0 else 0.17
		var u := lt / dur
		var f := lerpf(2400.0, 3250.0, u) if note == 0 else lerpf(3100.0, 2600.0, u)
		return sin(TAU * f * lt) * sin(u * PI) * 0.28
	)
	streams["bird_2"] = _make_wav(0.55, func(t: float, _d: float, _st: Array) -> float:
		var seg := int(floor(t / 0.18))
		if seg > 2:
			return 0.0
		var lt := fmod(t, 0.18)
		var u := lt / 0.14
		if u > 1.0:
			return 0.0
		var base := 2150.0 + float(seg) * 320.0
		var f := base + 420.0 * sin(u * PI)
		return sin(TAU * f * lt) * sin(u * PI) * 0.26
	)
	# Nighttime warm Moscow crickets
	streams["cricket"] = _make_wav(0.65, func(t: float, _d: float, _st: Array) -> float:
		var pulse_i := int(floor(t / 0.11))
		if pulse_i > 4:
			return 0.0
		var lt := fmod(t, 0.11)
		if lt > 0.065:
			return 0.0
		var u := lt / 0.065
		return sin(TAU * 4250.0 * lt) * sin(u * PI) * (0.65 + 0.35 * sin(TAU * 90.0 * lt)) * 0.20
	)
	# Rolling distant thunder during rain
	streams["thunder"] = _make_wav(2.2, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.018)
		st[1] = lerpf(st[1], st[0], 0.03)
		var rumble: float = float(st[1]) * 3.2 + sin(TAU * 38.0 * t) * 0.18
		var env := sin(minf(1.0, u * 5.5) * PI * 0.5) * exp(-maxf(0.0, u - 0.15) * 2.4)
		return clampf(rumble * env, -1.0, 1.0)
	)
	# Subtle distant Moscow metro / city rumble
	streams["distant_city"] = _make_wav(1.4, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		st[0] = lerpf(st[0], n, 0.025)
		var body: float = float(st[0]) * 1.6 + sin(TAU * 62.0 * t) * 0.15 + sin(TAU * 93.0 * t) * 0.09
		return clampf(body * sin(u * PI) * 0.42, -1.0, 1.0)
	)
	streams["emp"] = _make_wav(0.75, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var freq := lerpf(960.0, 44.0, pow(u, 0.68))
		st[0] += TAU * freq / RATE
		var buzz := sin(st[0]) * 0.72 + sin(st[0] * 1.5) * 0.28 + sin(TAU * 48.0 * t) * 0.35 * exp(-u * 2.6)
		var crackle := _rng.randf_range(-0.32, 0.32) if (u < 0.45 and _rng.randf() < 0.25) else 0.0
		return clampf((buzz * (0.72 + 0.28 * sin(TAU * 24.0 * t)) + crackle) * exp(-u * 2.8), -1.0, 1.0)
	)
	# Formant-filtered visceral combat screams (3 distinct voices)
	streams["scream_1"] = _make_wav(0.52, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var pitch := lerpf(320.0, 138.0, pow(u, 0.65)) + sin(TAU * 22.0 * t) * 14.0
		var ph := float(st[0]) + TAU * pitch / RATE
		st[0] = ph
		var glottal := sin(ph) * 0.55 + sin(ph * 2.0) * 0.35 + sin(ph * 3.0) * 0.22 + sin(ph * 5.0) * 0.12
		var breath := _rng.randf_range(-1.0, 1.0)
		var s1 := lerpf(float(st[1]), breath, 0.35)
		st[1] = s1
		var rasp := glottal * (0.8 + 0.2 * s1) + s1 * 0.28
		var env := sin(minf(1.0, u * 9.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.14) * 3.4)
		return clampf(rasp * env, -1.0, 1.0)
	)
	streams["scream_2"] = _make_wav(0.60, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var pitch := lerpf(210.0, 96.0, pow(u, 0.55)) + sin(TAU * 17.0 * t) * 9.0
		var ph := float(st[0]) + TAU * pitch / RATE
		st[0] = ph
		var glottal := sin(ph) * 0.60 + sin(ph * 2.0) * 0.42 + sin(ph * 4.0) * 0.20 + sin(ph * 6.0) * 0.10
		var s1 := lerpf(float(st[1]), _rng.randf_range(-1.0, 1.0), 0.28)
		st[1] = s1
		var env := sin(minf(1.0, u * 11.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.16) * 3.2)
		return clampf((glottal * 0.88 + s1 * 0.34) * env, -1.0, 1.0)
	)
	streams["scream_3"] = _make_wav(0.44, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var pitch := lerpf(410.0, 185.0, pow(u, 0.5))
		var ph := float(st[0]) + TAU * pitch / RATE
		st[0] = ph
		var glottal := sin(ph) * 0.52 + sin(ph * 2.01) * 0.38 + sin(ph * 3.02) * 0.25
		var s1 := lerpf(float(st[1]), _rng.randf_range(-1.0, 1.0), 0.42)
		st[1] = s1
		var env := sin(minf(1.0, u * 14.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.10) * 4.1)
		return clampf((glottal * 0.85 + s1 * 0.30) * env, -1.0, 1.0)
	)
	# Short visceral flesh impact & grunt
	streams["grunt"] = _make_wav(0.17, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var thud := sin(TAU * lerpf(165.0, 58.0, u) * t) * 0.68
		var s0 := lerpf(float(st[0]), _rng.randf_range(-1.0, 1.0), 0.35)
		st[0] = s0
		return clampf((thud + s0 * 0.45) * exp(-u * 6.2), -1.0, 1.0)
	)
	# Metallic armor ricochet & hull crunch
	streams["hit_armor"] = _make_wav(0.16, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var clang := sin(TAU * 620.0 * t) * 0.42 + sin(TAU * 1380.0 * t) * 0.24
		var ping := sin(TAU * lerpf(1950.0, 740.0, u) * t) * 0.30
		var s0 := lerpf(float(st[0]), _rng.randf_range(-1.0, 1.0), 0.55)
		st[0] = s0
		return clampf((clang + ping + s0 * 0.32) * exp(-u * 8.5), -1.0, 1.0)
	)
	# Building ruin collapse shatter & heavy stone rumble
	streams["ruin_collapse"] = _make_wav(1.20, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		var s0 := lerpf(float(st[0]), n, lerpf(0.28, 0.04, u))
		var s1 := lerpf(float(st[1]), s0, 0.10)
		st[0] = s0
		st[1] = s1
		var sub := sin(TAU * lerpf(58.0, 24.0, u) * t) * 0.65 * exp(-u * 2.2)
		var rocks := (n * 0.52) if (u > 0.08 and _rng.randf() < 0.09) else 0.0
		return clampf((sub + s1 * 1.45) * exp(-u * 2.0) + rocks * exp(-u * 1.8), -1.0, 1.0)
	)
	# Underground subway drone bed (seamless 4.8s loop)
	var metro_bed := _make_wav(4.8, func(t: float, d: float, st: Array) -> float:
		var n := _rng.randf_range(-1.0, 1.0)
		var s0 := lerpf(float(st[0]), n, 0.04)
		var s1 := lerpf(float(st[1]), s0, 0.04)
		st[0] = s0
		st[1] = s1
		var vent := sin(TAU * 50.0 * t) * 0.14 + sin(TAU * 100.0 * t) * 0.06
		var swell := 0.72 + 0.28 * sin(TAU * t / d)
		return clampf((s1 * 2.4 + vent) * swell, -1.0, 1.0)
	)
	metro_bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	metro_bed.loop_end = int(4.8 * RATE)
	streams["metro_bed"] = metro_bed
	# Adaptive combat tension bed (~96 BPM tactical pulse + sub drone, seamless 4.8s loop)
	var combat_bed := _make_wav(4.8, func(t: float, d: float, st: Array) -> float:
		var n := _rng.randf_range(-1.0, 1.0)
		var s0 := lerpf(float(st[0]), n, 0.06)
		st[0] = s0
		var beat_t := fmod(t, 0.6) / 0.6
		var pulse := exp(-beat_t * 6.5) * sin(TAU * lerpf(78.0, 38.0, beat_t) * beat_t * 0.6) * 0.58
		var drone := (sin(TAU * 55.0 * t) * 0.22 + sin(TAU * 82.4 * t) * 0.12) * (0.75 + 0.25 * sin(TAU * t / d))
		return clampf(pulse + drone + s0 * 0.32, -1.0, 1.0)
	)
	combat_bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
	combat_bed.loop_end = int(4.8 * RATE)
	streams["combat_bed"] = combat_bed
	# Driving industrial battle bass & snare pulse synced to the 0.6s beat grid
	var battle_rhythm := _make_wav(4.8, func(t: float, _d: float, st: Array) -> float:
		var bar_step := int(floor(t / 0.15))
		var step_t := fmod(t, 0.15)
		var sub_u := step_t / 0.15
		var notes := [55.0, 55.0, 65.41, 55.0, 73.42, 65.41, 55.0, 82.41]
		var bf := float(notes[bar_step % notes.size()])
		var ph := float(st[0]) + TAU * bf / RATE
		st[0] = ph
		var saw := (sin(ph) * 0.55 + sin(ph * 2.0) * 0.30 + sin(ph * 3.0) * 0.18) * exp(-sub_u * 2.8)
		var snare := 0.0
		if bar_step % 4 == 2:
			snare = _rng.randf_range(-1.0, 1.0) * exp(-sub_u * 7.5) * 0.42
		elif bar_step % 2 == 1:
			snare = _rng.randf_range(-1.0, 1.0) * exp(-sub_u * 14.0) * 0.18
		return clampf(saw * 0.62 + snare, -1.0, 1.0)
	)
	battle_rhythm.loop_mode = AudioStreamWAV.LOOP_FORWARD
	battle_rhythm.loop_end = int(4.8 * RATE)
	streams["battle_rhythm"] = battle_rhythm
	# Far-off firefight rumble & echoes
	streams["distant_battle"] = _make_wav(1.4, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		var s0 := lerpf(float(st[0]), n, 0.045)
		st[0] = s0
		var thud := exp(-fmod(t, 0.45) * 9.0) * sin(TAU * 48.0 * t) * 0.45
		var pops := (n * 0.35) if _rng.randf() < 0.015 else 0.0
		return clampf((s0 * 1.4 + thud + pops) * sin(u * PI) * 0.55, -1.0, 1.0)
	)
	# Distant wailing city air-raid siren
	streams["siren_far"] = _make_wav(2.0, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var f := lerpf(340.0, 560.0, sin(u * PI))
		var ph := float(st[0]) + TAU * f / RATE
		st[0] = ph
		return clampf((sin(ph) * 0.52 + sin(ph * 2.0) * 0.15) * sin(u * PI) * 0.35, -1.0, 1.0)
	)
	# Subterranean metal stress groan
	streams["metal_creak"] = _make_wav(1.1, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var f := 140.0 + 45.0 * sin(TAU * 3.0 * t)
		var ph := float(st[0]) + TAU * f / RATE
		st[0] = ph
		var s1 := lerpf(float(st[1]), _rng.randf_range(-1.0, 1.0), 0.12)
		st[1] = s1
		return clampf((sin(ph) * 0.42 + s1 * 0.35) * sin(u * PI) * 0.40, -1.0, 1.0)
	)
	# Deep guttural baritone combat scream
	streams["scream_4"] = _make_wav(0.58, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var pitch := lerpf(155.0, 72.0, pow(u, 0.6)) + sin(TAU * 13.0 * t) * 7.0
		var ph := float(st[0]) + TAU * pitch / RATE
		st[0] = ph
		var glottal := sin(ph) * 0.58 + sin(ph * 2.0) * 0.36 + sin(ph * 3.0) * 0.24 + sin(ph * 5.0) * 0.10
		var s1 := lerpf(float(st[1]), _rng.randf_range(-1.0, 1.0), 0.26)
		st[1] = s1
		var env := sin(minf(1.0, u * 10.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.15) * 3.1)
		return clampf((glottal * (0.82 + 0.18 * s1) + s1 * 0.30) * env, -1.0, 1.0)
	)
	# Triumphant 3-note rank promotion fanfare
	streams["promotion"] = _make_wav(0.55, func(t: float, d: float, _st: Array) -> float:
		var step_i := 0 if t < 0.14 else (1 if t < 0.28 else 2)
		var lt := t if step_i == 0 else (t - 0.14 if step_i == 1 else t - 0.28)
		var dur := 0.14 if step_i < 2 else (d - 0.28)
		var u := clampf(lt / maxf(0.01, dur), 0.0, 1.0)
		var freq := 523.25 if step_i == 0 else (659.25 if step_i == 1 else 783.99)
		var tone := sin(TAU * freq * lt) * 0.52 + sin(TAU * freq * 2.0 * lt) * 0.24 + sin(TAU * freq * 3.0 * lt) * 0.10
		var env := sin(minf(1.0, u * 9.0) * PI * 0.5) * exp(-u * (3.6 if step_i < 2 else 2.2))
		return clampf(tone * env, -1.0, 1.0)
	)
	# Punchy double-pulse kill-streak power sting
	streams["streak"] = _make_wav(0.36, func(t: float, d: float, _st: Array) -> float:
		var pulse_i := 0 if t < 0.14 else 1
		var lt := t if pulse_i == 0 else (t - 0.14)
		var dur := 0.14 if pulse_i == 0 else (d - 0.14)
		var u := clampf(lt / maxf(0.01, dur), 0.0, 1.0)
		var chord := sin(TAU * 220.0 * lt) * 0.44 + sin(TAU * 330.0 * lt) * 0.32 + sin(TAU * 440.0 * lt) * 0.24
		return clampf(chord * sin(minf(1.0, u * 12.0) * PI * 0.5) * exp(-u * 4.5), -1.0, 1.0)
	)
	# Snapping timber & foliage shatter crackle
	streams["wood_shatter"] = _make_wav(0.32, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var n := _rng.randf_range(-1.0, 1.0)
		var s0 := lerpf(float(st[0]), n, 0.58)
		var s1 := lerpf(float(st[1]), s0, 0.22)
		st[0] = s0
		st[1] = s1
		var hp := s0 - s1
		var snap := (sin(TAU * 460.0 * t) * 0.32 + sin(TAU * 890.0 * t) * 0.18) * exp(-fmod(t, 0.08) * 38.0)
		return clampf((hp * 1.35 + snap) * exp(-u * 5.2), -1.0, 1.0)
	)
	# Monumental seismic horn + hydraulic charge sweep for Uber-Units
	streams["uber_deploy"] = _make_wav(1.15, func(t: float, d: float, st: Array) -> float:
		var u := t / d
		var horn := sin(TAU * 65.41 * t) * 0.56 + sin(TAU * 130.81 * t) * 0.34 + sin(TAU * 196.0 * t) * 0.16
		var f_sweep := lerpf(160.0, 520.0, pow(u, 0.7))
		var ph := float(st[0]) + TAU * f_sweep / RATE
		st[0] = ph
		var charge := sin(ph) * 0.26 * sin(u * PI)
		var env := sin(minf(1.0, u * 6.0) * PI * 0.5) * exp(-maxf(0.0, u - 0.35) * 2.5)
		return clampf((horn + charge) * env, -1.0, 1.0)
	)
	# Triumphant rising major brass fanfare for mission victory
	streams["victory"] = _make_wav(1.55, func(t: float, _d: float, _st: Array) -> float:
		var starts := [0.0, 0.14, 0.28, 0.44]
		var freqs := [261.63, 329.63, 392.00, 523.25]
		var decays := [4.2, 4.2, 4.0, 2.0]
		var val := 0.0
		for ni in 4:
			var lt := t - float(starts[ni])
			if lt < 0.0:
				continue
			var f := float(freqs[ni])
			var att := sin(minf(1.0, lt / 0.018) * PI * 0.5)
			var env := att * exp(-lt * float(decays[ni]))
			var tone := sin(TAU * f * lt) * 0.46 + sin(TAU * f * 1.5 * lt) * 0.18 + sin(TAU * f * 2.0 * lt) * 0.14
			val += tone * env * (0.58 if ni == 3 else 0.34)
		return clampf(val, -1.0, 1.0)
	)
	# Somber descending minor cadence for mission defeat
	streams["defeat"] = _make_wav(1.25, func(t: float, _d: float, _st: Array) -> float:
		var starts := [0.0, 0.24, 0.48, 0.72]
		var freqs := [146.83, 130.81, 116.54, 110.00]
		var val := 0.0
		for ni in 4:
			var lt := t - float(starts[ni])
			if lt < 0.0:
				continue
			var f := float(freqs[ni])
			var att := sin(minf(1.0, lt / 0.025) * PI * 0.5)
			var env := att * exp(-lt * (3.2 if ni < 3 else 2.4))
			var tone := sin(TAU * f * lt) * 0.50 + sin(TAU * f * 2.0 * lt) * 0.16 + sin(TAU * f * 0.5 * lt) * 0.20
			val += tone * env * 0.42
		return clampf(val, -1.0, 1.0)
	)
	# SoundCraft DSP-mastered signature boss & EMP SFX
	for sk: Array in [
		["ban_hammer", "res://assets/audio/sfx_ban_hammer.wav", 210.0],
		["rkn_siren", "res://assets/audio/sfx_rkn_siren.wav", 310.0],
		["orbital_emp", "res://assets/audio/sfx_orbital_emp.wav", 150.0],
	]:
		var sname := str(sk[0])
		var spath := str(sk[1])
		var sfreq := float(sk[2])
		if ResourceLoader.exists(spath):
			var loaded_st := load(spath) as AudioStream
			if loaded_st != null:
				streams[sname] = loaded_st
				continue
		streams[sname] = _make_wav(0.55, func(t: float, d: float, _st: Array) -> float:
			return sin(TAU * sfreq * t) * exp(-(t / d) * 4.5) * 0.7
		)

func _make_soft_wind(duration: float) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var xfade := int(0.50 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(samples + xfade)
	var lp1 := 0.0
	var lp2 := 0.0
	for _w in 500:
		var nw := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, nw, 0.022)
		lp2 = lerpf(lp2, lp1, 0.048)
	for i in samples + xfade:
		var t := float(i) / float(RATE)
		var n := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.022)
		lp2 = lerpf(lp2, lp1, 0.048)
		var gust := 0.65 + 0.25 * sin(TAU * t / duration) + 0.10 * sin(TAU * 2.0 * t / duration + 1.1)
		var air := 0.5 + 0.5 * sin(TAU * 2.0 * t / duration)
		var hum := sin(TAU * 55.0 * t) * 0.035
		raw[i] = clampf((lp2 * 1.15 + (lp1 - lp2) * 0.18 * air) * gust + hum, -1.0, 1.0)
	return _encode_loop_wav(raw, samples, xfade)


func _make_soft_rain(duration: float) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var xfade := int(0.45 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(samples + xfade)
	var lp1 := 0.0
	var lp2 := 0.0
	for _w in 500:
		var nw := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, nw, 0.085)
		lp2 = lerpf(lp2, lp1, 0.065)
	for i in samples + xfade:
		var n := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.085)
		lp2 = lerpf(lp2, lp1, 0.065)
		raw[i] = clampf(lp2 * 1.15 + (lp1 - lp2) * 0.26, -1.0, 1.0)
	return _encode_loop_wav(raw, samples, xfade)


func _encode_loop_wav(raw: PackedFloat32Array, samples: int, xfade: int) -> AudioStreamWAV:
	for i in xfade:
		var alpha := float(i) / float(xfade)
		var w_head := sin(alpha * PI * 0.5)
		var w_tail := cos(alpha * PI * 0.5)
		raw[i] = clampf(raw[i] * w_head + raw[samples + i] * w_tail, -1.0, 1.0)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var s := clampi(int(roundf(raw[i] * 32767.0)), -32768, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples
	return wav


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
