class_name CameraController
extends Node3D
## Orbit / pan / zoom rig for the preview viewport.
##
## The rig sits on the look-at point; the camera is a child positioned on a
## sphere around it. Mouse drags rotate the sphere, the wheel changes its
## radius and the middle/right button pans the rig. All mouse handling is
## skipped while the pointer is over the UI panel so sliders keep working.

@export var default_yaw_deg: float = 19.0
@export var default_pitch_deg: float = 6.0
@export var default_distance: float = 3.8
@export var min_distance: float = 1.15
@export var max_distance: float = 7.5
@export var min_pitch_deg: float = -10.0
@export var max_pitch_deg: float = 82.0
@export var orbit_sensitivity: float = 0.0055
@export var zoom_sensitivity: float = 0.1
@export var pan_sensitivity: float = 0.0018
@export var look_target_y: float = 0.93

var yaw: float = 0.0
var pitch: float = 0.0
var distance: float = 3.8
var _look_target := Vector3(0.0, 1.02, 0.0)
var _portrait := false
var _jump_frame := 0.0
var _frame_tween: Tween
var _head_y := 1.5
var _portrait_distance := 1.65
var _dragging := false
var _panning := false
var _ui_guard: Control = null


func _ready() -> void:
	yaw = deg_to_rad(default_yaw_deg)
	pitch = deg_to_rad(default_pitch_deg)
	distance = default_distance
	_look_target = Vector3(0.0, look_target_y, 0.0)
	position = _look_target
	_update_camera()


func frame_avatar(p: CharacterParams) -> void:
	var zoom := distance / (_portrait_distance if _portrait else default_distance)
	var pan := _look_target.y - (_head_y if _portrait else look_target_y)
	look_target_y = 0.498 * p.height
	_head_y = (1.0 - 0.178 * p.head_size) * p.height
	_portrait_distance = 1.06 * p.height * p.head_size
	default_distance = 2.21 * p.height
	_look_target.y = (_head_y if _portrait else look_target_y) + pan
	position = _look_target
	distance = clampf((_portrait_distance if _portrait else default_distance) * zoom, min_distance, max_distance)
	_update_camera()


func preview_motion(clip: String) -> void:
	if _portrait and clip in ["walk", "jump", "crouch"]:
		reset_view()
	var target := 1.0 if clip == "jump" else 0.0
	if _frame_tween and _frame_tween.is_valid():
		_frame_tween.kill()
	if is_equal_approx(target, _jump_frame):
		return
	_frame_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_frame_tween.tween_method(_set_jump_frame, _jump_frame, target, 0.28)


func _set_jump_frame(amount: float) -> void:
	_jump_frame = amount
	_update_camera()


func set_ui_guard(panel: Control) -> void:
	_ui_guard = panel


func face_view() -> void:
	_portrait = true
	yaw = 0.0
	pitch = 0.0
	distance = _portrait_distance
	_look_target = Vector3(0.0, _head_y, 0.0)
	position = _look_target
	_update_camera()


func reset_view() -> void:
	_portrait = false
	yaw = deg_to_rad(default_yaw_deg)
	pitch = deg_to_rad(default_pitch_deg)
	distance = default_distance
	_look_target = Vector3(0.0, look_target_y, 0.0)
	position = _look_target
	_update_camera()


func _update_camera() -> void:
	var camera := get_node_or_null("Camera") as Camera3D
	if camera == null:
		return
	var cos_pitch := cos(pitch)
	var extra := 0.0 if _portrait else _jump_frame
	var radius := distance * (1.0 + 0.115 * extra)
	var offset := Vector3.UP * (default_distance * 0.029 * extra)
	camera.position = offset + radius * Vector3(cos_pitch * sin(yaw), sin(pitch), cos_pitch * cos(yaw))
	camera.look_at(global_position + offset, Vector3.UP)
	camera.h_offset = -0.432 * radius * tan(deg_to_rad(camera.fov * 0.5))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_release_mouse()
		return

	if event is InputEventMouse:
		if _ui_guard != null and _ui_guard.is_visible() and _ui_guard.get_global_rect().has_point(event.position):
			return

	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed:
				var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				var steps: float = event.factor if event.factor > 0.0 else 1.0
				distance = clampf(distance * (1.0 - direction * steps * zoom_sensitivity), min_distance, max_distance)
				_update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not _dragging:
				_dragging = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif not event.pressed:
				_dragging = false
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_panning = event.pressed
			if event.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion:
		if _dragging:
			yaw -= event.relative.x * orbit_sensitivity
			pitch = clampf(pitch + event.relative.y * orbit_sensitivity,
					deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
			_update_camera()
		elif _panning:
			var camera := get_node_or_null("Camera") as Camera3D
			if camera != null:
				var basis := camera.global_transform.basis
				var right: Vector3 = basis.x
				var up: Vector3 = basis.y
				var step := distance * pan_sensitivity
				_look_target += (right * -event.relative.x + up * event.relative.y) * step
				_look_target.y = clampf(_look_target.y, 0.35, 2.4)
				position = _look_target
				_update_camera()


func _release_mouse() -> void:
	_dragging = false
	_panning = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_mouse()
