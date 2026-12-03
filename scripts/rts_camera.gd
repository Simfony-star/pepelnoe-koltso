extends Node3D

## Rig whose direct child Camera3D looks at a bounded point on the XZ plane.
@onready var camera: Camera3D = $Camera3D

@export var minimum_size: float = 17.0
@export var maximum_size: float = 70.0
@export var initial_size: float = 40.0
@export var pan_speed: float = 0.85

const VIEW_OFFSET := Vector3(30.0, 52.0, 42.0)
const ZOOM_STEP := 1.16

var focus := Vector2(-14.0, -13.0)
var half_extent: float = 48.0
var dragging := false
var input_locked := false
var drag_anchor := Vector3.ZERO
var _shake_power := 0.0
var _shake_time := 0.0
var _shake_offset := Vector3.ZERO
var _glide_active := false
var _glide_target := Vector2.ZERO
var _touches: Dictionary = {}
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
var _target_size: float = 40.0
var _zoom_pivot := Vector2.ZERO
var _zooming := false

func _ready() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = clampf(initial_size, minimum_size, maximum_size)
	_target_size = camera.size
	camera.near = 0.25
	camera.far = 125.0
	camera.current = true
	apply_pose()
	get_window().focus_exited.connect(end_drag)

func shake(amount: float, world_pos: Vector3 = Vector3.ZERO) -> void:
	var atten := 1.0
	if world_pos != Vector3.ZERO:
		var dist := Vector2(world_pos.x - focus.x, world_pos.z - focus.y).length()
		atten = clampf(1.0 - dist / maxf(24.0, camera.size * 1.15), 0.15, 1.0)
	_shake_power = minf(1.35, maxf(_shake_power, amount * atten))

func set_bounds(extent: float) -> void:
	if not is_finite(extent) or extent <= 0.0:
		return
	half_extent = extent
	focus_on(Vector3(focus.x, 0.0, focus.y))

func _apply_focus(point: Vector3) -> void:
	if not point.is_finite():
		return
	focus = Vector2(point.x, point.z).clamp(Vector2.ONE * -half_extent, Vector2.ONE * half_extent)
	if is_node_ready():
		apply_pose()

func focus_on(point: Vector3) -> void:
	if not point.is_finite():
		return
	_glide_active = false
	_zooming = false
	if is_instance_valid(camera):
		_target_size = camera.size
	_apply_focus(point)


func glide_to(point: Vector3) -> void:
	if not point.is_finite():
		return
	_zooming = false
	if is_instance_valid(camera):
		_target_size = camera.size
	_glide_target = Vector2(point.x, point.z).clamp(Vector2.ONE * -half_extent, Vector2.ONE * half_extent)
	_glide_active = true

func _process(delta: float) -> void:
	var shaking := _shake_power > 0.004
	if shaking:
		_shake_time += delta * 46.0
		_shake_power = maxf(0.0, _shake_power - delta * 2.8)
		var mag := _shake_power * _shake_power * 0.72
		_shake_offset = Vector3(
			sin(_shake_time * 1.13) * mag,
			cos(_shake_time * 1.71) * mag * 0.45,
			sin(_shake_time * 0.87 + 1.4) * mag
		)
	elif _shake_offset != Vector3.ZERO:
		_shake_offset = Vector3.ZERO
		apply_pose()
	if input_locked:
		if _zooming and is_instance_valid(camera):
			_zooming = false
			_target_size = camera.size
	elif _zooming and is_instance_valid(camera):
		var t_z := 1.0 - exp(-18.0 * delta)
		var next_sz := lerpf(camera.size, _target_size, t_z)
		if absf(_target_size - next_sz) <= 0.04:
			next_sz = _target_size
			_zooming = false
		if not is_equal_approx(next_sz, camera.size):
			var z_before := ground_at(_zoom_pivot)
			camera.size = next_sz
			var z_after := ground_at(_zoom_pivot)
			_apply_focus(Vector3(focus.x, 0.0, focus.y) + z_before - z_after)
			if dragging:
				drag_anchor = ground_at(_zoom_pivot)
		elif not _zooming:
			camera.size = _target_size
	elif is_instance_valid(camera):
		_target_size = camera.size
	if _glide_active and not dragging:
		focus = focus.lerp(_glide_target, clampf(delta * 10.5, 0.0, 1.0))
		if focus.distance_to(_glide_target) <= 0.15:
			focus = _glide_target
			_glide_active = false
		apply_pose()
	if dragging:
		_glide_active = false
		if shaking:
			apply_pose()
		return
	if input_locked:
		if shaking:
			apply_pose()
		return
	var control := get_viewport().gui_get_focus_owner()
	if control is LineEdit or control is TextEdit:
		if shaking:
			apply_pose()
		return
	var input := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if input == Vector2.ZERO:
		if shaking:
			apply_pose()
		return
	_glide_active = false
	var right := camera.global_basis.x
	var screen_down := Vector3(camera.global_basis.z.x, 0.0, camera.global_basis.z.z).normalized()
	var offset := (right * input.x + screen_down * input.y) * pan_speed * camera.size * delta
	_apply_focus(Vector3(focus.x, 0.0, focus.y) + offset)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 2:
				end_drag()
				_glide_active = false
				var pts := _touches.values()
				var p0: Vector2 = pts[0]
				var p1: Vector2 = pts[1]
				_pinch_dist = maxf(10.0, p0.distance_to(p1))
				_pinch_mid = (p0 + p1) * 0.5
		else:
			_touches.erase(st.index)
		return
	if event is InputEventScreenDrag and _touches.size() >= 2:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
		if _touches.size() == 2 and not input_locked:
			var pts := _touches.values()
			var p0: Vector2 = pts[0]
			var p1: Vector2 = pts[1]
			var new_dist := maxf(10.0, p0.distance_to(p1))
			var new_mid := (p0 + p1) * 0.5
			if _pinch_dist > 10.0:
				var pan_delta := ground_at(_pinch_mid) - ground_at(new_mid)
				_apply_focus(Vector3(focus.x, 0.0, focus.y) + pan_delta)
				var zf := clampf(_pinch_dist / new_dist, 0.78, 1.28)
				if absf(zf - 1.0) > 0.004:
					zoom_at(zf, new_mid, true)
			_pinch_dist = new_dist
			_pinch_mid = new_mid
			get_viewport().set_input_as_handled()
		return
	# Finish an acquired drag even when the cursor moves over a GUI control.
	if not dragging:
		return
	if event.is_action_released("pan_drag"):
		end_drag()
	elif event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
			end_drag()
			return
		var translation := drag_anchor - ground_at(event.position)
		_apply_focus(Vector3(focus.x, 0.0, focus.y) + translation)
		drag_anchor = ground_at(event.position)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event.is_action_pressed("pan_drag") and event is InputEventMouseButton:
		drag_anchor = ground_at(event.position)
		dragging = true
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out"):
		var factor := 1.0 / ZOOM_STEP if event.is_action_pressed("zoom_in") else ZOOM_STEP
		var pivot := get_viewport().get_visible_rect().get_center()
		# Synthetic wheel events have no pointer position. Keep the centre fixed.
		if event is InputEventMouseButton and event.position != Vector2.ZERO:
			pivot = event.position
		zoom_at(factor, pivot)
		get_viewport().set_input_as_handled()

func end_drag() -> void:
	dragging = false


func touch_pan_delta(prev_px: Vector2, cur_px: Vector2) -> void:
	if input_locked:
		return
	_glide_active = false
	var translation := ground_at(prev_px) - ground_at(cur_px)
	_apply_focus(Vector3(focus.x, 0.0, focus.y) + translation)

func zoom_at(factor: float, pivot: Vector2, immediate: bool = false) -> void:
	var base_sz: float = _target_size if (_zooming and not immediate) else camera.size
	var new_size := clampf(base_sz * factor, minimum_size, maximum_size)
	if immediate:
		_zooming = false
		_target_size = new_size
		if is_equal_approx(new_size, camera.size):
			return
		var before := ground_at(pivot)
		camera.size = new_size
		var after := ground_at(pivot)
		_apply_focus(Vector3(focus.x, 0.0, focus.y) + before - after)
		if dragging:
			drag_anchor = ground_at(pivot)
		return
	if _zooming and is_equal_approx(new_size, _target_size):
		return
	if not _zooming and is_equal_approx(new_size, camera.size):
		return
	_target_size = new_size
	_zoom_pivot = pivot
	_zooming = true

func ground_at(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	return origin - direction * (origin.y / direction.y)

func apply_pose() -> void:
	global_position = Vector3(focus.x, 0.0, focus.y)
	if is_instance_valid(camera):
		camera.near = clampf(48.0 - camera.size * 0.52, 8.0, 24.0)
		camera.far = clampf(92.0 + camera.size * 0.68, 108.0, 175.0)
	var target := global_position + _shake_offset
	camera.look_at_from_position(target + VIEW_OFFSET, target, Vector3.UP)
