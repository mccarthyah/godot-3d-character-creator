extends SceneTree
## Run after project import with godot --headless --script res://tests/avatar_motion_test.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var avatar: Character = scene.get_node("CharacterRoot")
	var player: AnimationPlayer = avatar.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_check(avatar.is_playing("idle"), "Preview should start in idle")
	_check(not avatar.play_animation("unknown"), "Invalid clip accepted")
	for clip: String in Character.Motion.DURATIONS:
		var anim := player.get_animation(clip)
		_check(anim != null, "Missing clip " + clip)
		if clip in ["jump", "wave", "crouch"]:
			_check(anim.loop_mode == Animation.LOOP_NONE, "%s loops" % clip)
		if anim == null:
			continue
		for k in anim.get_track_count():
			_check(avatar.has_node(anim.track_get_path(k)), "Unresolved track in " + clip)
		for height: float in [1.45, 2.05]:
			avatar.stop_animation()
			avatar.play_animation(clip)
			player.advance(0.3)
			var p := avatar.get_params()
			p.height = height
			p.build = 0 if height < 1.7 else 1
			p.sleeve_length = p.build
			p.bottom_length = p.build
			avatar.set_params(p)
			await process_frame
			await process_frame
			_check(avatar.is_playing(clip), "Refit interrupted " + clip)
			var high := -INF
			var low := INF
			var foot_error := 0.0
			var peak := 0.0
			for frame in 100:
				player.seek(anim.length * frame / 100.0, true)
				var hip := avatar._hips.position.y
				low = minf(low, hip)
				high = maxf(high, hip)
				var left: float = avatar._legs.l.foot.global_position.y / height
				var right: float = avatar._legs.r.foot.global_position.y / height
				var sole := minf(left, right) - Character.Motion.ANKLE
				peak = maxf(peak, sole)
				if clip != "jump":
					foot_error = maxf(foot_error, absf(sole))
			_check(foot_error < 0.002, "%s planted foot error %s" % [clip, foot_error])
			if clip == "jump":
				_check(peak > 0.15 and low < 0.33, "Jump needs lift and compression")
			if clip == "crouch":
				_check(high > 0.38, "Crouch does not return upright")
				_check(low < 0.30, "Crouch does not descend")
				_check(high - low > 0.08, "Crouch is static")
			if clip == "walk":
				_check(high - low > 0.012, "Walk has no weight transfer")

	_check_fight_clips(avatar, player)
	_check_idle_transitions(avatar, player, scene.get_node("Overlay/UI"))
	_check_one_shot_returns(avatar, player)
	avatar.play_animation("walk")
	player.advance(0.5)
	avatar.play_animation("jump")
	for tick in 27:
		player.advance(0.02)
	var before := avatar._hips.position
	_check(before.y > 0.5, "Test did not reach jump apex")
	var copy := avatar.export_copy()
	_check(is_equal_approx(copy.get_node("Rig/Hips").position.y, Character.Motion.HIP_Y), "Export is airborne")
	_check(copy.get_node("AnimationPlayer").get_animation_list().size() == Character.Motion.DURATIONS.size(), "Export lost clips")
	var exported: AnimationPlayer = copy.get_node("AnimationPlayer")
	_check(exported.get_blend_time("fight_idle", "idle") > 0.2, "Export lost the idle blend")
	copy.free()
	_check(avatar._hips.position.is_equal_approx(before), "Export changed the running pose")
	player.advance(0.6)
	_check(avatar.is_playing("walk"), "Jump did not return to walk")
	avatar.stop_animation()
	_check(not avatar.is_playing(), "Stop failed")
	_check(is_equal_approx(avatar._hips.position.y, Character.Motion.HIP_Y), "Stop did not restore hips")
	var ui: CreatorUI = scene.get_node("Overlay/UI")
	for i in CreatorUI.SHORTCUTS.size():
		var event := InputEventKey.new()
		event.keycode = CreatorUI.SHORTCUTS[i]
		event.pressed = true
		root.push_input(event, true)
		var expected: String = CreatorUI.PREVIEWS[i]
		_check(ui._motion_buttons[expected].button_pressed, "Key did not select " + expected)
		if not expected.is_empty():
			_check(avatar.is_playing(expected), "Key did not play " + expected)
		event.pressed = false
		root.push_input(event, true)
	print("Motion checks finished with %d failures" % failures)
	quit(1 if failures else 0)


func _check_fight_clips(avatar: Character, player: AnimationPlayer) -> void:
	var guard := player.get_animation("fight_idle")
	_check(guard.loop_mode == Animation.LOOP_LINEAR, "Guard is not looping")
	var previous_height := 0.0
	var scale := avatar.get_params().height
	for clip in Character.Motion.STRIKES:
		var anim := player.get_animation(clip)
		_check(anim.loop_mode == Animation.LOOP_NONE, "Strike loops: " + clip)
		# The first and last poses must match the guard on every animated joint.
		for k in guard.get_track_count():
			var track := anim.find_track(guard.track_get_path(k), guard.track_get_type(k))
			_check(track >= 0, "Missing guard track in " + clip)
			if track < 0:
				continue
			var rest: Variant = guard.track_get_key_value(k, 0)
			var last := anim.track_get_key_count(track) - 1
			for frame in [0, last]:
				_check(is_same_pose(rest, anim.track_get_key_value(track, frame)), "Guard mismatch in " + clip)
		avatar.stop_animation()
		avatar.play_animation(clip)
		player.advance(0.1)
		player.seek(0.0, true)
		var planted: Vector3 = avatar._legs.l.foot.global_position
		var rear: Vector3 = avatar._legs.r.foot.global_position
		var hand: Node3D = avatar._arms.l.hand if clip in ["jab", "hook"] else avatar._arms.r.hand
		var start := hand.global_position
		var travel := 0.0
		var drift := 0.0
		for i in 60:
			player.seek(anim.length * i / 60.0, true)
			drift = maxf(drift, planted.distance_to(avatar._legs.l.foot.global_position))
			if clip not in Character.Motion.KICKS:
				drift = maxf(drift, rear.distance_to(avatar._legs.r.foot.global_position))
			travel = maxf(travel, hand.global_position.distance_to(start))
		_check(drift / scale < 0.002, "%s foot drift %f" % [clip, drift / scale])
		if clip in Character.Motion.KICKS:
			player.seek(anim.length * 0.53, true)
			var height: float = avatar._legs.r.foot.global_position.y / scale
			_check(height > previous_height + 0.13, "Kick height missing or out of order in " + clip)
			previous_height = height
		else:
			_check(travel / scale > 0.09, "Punch motion too small in " + clip)
		# Cross the actual completion signal. Matching end keys alone won't
		# catch a neutral frame inserted by the playback controller.
		player.seek(anim.length - 0.01, true)
		for frame in 10:
			var before := hand.global_position
			player.advance(1.0 / 60.0)
			_check(hand.global_position.distance_to(before) < 0.025 * scale,
				"Hand snapped on return to guard: " + clip)
			_check(absf(avatar._hips.position.y - 0.357) < 0.01,
				"Lost guard on recovery: " + clip)
		_check(avatar.is_playing("fight_idle"), "Strike did not recover to guard: " + clip)
	avatar.stop_animation()


func _check_idle_transitions(avatar: Character, player: AnimationPlayer, ui: CreatorUI) -> void:
	for target in ["idle", ""]:
		ui._preview("fight_idle")
		for frame in 30:
			player.advance(1.0 / 60.0)
		var start := avatar._hips.position.y
		ui._preview(target)
		_check(is_equal_approx(avatar._hips.position.y, start), "Idle transition snapped on input")
		for frame in 24:
			var arm: Quaternion = avatar._arms.r.fore.quaternion
			player.advance(1.0 / 60.0)
			if avatar._stop_tween:
				avatar._stop_tween.custom_step(1.0 / 60.0)
			_check(arm.angle_to(avatar._arms.r.fore.quaternion) < deg_to_rad(8.0), "Abrupt guard release")
		_check(is_equal_approx(avatar._hips.position.y, Character.Motion.HIP_Y), "Did not settle upright")
		_check(avatar.is_playing() == (target == "idle"), "Wrong playback state after guard release")
	ui._preview("crouch")
	player.advance(0.3)
	ui._preview("")
	player.advance(0.05)
	ui._preview("walk")
	_check(avatar._stop_tween == null and avatar.is_playing("walk"), "Stop did not yield to a new action")
	avatar.stop_animation()


func _check_one_shot_returns(avatar: Character, player: AnimationPlayer) -> void:
	var crouch := player.get_animation("crouch")
	var ticks := int(crouch.length * 60.0) + 15
	for mode in ["stopped", "idle", "walk"]:
		avatar.stop_animation()
		player.advance(0.0)
		if mode == "idle":
			avatar.play_animation("idle")
			player.advance(0.1)
		elif mode == "walk":
			avatar.play_animation("walk")
			player.advance(0.1)
		avatar.play_animation("crouch")
		_check(avatar.is_playing("crouch"), "Crouch did not start from " + mode)
		for tick in ticks:
			player.advance(1.0 / 60.0)
		if mode == "stopped":
			_check(not avatar.is_playing(), "Crouch did not stop after completion")
		else:
			_check(avatar.is_playing(mode), "Crouch did not resume " + mode)


func is_same_pose(a: Variant, b: Variant) -> bool:
	if a is float:
		return is_equal_approx(a, b)
	if a is Quaternion:
		return absf(a.dot(b)) > 0.99999
	return a.is_equal_approx(b)
