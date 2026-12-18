class_name CreatorUI
extends Control
## The creator panel: every control writes into a CharacterParams instance
## which is forwarded to the Character node.
##
## Layout (modelled on the creature studio): a polished side panel in
## landscape or a bottom sheet in portrait, with a compact title bar, a
## quick action row, a nav grid of tabs and one scrollable page per tab.

signal params_changed(params: CharacterParams)
signal reset_view_requested()
signal face_view_requested()
signal hands_view_requested()
signal feet_view_requested()
signal view_changed()

const Wardrobe = preload("res://scripts/wardrobe_catalog.gd")
const SpriteDialog = preload("res://scripts/sprite_dialog.gd")
const DYES: Array[Color] = [Color("ad2149"), Color("da6b29"), Color("dbac45"), Color("237658"),
	Color("16888d"), Color("334d8f"), Color("6640a7"), Color("232339")]
const LEATHERS: Array[Color] = [Color("202039"), Color("563228"), Color("a65b2f"), Color("ebdcca"),
	Color("ad2149"), Color("237658"), Color("334d8f"), Color("6640a7")]
const SECTION_COLOR := Color("70d6cd")
const TEXT_COLOR := Color(0.84, 0.87, 0.93)
const MUTED_COLOR := Color(0.6, 0.64, 0.73)
const PRIMARY_COLOR := Color("14757c")
const PRIMARY_HOVER := Color("16888d")
const PRIMARY_PRESSED := Color("106068")
const PAGE_ORDER := ["Wardrobe", "Body", "Motion", "Face", "Presets"]
# Panel size contract — read by the camera to keep the character clear of the
# chrome. Keep in sync with _apply_layout.
const SHEET_HEIGHT_FRAC := 0.66
const PANEL_WIDTH_FRAC := 0.48
const PANEL_WIDTH_MAX := 460.0
const PREVIEWS := ["idle", "walk", "jump", "crouch", "wave", "fight_idle"] + Character.Motion.STRIKES + [""]
const SHORTCUTS := [KEY_1, KEY_3, KEY_4, KEY_5, KEY_2, KEY_F, KEY_J, KEY_K, KEY_L, KEY_U,
	KEY_Z, KEY_X, KEY_C, KEY_0]

# Menu-item scale: every menu control is built at this fraction of its
# original size. Geometry (panel, sheet, camera, separations, columns)
# is intentionally left untouched.
const MENU_SCALE := 0.65


func _menu_size(value: float) -> float:
	return value * MENU_SCALE


func _menu_font(value: int) -> int:
	return maxi(1, int(roundf(value * MENU_SCALE)))


var _motion_buttons: Dictionary = {}
var _character: Character = null
var _params := CharacterParams.new()
var _panel: PanelContainer
var _header_title: Label
var _header_bar: VBoxContainer
var _tools: GridContainer
var _tools_scroll: ScrollContainer
var _tools_button: Button
var _header_actions: Array[Button] = []
var _preview_button: Button
var _pages: Dictionary = {}
var _tabs: Dictionary = {}
var _page_stack: VBoxContainer
var _nav: GridContainer
var _hint: Label
var _landscape_views: HBoxContainer
var _portrait_views: HBoxContainer
var _is_portrait := false
var _manual_layout := false
var _force_portrait := false
var _preview_active := false
var _suspend := false
var _value_labels := {}
var _wardrobe_grid: GridContainer = null
var _wardrobe_grid_portrait := false
var _value_formats := {}
var _swatch_rows: Array = []
var _tab_buttons: Array[Button] = []
var _swatch_chips: Array[Button] = []
var _sliders := {}
var _pickers := {}
var _options := {}
var _status_label: Label
var _slot_button: OptionButton
var _sprite_dialog: SpriteDialog
var _page_buttons: ButtonGroup = ButtonGroup.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_portrait = _viewport_portrait()
	_build()
	_wardrobe_grid_portrait = _is_portrait
	# Let the sheet's children keep working (press/drag) while unhandled
	# events bubble to the ScrollContainer, so touch-drag scrolls the pages.
	for scroll in _page_stack.get_children():
		_set_content_pass(scroll)
	reset_view_requested.connect(_return_to_wardrobe)
	get_viewport().size_changed.connect(_on_viewport_changed)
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


# --- Build -----------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_child(shell)
	_build_header(shell)
	_build_nav_and_pages(shell)
	shell.add_child(_tools_scroll)
	_build_body()
	_build_footer(shell)
	_preview_button = Button.new()
	_preview_button.text = "Return to studio"
	_preview_button.position = Vector2(16, 16)
	_style_control(_preview_button, 56.0, 20)
	_preview_button.visible = false
	_preview_button.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_preview_button)
	_preview_button.pressed.connect(_toggle_preview)


func _build_body() -> void:
	_build_wardrobe_page(_pages["Wardrobe"])
	_build_body_page(_pages["Body"])
	_build_motion_page(_pages["Motion"])
	_build_face_page(_pages["Face"])
	_build_presets_page(_pages["Presets"])


func _build_header(shell: VBoxContainer) -> void:
	_header_bar = VBoxContainer.new()
	shell.add_child(_header_bar)
	var title_row := HBoxContainer.new()
	_header_bar.add_child(title_row)
	_header_title = Label.new()
	_header_title.text = "Character Studio"
	_header_title.add_theme_font_size_override("font_size", _menu_font(19))
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_header_title)
	_tools_button = _button("Tools", _toggle_tools)
	title_row.add_child(_tools_button)
	_tools = GridContainer.new()
	_tools.columns = 4
	_tools_scroll = ScrollContainer.new()
	_tools_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tools_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools_scroll.add_child(_tools)
	_tools_scroll.hide()
	for title in ["Randomize", "Reset", "Layout", "Preview"]:
		var action := Button.new()
		action.text = title
		_style_control(action, 42.0, 15)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_header_actions.append(action)
		_tools.add_child(action)
		match title:
			"Randomize": action.pressed.connect(_randomize)
			"Reset": action.pressed.connect(_reset)
			"Layout": action.pressed.connect(_toggle_layout)
			"Preview": action.pressed.connect(_toggle_preview)

func _build_nav_and_pages(shell: VBoxContainer) -> void:
	_nav = GridContainer.new()
	_nav.columns = 3
	_nav.add_theme_constant_override("h_separation", 6)
	_nav.add_theme_constant_override("v_separation", 6)
	shell.add_child(_nav)

	_page_stack = VBoxContainer.new()
	_page_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(_page_stack)
	for title in PAGE_ORDER:
		var tab := Button.new()
		tab.name = "Tab"
		tab.text = title
		tab.toggle_mode = true
		tab.button_group = _page_buttons
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_control(tab, 44.0, 15)
		_nav.add_child(tab)
		tab.pressed.connect(_show_page.bind(title))
		_tabs[title] = tab
		_tab_buttons.append(tab)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		scroll.scroll_horizontal_by_default = false
		scroll.scroll_deadzone = 40
		_page_stack.add_child(scroll)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 12)
		scroll.add_child(content)
		_pages[title] = content
		scroll.visible = title == "Wardrobe"
		tab.set_pressed_no_signal(title == "Wardrobe")


func _build_footer(shell: VBoxContainer) -> void:
	_hint = Label.new()
	_hint.text = "Drag to orbit  /  Scroll to zoom"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.anchor_top = 0.945
	_hint.add_theme_font_size_override("font_size", _menu_font(14))
	_hint.add_theme_color_override("font_color", TEXT_COLOR)
	add_child(_hint)

	_landscape_views = _build_views_row()
	_landscape_views.anchor_left = 0.67
	_landscape_views.anchor_right = 0.98
	_landscape_views.anchor_top = 0.93
	_landscape_views.anchor_bottom = 0.98
	add_child(_landscape_views)

	# Portrait: pinned to the bottom of the bottom sheet, in-flow.
	_portrait_views = _build_views_row()
	_portrait_views.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_views.mouse_filter = Control.MOUSE_FILTER_STOP
	shell.add_child(_portrait_views)
	_portrait_views.hide()


func _build_views_row() -> HBoxContainer:
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 8)
	views.add_child(_button("Face", _edit_face))
	views.add_child(_button("Hands", _inspect_hands))
	views.add_child(_button("Feet", feet_view_requested.emit))
	views.add_child(_button("Full body", _on_done))
	for button in views.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return views


# --- Pages ------------------------------------------------------------------

func _build_wardrobe_page(box: VBoxContainer) -> void:
	_section(box, "Wardrobe")
	var grid := _new_selector_grid()
	_wardrobe_grid = grid
	box.add_child(grid)
	_wardrobe_selectors(grid, true)
	_build_outfit_section(box)


func _rebuild_wardrobe_selectors(portrait: bool) -> void:
	if _wardrobe_grid == null:
		return
	var page := _wardrobe_grid.get_parent()
	for prop in ["hat", "outfit", "cape", "footwear", "gloves", "facial_hair", "accessory"]:
		_options.erase(prop)
	var grid := _wardrobe_grid
	_wardrobe_grid = _new_selector_grid()
	page.remove_child(grid)
	grid.queue_free()
	page.add_child(_wardrobe_grid)
	page.move_child(_wardrobe_grid, 2)
	_wardrobe_selectors(_wardrobe_grid, portrait)
	_set_content_pass(page.get_parent())


func _new_selector_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


func _wardrobe_selectors(grid: GridContainer, portrait: bool) -> void:
	grid.columns = 1
	if portrait:
		_wardrobe_cell(grid, "Hat", "hat", Wardrobe.HATS)
		_wardrobe_cell(grid, "Outfit", "outfit", Wardrobe.OUTFITS)
		_wardrobe_cell(grid, "Cape", "cape", Wardrobe.CAPES)
		_wardrobe_cell(grid, "Shoes", "footwear", Wardrobe.FOOTWEAR)
		_wardrobe_cell(grid, "Gloves", "gloves", Wardrobe.GLOVES)
		_wardrobe_cell(grid, "Beard", "facial_hair", Wardrobe.FACIAL_HAIR)
		_eyewear_cell(grid)
	else:
		_wardrobe_row(grid, "Hat", "hat", Wardrobe.HATS)
		_wardrobe_row(grid, "Outfit", "outfit", Wardrobe.OUTFITS)
		_wardrobe_row(grid, "Cape", "cape", Wardrobe.CAPES)
		_wardrobe_row(grid, "Shoes", "footwear", Wardrobe.FOOTWEAR)
		_wardrobe_row(grid, "Gloves", "gloves", Wardrobe.GLOVES)
		_wardrobe_row(grid, "Beard", "facial_hair", Wardrobe.FACIAL_HAIR)
		_option(grid, "Eyewear", "accessory", ["None", "Glasses"], ["none", "glasses"])


func _wardrobe_cell(box: GridContainer, title: String, prop: String, catalog: Dictionary) -> void:
	var values: Array[String] = []
	values.assign(catalog.keys())
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 5)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_cell_head(cell, title, prop)
	var option := _option_button(prop, values)
	for id in values:
		option.add_item(catalog[id])
	var index := values.find(_params.get(prop))
	if index >= 0:
		option.select(index)
	cell.add_child(option)
	box.add_child(cell)
	_options[prop] = {"button": option, "values": values}


func _eyewear_cell(box: GridContainer) -> void:
	var values: Array[String] = ["none", "glasses"]
	var labels: Array[String] = ["None", "Glasses"]
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 5)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_cell_head(cell, "Eyewear", "accessory")
	var option := _option_button("accessory", values)
	for i in labels.size():
		option.add_item(labels[i], i)
	var index := values.find(_params.get("accessory"))
	if index >= 0:
		option.select(index)
	cell.add_child(option)
	box.add_child(cell)
	_options["accessory"] = {"button": option, "values": values}


func _build_cell_head(cell: VBoxContainer, title: String, prop: String) -> void:
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 4)
	var label := Label.new()
	label.text = title
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _menu_font(16))
	label.add_theme_color_override("font_color", TEXT_COLOR)
	head.add_child(label)
	var prev := _mini_button("<", _cycle.bind(prop, -1))
	var next := _mini_button(">", _cycle.bind(prop, 1))
	prev.tooltip_text = "Previous " + title.to_lower()
	next.tooltip_text = "Next " + title.to_lower()
	head.add_child(prev)
	head.add_child(next)
	cell.add_child(head)


func _mini_button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(_menu_size(44), _menu_size(44))
	button.pressed.connect(callable)
	button.add_theme_stylebox_override("normal", _flat(Color("223550"), 6))
	button.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 6))
	return button


func _option_button(prop: String, values: Array[String]) -> OptionButton:
	var option := OptionButton.new()
	option.name = prop.capitalize() + "Style"
	option.fit_to_longest_item = false
	option.clip_text = true
	_style_control(option, 46, 18)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.item_selected.connect(_on_option.bind(prop, values))
	return option


func _build_body_page(box: VBoxContainer) -> void:
	_section(box, "Body")
	_slider(box, "Height", 1.45, 2.05, 0.01, "height", "%.2f m")
	_slider(box, "Build", 0.0, 1.0, 0.01, "build", "%.0f%%")
	_slider(box, "Head size", 0.82, 1.18, 0.01, "head_size", "%.2f×")
	_section(box, "Skin")
	_color(box, "Skin tone", "skin", Palettes.SKIN)
	_section(box, "Hair")
	_option(box, "Style", "hair_style", ["Bald", "Short", "Bob", "Long", "Ponytail", "Curly"],
		["bald", "short", "bob", "long", "ponytail", "curly"])
	_color(box, "Color", "hair_color", Palettes.HAIR)


func _build_motion_page(box: VBoxContainer) -> void:
	_section(box, "Motion")
	for i in PREVIEWS.size():
		var clip: String = PREVIEWS[i]
		if clip == "fight_idle":
			var heading := Label.new()
			heading.text = "FIGHT"
			heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
			heading.add_theme_font_size_override("font_size", _menu_font(13 if _is_portrait else 14))
			heading.add_theme_color_override("font_color", SECTION_COLOR)
			heading.custom_minimum_size.y = _menu_size(30)
			box.add_child(heading)
		var caption := "Stop" if clip.is_empty() else clip.capitalize()
		var button := _button(caption, _preview.bind(clip))
		button.name = caption
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var color := PRIMARY_COLOR if "pressed" in state else Color("132239")
			if "hover" in state:
				color = color.lightened(0.08)
			var box_style := _flat(color, 9)
			box_style.content_margin_left = 15
			button.add_theme_stylebox_override(state, box_style)
		var key := Label.new()
		key.text = OS.get_keycode_string(SHORTCUTS[i])
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_font_size_override("font_size", _menu_font(14))
		key.add_theme_color_override("font_color", TEXT_COLOR)
		button.add_child(key)
		key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		key.position.x -= 16
		box.add_child(button)
		_motion_buttons[clip] = button


func _build_face_page(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(_button("Done", _on_done))
	row.add_child(_button("Reset face", _reset_face))
	for item in row.get_children():
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section(box, "Face shape")
	_wardrobe_row(box, "Shape", "face_shape", CharacterParams.FACE_SHAPES)
	_face_slider(box, "Jaw width", "jaw_width")
	_face_slider(box, "Chin length", "chin_length")
	_section(box, "Eyes")
	_wardrobe_row(box, "Shape", "eye_shape", CharacterParams.EYE_SHAPES)
	_face_slider(box, "Size", "eye_size")
	_face_slider(box, "Spacing", "eye_spacing")
	_face_slider(box, "Tilt", "eye_tilt")
	_color(box, "Eye colour", "eye_color", Palettes.EYES)
	_section(box, "Mouth")
	_wardrobe_row(box, "Style", "mouth_style", CharacterParams.MOUTHS)
	_face_slider(box, "Width", "mouth_width")
	_face_slider(box, "Height", "mouth_height")
	_section(box, "Eyebrows")
	_wardrobe_row(box, "Style", "brow_style", CharacterParams.BROWS)
	_face_slider(box, "Height", "brow_height")
	_face_slider(box, "Thickness", "brow_thickness")
	_face_slider(box, "Tilt", "brow_tilt")


func _build_presets_page(box: VBoxContainer) -> void:
	_section(box, "Presets")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_slot_button = OptionButton.new()
	_slot_button.add_item("A", 0)
	_slot_button.add_item("B", 1)
	_slot_button.add_item("C", 2)
	_style_control(_slot_button, 48, 16)
	_slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_slot_button)
	row.add_child(_button("Save", _save_preset))
	row.add_child(_button("Load", _load_preset))
	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", MUTED_COLOR)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)
	box.add_child(_button("Export character (.tscn)", _export_scene))
	box.add_child(_button("Export 2D sprites…", _open_sprites))


func _build_outfit_section(box: VBoxContainer) -> void:
	_section(box, "Colours & fit")
	_color(box, "Fabric", "top_color", Palettes.TOPS)
	_color(box, "Contrast", "bottom_color", Palettes.BOTTOMS)
	_color(box, "Hat", "hat_color", DYES)
	_color(box, "Cape", "cape_color", DYES)
	_color(box, "Shoes", "shoe_color", LEATHERS)
	_color(box, "Gloves", "glove_color", LEATHERS)
	_color(box, "Beard", "beard_color", Palettes.HAIR)
	_slider(box, "Sleeve length", 0.0, 1.0, 0.01, "sleeve_length", "%.0f%%")
	_slider(box, "Hem length", 0.0, 1.0, 0.01, "bottom_length", "%.0f%%")


# --- Motion ------------------------------------------------------------------

func _show_animation(clip: String) -> void:
	for key in _motion_buttons:
		var button: Button = _motion_buttons[key]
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


# --- Views --------------------------------------------------------------------

func _edit_face() -> void:
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	_show_page("Face")
	face_view_requested.emit()


func _inspect_hands() -> void:
	# Raised or swinging hands can be outside the close-up frame.
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	hands_view_requested.emit()


func _on_done() -> void:
	reset_view_requested.emit()


func _return_to_wardrobe() -> void:
	_show_page("Wardrobe")


func _reset_face() -> void:
	_params.copy_face(CharacterParams.new())
	set_params(_params)


func _show_page(title: String) -> void:
	_close_tools()
	for name in _pages:
		var content: VBoxContainer = _pages[name]
		content.get_parent().visible = name == title
	for name in _tabs:
		var tab: Button = _tabs[name]
		tab.set_pressed_no_signal(name == title)


# --- Actions ------------------------------------------------------------------

func _open_sprites() -> void:
	if _sprite_dialog == null:
		_sprite_dialog = SpriteDialog.new()
		_sprite_dialog.visible = false
		_sprite_dialog.character = _character
		add_child(_sprite_dialog)
	_sprite_dialog.popup_centered()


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


# --- Layout --------------------------------------------------------------------

func _on_viewport_changed() -> void:
	_manual_layout = false
	if _manual_layout:
		_apply_layout(_force_portrait)
		return
	_apply_layout(_viewport_portrait())


func _apply_layout(portrait: bool) -> void:
	if portrait != _wardrobe_grid_portrait:
		_rebuild_wardrobe_selectors(portrait)
		_wardrobe_grid_portrait = portrait
	_is_portrait = portrait
	_panel.set_meta("portrait_layout", portrait)
	if portrait:
		# Bottom-sheet drawer: the avatar lives in the visible area above.
		_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_panel.offset_left = 6
		_panel.offset_right = -6
		_panel.offset_bottom = -6
		var sheet_height := roundf(get_viewport().get_visible_rect().size.y * SHEET_HEIGHT_FRAC)
		_panel.offset_top = -sheet_height
	else:
		# Standard side-docked panel.
		_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		_panel.offset_left = 12
		_panel.offset_top = 12
		_panel.offset_bottom = -12
		_panel.offset_right = minf(get_viewport().get_visible_rect().size.x * PANEL_WIDTH_FRAC, PANEL_WIDTH_MAX)
	var vp_size := get_viewport().get_visible_rect().size
	var panel_width := vp_size.x - 12.0 if portrait else minf(vp_size.x * PANEL_WIDTH_FRAC, PANEL_WIDTH_MAX) - 12.0
	var compact := panel_width < 400.0 or vp_size.y < 520.0
	_header_title.visible = true
	_header_title.text = "Studio" if compact else "Character Studio"
	_tools.columns = 2 if compact else 4
	for i in _header_actions.size():
		var action := _header_actions[i]
		action.text = ["Random", "Reset", "Layout", "Preview"][i]
		if i == 2:
			action.disabled = vp_size.y < 520.0
		action.custom_minimum_size = Vector2(0, _menu_size(44))
		action.add_theme_font_size_override("font_size", _menu_font(20 if portrait else 16))
	_nav.columns = 3 if portrait or panel_width < 450.0 else 5
	for tab in _tab_buttons:
		tab.custom_minimum_size = Vector2(0, _menu_size(44))
		tab.add_theme_font_size_override("font_size", _menu_font(20 if portrait else 16))
	for swatch_row in _swatch_rows:
		swatch_row.columns = 4 if portrait else (5 if compact else 8)
	for chip in _swatch_chips:
		chip.custom_minimum_size = Vector2(0, _menu_size(44))
	for title in _pages:
		var content: VBoxContainer = _pages[title]
		var scroll := content.get_parent() as ScrollContainer
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.scroll_deadzone = 12
		var bar := scroll.get_v_scroll_bar()
		bar.custom_minimum_size.x = 10
	_apply_control_sizing(portrait)
	_landscape_views.hide()
	_portrait_views.visible = not _preview_active
	_hint.hide()
	for i in _portrait_views.get_child_count():
		var view_btn := _portrait_views.get_child(i) as Button
		view_btn.text = ["Face", "Hands", "Feet", "Full"][i]
		view_btn.add_theme_font_size_override("font_size", _menu_font(18 if portrait else 15))
		view_btn.clip_text = true
		view_btn.custom_minimum_size.x = _menu_size(44)
	view_changed.emit()


func _toggle_tools() -> void:
	_tools_scroll.visible = not _tools_scroll.visible
	_page_stack.visible = not _tools_scroll.visible
	_tools_button.text = "Close" if _tools_scroll.visible else "Tools"


func _close_tools() -> void:
	_tools_scroll.hide()
	_page_stack.show()
	_tools_button.text = "Tools"


func _apply_control_sizing(portrait: bool) -> void:
	# Bigger, easier touch targets in portrait; a steady baseline in
	# landscape. Re-read on every resize so rotating never leaves stale sizes.
	var min_h := _menu_size(56.0 if portrait else 44.0)
	_size_children(_panel, min_h, portrait)
	_size_children(_landscape_views, min_h, portrait)
	_size_children(_portrait_views, min_h, portrait)


func _size_children(control: Control, min_h: float, portrait: bool) -> void:
	for child in control.get_children():
		if not child is Control:
			continue
		if child is Label or child is Button or child is LineEdit or child is SpinBox:
			if not child.has_meta("original_font_size"):
				child.set_meta("original_font_size", child.get_theme_font_size("font_size"))
			var original := int(child.get_meta("original_font_size"))
			child.add_theme_font_size_override("font_size", maxi(original, _menu_font(20)) if portrait else original)
		if child is Button or child is HSlider or child is SpinBox:
			child.custom_minimum_size.y = min_h
		if child is OptionButton:
			var popup: PopupMenu = child.get_popup()
			popup.add_theme_font_size_override("font_size", _menu_font(21 if portrait else 16))
			popup.add_theme_constant_override("v_separation", 12 if portrait else 4)
		_size_children(child, min_h, portrait)


func _set_content_pass(control: Control) -> void:
	for child in control.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_PASS
			_set_content_pass(child)


func _viewport_portrait() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x


func _toggle_layout() -> void:
	_close_tools()
	if get_viewport().get_visible_rect().size.y < 520.0:
		return
	_manual_layout = true
	_force_portrait = not _is_portrait
	_apply_layout(_force_portrait)
	emit_signal("view_changed")


func _toggle_preview() -> void:
	_close_tools()
	_preview_active = not _preview_active
	var hidden := _preview_active
	_panel.visible = not hidden
	_landscape_views.hide()
	_portrait_views.visible = not hidden
	_hint.hide()
	_preview_button.visible = hidden
	emit_signal("view_changed")


# --- Styles -----------------------------------------------------------------

func _panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("141c2b")
	box.border_color = Color("384c6c")
	box.border_width_left = 1
	box.border_width_top = 2
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = 16
	box.corner_radius_top_right = 16
	box.corner_radius_bottom_left = 12
	box.corner_radius_bottom_right = 12
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box


func _flat(color: Color, radius: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	return box


func _style_control(c: Control, min_h: float, font_sz: int = 18) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, _menu_size(min_h))
	if font_sz > 0:
		c.add_theme_font_size_override("font_size", _menu_font(font_sz))


func _section(box: VBoxContainer, title: String) -> void:
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_size_override("font_size", _menu_font(16 if _is_portrait else 14))
	label.add_theme_color_override("font_color", SECTION_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	box.add_child(HSeparator.new())


func _slider(box: VBoxContainer, title: String, min_value: float, max_value: float, step: float, prop: String, fmt: String) -> void:
	var group := VBoxContainer.new()
	var row := HBoxContainer.new()
	group.add_child(row)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value_label := Label.new()
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.custom_minimum_size = Vector2(_menu_size(66), 0)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size.y = _menu_size(52)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = clampf(float(_params.get(prop)), min_value, max_value)
	slider.value_changed.connect(_on_slider.bind(prop, fmt, value_label))
	group.add_child(slider)
	box.add_child(group)
	_sliders[prop] = slider
	_value_labels[prop] = value_label
	_value_formats[prop] = fmt
	value_label.text = _format_value(fmt, _params.get(prop))


func _color(box: VBoxContainer, title: String, prop: String, swatches: Array[Color]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(_menu_size(96), 0)
	row.add_child(label)
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(_menu_size(56), _menu_size(44))
	picker.color = _params.get(prop)
	picker.color_changed.connect(_on_color.bind(prop))
	row.add_child(picker)
	box.add_child(row)
	_pickers[prop] = picker
	# Wrap in a grid so narrow portrait sheets never push past their width.
	var swatch_row := GridContainer.new()
	swatch_row.columns = 8
	swatch_row.add_theme_constant_override("h_separation", 8)
	swatch_row.add_theme_constant_override("v_separation", 8)
	swatch_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for swatch in swatches:
		var chip := Button.new()
		chip.name = "Swatch"
		chip.custom_minimum_size = Vector2(0, _menu_size(40))
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.tooltip_text = "#%s" % swatch.to_html()
		chip.add_theme_stylebox_override("normal", _flat(swatch, 6))
		chip.add_theme_stylebox_override("hover", _flat(swatch.lightened(0.14), 6))
		chip.pressed.connect(_on_swatch.bind(prop, swatch))
		swatch_row.add_child(chip)
		_swatch_chips.append(chip)
	box.add_child(swatch_row)
	_swatch_rows.append(swatch_row)


func _wardrobe_row(box: Control, title: String, prop: String, catalog: Dictionary) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = _menu_size(57)
	row.add_child(label)
	var values: Array[String] = []
	values.assign(catalog.keys())
	var option := OptionButton.new()
	option.name = prop.capitalize() + "Style"
	option.fit_to_longest_item = false
	option.clip_text = true
	_style_control(option, 48, 16)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in values:
		option.add_item(catalog[id])
	option.select(values.find(_params.get(prop)))
	option.item_selected.connect(_on_option.bind(prop, values))
	var prev := _button("<", _cycle.bind(prop, -1))
	var next := _button(">", _cycle.bind(prop, 1))
	for button in [prev, next]:
		button.custom_minimum_size = Vector2(_menu_size(40), _menu_size(48)) if _is_portrait else Vector2(_menu_size(38), _menu_size(44))
		button.add_theme_stylebox_override("normal", _flat(Color("223550"), 6))
		button.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 6))
	prev.tooltip_text = "Previous " + title.to_lower()
	next.tooltip_text = "Next " + title.to_lower()
	row.add_child(prev)
	row.add_child(option)
	row.add_child(next)
	box.add_child(row)
	_options[prop] = {"button": option, "values": values}


func _cycle(prop: String, direction: int) -> void:
	var option: OptionButton = _options[prop].button
	var index := posmod(option.selected + direction, option.item_count)
	option.select(index)
	_on_option(index, prop, _options[prop].values)


func _option(box: Control, title: String, prop: String, labels: Array[String], values: Array[String]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(_menu_size(96), 0)
	row.add_child(label)
	var option := OptionButton.new()
	option.fit_to_longest_item = false
	option.clip_text = true
	_style_control(option, 48, 16)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in labels.size():
		option.add_item(labels[i], i)
	var index := values.find(_params.get(prop))
	if index < 0:
		index = 0
	option.select(index)
	option.item_selected.connect(_on_option.bind(prop, values))
	row.add_child(option)
	box.add_child(row)
	_options[prop] = {"button": option, "labels": labels, "values": values}


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", _menu_font(16))
	button.pressed.connect(callable)
	button.custom_minimum_size.y = _menu_size(48 if _is_portrait else 44)
	return button


func _face_slider(box: VBoxContainer, label: String, prop: String) -> void:
	var limits: Vector2 = CharacterParams.FACE_RANGES[prop]
	var tilt := prop.ends_with("_tilt")
	_slider(box, label, limits.x, limits.y, 1.0 if tilt else 0.01, prop, "%.0f°" if tilt else "%.0f%%")


# --- Callbacks --------------------------------------------------------------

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
