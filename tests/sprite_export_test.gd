extends SceneTree
## Headless checks cover the layout. With a renderer also exercise the UI,
## cancellation and a real ZIP. Pass -- --full for the entire animation set.
const Baker = preload("res://scripts/sprite_export.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	for pixels in range(Baker.MIN_PIXELS, Baker.MAX_PIXELS + 1):
		for rate in [12, 16, 24, 30]:
			for clip in Character.Motion.DURATIONS:
				var info := Baker.layout(clip, pixels, rate)
				var sheets: int = info.files.size()
				_check((sheets - 1) * info.frames_per_sheet < info.frames and
					sheets * info.frames_per_sheet >= info.frames, "Page count for " + clip)
				if sheets > 1:
					var first := Baker.frame_rect(info, pixels, 0, info.frames_per_sheet)
					_check(first.position == Vector2i.ZERO, "Page does not restart at zero")
				var last := Baker.frame_rect(info, pixels, 7, info.frames - 1)
				_check(last.end.y <= Baker.MAX_SIDE and info.columns * pixels <= Baker.MAX_SIDE, "Oversized sheet")
				_check(is_equal_approx(info.frames / info.fps, info.duration), "Incorrect duration " + clip)
				var end := Baker.sample_time(info, info.frames - 1)
				_check((end < info.duration) if info.loop else is_equal_approx(end, info.duration),
					"Wrong end pose " + clip)
	if DisplayServer.get_name() != "headless":
		await _render()
	print("Sprite export checks finished with %d failures" % failures)
	quit(1 if failures else 0)


func _render() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui: CreatorUI = main.get_node("Overlay/UI")
	var params := CharacterParams.new()
	params.outfit = "astral"
	params.hat = "wizard"
	params.cape = "night"
	params.face_shape = "heart"
	params.eye_shape = "round"
	params.eye_size = 1.12
	params.mouth_style = "laugh"
	params.brow_style = "arched"
	params.head_size = 1.18
	params.build = 1.0
	ui.set_params(params)
	ui._preview("walk")
	ui._open_sprites()
	var dialog := ui._sprite_dialog
	_check(dialog._pixels() == 96, "Default output resolution changed")
	dialog._activate()
	dialog._close()
	while dialog._job:
		await process_frame
	_check(dialog._path.is_empty() and not dialog._action.disabled, "Cancellation blocked retry")
	if not OS.get_cmdline_user_args().has("--full"):
		dialog._set.select(1)
		dialog._size.select(dialog.SIZES.size())
		dialog._custom.value = 257
		_check(dialog._custom.visible and dialog._pixels() == 257, "Custom size unavailable")
		_check(dialog._summary.text.contains("2 PNGs"), "Incorrect sheet count")
		dialog._angle.select(2)
	await dialog._activate()
	_check(ui._character.is_playing("walk"), "Capture changed the creator animation")
	var zip := ZIPReader.new()
	if dialog._path.is_empty() or zip.open(dialog._path) != OK:
		_check(false, "Missing archive")
		return
	var meta: Dictionary = JSON.parse_string(zip.read_file("animations.json").get_string_from_utf8())
	_check(meta.frame_size == dialog._pixels(), "Exported resolution differs from selection")
	_check(meta.animations.size() == dialog._clips().size(), "Missing clips")
	var frames := zip.read_file("frames.tres").get_string_from_utf8()
	_check(zip.file_exists("character.tscn"), "Missing Godot scene")
	for clip: String in meta.animations:
		var info: Dictionary = meta.animations[clip]
		var sheet := Image.new()
		var page := -1
		for d in Baker.DIRECTIONS.size():
			var key := clip + "_" + str(Baker.DIRECTIONS[d])
			_check(frames.contains('&"' + key + '"'), "Missing animation " + key)
			var poses := {}
			for f in int(info.frames):
				var index := floori(float(f) / info.frames_per_sheet)
				if index != page:
					page = index
					var file: String = info.files[page]
					_check(sheet.load_png_from_buffer(zip.read_file(file)) == OK, "Missing PNG " + file)
					_check(sheet.get_width() == info.columns * meta.frame_size and
						sheet.get_height() == info.rows_per_direction * 8 * meta.frame_size, "Wrong sheet size")
					_check(frames.contains('id="' + key + '_%d"]\natlas = ExtResource("%s")' %
						[f, file.get_basename()]), "Wrong atlas on " + key)
				var cell := Baker.frame_rect(info, int(meta.frame_size), d, f)
				var image := sheet.get_region(cell)
				var bounds := image.get_used_rect()
				_check(bounds.has_area() and Rect2i(Vector2i.ONE, cell.size - Vector2i(2, 2)).encloses(bounds),
					"Empty or cropped frame %s %d" % [key, f])
				if clip == "walk":
					poses[hash(image.get_data())] = true
			if clip == "walk":
				_check(poses.size() == info.frames, "Repeated step in " + key)
	zip.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dialog._path))
	dialog._close()
