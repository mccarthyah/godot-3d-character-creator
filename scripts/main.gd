extends Node3D
## Scene bootstrap: environment, lights, stage and the two sub-systems
## (avatar + creator UI). Everything else lives in the individual scripts.

var _ui: CreatorUI
var _character: Character
var _camera: CameraController


func _ready() -> void:
	_configure_mobile_scale()
	_setup_environment()

	_character = $CharacterRoot
	_ui = $Overlay/UI
	_camera = $CameraRig
	_build_stage()

	_camera.set_ui_guard(_ui.get_panel())
	_camera.set_panel(_ui.get_panel())
	_ui.bind(_character)
	_ui.params_changed.connect(_camera.frame_avatar)
	_ui.reset_view_requested.connect(_camera.reset_view)
	_ui.face_view_requested.connect(_camera.face_view)
	_ui.hands_view_requested.connect(_camera.hands_view)
	_ui.feet_view_requested.connect(_camera.feet_view)
	_ui.view_changed.connect(_camera.update_now)
	_camera.update_now()

	var defaults := CharacterParams.new()
	_character.set_params(defaults)
	_ui.set_params(defaults)
	_character.animation_changed.connect(_camera.preview_motion)
	_character.play_animation("idle")


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 0
	env.ssao_enabled = true
	env.ssao_radius = 0.12
	env.ssao_intensity = 2.1
	env.ssao_light_affect = 0.34
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3e3f9")
	env.ambient_light_energy = 0.34
	env.ambient_light_sky_contribution = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var layer := CanvasLayer.new()
	layer.layer = -5
	add_child(layer)
	var backdrop := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.width = 1024
	gradient.height = 640
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.63, 0.42)
	gradient.fill_to = Vector2(1.23, 0.68)
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("506883"), Color("152138")])
	backdrop.texture = gradient
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_add_light("Key", Color("ffead4"), 1.1, Vector3(-4, 5, 4), true)
	_add_light("Fill", Color("c5e1ff"), 0.43, Vector3(4, 2, 4), false)
	_add_light("Rim", Color("ffe3be"), 1.9, Vector3(3, 4, -4), false)


func _add_light(label: String, color: Color, energy: float, source: Vector3, cast_shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.name = label
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = cast_shadows
	if cast_shadows:
		light.light_angular_distance = 8.0
		light.shadow_blur = 2.5
		light.directional_shadow_max_distance = 10.0
	light.position = source
	add_child(light)
	light.look_at(Vector3(0, 1, 0), Vector3.UP)


func _build_stage() -> void:
	var plinth := MeshInstance3D.new()
	plinth.mesh = MeshFactory.profile([
		Vector4(0.72, -0.074, 0.72, 0), Vector4(0.754, -0.068, 0.754, 0),
		Vector4(0.762, -0.054, 0.762, 0), Vector4(0.762, -0.019, 0.762, 0),
		Vector4(0.753, -0.006, 0.753, 0), Vector4(0.74, 0, 0.74, 0)
	], 96)
	plinth.material_override = MaterialFactory.cloth(Color("52667f"), 0.9)
	plinth.scale = Vector3(0.80, 1, 0.80)
	add_child(plinth)
	var rim := MeshInstance3D.new()
	rim.mesh = MeshFactory.torus(0.719, 0.725)
	rim.material_override = MaterialFactory.cloth(Color("94b4ce"), 0.6)
	rim.scale = plinth.scale
	add_child(rim)
	_ui.params_changed.connect(func(p: CharacterParams):
		var size := 0.42 * p.height
		plinth.scale = Vector3(size, 1, size)
		rim.scale = plinth.scale
	)
	var contact := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.37, 0.86)
	contact.mesh = plane
	contact.position = Vector3(0, 0.002, 0.05)
	var shade := StandardMaterial3D.new()
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.albedo_texture = ImageTexture.create_from_image(
		MeshFactory.radial_image(192, Color(0.025, 0.04, 0.11, 0.8), Color(0.025, 0.04, 0.11, 0)))
	contact.material_override = shade
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)


func _configure_mobile_scale() -> void:
	# Web canvas pixels can be 2–3 times larger than CSS touch coordinates.
	# Keep the interface in logical points instead of shrinking it on Retina.
	var factor := 1.0
	if OS.has_feature("web"):
		factor = float(JavaScriptBridge.eval("window.devicePixelRatio || 1"))
	elif OS.has_feature("ios"):
		factor = DisplayServer.screen_get_scale()
	if factor > 1.0:
		var window := get_tree().root
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_size = Vector2i.ZERO
		window.content_scale_factor = factor
