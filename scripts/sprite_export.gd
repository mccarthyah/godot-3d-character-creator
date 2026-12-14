extends Node
## Capture a single point in time from all eight angles in one render pass.
## The export rig is isolated from the creator's controls, lights and stage.
signal progress(completed: int, total: int, clip: String)

const DIRECTIONS := ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const MAX_SIDE := 4096
const MIN_PIXELS := 16
const MAX_PIXELS := 512
const GRID := Vector2i(4, 2)
const Motion = preload("res://scripts/avatar_motion.gd")
var cancelled := false
var _players: Array[AnimationPlayer] = []
var _view: SubViewport
var _zip: ZIPPacker


static func layout(clip: String, pixels: int, fps: int) -> Dictionary:
	var duration: float = Motion.DURATIONS[clip]
	var count := maxi(2, roundi(duration * fps))
	# Keep all eight directions together on each page. Split long clips in
	# time so neither dimension ever exceeds the texture limit.
	var across := floori(float(MAX_SIDE) / pixels)
	var per_page := mini(count, across * floori(float(across) / DIRECTIONS.size()))
	var rows := ceili(float(per_page) / across)
	var columns := ceili(float(per_page) / rows)
	var files := PackedStringArray()
	for start in range(0, count, per_page):
		files.append(clip + ".png" if start == 0 else "%s_%d.png" % [clip, files.size() + 1])
	return {"file": files[0], "files": files, "frames_per_sheet": per_page,
		"frames": count, "columns": columns,
		"rows_per_direction": rows, "duration": duration, "fps": count / duration,
		"loop": clip not in Motion.ONE_SHOTS}


static func frame_rect(info: Dictionary, pixels: int, direction: int, frame: int) -> Rect2i:
	frame %= int(info.frames_per_sheet)
	var row := direction * int(info.rows_per_direction) + floori(float(frame) / info.columns)
	return Rect2i((frame % int(info.columns)) * pixels, row * pixels, pixels, pixels)


static func sample_time(info: Dictionary, frame: int) -> float:
	# Only one-shots include the final pose. Loops wrap straight to frame zero.
	return info.duration * frame / (info.frames if info.loop else info.frames - 1)


func bake(character: Character, clips: Array, pixels: int, fps: int, pitch: int, path: String) -> Error:
	if clips.is_empty() or pixels < MIN_PIXELS or pixels > MAX_PIXELS or fps not in [12, 16, 24, 30]:
		return ERR_INVALID_PARAMETER
	if DisplayServer.get_name() == "headless":
		return ERR_UNAVAILABLE
	if FileAccess.file_exists(path):
		return ERR_ALREADY_EXISTS
	var plan := {}
	var total := 0
	for clip: String in clips:
		if not Motion.DURATIONS.has(clip) or plan.has(clip):
			return ERR_INVALID_PARAMETER
		var info := layout(clip, pixels, fps)
		plan[clip] = info
		total += info.frames
	var anchor := Vector2i(roundi(pixels * 0.5), roundi(pixels * 0.83))
	var meta := {"frame_size": pixels, "anchor": [anchor.x, anchor.y],
		"directions": DIRECTIONS, "view_degrees": pitch, "animations": plan}
	_zip = ZIPPacker.new()
	var error := _zip.open(path)
	if error != OK:
		return error
	_setup(character, pixels, pitch, anchor)
	var done := 0
	for clip: String in plan:
		var info: Dictionary = plan[clip]
		var sheet := Image.create(info.columns * pixels, info.rows_per_direction * 8 * pixels,
			false, Image.FORMAT_RGBA8)
		for player in _players:
			player.play(clip, 0.0)
		var page := 0
		for frame in info.frames:
			progress.emit(done, total, clip)
			for player in _players:
				player.seek(sample_time(info, frame), true)
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if cancelled:
				error = ERR_SKIP
				break
			var image := _view.get_texture().get_image()
			if image == null or image.is_empty():
				error = ERR_CANT_ACQUIRE_RESOURCE
				break
			image.convert(Image.FORMAT_RGBA8)
			# Smooth silhouette edges while retaining straight alpha for PNG.
			image.fix_alpha_edges()
			if image.get_size() != GRID * pixels:
				image.resize(GRID.x * pixels, GRID.y * pixels, Image.INTERPOLATE_BILINEAR)
			for d in DIRECTIONS.size():
				var source := Vector2i(d % GRID.x, d >> 2) * pixels
				var dest := frame_rect(info, pixels, d, frame)
				sheet.blit_rect(image, Rect2i(source, dest.size), dest.position)
			done += 1
			if (frame + 1) % int(info.frames_per_sheet) == 0 or frame + 1 == info.frames:
				error = _write(info.files[page], sheet.save_png_to_buffer())
				if error != OK:
					break
				page += 1
				if page < info.files.size():
					sheet.fill(Color.TRANSPARENT)
		if error != OK:
			break
	_players.clear()
	_view.queue_free()
	if error == OK:
		progress.emit(total, total, "packaging")
		error = _write("animations.json", JSON.stringify(meta, "\t").to_utf8_buffer())
	if error == OK:
		error = _write("frames.tres", frames_resource(plan, pixels).to_utf8_buffer())
	if error == OK:
		var first: String = "walk" if plan.has("walk") else clips[0]
		error = _write("character.tscn", scene_text(first, anchor).to_utf8_buffer())
	var close_error := _zip.close()
	if error == OK:
		error = close_error
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return error


func _write(filename: String, data: PackedByteArray) -> Error:
	if data.is_empty():
		return ERR_FILE_CORRUPT
	var error := _zip.start_file(filename)
	if error != OK:
		return error
	error = _zip.write_file(data)
	var end_error := _zip.close_file()
	return error if error != OK else end_error


func _setup(character: Character, pixels: int, pitch: int, anchor: Vector2i) -> void:
	_view = SubViewport.new()
	_view.size = GRID * (pixels * 2 if pixels <= 256 else pixels)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var params := character.get_params()
	var extra := CharacterParams.Wardrobe.clearance(params.hat) * 0.15 * params.head_size
	var span := 1.5 + extra
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = span * GRID.y
	camera.position.z = 4
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("edefff")
	env.ambient_light_energy = 0.54
	camera.environment = env
	_view.add_child(camera)
	_light(Vector3(-3, 5, 4), Color("fff2dd"), 1.15)
	_light(Vector3(4, 1, 3), Color("d5e5ff"), 0.52)
	_light(Vector3(1, 3, -4), Color("fff0db"), 1.4)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(pitch))
	for d in DIRECTIONS.size():
		var model := character.export_copy()
		_view.add_child(model)
		var facing := Basis(Vector3.UP, d * TAU / 8)
		model.basis = (tilt * facing).scaled(Vector3.ONE / params.height)
		var x := (d % GRID.x) - 2.0 + float(anchor.x) / pixels
		model.position = Vector3(x, 1.0 - (d >> 2) - float(anchor.y) / pixels, 0) * span
		var player: AnimationPlayer = model.get_node("AnimationPlayer")
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_players.append(player)


func _light(direction: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	_view.add_child(light)
	light.look_at(-direction, Vector3.UP)


## Relative paths keep each unpacked set portable between Godot projects.
static func frames_resource(plan: Dictionary, pixels: int) -> String:
	var lines := PackedStringArray(['[gd_resource type="SpriteFrames" format=3]', ""])
	var animations := PackedStringArray()
	for clip: String in plan:
		for file: String in plan[clip].files:
			lines.append('[ext_resource type="Texture2D" path="%s" id="%s"]' % [file, file.get_basename()])
	for clip: String in plan:
		var info: Dictionary = plan[clip]
		for d in DIRECTIONS.size():
			var name_2d := "%s_%s" % [clip, DIRECTIONS[d]]
			var frames := PackedStringArray()
			for f in info.frames:
				var rect := frame_rect(info, pixels, d, f)
				var id := "%s_%d" % [name_2d, f]
				lines.append('\n[sub_resource type="AtlasTexture" id="%s"]' % id)
				var file: String = info.files[floori(float(f) / info.frames_per_sheet)]
				lines.append('atlas = ExtResource("%s")' % file.get_basename())
				lines.append("region = Rect2(%d, %d, %d, %d)" % [rect.position.x, rect.position.y, pixels, pixels])
				lines.append("filter_clip = true")
				frames.append('{"duration": 1.0, "texture": SubResource("%s")}' % id)
			animations.append('{"frames": [%s], "loop": %s, "name": &"%s", "speed": %.6f}' %
				[", ".join(frames), str(info.loop), name_2d, info.fps])
	lines.append("\n[resource]\nanimations = [\n%s\n]\n" % ",\n".join(animations))
	return "\n".join(lines)


static func scene_text(clip: String, anchor: Vector2i) -> String:
	return """[gd_scene format=3]

[ext_resource type="SpriteFrames" path="frames.tres" id="frames"]

[node name="Character" type="AnimatedSprite2D"]
sprite_frames = ExtResource("frames")
animation = &"%s_s"
autoplay = "%s_s"
centered = false
offset = Vector2(-%d, -%d)
""" % [clip, clip, anchor.x, anchor.y]
