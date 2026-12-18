extends Window
## Choose a set, render once, then reveal the desktop ZIP or download it on Web.
const Baker = preload("res://scripts/sprite_export.gd")
const SETS := {
	"All animations": ["walk", "idle", "jump", "wave", "crouch", "fight_idle"] + Character.Motion.STRIKES,
	"Walk only": ["walk"],
	"Movement": ["walk", "idle", "jump", "wave", "crouch"],
	"Fight": ["fight_idle"] + Character.Motion.STRIKES
}
const SIZES := [16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512]
const ACCENT := Color("70d6cd")
var character: Character
var _set: OptionButton
var _size: OptionButton
var _custom: SpinBox
var _custom_label: Label
var _fps: OptionButton
var _angle: OptionButton
var _summary: Label
var _progress: ProgressBar
var _action: Button
var _back: Button
var _settings: GridContainer
var _job: Baker
var _path := ""


func _ready() -> void:
	title = "Export 2D sprites"
	exclusive = true
	transient = true
	unresizable = true
	size = _sized()
	close_requested.connect(_close)
	get_tree().root.size_changed.connect(_on_viewport_changed)
	var background := ColorRect.new()
	background.color = Color("111d30")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	background.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16 if _portrait_screen() else 24)
	body.add_theme_constant_override("separation", 8 if _portrait_screen() else 12)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_horizontal_by_default = false
	scroll.scroll_deadzone = 24
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	body.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10 if _portrait_screen() else 12)
	scroll.add_child(content)
	_label(content, "Eight directions", 18 if _portrait_screen() else 24, Color.WHITE)
	_label(content, "Transparent PNG sheets  /  Godot SpriteFrames  /  JSON", 13 if _portrait_screen() else 15, ACCENT)
	_label(content, "Pick an animation set, resolution and angle, then export.", 12, Color("d5dfef"))
	_settings = GridContainer.new()
	_settings.columns = 1 if _portrait_screen() else 2
	_settings.add_theme_constant_override("h_separation", 16 if _portrait_screen() else 28)
	_settings.add_theme_constant_override("v_separation", 8 if _portrait_screen() else 10)
	content.add_child(_settings)
	_set = _choice("Animation set", SETS.keys(), 0)
	var presets := []
	for pixels in SIZES:
		presets.append("%d × %d px" % [pixels, pixels])
	presets.append("Custom…")
	_size = _choice("Output resolution", presets, SIZES.find(96))
	_custom_label = _label(_settings, "Custom side length", 16, Color("d5dfef"))
	_custom = SpinBox.new()
	_custom.min_value = Baker.MIN_PIXELS
	_custom.max_value = Baker.MAX_PIXELS
	_custom.value = 96
	_custom.suffix = "px"
	_custom.custom_minimum_size.y = 48
	_custom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_custom.value_changed.connect(_describe.unbind(1))
	_settings.add_child(_custom)
	_fps = _choice("Frame rate", ["12 fps", "16 fps", "24 fps", "30 fps"], 2)
	_angle = _choice("Camera angle", ["Level  /  0°", "Raised  /  20°", "Overhead  /  35°"], 1)
	# Fixed footer: summary, progress and the actions stay pinned to the
	# bottom of the dialog so they can never be hidden by the settings above.
	var footer := VBoxContainer.new()
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_theme_constant_override("separation", 8 if _portrait_screen() else 12)
	body.add_child(footer)
	var divider := HSeparator.new()
	divider.add_theme_stylebox_override("separator", _separator())
	footer.add_child(divider)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 13 if _portrait_screen() else 15)
	_summary.add_theme_color_override("font_color", Color("d5dfef"))
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_summary)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 8
	_progress.show_percentage = false
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(_progress)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10 if _portrait_screen() else 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(row)
	_back = Button.new()
	_back.custom_minimum_size = Vector2(124, 48) if _portrait_screen() else Vector2(128, 48)
	_back.pressed.connect(_back_pressed)
	row.add_child(_back)
	_action = Button.new()
	_action.custom_minimum_size.y = 48
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action.pressed.connect(_activate)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(6)
		style.bg_color = Color("16888d") if state == "hover" else Color("14757c")
		_action.add_theme_stylebox_override(state, style)
	row.add_child(_action)
	_set_content_pass(content)
	_reset()


func _on_viewport_changed() -> void:
	# Keep the dialog sized and centered to the viewport on resize/orientation change.
	if not is_visible():
		return
	size = _sized()
	popup_centered()


func _screensize() -> Vector2:
	var viewport := get_tree().root
	return viewport.get_visible_rect().size if viewport != null else Vector2(1280, 800)


func _portrait_screen() -> bool:
	var size := _screensize()
	return size.y > size.x


func _sized() -> Vector2i:
	var size := _screensize()
	var width := mini(540, int(size.x * 0.94))
	var height := mini(700, int(size.y * 0.94))
	return Vector2i(width, height)


func _set_content_pass(control: Control) -> void:
	# Let children keep their own touch/press feel while unhandled events
	# bubble to the ScrollContainer so dragging scrolls the settings area.
	for child in control.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_PASS
			_set_content_pass(child)


func _separator() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("22354d")
	box.set_content_margin_all(0.0)
	return box


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _choice(caption: String, options: Array, initial: int) -> OptionButton:
	_label(_settings, caption, 16, Color("d5dfef"))
	var choice := OptionButton.new()
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.custom_minimum_size.y = 48
	for option in options:
		choice.add_item(option)
	choice.select(initial)
	choice.item_selected.connect(_describe.unbind(1))
	_settings.add_child(choice)
	return choice


func _clips() -> Array:
	return SETS[_set.get_item_text(_set.selected)]


func _pixels() -> int:
	return int(_custom.value) if _size.selected == SIZES.size() else SIZES[_size.selected]


func _rate() -> int:
	return [12, 16, 24, 30][_fps.selected]


func _describe() -> void:
	_custom.visible = _size.selected == SIZES.size()
	_custom_label.visible = _custom.visible
	var pixels := _pixels()
	var count := 0
	var files := 0
	var largest := Vector2i.ZERO
	for clip: String in _clips():
		var info := Baker.layout(clip, pixels, _rate())
		count += info.frames
		files += info.files.size()
		var sheet := Vector2i(info.columns, info.rows_per_direction * Baker.DIRECTIONS.size()) * pixels
		if sheet.x * sheet.y > largest.x * largest.y:
			largest = sheet
	_summary.text = "%d × %d px per frame   ·   %d frames across 8 directions\n" % [pixels, pixels, count * 8]
	_summary.text += "%d PNG%s   ·   Largest sheet %d × %d px\n" % [
		files, "" if files == 1 else "s", largest.x, largest.y]
	if "walk" in _clips():
		_summary.text += "Each one-second walk cycle has %d frames." % _rate()
	else:
		_summary.text += "Fight idle loops. Each strike plays once."


func _reset() -> void:
	if OS.has_feature("web") and not _path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))
	_path = ""
	_action.text = "Export ZIP"
	_action.disabled = false
	_back.text = "Close"
	_progress.value = 0
	_custom.editable = true
	for child in _settings.get_children():
		if child is OptionButton:
			child.disabled = false
	_describe()


func _activate() -> void:
	if _job:
		return
	if not _path.is_empty():
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(_path), _path.get_file(), "application/zip")
		else:
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(_path))
		return
	for child in _settings.get_children():
		if child is OptionButton:
			child.disabled = true
	_custom.editable = false
	_action.disabled = true
	_action.text = "Rendering…"
	_back.text = "Cancel"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://sprites_%dpx_%dfps_%s_%d.zip" % [_pixels(), _rate(), stamp, Time.get_ticks_msec()]
	_job = Baker.new()
	add_child(_job)
	_job.progress.connect(_update_progress)
	var angle: int = [0, 20, 35][_angle.selected]
	var result := await _job.bake(character, _clips(), _pixels(), _rate(), angle, path)
	_job.queue_free()
	_job = null
	if result != OK:
		_reset()
		_summary.text = "Export cancelled." if result == ERR_SKIP else "Export failed. " + error_string(result)
		return
	_path = path
	_action.disabled = false
	_action.text = "Download ZIP" if OS.has_feature("web") else "Show ZIP in folder"
	_back.text = "New export"
	_summary.text = "Ready · %s\nUnzip into a new folder in your 2D project." % _path.get_file()


func _update_progress(current: int, total: int, clip: String) -> void:
	_progress.value = 100.0 * current / total
	_summary.text = "%s · %d of %d frames\nKeep this window open while the ZIP is built." % [
		clip.capitalize(), current * 8, total * 8]


func _back_pressed() -> void:
	if not _path.is_empty():
		_reset()
	else:
		_close()


func _close() -> void:
	if _job:
		_job.cancelled = true
	else:
		_reset()
		hide()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		_close()
