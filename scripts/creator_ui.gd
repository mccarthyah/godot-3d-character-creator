class_name CreatorUI
extends Control
## The creator panel: every control writes into a CharacterParams instance
## which is forwarded to the Character node.

signal params_changed(params: CharacterParams)
signal reset_view_requested()

const PANEL_RIGHT := 0.27
const SECTION_COLOR := Color(0.56, 0.64, 0.8)
const TEXT_COLOR := Color(0.84, 0.87, 0.93)
const MUTED_COLOR := Color(0.6, 0.64, 0.73)
const PRIMARY_COLOR := Color(0.3, 0.46, 0.78)
const PRIMARY_HOVER := Color(0.38, 0.56, 0.92)
const PRIMARY_PRESSED := Color(0.24, 0.36, 0.62)

var _character: Character = null
var _params := CharacterParams.new()
var _panel: PanelContainer
var _content: VBoxContainer
var _suspend := false
var _value_labels := {}
var _value_formats := {}
var _sliders := {}
var _pickers := {}
var _options := {}
var _status_label: Label
var _slot_button: OptionButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func bind(character: Character) -> void:
	_character = character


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
	_panel.anchor_left = 0.02
	_panel.anchor_top = 0.02
	_panel.anchor_right = PANEL_RIGHT
	_panel.anchor_bottom = 0.02
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var scroll := ScrollContainer.new()
	margin.add_child(scroll)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(_content)

	_build_header()
	_build_body_section()
	_build_skin_section()
	_build_hair_section()
	_build_face_section()
	_build_outfit_section()
	_build_preset_section()
	_build_footer()


func _build_header() -> void:
	var title := Label.new()
	title.text = "Character Creator"
	title.add_theme_font_size_override("font_size", 26)
	_content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Procedural avatar · all meshes generated at runtime"
	subtitle.add_theme_color_override("font_color", MUTED_COLOR)
	_content.add_child(subtitle)

	var row := HBoxContainer.new()
	var randomize := _button("Randomize look", Callable(self, "_randomize"))
	randomize.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	randomize.add_theme_stylebox_override("normal", _flat(PRIMARY_COLOR, 8))
	randomize.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 8))
	randomize.add_theme_stylebox_override("pressed", _flat(PRIMARY_PRESSED, 8))
	randomize.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(randomize)
	row.add_child(_button("Reset", Callable(self, "_reset")))
	_content.add_child(row)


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
	_section("Face")
	_color("Eye color", "eye_color", Palettes.EYES)
	_option("Accessories", "accessory", ["None", "Glasses", "Cap"],
			["none", "glasses", "cap"])


func _build_outfit_section() -> void:
	_section("Outfit")
	_color("Top", "top_color", Palettes.TOPS)
	_color("Bottom", "bottom_color", Palettes.BOTTOMS)
	_slider("Sleeve length", 0.0, 1.0, 0.01, "sleeve_length", "%.0f%%")
	_slider("Pants length", 0.0, 1.0, 0.01, "bottom_length", "%.0f%%")


func _build_preset_section() -> void:
	_section("Presets")
	var row := HBoxContainer.new()
	_slot_button = OptionButton.new()
	_slot_button.add_item("A", 0)
	_slot_button.add_item("B", 1)
	_slot_button.add_item("C", 2)
	_slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_slot_button)
	row.add_child(_button("Save", Callable(self, "_save_preset")))
	row.add_child(_button("Load", Callable(self, "_load_preset")))
	_content.add_child(row)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", MUTED_COLOR)
	_content.add_child(_status_label)


func _build_footer() -> void:
	var export_button := _button("Export character (.tscn)", Callable(self, "_export_scene"))
	export_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(export_button)

	var hint := Label.new()
	hint.text = "Drag to orbit · Scroll to zoom · Esc releases the mouse"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.3
	hint.anchor_right = 0.7
	hint.anchor_top = 0.96
	hint.anchor_bottom = 0.99
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", MUTED_COLOR)
	add_child(hint)

	var reset_view := Button.new()
	reset_view.text = "Reset view"
	reset_view.mouse_filter = Control.MOUSE_FILTER_STOP
	reset_view.anchor_left = 0.88
	reset_view.anchor_right = 0.98
	reset_view.anchor_top = 0.94
	reset_view.anchor_bottom = 0.98
	reset_view.pressed.connect(func() -> void: emit_signal("reset_view_requested"))
	add_child(reset_view)


# --- Control helpers ----------------------------------------------------

func _section(title: String) -> void:
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_size_override("font_size", 12)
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
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = clampf(float(_params.get(prop)), min_value, max_value)
	slider.value_changed.connect(_on_slider.bind(prop, fmt, value_label))
	row.add_child(slider)

	_content.add_child(row)
	_sliders[prop] = slider
	_value_labels[prop] = value_label
	_value_formats[prop] = fmt
	value_label.text = fmt % float(_params.get(prop))


func _color(title: String, prop: String, swatches: Array[Color]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(52, 32)
	picker.color = _params.get(prop)
	picker.color_changed.connect(_on_color.bind(prop))
	row.add_child(picker)
	_content.add_child(row)
	_pickers[prop] = picker

	var swatch_row := HBoxContainer.new()
	for swatch in swatches:
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(26, 26)
		chip.tooltip_text = "#%s" % swatch.to_html()
		chip.add_theme_stylebox_override("normal", _flat(swatch, 6))
		chip.add_theme_stylebox_override("hover", _flat(swatch.lightened(0.14), 6))
		chip.pressed.connect(_on_swatch.bind(prop, swatch))
		swatch_row.add_child(chip)
	_content.add_child(swatch_row)


func _option(title: String, prop: String, labels: Array[String], values: Array[String]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var option := OptionButton.new()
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
	value_label.text = fmt % value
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


func _refresh_labels() -> void:
	for prop in _value_labels:
		var label := _value_labels[prop] as Label
		if label == null:
			continue
		var fmt: String = _value_formats.get(prop, "%.2f")
		label.text = fmt % float(_params.get(prop))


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
	fresh.skin = Palettes.SKIN[rng.randi(Palettes.SKIN.size())]
	fresh.hair_style = Palettes.HAIR_STYLES[rng.randi(Palettes.HAIR_STYLES.size())]
	fresh.hair_color = Palettes.HAIR[rng.randi(Palettes.HAIR.size())]
	fresh.eye_color = Palettes.EYES[rng.randi(Palettes.EYES.size())]
	var outfit := Palettes.OUTFIT_PAIRS[rng.randi(Palettes.OUTFIT_PAIRS.size())]
	fresh.top_color = outfit[0]
	fresh.bottom_color = outfit[1]
	fresh.sleeve_length = rng.randf_range(0.15, 1.0)
	fresh.bottom_length = rng.randf_range(0.55, 1.0)
	var roll := rng.randf()
	if roll < 0.55:
		fresh.accessory = "none"
	elif roll < 0.85:
		fresh.accessory = "glasses"
	else:
		fresh.accessory = "cap"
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
	var packed := PackedScene.pack(_character)
	var path := "user://character_%d.tscn" % Time.get_ticks_msec()
	var error := ResourceSaver.save(packed, path)
	if error == OK:
		_status_label.text = "Exported %s" % path.get_file()
	else:
		_status_label.text = "Export failed (error %d)" % error
