class_name CameraController
extends Node3D
## Orbit / pan / zoom rig for the preview viewport.
##
## The rig sits on the look-at point; the camera is a child positioned on a
## sphere around it. Mouse drags rotate the sphere, the wheel changes its
## radius and the middle/right button pans the rig. All mouse handling is
## skipped while the pointer is over the UI panel so sliders keep working.

@export var default_yaw_deg: float = 38.0
@export var default_pitch_deg: float = 24.0
@export var default_distance: float = 3.5
@export var min_distance: float = 2.2
@export var max_distance: float = 7.5
@export var min_pitch_deg: float = 6.0
@export var max_pitch_deg: float = 82.0
@export var orbit_sensitivity: float = 0.0055
@export var zoom_sensitivity: float = 0.0014
@export var pan_sensitivity: float = 0.0018
@export var look_target_y: float = 1.02

var yaw: float = 0.0
var pitch: float = 0.0
var distance: float = 3.5
var _look_target := Vector3(0.0, 1.02, 0.0)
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


func set_ui_guard(panel: Control) -> void:
	_ui_guard = panel


func reset_view() -> void:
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
	camera.position = Vector3(
		distance * cos_pitch * sin(yaw),
		distance * sin(pitch),
		distance * cos_pitch * cos(yaw)
	)
	camera.look_at(global_position, Vector3.UP)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and _ui_guard != null and _ui_guard.is_ancestor_of(focus):
		return

	if event is InputEventMouse:
		if _ui_guard != null and _ui_guard.is_visible() and _ui_guard.get_global_rect().has_point(event.position):
			return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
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
				var forward: Vector3 = -basis.z
				var step := distance * pan_sensitivity
				_look_target += (right * -event.relative.x + forward * -event.relative.y) * step
				_look_target.y = clampf(_look_target.y, 0.35, 2.4)
				position = _look_target
				_update_camera()
	elif event is InputEventMouseWheel:
		var wheel := clampf(event.wheel_y, -1.0, 1.0)
		if absf(wheel) > 0.001:
			distance = clampf(distance * (1.0 - wheel * zoom_sensitivity), min_distance, max_distance)
			_update_camera()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _dragging:
		_dragging = false
		_panning = false
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
