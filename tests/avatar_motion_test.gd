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
	for clip in ["idle", "walk", "jump", "crouch", "wave"]:
		var anim := player.get_animation(clip)
		_check(anim != null, "Missing clip " + clip)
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
				_check(high < 0.30, "Crouch too high")
			if clip == "walk":
				_check(high - low > 0.012, "Walk has no weight transfer")

	avatar.play_animation("walk")
	player.advance(0.5)
	avatar.play_animation("jump")
	for tick in 27:
		player.advance(0.02)
	var before := avatar._hips.position
	_check(before.y > 0.5, "Test did not reach jump apex")
	var copy := avatar.export_copy()
	_check(is_equal_approx(copy.get_node("Rig/Hips").position.y, Character.Motion.HIP_Y), "Export is airborne")
	_check(copy.get_node("AnimationPlayer").get_animation_list().size() == 5, "Export lost clips")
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
