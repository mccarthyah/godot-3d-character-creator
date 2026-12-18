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
@export var min_distance: float = 0.58
@export var max_distance: float = 11.0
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
var _panel: Control = null
enum View { BODY, FACE, HANDS, FEET }
var _view := View.BODY
var _height := 1.78
var _last_params: CharacterParams
var _hand_target := Vector3.ZERO
var _jump_frame := 0.0
var _frame_tween: Tween
var _last_portrait := false
var _user_zoomed := false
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
	_last_portrait = _portrait_viewport()
	get_viewport().size_changed.connect(_on_viewport_changed)
	_update_camera()


func _on_viewport_changed() -> void:
	var portrait := _portrait_viewport()
	if portrait != _last_portrait:
		# Orientation flip: re-frame for the new aspect instead of keeping
		# a stale zoom level.
		_last_portrait = portrait
		distance = _distance()
	_update_camera()


func _portrait_viewport() -> bool:
	if is_instance_valid(_panel) and _panel.has_meta("portrait_layout"):
		return bool(_panel.get_meta("portrait_layout"))
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x


func _camera_fov() -> float:
	var camera := get_node_or_null("Camera") as Camera3D
	if camera == null:
		return 33.0
	return camera.fov


func set_panel(panel: Control) -> void:
	_panel = panel


func update_now() -> void:
	if _last_params != null:
		frame_avatar(_last_params)
	else:
		_update_camera()


func _panel_fraction() -> float:
	# Fraction of the viewport covered by the panel on the relevant axis.
	# Returns 0 in preview mode (panel hidden). Layout contract is owned by
	# the UI (CreatorUI.SHEET_HEIGHT_FRAC / PANEL_WIDTH_FRAC) — read it here,
	# never panel.size, so framing is right on the first frame.
	if _panel == null or not _panel.visible:
		return 0.0
	var vp_size := get_viewport().get_visible_rect().size
	if _portrait_viewport():
		return CreatorUI.SHEET_HEIGHT_FRAC
	if vp_size.x <= 0:
		return 0.0
	return minf(vp_size.x * CreatorUI.PANEL_WIDTH_FRAC, CreatorUI.PANEL_WIDTH_MAX) / vp_size.x


func _sheet_fraction() -> float:
	if _panel == null or not _panel.visible:
		# Preview mode: the full viewport is available.
		return 0.0
	return CreatorUI.SHEET_HEIGHT_FRAC


func frame_avatar(p: CharacterParams) -> void:
	_last_params = p
	var zoom := distance / _distance()
	if not _user_zoomed:
		# No manual framing yet — re-frame for the current aspect.
		zoom = 1.0
	var pan := _look_target - _target()
	_height = p.height
	_hand_target = Vector3(0.181 * lerpf(0.85, 1.18, p.build), 0.363, 0.0) * p.height
	var extra := CharacterParams.Wardrobe.clearance(p.hat) * 0.15 * p.head_size
	look_target_y = (0.498 + extra * 0.5) * p.height
	_head_y = (1.0 - 0.178 * p.head_size + extra * 0.5) * p.height
	_portrait_distance = (1.06 * p.head_size + extra * 2.0) * p.height
	default_distance = (2.21 + extra * 1.95) * p.height
	if _portrait_viewport():
		# Portrait: fit the whole character (feet to crown incl. hat) in the
		# visible area above the bottom sheet.
		var sheet_fraction := _sheet_fraction()
		var fit_fraction := maxf(0.2, (1.0 - sheet_fraction) - 0.04)
		var tan_half := tan(deg_to_rad(_camera_fov() * 0.5))
		var fit_distance := p.height * 1.2 / (2.0 * fit_fraction * tan_half)
		default_distance = maxf(default_distance, fit_distance)
	_look_target = _target() + pan
	position = _look_target
	distance = clampf(_distance() * zoom, min_distance, max_distance)
	_update_camera()


func preview_motion(clip: String) -> void:
	var full_body := clip in ["walk", "jump", "crouch", "fight_idle"] or clip in Character.Motion.STRIKES
	if (_view != View.BODY and full_body) or (_view == View.HANDS and clip == "wave"):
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
	_focus(View.FACE, 0.0, 0.0)


func hands_view() -> void:
	_focus(View.HANDS, 1.22, 0.1)


func feet_view() -> void:
	_focus(View.FEET, 0.64, 0.27)


func reset_view() -> void:
	_focus(View.BODY, deg_to_rad(default_yaw_deg), deg_to_rad(default_pitch_deg))


func _target() -> Vector3:
	match _view:
		View.FACE: return Vector3.UP * _head_y
		View.HANDS: return _hand_target
		View.FEET: return Vector3(0, 0.107, 0.025) * _height
	return Vector3.UP * look_target_y


func _distance() -> float:
	match _view:
		View.FACE: return _portrait_distance
		View.HANDS: return 0.48 * _height
		View.FEET: return 0.66 * _height
	return default_distance


func _focus(view: View, azimuth: float, elevation: float) -> void:
	_view = view
	yaw = azimuth
	pitch = elevation
	distance = _distance()
	_look_target = _target()
	position = _look_target
	_update_camera()


func _update_camera() -> void:
	var camera := get_node_or_null("Camera") as Camera3D
	if camera == null:
		return
	var cos_pitch := cos(pitch)
	var extra := _jump_frame if _view == View.BODY else 0.0
	var radius := distance * (1.0 + 0.115 * extra)
	var offset := Vector3.UP * (default_distance * 0.029 * extra)
	camera.position = offset + radius * Vector3(cos_pitch * sin(yaw), sin(pitch), cos_pitch * cos(yaw))
	camera.look_at(global_position + offset, Vector3.UP)
	var tan_half := tan(deg_to_rad(camera.fov * 0.5))
	var vp_size := get_viewport().get_visible_rect().size
	if _portrait_viewport():
		# Centred horizontally; the look target is shifted so the character
		# sits centred in the visible area above the bottom sheet.
		var half_h := radius * tan_half
		camera.h_offset = 0.0
		if _panel != null and _panel.visible:
			camera.v_offset = -_sheet_fraction() * half_h
		else:
			camera.v_offset = 0.0
	else:
		# The side panel covers the left part of the viewport; shift the
		# character into the open right area.
		var half_w := radius * tan_half * (vp_size.x / vp_size.y if vp_size.y > 0 else 1.0)
		camera.h_offset = -_panel_fraction() * half_w
		camera.v_offset = 0.0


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
				_user_zoomed = true
				var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				var steps: float = event.factor if event.factor > 0.0 else 1.0
				distance = clampf(distance * (1.0 - direction * steps * zoom_sensitivity), min_distance, max_distance)
				_update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not _dragging:
				_dragging = true
				if not DisplayServer.is_touchscreen_available():
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif not event.pressed:
				_dragging = false
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_panning = event.pressed
			if event.pressed:
				if not DisplayServer.is_touchscreen_available():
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
				_look_target.y = clampf(_look_target.y, 0.04, 2.4)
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
