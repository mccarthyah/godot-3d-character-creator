extends Node3D
## Scene bootstrap: environment, lights, stage and the two sub-systems
## (avatar + creator UI). Everything else lives in the individual scripts.

var _ui: CreatorUI
var _character: Character
var _camera: CameraController


func _ready() -> void:
	_setup_environment()
	_build_stage()

	_character = $CharacterRoot
	_ui = $UI
	_camera = $CameraRig

	_camera.set_ui_guard(_ui.get_panel())
	_ui.bind(_character)
	_ui.reset_view_requested.connect(_camera.reset_view)

	var defaults := CharacterParams.new()
	_character.set_params(defaults)
	_ui.set_params(defaults)


## Demo shortcuts for the built-in clips: 1 idle, 2 wave, 0 stop.
func _unhandled_input(event: InputEvent) -> void:
	if _character == null or not (event is InputEventKey) or not event.is_pressed():
		return
	match event.keycode:
		KEY_1:
			_character.play_animation("idle")
		KEY_2:
			_character.play_animation("wave")
		KEY_0:
			_character.stop_animation()


func _setup_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.055, 0.063, 0.082)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.42, 0.47, 0.62)
	environment.ambient_light_energy = 1.15
	environment.ambient_light_sky_contribution = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.fog_enabled = true
	environment.fog_color = Color(0.075, 0.085, 0.11)
	environment.fog_density = 0.035

	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_add_light("KeyLight", Color(1.0, 0.94, 0.86), 3.2, Vector3(4.6, 6.2, 3.8), true)
	_add_light("FillLight", Color(0.55, 0.66, 0.95), 1.1, Vector3(-4.0, 2.6, -3.2), false)
	_add_light("RimLight", Color(1.0, 0.78, 0.55), 1.6, Vector3(-1.5, 3.4, -5.0), false)


func _add_light(name: String, color: Color, energy: float, position: Vector3, cast_shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.name = name
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = cast_shadows
	if cast_shadows:
		light.shadow_bias = 0.06
		light.shadow_normal_bias = 0.35
		light.shadow_blur = 1.4
		light.directional_shadow_max_distance = 14.0
	light.position = position
	light.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	add_child(light)


func _build_stage() -> void:
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(24.0, 24.0)
	ground.mesh = ground_mesh
	ground.rotation.x = deg_to_rad(-90.0)
	ground.position = Vector3(0.0, -0.015, 0.0)
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.075, 0.083, 0.105)
	ground_material.roughness = 1.0
	ground_material.metallic = 0.0
	ground.material_override = ground_material
	add_child(ground)

	var disc := MeshInstance3D.new()
	disc.name = "StageDisc"
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 1.75
	disc_mesh.bottom_radius = 1.75
	disc_mesh.height = 0.012
	disc_mesh.radial_segments = 64
	disc.mesh = disc_mesh
	var disc_material := StandardMaterial3D.new()
	disc_material.albedo_color = Color.WHITE
	disc_material.metallic = 0.0
	disc_material.roughness = 0.92
	var gradient := ImageTexture.create_from_image(
		MeshFactory.radial_image(256, Color(0.17, 0.19, 0.25), Color(0.075, 0.083, 0.105), 1.0)
	)
	disc_material.albedo_texture = gradient
	disc.material_override = disc_material
	add_child(disc)

	var contact := MeshInstance3D.new()
	contact.name = "ContactShadow"
	var contact_mesh := PlaneMesh.new()
	contact_mesh.size = Vector2(2.0, 2.0)
	contact.mesh = contact_mesh
	contact.rotation.x = deg_to_rad(-90.0)
	contact.position = Vector3(0.0, 0.012, 0.0)
	contact.scale = Vector3(0.85, 1.0, 1.05)
	var contact_material := StandardMaterial3D.new()
	contact_material.albedo_color = Color.BLACK
	contact_material.metallic = 0.0
	contact_material.roughness = 1.0
	contact_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact_material.albedo_texture = ImageTexture.create_from_image(
		MeshFactory.radial_image(256, Color(0.0, 0.0, 0.0, 0.55), Color(0.0, 0.0, 0.0, 0.0), 0.55)
	)
	contact_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	contact.material_override = contact_material
	add_child(contact)
