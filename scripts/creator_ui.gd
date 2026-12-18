class_name CreatorUI
extends Control
## The creator panel: every control writes into a CharacterParams instance
## which is forwarded to the Character node.

signal params_changed(params: CharacterParams)
signal reset_view_requested()
signal face_view_requested()
signal hands_view_requested()
signal feet_view_requested()

const Wardrobe = preload("res://scripts/wardrobe_catalog.gd")
const SpriteDialog = preload("res://scripts/sprite_dialog.gd")
const DYES: Array[Color] = [Color("ad2149"), Color("da6b29"), Color("dbac45"), Color("237658"),
	Color("16888d"), Color("334d8f"), Color("6640a7"), Color("232339")]
const LEATHERS: Array[Color] = [Color("202039"), Color("563228"), Color("a65b2f"), Color("ebdcca"),
	Color("ad2149"), Color("237658"), Color("334d8f"), Color("6640a7")]
const PANEL_RIGHT := 0.27
const SECTION_COLOR := Color("70d6cd")
const TEXT_COLOR := Color(0.84, 0.87, 0.93)
const MUTED_COLOR := Color(0.6, 0.64, 0.73)
const PRIMARY_COLOR := Color("14757c")
const PRIMARY_HOVER := Color("16888d")
const PRIMARY_PRESSED := Color("106068")

const PREVIEWS := ["idle", "walk", "jump", "crouch", "wave", "fight_idle"] + Character.Motion.STRIKES + [""]
const SHORTCUTS := [KEY_1, KEY_3, KEY_4, KEY_5, KEY_2, KEY_F, KEY_J, KEY_K, KEY_L, KEY_U,
	KEY_Z, KEY_X, KEY_C, KEY_0]
var _motion_buttons: Dictionary = {}
var _character: Character = null
var _params := CharacterParams.new()
var _panel: PanelContainer
var _margin: MarginContainer
var _content: VBoxContainer
var _main_scroll: ScrollContainer
var _face_scroll: ScrollContainer
var _motion_panel: VBoxContainer
var _motion_strip: ScrollContainer
var _header_title: Label
var _hint: Label
var _landscape_views: HBoxContainer
var _portrait_views: HBoxContainer
var _is_portrait := false
var _suspend := false
var _value_labels := {}
var _value_formats := {}
var _sliders := {}
var _pickers := {}
var _options := {}
var _status_label: Label
var _slot_button: OptionButton
var _sprite_dialog: SpriteDialog


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_portrait = _viewport_portrait()
	_build()
	# Let the sheet's children keep working (press/drag) while unhandled
	# events bubble to the ScrollContainer, so touch-drag scrolls the sheet.
	_set_content_pass(_main_scroll)
	_set_content_pass(_face_scroll)
	_main_scroll.scroll_deadzone = 40
	_face_scroll.scroll_deadzone = 40
	get_viewport().size_changed.connect(_on_viewport_changed)
	_apply_layout(_viewport_portrait())


func _set_content_pass(control: Control) -> void:
	for child in control.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_PASS
			_set_content_pass(child)


func _viewport_portrait() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x


func _on_viewport_changed() -> void:
	_apply_layout(_viewport_portrait())


func bind(character: Character) -> void:
	_character = character
	_character.animation_changed.connect(_show_animation)


func get_panel() -> Control:
	return _panel


func get_params() -> CharacterParams:
	return _params.duplicate()


func set_params(new_params: CharacterParams) -> void:
	_suspend = true
	_params = new_params.duplicate().normalize()
	for prop in _sliders:
		_sliders[prop].value = _params.get(prop)
	for prop in _pickers:
		_pickers[prop].color = _params.get(prop)
	for prop in _options:
		var info: Dictionary = _options[prop]
		var values: Array = info["values"]
		var index := values.find(_params.get(prop))
		if index >= 0:
			(info["button"] as OptionButton).select(index)
	_suspend = false
	_refresh_labels()
	_apply()


# --- Layout -------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _flat(Color("111d30"), 16))
	_panel.anchor_left = 0.02
	_panel.anchor_top = 0.02
	_panel.anchor_right = PANEL_RIGHT
	_panel.anchor_bottom = 0.98
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 18)
	_margin.add_theme_constant_override("margin_right", 16)
	_margin.add_theme_constant_override("margin_top", 16)
	_margin.add_theme_constant_override("margin_bottom", 14)
	_margin.anchor_left = 0.0
	_margin.anchor_right = 1.0
	_margin.anchor_top = 0.0
	_margin.anchor_bottom = 1.0
	_panel.add_child(_margin)

	_main_scroll = ScrollContainer.new()
	_margin.add_child(_main_scroll)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_main_scroll.add_child(_content)

	_build_header()
	_section("Wardrobe")
	_wardrobe_row("Hat", "hat", Wardrobe.HATS)
	_wardrobe_row("Outfit", "outfit", Wardrobe.OUTFITS)
	_wardrobe_row("Cape", "cape", Wardrobe.CAPES)
	_wardrobe_row("Shoes", "footwear", Wardrobe.FOOTWEAR)
	_wardrobe_row("Gloves", "gloves", Wardrobe.GLOVES)
	_wardrobe_row("Beard", "facial_hair", Wardrobe.FACIAL_HAIR)
	_option("Eyewear", "accessory", ["None", "Glasses"], ["none", "glasses"])
	_build_outfit_section()
	_build_body_section()
	_build_skin_section()
	_build_hair_section()
	_build_preset_section()
	_build_footer()
	_build_motion_panel()
	_face_scroll = ScrollContainer.new()
	_face_scroll.hide()
	_margin.add_child(_face_scroll)
	var main_content := _content
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_face_scroll.add_child(_content)
	_build_face_section()
	_content = main_content
	reset_view_requested.connect(_show_main)
	hands_view_requested.connect(_show_main)
	feet_view_requested.connect(_show_main)


func _build_motion_panel() -> void:
	# Landscape: vertical stack, top-right.
	_motion_panel = VBoxContainer.new()
	_motion_panel.name = "Animations"
	_motion_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_motion_panel.offset_left = -183
	_motion_panel.offset_right = -26
	_motion_panel.offset_top = 26
	_motion_panel.add_theme_constant_override("separation", 4)
	add_child(_motion_panel)
	_build_motion_into(_motion_panel, false)

	# Portrait: horizontal scroll strip at the top of the bottom sheet.
	_motion_strip = ScrollContainer.new()
	_motion_strip.name = "Animations"
	_motion_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	_motion_strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_motion_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_motion_strip.scroll_horizontal_by_default = true
	_motion_strip.scroll_deadzone = 40
	_motion_strip.anchor_left = 0.0
	_motion_strip.anchor_right = 1.0
	_motion_strip.anchor_top = 0.0
	_motion_strip.anchor_bottom = 0.0
	_motion_strip.offset_top = 12
	_motion_strip.offset_bottom = 76
	_motion_strip.offset_left = 12
	_motion_strip.offset_right = -12
	_motion_strip.custom_minimum_size.y = 64
	_panel.add_child(_motion_strip)
	_motion_strip.hide()
	_build_motion_into(_motion_strip, true)


func _build_motion_into(container: Control, portrait: bool) -> void:
	var row := VBoxContainer.new() if not portrait else HBoxContainer.new()
	row.add_theme_constant_override("separation", 6 if not portrait else 5)
	if portrait:
		# Let the row size to its content so the strip clips and scrolls
		# instead of squishing buttons.
		row.custom_minimum_size.y = 50
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := Label.new()
	title.text = "ANIMATIONS"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if portrait:
		# In the horizontal strip the ANIMATIONS caption eats space; the
		# buttons and FIGHT heading already make the strip read as animations.
		title.visible = false
		title.custom_minimum_size = Vector2(0, 0)
		row.add_child(title)
	else:
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", SECTION_COLOR)
		row.add_child(title)
	for i in PREVIEWS.size():
		var clip: String = PREVIEWS[i]
		if clip == "fight_idle":
			var heading := Label.new()
			heading.text = "FIGHT"
			heading.add_theme_font_size_override("font_size", 12 if portrait else 14)
			heading.add_theme_color_override("font_color", SECTION_COLOR)
			heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if portrait:
				heading.custom_minimum_size = Vector2(0, 48)
				heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(heading)
		var caption := "Stop" if clip.is_empty() else clip.capitalize()
		var button := _button(caption, _preview.bind(clip))
		button.name = caption
		button.custom_minimum_size = Vector2(96, 48) if portrait else Vector2(0, 44)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		if portrait:
			# Let touch-drag on a button scroll the strip; taps still work.
			button.mouse_filter = Control.MOUSE_FILTER_PASS
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var color := PRIMARY_COLOR if "pressed" in state else Color("132239")
			if "hover" in state:
				color = color.lightened(0.08)
			var box := _flat(color, 9)
			if not portrait:
				box.content_margin_left = 15
			button.add_theme_stylebox_override(state, box)
		if not portrait:
			var key := Label.new()
			key.text = OS.get_keycode_string(SHORTCUTS[i])
			key.mouse_filter = Control.MOUSE_FILTER_IGNORE
			key.add_theme_font_size_override("font_size", 14)
			key.add_theme_color_override("font_color", TEXT_COLOR)
			button.add_child(key)
			key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			key.position.x -= 16
		row.add_child(button)
		if not _motion_buttons.has(clip):
			_motion_buttons[clip] = []
		_motion_buttons[clip].append(button)
	container.add_child(row)


func _show_animation(clip: String) -> void:
	for key in _motion_buttons:
		for button in _motion_buttons[key]:
			button.set_pressed_no_signal(key == clip)


func _preview(clip: String) -> void:
	if clip.is_empty():
		_character.stop_animation(true)
	else:
		_character.play_animation(clip)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var index := SHORTCUTS.find(event.keycode)
	if index >= 0:
		_preview(PREVIEWS[index])
		get_viewport().set_input_as_handled()


func _build_header() -> void:
	_header_title = Label.new()
	_header_title.text = "Character Creator"
	_header_title.add_theme_font_size_override("font_size", 26)
	_content.add_child(_header_title)

	var row := HBoxContainer.new()
	var randomize := _button("Randomize look", Callable(self, "_randomize"))
	randomize.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	randomize.add_theme_stylebox_override("normal", _flat(PRIMARY_COLOR, 8))
	randomize.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 8))
	randomize.add_theme_stylebox_override("pressed", _flat(PRIMARY_PRESSED, 8))
	randomize.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(randomize)
	var reset := _button("Reset", _reset)
	reset.custom_minimum_size = Vector2(80, 44)
	row.add_child(reset)
	_content.add_child(row)

	var edit := _button("Edit face", _edit_face)
	edit.custom_minimum_size.y = 44
	_content.add_child(edit)
	var sprites := _button("Export 2D sprites…", _open_sprites)
	sprites.custom_minimum_size.y = 44
	_content.add_child(sprites)


func _open_sprites() -> void:
	if _sprite_dialog == null:
		_sprite_dialog = SpriteDialog.new()
		_sprite_dialog.visible = false
		_sprite_dialog.character = _character
		add_child(_sprite_dialog)
	_sprite_dialog.popup_centered()


func _build_body_section() -> void:
	_section("Body")
	_slider("Height", 1.45, 2.05, 0.01, "height", "%.2f m")
	_slider("Build", 0.0, 1.0, 0.01, "build", "%.0f%%")
	_slider("Head size", 0.82, 1.18, 0.01, "head_size", "%.2f×")


func _build_skin_section() -> void:
	_section("Skin")
	_color("Skin tone", "skin", Palettes.SKIN)


func _build_hair_section() -> void:
	_section("Hair")
	_option("Style", "hair_style", ["Bald", "Short", "Bob", "Long", "Ponytail", "Curly"],
			["bald", "short", "bob", "long", "ponytail", "curly"])
	_color("Color", "hair_color", Palettes.HAIR)


func _build_face_section() -> void:
	var row := HBoxContainer.new()
	_content.add_child(row)
	var done := _button("Done", reset_view_requested.emit)
	done.add_theme_stylebox_override("normal", _flat(PRIMARY_COLOR, 8))
	row.add_child(done)
	row.add_child(_button("Reset face", _reset_face))
	for item in row.get_children():
		item.custom_minimum_size.y = 44
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section("Face shape")
	_wardrobe_row("Shape", "face_shape", CharacterParams.FACE_SHAPES)
	_face_slider("Jaw width", "jaw_width")
	_face_slider("Chin length", "chin_length")
	_section("Eyes")
	_wardrobe_row("Shape", "eye_shape", CharacterParams.EYE_SHAPES)
	_face_slider("Size", "eye_size")
	_face_slider("Spacing", "eye_spacing")
	_face_slider("Tilt", "eye_tilt")
	_color("Eye colour", "eye_color", Palettes.EYES)
	_section("Mouth")
	_wardrobe_row("Style", "mouth_style", CharacterParams.MOUTHS)
	_face_slider("Width", "mouth_width")
	_face_slider("Height", "mouth_height")
	_section("Eyebrows")
	_wardrobe_row("Style", "brow_style", CharacterParams.BROWS)
	_face_slider("Height", "brow_height")
	_face_slider("Thickness", "brow_thickness")
	_face_slider("Tilt", "brow_tilt")


func _face_slider(label: String, prop: String) -> void:
	var limits: Vector2 = CharacterParams.FACE_RANGES[prop]
	var tilt := prop.ends_with("_tilt")
	_slider(label, limits.x, limits.y, 1.0 if tilt else 0.01, prop, "%.0f°" if tilt else "%.0f%%")


func _edit_face() -> void:
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	_main_scroll.hide()
	_face_scroll.show()
	face_view_requested.emit()


func _show_main() -> void:
	_face_scroll.hide()
	_main_scroll.show()


func _reset_face() -> void:
	_params.copy_face(CharacterParams.new())
	set_params(_params)


func _build_outfit_section() -> void:
	_section("Colours & fit")
	_color("Fabric", "top_color", Palettes.TOPS)
	_color("Contrast", "bottom_color", Palettes.BOTTOMS)
	_color("Hat", "hat_color", DYES)
	_color("Cape", "cape_color", DYES)
	_color("Shoes", "shoe_color", LEATHERS)
	_color("Gloves", "glove_color", LEATHERS)
	_color("Beard", "beard_color", Palettes.HAIR)
	_slider("Sleeve length", 0.0, 1.0, 0.01, "sleeve_length", "%.0f%%")
	_slider("Hem length", 0.0, 1.0, 0.01, "bottom_length", "%.0f%%")


func _build_preset_section() -> void:
	_section("Presets")
	var row := HBoxContainer.new()
	_slot_button = OptionButton.new()
	_slot_button.add_item("A", 0)
	_slot_button.add_item("B", 1)
	_slot_button.add_item("C", 2)
	_slot_button.custom_minimum_size.y = 44
	_slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_slot_button)
	row.add_child(_button("Save", Callable(self, "_save_preset")))
	row.add_child(_button("Load", Callable(self, "_load_preset")))
	_content.add_child(row)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", MUTED_COLOR)
	_content.add_child(_status_label)


func _inspect_hands() -> void:
	# Raised or swinging hands can be outside the close-up frame.
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	hands_view_requested.emit()


func _build_footer() -> void:
	var export_button := _button("Export character (.tscn)", Callable(self, "_export_scene"))
	export_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(export_button)

	_hint = Label.new()
	_hint.text = "Drag to orbit  /  Scroll to zoom"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.anchor_left = 0.295
	_hint.anchor_top = 0.945
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", TEXT_COLOR)
	add_child(_hint)

	_landscape_views = _build_views_row()
	_landscape_views.anchor_left = 0.67
	_landscape_views.anchor_right = 0.98
	_landscape_views.anchor_top = 0.93
	_landscape_views.anchor_bottom = 0.98
	add_child(_landscape_views)

	_portrait_views = _build_views_row()
	_portrait_views.anchor_left = 0.0
	_portrait_views.anchor_right = 1.0
	_portrait_views.anchor_top = 1.0
	_portrait_views.anchor_bottom = 1.0
	_portrait_views.offset_top = -62
	_portrait_views.offset_bottom = -10
	_portrait_views.offset_left = 12
	_portrait_views.offset_right = -12
	_portrait_views.custom_minimum_size.y = 50
	_portrait_views.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(_portrait_views)
	_portrait_views.hide()


func _build_views_row() -> HBoxContainer:
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 8)
	views.add_child(_button("Face", _edit_face))
	views.add_child(_button("Hands", _inspect_hands))
	views.add_child(_button("Feet", feet_view_requested.emit))
	views.add_child(_button("Full body", reset_view_requested.emit))
	for button in views.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 44
	return views


func _apply_layout(portrait: bool) -> void:
	_is_portrait = portrait
	if portrait:
		# Keep the top edge in sync with PORTRAIT_SHEET_TOP in
		# camera_controller.gd — the camera must frame the character in the
		# visible area above this edge.
		_panel.anchor_left = 0.02
		_panel.anchor_right = 0.98
		_panel.anchor_top = 0.44
		_panel.anchor_bottom = 0.98
		_margin.anchor_left = 0.0
		_margin.anchor_right = 1.0
		_margin.anchor_top = 0.0
		_margin.anchor_bottom = 1.0
		_margin.offset_left = 12
		_margin.offset_right = -12
		_margin.offset_top = 84
		_margin.offset_bottom = -64
		_margin.add_theme_constant_override("margin_left", 10)
		_margin.add_theme_constant_override("margin_right", 10)
		_margin.add_theme_constant_override("margin_top", 6)
		_margin.add_theme_constant_override("margin_bottom", 8)
		_header_title.add_theme_font_size_override("font_size", 24)
		_content.add_theme_constant_override("separation", 14)
		_apply_control_sizing(true)
		_portrait_views.show()
		_motion_strip.show()
		_landscape_views.hide()
		_motion_panel.hide()
		_hint.hide()
	else:
		_panel.anchor_left = 0.02
		_panel.anchor_right = PANEL_RIGHT
		_panel.anchor_top = 0.02
		_panel.anchor_bottom = 0.98
		_margin.anchor_left = 0.0
		_margin.anchor_right = 1.0
		_margin.anchor_top = 0.0
		_margin.anchor_bottom = 1.0
		_margin.offset_left = 0
		_margin.offset_right = 0
		_margin.offset_top = 0
		_margin.offset_bottom = 0
		_margin.add_theme_constant_override("margin_left", 18)
		_margin.add_theme_constant_override("margin_right", 16)
		_margin.add_theme_constant_override("margin_top", 16)
		_margin.add_theme_constant_override("margin_bottom", 14)
		_header_title.add_theme_font_size_override("font_size", 26)
		_content.add_theme_constant_override("separation", 12)
		_apply_control_sizing(false)
		_portrait_views.hide()
		_motion_strip.hide()
		_landscape_views.show()
		_motion_panel.show()
		_hint.show()



# --- Sizing --------------------------------------------------------------

func _apply_control_sizing(portrait: bool) -> void:
	# Bigger, easier touch targets in portrait; a steady 44 px baseline in
	# landscape. Re-read on every resize so rotating never leaves stale sizes.
	var min_h := 48.0 if portrait else 44.0
	for container in [_margin, _motion_strip, _portrait_views]:
		_size_children(container, min_h)


func _size_children(control: Control, min_h: float) -> void:
	for child in control.get_children():
		if child is Button and child.name != "Swatch":
			child.custom_minimum_size.y = min_h
		elif child is HSlider or child is ColorPickerButton or child is SpinBox:
			child.custom_minimum_size.y = min_h
		_size_children(child, min_h)


# --- Control helpers ----------------------------------------------------

func _section(title: String) -> void:
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_size_override("font_size", 16 if _is_portrait else 14)
	label.add_theme_color_override("font_color", SECTION_COLOR)
	_content.add_child(label)
	_content.add_child(HSeparator.new())


func _slider(title: String, min_value: float, max_value: float, step: float, prop: String, fmt: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var value_label := Label.new()
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.custom_minimum_size = Vector2(66, 0)
	row.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size.y = 44
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = clampf(float(_params.get(prop)), min_value, max_value)
	slider.value_changed.connect(_on_slider.bind(prop, fmt, value_label))
	row.add_child(slider)

	_content.add_child(row)
	_sliders[prop] = slider
	_value_labels[prop] = value_label
	_value_formats[prop] = fmt
	value_label.text = _format_value(fmt, _params.get(prop))


func _color(title: String, prop: String, swatches: Array[Color]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(56, 44)
	picker.color = _params.get(prop)
	picker.color_changed.connect(_on_color.bind(prop))
	row.add_child(picker)
	_content.add_child(row)
	_pickers[prop] = picker

	var swatch_row := HBoxContainer.new()
	for swatch in swatches:
		var chip := Button.new()
		chip.name = "Swatch"
		chip.custom_minimum_size = Vector2(40, 40)
		chip.tooltip_text = "#%s" % swatch.to_html()
		chip.add_theme_stylebox_override("normal", _flat(swatch, 6))
		chip.add_theme_stylebox_override("hover", _flat(swatch.lightened(0.14), 6))
		chip.pressed.connect(_on_swatch.bind(prop, swatch))
		swatch_row.add_child(chip)
	_content.add_child(swatch_row)


func _wardrobe_row(title: String, prop: String, catalog: Dictionary) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 57
	row.add_child(label)
	var values: Array[String] = []
	values.assign(catalog.keys())
	var option := OptionButton.new()
	option.name = prop.capitalize() + "Style"
	option.fit_to_longest_item = false
	option.clip_text = true
	option.custom_minimum_size.y = 44
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in values:
		option.add_item(catalog[id])
	option.select(values.find(_params.get(prop)))
	option.item_selected.connect(_on_option.bind(prop, values))
	var prev := _button("<", _cycle.bind(prop, -1))
	var next := _button(">", _cycle.bind(prop, 1))
	for button in [prev, next]:
		button.custom_minimum_size = Vector2(38, 44)
		button.add_theme_stylebox_override("normal", _flat(Color("223550"), 6))
		button.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 6))
	prev.tooltip_text = "Previous " + title.to_lower()
	next.tooltip_text = "Next " + title.to_lower()
	row.add_child(prev)
	row.add_child(option)
	row.add_child(next)
	_content.add_child(row)
	_options[prop] = {"button": option, "values": values}


func _cycle(prop: String, direction: int) -> void:
	var option: OptionButton = _options[prop].button
	var index := posmod(option.selected + direction, option.item_count)
	option.select(index)
	_on_option(index, prop, _options[prop].values)


func _option(title: String, prop: String, labels: Array[String], values: Array[String]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var option := OptionButton.new()
	option.custom_minimum_size.y = 44
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in labels.size():
		option.add_item(labels[i], i)
	var index := values.find(_params.get(prop))
	if index < 0:
		index = 0
	option.select(index)
	option.item_selected.connect(_on_option.bind(prop, values))
	row.add_child(option)
	_content.add_child(row)
	_options[prop] = {"button": option, "labels": labels, "values": values}


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callable)
	button.custom_minimum_size.y = 48 if _is_portrait else 44
	return button


func _flat(color: Color, radius: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	return box


# --- Callbacks ----------------------------------------------------------

func _on_slider(value: float, prop: String, fmt: String, value_label: Label) -> void:
	if _suspend:
		return
	_params.set(prop, value)
	value_label.text = _format_value(fmt, value)
	_apply()


func _on_color(color: Color, prop: String) -> void:
	if _suspend:
		return
	_params.set(prop, color)
	_apply()


func _on_swatch(prop: String, color: Color) -> void:
	_suspend = true
	_params.set(prop, color)
	_pickers[prop].color = color
	_suspend = false
	_apply()


func _on_option(index: int, prop: String, values: Array[String]) -> void:
	if _suspend or index < 0 or index >= values.size():
		return
	_params.set(prop, values[index])
	_apply()


func _format_value(fmt: String, value: float) -> String:
	return fmt % (value * 100.0 if fmt.ends_with("%%") else value)


func _refresh_labels() -> void:
	for prop in _value_labels:
		var label := _value_labels[prop] as Label
		if label == null:
			continue
		var fmt: String = _value_formats.get(prop, "%.2f")
		label.text = _format_value(fmt, _params.get(prop))


func _apply() -> void:
	if _character != null:
		_character.set_params(_params)
	emit_signal("params_changed", _params.duplicate())


# --- Actions ------------------------------------------------------------

func _reset() -> void:
	set_params(CharacterParams.new())
	_status_label.text = "Reset to defaults"


func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fresh := CharacterParams.new()
	fresh.height = rng.randf_range(1.55, 1.95)
	fresh.build = rng.randf_range(0.25, 0.85)
	fresh.head_size = rng.randf_range(0.9, 1.12)
	fresh.skin = Palettes.SKIN[rng.randi_range(0, Palettes.SKIN.size() - 1)]
	fresh.hair_style = Palettes.HAIR_STYLES[rng.randi_range(0, Palettes.HAIR_STYLES.size() - 1)]
	fresh.hair_color = Palettes.HAIR[rng.randi_range(0, Palettes.HAIR.size() - 1)]
	for prop in CharacterParams.FACE_STYLES:
		fresh.set(prop, CharacterParams.FACE_STYLES[prop].keys().pick_random())
	for prop in CharacterParams.FACE_RANGES:
		var limits: Vector2 = CharacterParams.FACE_RANGES[prop]
		var step := 1.0 if prop.ends_with("_tilt") else 0.01
		fresh.set(prop, snappedf(lerpf(limits.x, limits.y, rng.randf_range(0.18, 0.82)), step))
	fresh.eye_color = Palettes.EYES[rng.randi_range(0, Palettes.EYES.size() - 1)]
	var outfit: Array = Palettes.OUTFIT_PAIRS[rng.randi_range(0, Palettes.OUTFIT_PAIRS.size() - 1)]
	fresh.top_color = outfit[0]
	fresh.bottom_color = outfit[1]
	fresh.sleeve_length = rng.randf_range(0.15, 1.0)
	fresh.bottom_length = rng.randf_range(0.55, 1.0)
	fresh.accessory = "glasses" if rng.randf() < 0.22 else "none"
	fresh.hat = Wardrobe.HATS.keys().pick_random()
	fresh.outfit = Wardrobe.OUTFITS.keys().pick_random()
	fresh.cape = Wardrobe.CAPES.keys().pick_random() if rng.randf() < 0.56 else "none"
	fresh.hat_color = fresh.top_color if rng.randf() < 0.5 else DYES.pick_random()
	fresh.cape_color = DYES.pick_random()
	fresh.footwear = Wardrobe.FOOTWEAR.keys().pick_random()
	fresh.gloves = Wardrobe.GLOVES.keys().pick_random() if rng.randf() < 0.65 else "none"
	fresh.facial_hair = Wardrobe.FACIAL_HAIR.keys().pick_random() if rng.randf() < 0.35 else "none"
	fresh.shoe_color = LEATHERS.pick_random()
	fresh.glove_color = fresh.shoe_color if rng.randf() < 0.7 else fresh.top_color
	fresh.beard_color = fresh.hair_color
	set_params(fresh)
	_status_label.text = "Randomized"


func _save_preset() -> void:
	var index := _slot_index()
	var slot := PresetStore.SLOTS[index]
	if PresetStore.save(slot, _params):
		_status_label.text = "Saved to slot %s" % slot
	else:
		_status_label.text = "Could not save preset"


func _load_preset() -> void:
	var index := _slot_index()
	var slot := PresetStore.SLOTS[index]
	var loaded: CharacterParams = PresetStore.load(slot)
	if loaded == null:
		_status_label.text = "Slot %s is empty" % slot
		return
	set_params(loaded)
	_status_label.text = "Loaded slot %s" % slot


func _slot_index() -> int:
	var selected := _slot_button.selected
	if selected < 0 or selected >= _slot_button.item_count:
		return 0
	return _slot_button.get_item_id(selected)


func _export_scene() -> void:
	if _character == null:
		return
	# Save the generated rig and clips without the script that builds them again.
	var avatar := _character.export_copy()
	for child in avatar.find_children("*", "", true, false):
		child.owner = avatar
	var packed := PackedScene.new()
	var error := packed.pack(avatar)
	avatar.free()
	var path := "user://character_%d.tscn" % Time.get_ticks_msec()
	if error == OK:
		error = ResourceSaver.save(packed, path)
	if error == OK:
		_status_label.text = "Exported %s" % path.get_file()
	else:
		_status_label.text = "Export failed (error %d)" % error
