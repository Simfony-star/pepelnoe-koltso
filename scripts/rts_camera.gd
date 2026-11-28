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

func _ready() -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = clampf(initial_size, minimum_size, maximum_size)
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

func focus_on(point: Vector3) -> void:
	if not point.is_finite():
		return
	_glide_active = false
	focus = Vector2(point.x, point.z).clamp(Vector2.ONE * -half_extent, Vector2.ONE * half_extent)
	if is_node_ready():
		apply_pose()


func glide_to(point: Vector3) -> void:
	if not point.is_finite():
		return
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
	focus_on(Vector3(focus.x, 0.0, focus.y) + offset)

func _input(event: InputEvent) -> void:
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
		focus_on(Vector3(focus.x, 0.0, focus.y) + translation)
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

func zoom_at(factor: float, pivot: Vector2) -> void:
	var new_size := clampf(camera.size * factor, minimum_size, maximum_size)
	if is_equal_approx(new_size, camera.size):
		return
	var before := ground_at(pivot)
	camera.size = new_size
	var after := ground_at(pivot)
	focus_on(Vector3(focus.x, 0.0, focus.y) + before - after)
	if dragging:
		drag_anchor = ground_at(pivot)

func ground_at(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	return origin - direction * (origin.y / direction.y)

func apply_pose() -> void:
	global_position = Vector3(focus.x, 0.0, focus.y)
	var target := global_position + _shake_offset
	camera.look_at_from_position(target + VIEW_OFFSET, target, Vector3.UP)
