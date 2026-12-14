class_name Character
extends Node3D
## A jointed avatar. The head, torso and limbs are built in their own local
## coordinates so changing proportions preserves the animation track paths.

const Details = preload("res://scripts/avatar_details.gd")
const BLINK_MIN_TIME := 2.4
const BLINK_MAX_TIME := 6.5
const BLINK_DURATION := 0.16
const Motion = preload("res://scripts/avatar_motion.gd")
const IDLE_BLEND := 0.32
const STANCE_BLEND := 0.28

signal animation_changed(clip: String)

var _rig: Node3D
var _hips: Node3D
var _chest: Node3D
var _resume := ""
var _resume_blink := false
var _stop_tween: Tween
var params := CharacterParams.new()
var _dirty := true
var _blink_timer := 2.0
var _blink_active := false
var _blink_time := 0.0
var _blink_suspended := false
var _body: Node3D
var _torso: Node3D
var _neck_pivot: Node3D
var _arms := {}
var _legs := {}
var _head: Node3D
var _eye_group: Node3D
var _anim_player: AnimationPlayer
var _animation_library: AnimationLibrary
var _details := Details.new()
var _skirt: Node3D
var _cape: Node3D
var _mantle: Node3D
var _last_outfit := ""
var _last_cape := ""
var _last_gloves := ""
var _last_footwear := ""
var _last_build := -1.0
var _last_sleeve := -1.0
var _last_bottom := -1.0


func _ready() -> void:
	_rig = _details.group(self, "Rig")
	_hips = _details.group(_rig, "Hips")
	_chest = _details.group(_hips, "Chest")
	_body = _details.group(_chest, "Body")
	_body.position.y = -Motion.HIP_Y
	_torso = _details.group(_body, "Torso")
	_skirt = _details.group(_details.group(_hips, "SkirtPivot"), "Skirt")
	var pleats := MeshInstance3D.new()
	pleats.name = "Pleats"
	_skirt.add_child(pleats)
	_mantle = _details.group(_chest, "Mantle")
	_cape = _details.group(_details.group(_chest, "CapePivot"), "Cape")
	_neck_pivot = _details.group(_body, "NeckPivot")
	_head = _details.group(_neck_pivot, "Head")
	_eye_group = _details.make_face(_head)
	for side in ["l", "r"]:
		var arm := _details.group(_chest, "Arm" + side.to_upper())
		var rest := _details.group(arm, "ArmRest")
		var upper := _details.group(rest, "UpperArm")
		var fore := _details.group(upper, "Forearm")
		var hand := _details.group(fore, "Hand")
		_arms[side] = {"root": arm, "rest": rest, "upper": upper, "fore": fore, "hand": hand}
		var leg := _details.group(_hips, "Leg" + side.to_upper())
		var thigh := _details.group(_details.group(leg, "LegRest"), "Thigh")
		var shin := _details.group(thigh, "Shin")
		var foot := _details.group(shin, "Foot")
		_legs[side] = {"root": leg, "thigh": thigh, "shin": shin, "foot": foot,
			"boot": _details.group(shin, "Boot")}
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	add_child(_anim_player)
	_animation_library = Motion.new().build()
	_anim_player.add_animation_library("", _animation_library)
	# Keep these transitions on the player so exported scenes inherit them.
	for clip: String in Motion.DURATIONS:
		_anim_player.set_blend_time(clip, "idle", IDLE_BLEND)
		_anim_player.set_blend_time(clip, "fight_idle", 0.12 if clip in Motion.STRIKES else STANCE_BLEND)
		_anim_player.set_blend_time(clip, "crouch", STANCE_BLEND)
		_anim_player.set_blend_time(clip, "walk", 0.22)
	_anim_player.animation_finished.connect(_on_finished)
	_anim_player.mixer_applied.connect(_ground_blend)
	_rebuild()
	stop_animation()


func set_params(new_params: CharacterParams) -> void:
	params = new_params.duplicate().normalize()
	_dirty = true


func get_params() -> CharacterParams:
	return params.duplicate()


func _process(delta: float) -> void:
	if _dirty:
		_rebuild()
	if not _blink_suspended:
		_update_blink(delta)


func _rebuild() -> void:
	_dirty = false
	_details.update_look(params)
	var h := params.height
	var radius := 0.15 * params.head_size
	var shoulder := 0.663 - (radius - 0.15) * 1.55
	var width := lerpf(0.85, 1.18, params.build)
	_rig.scale = Vector3.ONE * h
	_neck_pivot.position = Vector3(0.0, 1.0 - radius * 1.78, 0.009)
	_head.position = Vector3.UP * radius * 0.78
	_head.scale = Vector3.ONE * radius
	_torso.position.y = 0.39
	_torso.scale = Vector3(width, (shoulder - 0.39) / 0.273, 0.85 + width * 0.15)
	var changed := _last_outfit != params.outfit
	if changed:
		_details.make_top(_torso, params.outfit)
	if params.outfit == "hoodie":
		_torso.get_node("Hood").visible = params.cape == "none"
	_skirt.scale.x = width
	_cape.scale.x = width
	_mantle.scale.x = width
	_mantle.position.y = shoulder - Motion.HIP_Y - 0.003
	_cape.get_parent().position = _mantle.position + Vector3.FORWARD * _details.capes.ANCHOR
	if changed or _last_bottom != params.bottom_length:
		_details.clothes.skirt(_skirt, params.outfit, params.bottom_length)
		var hem: MeshInstance3D = _skirt.get_node("Pleats")
		Motion.fit_hem(_animation_library, hem.mesh != null)
		# A paused preview may never advance after a wardrobe change.
		if hem.mesh and _anim_player.current_animation in Motion.KICKS:
			var kick := _anim_player.get_animation(_anim_player.current_animation)
			var track := kick.find_track(Motion.PART, Animation.TYPE_BLEND_SHAPE)
			hem.set_blend_shape_value(0, kick.blend_shape_track_interpolate(track, _anim_player.current_animation_position))
	if changed or _last_cape != params.cape or _last_bottom != params.bottom_length:
		_details.capes.build(_cape, _mantle, params.cape, params.outfit, params.bottom_length)
	for side in ["l", "r"]:
		var s := -1.0 if side == "l" else 1.0
		var arm: Dictionary = _arms[side]
		arm.root.position = Vector3(s * 0.127 * width, shoulder - 0.019 - Motion.HIP_Y, 0.0)
		# Keep the animated shoulder pivot uniformly scaled during the wave.
		arm.rest.scale = Vector3(width, (shoulder - 0.39) / 0.273, 0.9 + 0.1 * width)
		arm.rest.rotation.z = s * 0.18
		arm.rest.rotation.x = 0.13
		arm.fore.position.y = -0.131
		arm.hand.position.y = -0.124
		var leg: Dictionary = _legs[side]
		leg.root.position.x = s * 0.061 * width
		leg.shin.position.y = -Motion.THIGH
		leg.foot.position.y = -Motion.SHIN
		if changed or params.sleeve_length != _last_sleeve or params.gloves != _last_gloves:
			_details.make_arm(arm, s, params)
		var puff: Node3D = arm.upper.get_node_or_null("Shoulder")
		if puff:
			puff.visible = params.cape == "none"
		if params.gloves != _last_gloves:
			_details.make_hand(arm, s, params.gloves)
		if changed or params.build != _last_build or params.bottom_length != _last_bottom \
				or params.footwear != _last_footwear:
			_details.make_leg(leg, width, s, params)
	_last_gloves = params.gloves
	_last_footwear = params.footwear
	_last_outfit = params.outfit
	_last_cape = params.cape
	_last_build = params.build
	_last_sleeve = params.sleeve_length
	_last_bottom = params.bottom_length


# --- Animation ----------------------------------------------------------

## Looping poses resume after a one-shot. Each clip keys the same set of
## pivots so transitions never leave a joint behind in the previous pose.
func play_animation(clip: String, suspend_blink: bool = false) -> bool:
	if _animation_library == null or not _animation_library.has_animation(clip):
		return false
	if clip in Motion.STRIKES:
		_resume = "fight_idle"
		_resume_blink = suspend_blink
	elif clip not in Motion.ONE_SHOTS:
		_resume = clip
		_resume_blink = suspend_blink
	if clip in Motion.ONE_SHOTS and is_playing(clip):
		_anim_player.seek(0.0, true)
	if not is_playing() and (clip in Motion.STRIKES or clip in ["crouch", "fight_idle"]):
		_anim_player.play("idle")
		_anim_player.advance(0)
	_play_clip(clip, suspend_blink)
	return true


func _play_clip(clip: String, suspend_blink: bool) -> void:
	_cancel_stop()
	_blink_suspended = suspend_blink
	if suspend_blink:
		_blink_active = false
		_blink_time = 0.0
		_eye_group.scale.y = 1.0
	var blend := -1.0
	if clip in Motion.STRIKES:
		blend = 0.075
	elif clip in Motion.ONE_SHOTS:
		blend = 0.24 if is_playing("crouch") else 0.12
	_anim_player.play(clip, blend)
	animation_changed.emit(clip)


## Interpolating joint rotations between two grounded poses can push a foot
## below the stage. Correct only downward errors, preserving airborne frames.
func _ground_blend() -> void:
	var left := _rig.to_local(_legs.l.foot.global_position as Vector3)
	var right := _rig.to_local(_legs.r.foot.global_position as Vector3)
	var depth := Motion.ANKLE - minf(left.y, right.y)
	if depth > 0.0001:
		_hips.position.y += depth


func _on_finished(_clip: StringName) -> void:
	if _resume.is_empty():
		stop_animation()
	else:
		# Godot reports playback stopped here, but the last pose is still
		# available to blend from. Priming idle would overwrite that pose.
		_play_clip(_resume, _resume_blink)


func stop_animation(smooth := false) -> void:
	if not _anim_player:
		return
	_resume = ""
	_blink_suspended = false
	if smooth and _stop_tween:
		animation_changed.emit("")
		return
	if smooth and is_playing():
		# Blend to the first idle frame without starting the breathing loop.
		_anim_player.play("idle", IDLE_BLEND, 0.0)
		_anim_player.seek(0.0)
		_stop_tween = create_tween()
		_stop_tween.tween_interval(IDLE_BLEND)
		_stop_tween.tween_callback(_finish_stop)
	else:
		_cancel_stop()
		_finish_stop()
	animation_changed.emit("")


func _cancel_stop() -> void:
	if _stop_tween:
		_stop_tween.kill()
		_stop_tween = null


func _finish_stop() -> void:
	_stop_tween = null
	_anim_player.stop()
	_rest_pose(self)


## The first idle frame is the standing pose. Apply it to a detached export
## too, so saving mid-jump doesn't bake in a raised position or a blink.
func _rest_pose(avatar: Node3D) -> void:
	var idle := _animation_library.get_animation("idle")
	for track in idle.get_track_count():
		var joint := avatar.get_node(idle.track_get_path(track)) as Node3D
		if idle.track_get_type(track) == Animation.TYPE_BLEND_SHAPE:
			(joint as MeshInstance3D).set_blend_shape_value(0, 0.0)
		elif idle.track_get_type(track) == Animation.TYPE_POSITION_3D:
			joint.position = idle.track_get_key_value(track, 0)
		elif idle.track_get_type(track) == Animation.TYPE_SCALE_3D:
			joint.scale = idle.track_get_key_value(track, 0)
		else:
			joint.quaternion = idle.track_get_key_value(track, 0)
	avatar.get_node(Motion.NECK + "/Head/Eyes").scale.y = 1.0


func export_copy() -> Node3D:
	if _dirty:
		_rebuild()
	var avatar := duplicate(0) as Node3D
	_rest_pose(avatar)
	return avatar


func is_playing(clip: String = "") -> bool:
	return _anim_player != null and _anim_player.is_playing() and (
			clip.is_empty() or _anim_player.current_animation == clip)


func get_animation_names() -> Array:
	var names: Array = []
	if _animation_library != null:
		for key in _animation_library.get_animation_list():
			names.append(String(key))
	return names


# --- Blinking -----------------------------------------------------------

func _update_blink(delta: float) -> void:
	if _blink_active:
		_blink_time += delta
		var progress := _blink_time / BLINK_DURATION
		if progress >= 1.0:
			_blink_active = false
			_blink_time = 0.0
			_eye_group.scale.y = 1.0
		else:
			_eye_group.scale.y = lerpf(1.0, 0.08, sin(progress * PI))
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_active = true
			_blink_time = 0.0
			_blink_timer = randf_range(BLINK_MIN_TIME, BLINK_MAX_TIME)
