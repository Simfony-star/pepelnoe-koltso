extends Control

# Full-screen Campaign Finale CGI cutscene player (Desktop VideoStreamTheora + WebGL HTML5 MP4 overlay).

signal finished(from_victory: bool)

const DESKTOP_OGV := "res://assets/campaign/briefing_videos/finale_cinematic.ogv"
const WEB_MP4_REL := "videos/finale_cinematic.mp4?v=1"
const EXPECTED_DURATION := 71.83

var backdrop: ColorRect
var aspect_box: AspectRatioContainer
var video_player: VideoStreamPlayer
var progress_bg: ColorRect
var progress_fill: ColorRect
var skip_btn: Button

var _active := false
var _web_active := false
var _muted := false
var _from_victory := true
var _elapsed := 0.0
var _fonts := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_fonts()
	_build_ui()
	hide()


func _build_fonts() -> void:
	for family in ["headline", "mono"]:
		var f := SystemFont.new()
		match family:
			"headline":
				f.font_names = PackedStringArray(["Bahnschrift", "Arial", "DejaVu Sans"])
				f.font_weight = 700
			"mono":
				f.font_names = PackedStringArray(["Consolas", "Menlo", "DejaVu Sans Mono"])
		_fonts[family] = f


func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.name = "FinaleBackdrop"
	backdrop.color = Color("#000000")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	aspect_box = AspectRatioContainer.new()
	aspect_box.name = "FinaleAspect"
	aspect_box.ratio = 16.0 / 9.0
	aspect_box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	aspect_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aspect_box)

	video_player = VideoStreamPlayer.new()
	video_player.name = "FinaleVideoPlayer"
	video_player.expand = true
	video_player.loop = false
	video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video_player.finished.connect(_on_desktop_video_finished)
	aspect_box.add_child(video_player)

	progress_bg = ColorRect.new()
	progress_bg.name = "FinaleProgressBg"
	progress_bg.color = Color(1.0, 1.0, 1.0, 0.14)
	progress_bg.anchor_left = 0.0
	progress_bg.anchor_right = 1.0
	progress_bg.anchor_top = 1.0
	progress_bg.anchor_bottom = 1.0
	progress_bg.offset_top = -3.0
	progress_bg.offset_bottom = 0.0
	progress_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(progress_bg)

	progress_fill = ColorRect.new()
	progress_fill.name = "FinaleProgressFill"
	progress_fill.color = Color("#ffd166")
	progress_fill.anchor_left = 0.0
	progress_fill.anchor_top = 1.0
	progress_fill.anchor_bottom = 1.0
	progress_fill.offset_top = -3.0
	progress_fill.offset_bottom = 0.0
	progress_fill.size = Vector2(0.0, 3.0)
	progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(progress_fill)

	skip_btn = Button.new()
	skip_btn.name = "SkipFinaleBtn"
	skip_btn.text = "ПРОПУСТИТЬ › [ESC]"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip_btn.anchor_left = 1.0
	skip_btn.anchor_right = 1.0
	skip_btn.anchor_top = 0.0
	skip_btn.anchor_bottom = 0.0
	skip_btn.offset_left = -224.0
	skip_btn.offset_right = -22.0
	skip_btn.offset_top = 18.0
	skip_btn.offset_bottom = 54.0
	skip_btn.add_theme_font_override("font", _fonts["headline"])
	skip_btn.add_theme_font_size_override("font_size", 13)
	skip_btn.add_theme_color_override("font_color", Color("#f6eed9"))
	var st_n := StyleBoxFlat.new()
	st_n.bg_color = Color(0.05, 0.09, 0.12, 0.86)
	st_n.border_width_left = 3
	st_n.border_width_top = 1
	st_n.border_width_right = 1
	st_n.border_width_bottom = 1
	st_n.border_color = Color("#ffd166")
	st_n.set_corner_radius_all(3)
	var st_h := st_n.duplicate() as StyleBoxFlat
	st_h.bg_color = Color(0.12, 0.17, 0.21, 0.94)
	skip_btn.add_theme_stylebox_override("normal", st_n)
	skip_btn.add_theme_stylebox_override("hover", st_h)
	skip_btn.add_theme_stylebox_override("pressed", st_h)
	skip_btn.pressed.connect(_complete)
	add_child(skip_btn)


func play_finale(is_muted: bool, from_victory: bool = true) -> void:
	stop_and_hide()
	_muted = is_muted
	_from_victory = from_victory
	_elapsed = 0.0
	_active = true
	show()

	if DisplayServer.get_name() == "headless":
		call_deferred("_complete")
		return

	if OS.has_feature("web"):
		_web_active = true
		video_player.visible = false
		skip_btn.visible = false
		progress_bg.visible = false
		progress_fill.visible = false
		_start_web_overlay()
		return

	_web_active = false
	if not ResourceLoader.exists(DESKTOP_OGV):
		call_deferred("_complete")
		return
	var vs := load(DESKTOP_OGV) as VideoStream
	if vs == null:
		call_deferred("_complete")
		return
	video_player.visible = true
	skip_btn.visible = true
	progress_bg.visible = true
	progress_fill.visible = true
	progress_fill.size.x = 0.0
	video_player.stream = vs
	video_player.volume_db = -80.0 if _muted else 0.0
	video_player.play()


func _start_web_overlay() -> void:
	var muted_js := "true" if _muted else "false"
	var skip_txt := String(TranslationServer.translate("ПРОПУСТИТЬ › [ESC]")).replace("'", "")
	var play_txt := String(TranslationServer.translate("СМОТРЕТЬ ФИНАЛ ›")).replace("'", "")
	var js := (
		"(function(){"
		+ "if(window.__pkCleanupFinale){window.__pkCleanupFinale();}"
		+ "window.__pkFinaleDone=0;"
		+ "var url=new URL('" + WEB_MP4_REL + "',window.location.href).href;"
		+ "var ov=document.createElement('div');"
		+ "ov.id='pk-finale-overlay';"
		+ "ov.style.cssText='position:fixed;inset:0;z-index:99999;background:#000;display:flex;align-items:center;justify-content:center;';"
		+ "var v=document.createElement('video');"
		+ "v.id='pk-finale-vid';"
		+ "v.src=url;"
		+ "v.playsInline=true;"
		+ "v.preload='auto';"
		+ "v.muted=" + muted_js + ";"
		+ "v.style.cssText='width:100%;height:100%;object-fit:contain;background:#000;';"
		+ "var btn=document.createElement('button');"
		+ "btn.textContent='" + skip_txt + "';"
		+ "btn.style.cssText='position:fixed;top:18px;right:22px;z-index:100001;padding:9px 16px;background:rgba(12,22,30,0.86);color:#f6eed9;border:1px solid #ffd166;border-left:3px solid #ffd166;border-radius:3px;font:700 13px sans-serif;cursor:pointer;';"
		+ "var startedAt=Date.now();"
		+ "var onKey=function(e){if(Date.now()-startedAt<450)return;if(e.code==='Escape'||e.code==='Space'||e.code==='Enter'){e.preventDefault();window.__pkCleanupFinale();}};"
		+ "window.__pkCleanupFinale=function(){"
		+ "window.removeEventListener('keydown',onKey,true);"
		+ "try{v.pause();v.removeAttribute('src');v.load();}catch(_e){}"
		+ "if(ov&&ov.parentNode){ov.parentNode.removeChild(ov);}"
		+ "var c=document.getElementById('canvas');if(c&&c.focus){try{c.focus();}catch(_e2){}}"
		+ "window.__pkFinaleDone=1;"
		+ "window.__pkCleanupFinale=null;"
		+ "};"
		+ "btn.onclick=function(){if(window.__pkCleanupFinale)window.__pkCleanupFinale();};"
		+ "v.onended=function(){if(window.__pkCleanupFinale)window.__pkCleanupFinale();};"
		+ "v.onerror=function(){if(window.__pkCleanupFinale)window.__pkCleanupFinale();};"
		+ "ov.appendChild(v);ov.appendChild(btn);document.body.appendChild(ov);"
		+ "window.addEventListener('keydown',onKey,true);"
		+ "var pr=v.play();"
		+ "if(pr&&pr.catch){pr.catch(function(){"
		+ "var pb=document.createElement('button');"
		+ "pb.textContent='" + play_txt + "';"
		+ "pb.style.cssText='position:fixed;left:50%;top:50%;transform:translate(-50%,-50%);z-index:100002;padding:16px 32px;background:rgba(12,22,30,0.92);color:#ffd166;border:2px solid #ffd166;border-radius:4px;font:700 18px sans-serif;cursor:pointer;';"
		+ "pb.onclick=function(){pb.remove();v.play().catch(function(){if(window.__pkCleanupFinale)window.__pkCleanupFinale();});};"
		+ "ov.appendChild(pb);"
		+ "});}"
		+ "})();"
	)
	JavaScriptBridge.eval(js)


func set_muted(is_muted: bool) -> void:
	_muted = is_muted
	if is_instance_valid(video_player):
		video_player.volume_db = -80.0 if _muted else 0.0
	if _web_active and OS.has_feature("web"):
		JavaScriptBridge.eval("var v=document.getElementById('pk-finale-vid');if(v)v.muted=" + ("true" if _muted else "false") + ";")


func stop_and_hide() -> void:
	_active = false
	if _web_active:
		_web_active = false
		if OS.has_feature("web"):
			JavaScriptBridge.eval("if(window.__pkCleanupFinale){window.__pkCleanupFinale();}")
	if is_instance_valid(video_player):
		video_player.stop()
		video_player.stream = null
	hide()


func _on_desktop_video_finished() -> void:
	if _active and not _web_active:
		_complete()


func _complete() -> void:
	if not _active:
		return
	var fv := _from_victory
	stop_and_hide()
	finished.emit(fv)


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _web_active:
		if OS.has_feature("web"):
			var done_val: Variant = JavaScriptBridge.eval("window.__pkFinaleDone ? 1 : 0")
			if int(done_val) == 1 or _elapsed >= 85.0:
				_complete()
		else:
			_complete()
		return
	if is_instance_valid(progress_fill):
		progress_fill.size.x = size.x * clampf(_elapsed / EXPECTED_DURATION, 0.0, 1.0)
	if (_elapsed >= 1.5 and is_instance_valid(video_player) and not video_player.is_playing()) or _elapsed >= 76.0:
		_complete()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _web_active or _elapsed < 0.45:
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_complete()


func _exit_tree() -> void:
	if _web_active and OS.has_feature("web"):
		JavaScriptBridge.eval("if(window.__pkCleanupFinale){window.__pkCleanupFinale();}")
