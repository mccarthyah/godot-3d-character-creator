class_name Character
extends Node3D
## The avatar itself.
##
## Nothing is imported: limbs are capsules, the torso and clothing are
## lathes revolved around the Y axis, the head is a sphere and the hair is
## a sphere cap. Every rebuild only regenerates a handful of small meshes,
## which is what makes live slider editing cheap.
##
## Motion is layered on top as node-transform clips (see play_animation). The
## limb chains double as the rig: rotating UpperArm bends the elbow, Forearm
## the wrist, and so on. Nothing is skinned, so clips keep working after any
## geometry rebuild.

const HEAD_RADIUS_RATIO := 0.122
const SHOULDER_WIDTH_RATIO := 0.165

const BLINK_MIN_TIME := 2.4
const BLINK_MAX_TIME := 6.5
const BLINK_DURATION := 0.16

# Clip lengths; the clips themselves are authored in code (see _build_animation_library).
const IDLE_CLIP_LENGTH := 4.0
const WAVE_CLIP_LENGTH := 1.6

# Hair cut angle (radians from the north pole) per style.
static var HAIR_CUT := {
	"bald": 0.0,
	"short": 1.05,
	"bob": 1.18,
	"long": 1.18,
	"ponytail": 1.18,
	"curly": 1.12,
}

var params: CharacterParams = CharacterParams.new()

var _dirty := true
var _blink_timer := 2.0
var _blink_active := false
var _blink_time := 0.0
var _last_hair_style := ""
# While a clip drives the eyes, the procedural blink stands down.
var _blink_suspended := false

# --- Nodes ---------------------------------------------------------------
var _body: Node3D
var _torso: MeshInstance3D
var _neck: MeshInstance3D
var _neck_pivot: Node3D
var _arms := {}
var _legs := {}
var _head: Node3D
var _head_mesh: MeshInstance3D
var _eye_group: Node3D
var _hair_cap: MeshInstance3D
var _hair_back: MeshInstance3D
var _ponytail: MeshInstance3D
var _hair_tie: MeshInstance3D
var _curls: Node3D
var _shirt: MeshInstance3D
var _collar: MeshInstance3D
var _glasses: Node3D
var _hat: Node3D
var _anim_player: AnimationPlayer
var _animation_library: AnimationLibrary

# --- Materials ----------------------------------------------------------
var _mat_skin: StandardMaterial3D
var _mat_hair: StandardMaterial3D
var _mat_brow: StandardMaterial3D
var _mat_eye_white: StandardMaterial3D
var _mat_iris: StandardMaterial3D
var _mat_pupil: StandardMaterial3D
var _mat_glint: StandardMaterial3D
var _mat_top: StandardMaterial3D
var _mat_bottom: StandardMaterial3D
var _mat_shoe: StandardMaterial3D
var _mat_metal: StandardMaterial3D
var _mat_hat: StandardMaterial3D


func _ready() -> void:
	_build_skeleton()
	_ensure_materials()
	_apply_colors()
	_rebuild()
	_build_animation_library()
	_dirty = false


## Called by the UI whenever a slider, swatch or option changes.
func set_params(new_params: CharacterParams) -> void:
	params = new_params.duplicate().normalize()
	_apply_colors()
	_dirty = true


func get_params() -> CharacterParams:
	return params.duplicate()


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		_rebuild()
	if _blink_suspended and _blink_active:
		# A clip owns the eyes while it runs; drop any in-flight blink.
		_blink_active = false
		_blink_time = 0.0
		_eye_group.scale.y = 1.0
	_update_blink(delta)


# --- Construction -------------------------------------------------------

func _build_skeleton() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	_neck = MeshInstance3D.new()
	_neck.name = "Neck"
	_body.add_child(_neck)

	_torso = MeshInstance3D.new()
	_torso.name = "Torso"
	_body.add_child(_torso)

	for side in ["l", "r"]:
		_arms[side] = _create_arm(side)
		_legs[side] = _create_leg(side)

	_create_neck_pivot()
	_create_head()
	_create_hair()
	_create_outfit()
	_create_accessories()
	_create_animation_player()


func _create_arm(side: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Arm" + side.to_upper()
	add_child(root)

	# Rest pose in its own node, so clips can rotate UpperArm freely.
	var rest := Node3D.new()
	rest.name = "ArmRest"
	root.add_child(rest)

	var upper := Node3D.new()
	upper.name = "UpperArm"
	rest.add_child(upper)

	var upper_mesh := MeshInstance3D.new()
	upper_mesh.name = "UpperArmMesh"
	upper.add_child(upper_mesh)

	var sleeve := MeshInstance3D.new()
	sleeve.name = "Sleeve"
	upper.add_child(sleeve)

	var fore := Node3D.new()
	fore.name = "Forearm"
	upper.add_child(fore)

	var fore_mesh := MeshInstance3D.new()
	fore_mesh.name = "ForearmMesh"
	fore.add_child(fore_mesh)

	var hand := Node3D.new()
	hand.name = "Hand"
	fore.add_child(hand)

	var hand_mesh := MeshInstance3D.new()
	hand_mesh.name = "HandMesh"
	hand.add_child(hand_mesh)

	return {
		"root": root,
		"rest": rest,
		"upper": upper,
		"upper_mesh": upper_mesh,
		"sleeve": sleeve,
		"fore": fore,
		"fore_mesh": fore_mesh,
		"hand": hand,
		"hand_mesh": hand_mesh,
	}


func _create_leg(side: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Leg" + side.to_upper()
	add_child(root)

	# Rest pose in its own node, so clips can rotate Thigh freely.
	var rest := Node3D.new()
	rest.name = "LegRest"
	root.add_child(rest)

	var thigh := Node3D.new()
	thigh.name = "Thigh"
	rest.add_child(thigh)

	var thigh_mesh := MeshInstance3D.new()
	thigh_mesh.name = "ThighMesh"
	thigh.add_child(thigh_mesh)

	var pants_thigh := MeshInstance3D.new()
	pants_thigh.name = "PantsThigh"
	thigh.add_child(pants_thigh)

	var shin := Node3D.new()
	shin.name = "Shin"
	thigh.add_child(shin)

	var shin_mesh := MeshInstance3D.new()
	shin_mesh.name = "ShinMesh"
	shin.add_child(shin_mesh)

	var pants_shin := MeshInstance3D.new()
	pants_shin.name = "PantsShin"
	shin.add_child(pants_shin)

	var foot := Node3D.new()
	foot.name = "Foot"
	shin.add_child(foot)

	var shoe := MeshInstance3D.new()
	shoe.name = "Shoe"
	foot.add_child(shoe)

	return {
		"root": root,
		"rest": rest,
		"thigh": thigh,
		"thigh_mesh": thigh_mesh,
		"pants_thigh": pants_thigh,
		"shin": shin,
		"shin_mesh": shin_mesh,
		"pants_shin": pants_shin,
		"foot": foot,
		"shoe": shoe,
	}


func _create_neck_pivot() -> void:
	# Head rotation origin: the top of the neck, not the centre of the skull.
	_neck_pivot = Node3D.new()
	_neck_pivot.name = "NeckPivot"
	add_child(_neck_pivot)


func _create_animation_player() -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	add_child(_anim_player)
	# Default (empty-key) library, so play("idle") addresses the clip directly.
	_animation_library = AnimationLibrary.new()
	_anim_player.add_animation_library("", _animation_library)


func _create_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_neck_pivot.add_child(_head)

	_head_mesh = MeshInstance3D.new()
	_head_mesh.name = "HeadMesh"
	_head.add_child(_head_mesh)

	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "Ear"
		ear.mesh = MeshFactory.sphere(0.115)
		ear.position = Vector3(side * 0.985, -0.03, -0.02)
		ear.scale = Vector3(0.82, 1.0, 0.9)
		_head.add_child(ear)

	_eye_group = Node3D.new()
	_eye_group.name = "Eyes"
	_head.add_child(_eye_group)

	for side in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.name = "Eye"
		eye.position = Vector3(side * 0.135, 0.02, 0.93)
		_eye_group.add_child(eye)

		var white := MeshInstance3D.new()
		white.mesh = MeshFactory.sphere(0.118)
		eye.add_child(white)

		var iris := MeshInstance3D.new()
		iris.mesh = MeshFactory.sphere(0.102)
		iris.position = Vector3(0.0, 0.0, 0.012)
		eye.add_child(iris)

		var pupil := MeshInstance3D.new()
		pupil.mesh = MeshFactory.sphere(0.048)
		pupil.position = Vector3(0.0, 0.0, 0.022)
		eye.add_child(pupil)

		var glint := MeshInstance3D.new()
		glint.mesh = MeshFactory.sphere(0.028)
		glint.position = Vector3(0.035, 0.045, 0.05)
		eye.add_child(glint)

	for side in [-1.0, 1.0]:
		var brow := MeshInstance3D.new()
		brow.name = "Brow"
		brow.mesh = MeshFactory.capsule(0.022, 0.1)
		brow.position = Vector3(side * 0.142, 0.205, 0.985)
		brow.rotation.z = -side * deg_to_rad(16.0)
		_head.add_child(brow)


func _create_hair() -> void:
	_hair_cap = MeshInstance3D.new()
	_hair_cap.name = "HairCap"
	_head.add_child(_hair_cap)
	_hair_cap.mesh = MeshFactory.sphere_cap(1.03, 0.0, 1.18, 36, 16)

	_hair_back = MeshInstance3D.new()
	_hair_back.name = "HairBack"
	_head.add_child(_hair_back)
	_hair_back.mesh = MeshFactory.sphere(1.06)
	_hair_back.visible = false

	_ponytail = MeshInstance3D.new()
	_ponytail.name = "Ponytail"
	_ponytail.position = Vector3(0.0, 0.0, -1.02)
	_ponytail.mesh = MeshFactory.lathe([
		Vector2(0.05, 0.95),
		Vector2(0.036, 0.4),
		Vector2(0.018, -0.35),
		Vector2(0.012, -0.9),
	], 28, true, true)
	_head.add_child(_ponytail)
	_ponytail.visible = false

	_hair_tie = MeshInstance3D.new()
	_hair_tie.name = "HairTie"
	_hair_tie.position = Vector3(0.0, 0.95, -1.02)
	_hair_tie.rotation.x = deg_to_rad(-90.0)
	_hair_tie.mesh = MeshFactory.torus(0.052, 0.062)
	_head.add_child(_hair_tie)
	_hair_tie.visible = false

	_curls = Node3D.new()
	_curls.name = "Curls"
	_head.add_child(_curls)
	for i in 9:
		var curl := MeshInstance3D.new()
		curl.name = "Curl"
		curl.mesh = MeshFactory.sphere(0.075)
		var polar := 0.18 + 0.52 * float(i) / 8.0
		var azimuth := 0.35 + 2.39996 * float(i)
		curl.position = Vector3(sin(polar) * cos(azimuth), cos(polar), sin(polar) * sin(azimuth)) * 1.04
		_curls.add_child(curl)
	_curls.visible = false


func _create_outfit() -> void:
	_shirt = MeshInstance3D.new()
	_shirt.name = "Shirt"
	_body.add_child(_shirt)

	_collar = MeshInstance3D.new()
	_collar.name = "Collar"
	_body.add_child(_collar)


func _create_accessories() -> void:
	_glasses = Node3D.new()
	_glasses.name = "Glasses"
	_head.add_child(_glasses)

	for side in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		rim.name = "Lens"
		rim.mesh = MeshFactory.torus(0.072, 0.095)
		rim.position = Vector3(side * 0.135, 0.02, 0.955)
		_glasses.add_child(rim)

	var bridge := MeshInstance3D.new()
	bridge.name = "Bridge"
	bridge.mesh = MeshFactory.capsule(0.012, 0.3)
	bridge.position = Vector3(0.0, 0.02, 0.965)
	bridge.rotation.z = deg_to_rad(-90.0)
	_glasses.add_child(bridge)

	for side in [-1.0, 1.0]:
		var temple := MeshInstance3D.new()
		temple.name = "Temple"
		temple.mesh = MeshFactory.capsule(0.009, 0.2)
		temple.position = Vector3(side * 0.32, 0.01, 0.96)
		temple.rotation.z = deg_to_rad(90.0)
		_glasses.add_child(temple)

	_hat = Node3D.new()
	_hat.name = "Cap"
	_hat.visible = false
	_head.add_child(_hat)

	var dome := MeshInstance3D.new()
	dome.name = "Dome"
	dome.mesh = MeshFactory.sphere_cap(1.05, 0.0, 1.3, 36, 16)
	_hat.add_child(dome)

	var brim := MeshInstance3D.new()
	brim.name = "Brim"
	brim.mesh = MeshFactory.sphere(0.22)
	brim.position = Vector3(0.0, 0.2, 0.98)
	brim.scale = Vector3(1.7, 0.13, 0.6)
	_hat.add_child(brim)

	var band := MeshInstance3D.new()
	band.name = "Band"
	band.mesh = MeshFactory.torus(0.97, 1.02)
	band.position = Vector3(0.0, 0.27, 0.0)
	band.rotation.x = deg_to_rad(-90.0)
	_hat.add_child(band)


# --- Materials ----------------------------------------------------------

func _ensure_materials() -> void:
	_mat_skin = MaterialFactory.skin(params.skin)
	_mat_hair = MaterialFactory.hair(params.hair_color)
	_mat_brow = MaterialFactory.hair(params.hair_color.darkened(0.35))
	_mat_eye_white = MaterialFactory.eye_white()
	_mat_iris = MaterialFactory.eye(params.eye_color)
	_mat_pupil = MaterialFactory.pupil()
	_mat_glint = MaterialFactory.glint()
	_mat_top = MaterialFactory.cloth(params.top_color, 0.72)
	_mat_bottom = MaterialFactory.cloth(params.bottom_color, 0.86)
	_mat_shoe = MaterialFactory.cloth(params.bottom_color.darkened(0.45), 0.9)
	_mat_metal = MaterialFactory.metal(Color(0.16, 0.17, 0.2))
	_mat_hat = MaterialFactory.cloth(params.top_color.darkened(0.12), 0.8)

	_neck.material_override = _mat_skin
	_torso.material_override = _mat_skin
	_head_mesh.material_override = _mat_skin

	for side in ["l", "r"]:
		var arm := _arms[side]
		arm["upper_mesh"].material_override = _mat_skin
		arm["fore_mesh"].material_override = _mat_skin
		arm["hand_mesh"].material_override = _mat_skin
		arm["sleeve"].material_override = _mat_top
		var leg := _legs[side]
		leg["thigh_mesh"].material_override = _mat_skin
		leg["shin_mesh"].material_override = _mat_skin
		leg["pants_thigh"].material_override = _mat_bottom
		leg["pants_shin"].material_override = _mat_bottom
		leg["shoe"].material_override = _mat_shoe

	_shirt.material_override = _mat_top
	_collar.material_override = _mat_top

	_hair_cap.material_override = _mat_hair
	_hair_back.material_override = _mat_hair
	_ponytail.material_override = _mat_hair
	_hair_tie.material_override = _mat_hair
	for child in _curls.get_children():
		if child is MeshInstance3D:
			child.material_override = _mat_hair

	for eye in _eye_group.get_children():
		# Each eye node holds four meshes in order: white, iris, pupil, glint.
		var meshes := eye.get_children()
		if meshes.size() < 4:
			continue
		(meshes[0] as MeshInstance3D).material_override = _mat_eye_white
		(meshes[1] as MeshInstance3D).material_override = _mat_iris
		(meshes[2] as MeshInstance3D).material_override = _mat_pupil
		(meshes[3] as MeshInstance3D).material_override = _mat_glint

	for brow in _head.get_children():
		if brow.name == "Brow":
			brow.material_override = _mat_brow

	for child in _glasses.get_children():
		child.material_override = _mat_metal
	for child in _hat.get_children():
		child.material_override = _mat_hat


func _apply_colors() -> void:
	if _mat_skin == null:
		return
	_mat_skin.albedo_color = params.skin
	_mat_hair.albedo_color = params.hair_color
	_mat_brow.albedo_color = params.hair_color.darkened(0.35)
	_mat_iris.albedo_color = params.eye_color
	_mat_top.albedo_color = params.top_color
	_mat_bottom.albedo_color = params.bottom_color
	_mat_shoe.albedo_color = params.bottom_color.darkened(0.45)
	_mat_hat.albedo_color = params.top_color.darkened(0.12)


# --- Geometry -----------------------------------------------------------

func _rebuild() -> void:
	if _head == null:
		return

	var height := maxf(params.height, 1.0)
	var build := clampf(params.build, 0.0, 1.0)
	var shoulder_half := SHOULDER_WIDTH_RATIO * height * (0.82 + 0.36 * build)
	var head_radius := HEAD_RADIUS_RATIO * height * clampf(params.head_size, 0.7, 1.3)
	var head_y := height - head_radius - 0.006 * height
	var shoulder_y := 0.73 * height
	var hip_y := 0.555 * height

	# Head ---------------------------------------------------------------
	# The skull hangs off the neck pivot; clips rotate Head about that pivot.
	_neck_pivot.position = Vector3(0.0, head_y - head_radius * 0.86, 0.0)
	_head.position = Vector3(0.0, head_radius * 0.86, 0.0)
	_head.scale = Vector3.ONE * head_radius
	_head_mesh.scale = Vector3(0.98, 0.94, 0.98)

	# Neck ---------------------------------------------------------------
	var neck_radius := 0.036 * height
	var neck_top := head_y - head_radius * 0.86
	var neck_bottom := shoulder_y + 0.01 * height
	_neck.mesh = MeshFactory.capsule(neck_radius, neck_top - neck_bottom + neck_radius * 2.0)
	_neck.position = Vector3(0.0, (neck_top + neck_bottom) * 0.5, 0.0)

	# Torso --------------------------------------------------------------
	var torso_profile: Array = [
		Vector2(0.44, hip_y),
		Vector2(0.53, hip_y + 0.035 * height),
		Vector2(0.66, hip_y + 0.085 * height),
		Vector2(0.82, hip_y + 0.135 * height),
		Vector2(0.95, hip_y + 0.17 * height),
		Vector2(1.0, shoulder_y),
	]
	_torso.mesh = MeshFactory.lathe(torso_profile, 40, true, true)

	# Arms ---------------------------------------------------------------
	for side in ["l", "r"]:
		var sign := -1.0 if side == "l" else 1.0
		var arm := _arms[side]
		var upper_length := 0.155 * height
		var fore_length := 0.145 * height
		var arm_radius := 0.031 * height * (0.92 + 0.22 * build)
		var shoulder_x := sign * (shoulder_half * 0.9 + 0.02 * height)

		arm["root"].position = Vector3(shoulder_x, shoulder_y - 0.006 * height, 0.0)
		arm["rest"].rotation.z = sign * deg_to_rad(7.0)

		arm["upper_mesh"].mesh = MeshFactory.capsule(arm_radius, upper_length + arm_radius * 2.0)
		arm["upper_mesh"].position = Vector3(0.0, -upper_length * 0.5, 0.0)

		arm["fore"].position = Vector3(0.0, -upper_length, 0.0)
		var fore_radius := arm_radius * 0.86
		arm["fore_mesh"].mesh = MeshFactory.capsule(fore_radius, fore_length + fore_radius * 2.0)
		arm["fore_mesh"].position = Vector3(0.0, -fore_length * 0.5, 0.0)

		arm["hand"].position = Vector3(0.0, -fore_length, 0.0)
		arm["hand_mesh"].mesh = MeshFactory.sphere(0.028 * height)
		arm["hand_mesh"].position = Vector3(0.0, -0.012 * height, 0.0)
		arm["hand_mesh"].scale = Vector3(0.86, 1.12, 0.92)

		var sleeve_length := lerpf(0.03 * height, 0.19 * height, params.sleeve_length)
		arm["sleeve"].visible = sleeve_length > 0.035 * height
		arm["sleeve"].mesh = MeshFactory.capsule(arm_radius * 1.16, sleeve_length + arm_radius * 2.32)
		arm["sleeve"].position = Vector3(0.0, -sleeve_length * 0.5, 0.0)

	# Legs ---------------------------------------------------------------
	for side in ["l", "r"]:
		var sign := -1.0 if side == "l" else 1.0
		var leg := _legs[side]
		var thigh_length := 0.255 * height
		var shin_length := 0.25 * height
		var thigh_radius := 0.062 * height * (0.9 + 0.2 * build)
		var shin_radius := 0.048 * height * (0.9 + 0.2 * build)

		leg["root"].position = Vector3(sign * 0.095 * height, hip_y, 0.0)
		leg["rest"].rotation.z = sign * deg_to_rad(4.0)

		leg["thigh_mesh"].mesh = MeshFactory.capsule(thigh_radius, thigh_length + thigh_radius * 2.0)
		leg["thigh_mesh"].position = Vector3(0.0, -thigh_length * 0.5, 0.0)

		leg["shin"].position = Vector3(0.0, -thigh_length, 0.0)
		leg["shin_mesh"].mesh = MeshFactory.capsule(shin_radius, shin_length + shin_radius * 2.0)
		leg["shin_mesh"].position = Vector3(0.0, -shin_length * 0.5, 0.0)

		# Trousers -------------------------------------------------
		var pants_thigh := leg["pants_thigh"]
		pants_thigh.mesh = MeshFactory.lathe([
			Vector2(thigh_radius * 1.1, 0.0),
			Vector2(thigh_radius * 1.12, -thigh_length * 0.5),
			Vector2(thigh_radius * 1.04, -thigh_length),
		], 32, true, false)
		pants_thigh.position = Vector3(0.0, -thigh_length * 0.5, 0.0)

		var pants_shin := leg["pants_shin"]
		var pants_length := clampf(params.bottom_length, 0.0, 1.0)
		pants_shin.visible = pants_length > 0.02
		pants_shin.mesh = MeshFactory.lathe([
			Vector2(shin_radius * 1.08, 0.0),
			Vector2(shin_radius * 1.02, -shin_length * 0.5),
			Vector2(shin_radius * 0.95, -shin_length),
		], 28, true, false)
		pants_shin.position = Vector3.ZERO
		pants_shin.scale = Vector3(1.0, pants_length, 1.0)

		# Shoes ------------------------------------------------------
		var shoe := leg["shoe"]
		shoe.mesh = MeshFactory.sphere(0.032 * height)
		shoe.position = Vector3(0.0, -0.030 * height, 0.012 * height)
		shoe.scale = Vector3(1.32, 0.55, 1.42)

	# Shirt --------------------------------------------------------------
	var shirt_profile: Array = [
		Vector2(0.44 * shoulder_half + 0.004 * height, hip_y - 0.035 * height),
		Vector2(0.54 * shoulder_half + 0.004 * height, hip_y + 0.02 * height),
		Vector2(0.68 * shoulder_half + 0.004 * height, hip_y + 0.075 * height),
		Vector2(0.84 * shoulder_half + 0.004 * height, hip_y + 0.125 * height),
		Vector2(1.02 * shoulder_half + 0.004 * height, shoulder_y + 0.004 * height),
	]
	_shirt.mesh = MeshFactory.lathe(shirt_profile, 40, false, true)

	_collar.mesh = MeshFactory.torus(0.048 * height, 0.082 * height)
	_collar.position = Vector3(0.0, shoulder_y + 0.008 * height, 0.0)
	_collar.rotation.x = deg_to_rad(-90.0)

	# Hair ---------------------------------------------------------------
	var style := params.hair_style
	_hair_cap.visible = style != "bald"
	if style != _last_hair_style:
		_hair_cap.mesh = MeshFactory.sphere_cap(1.03, 0.0, HAIR_CUT.get(style, 1.18), 36, 16)
		_last_hair_style = style

	_hair_back.visible = style == "bob" or style == "long"
	if style == "bob":
		_hair_back.position = Vector3(0.0, -0.08, -0.12)
		_hair_back.scale = Vector3(1.02, 1.22, 1.0)
	elif style == "long":
		_hair_back.position = Vector3(0.0, -0.3, -0.14)
		_hair_back.scale = Vector3(1.0, 1.65, 1.0)

	_ponytail.visible = style == "ponytail"
	_hair_tie.visible = style == "ponytail"
	_curls.visible = style == "curly"

	# Accessories --------------------------------------------------------
	_glasses.visible = params.accessory == "glasses"
	_hat.visible = params.accessory == "cap"


# --- Animation ----------------------------------------------------------

## Play a clip from the built-in library by name; returns false if the name is
## unknown. Clips animate node transforms only, so they are re-applied every
## frame and survive geometry rebuilds.
func play_animation(name: String, suspend_blink: bool = false) -> bool:
	if _anim_player == null or _animation_library == null:
		return false
	if not _animation_library.has_animation(name):
		return false
	_blink_suspended = suspend_blink
	_anim_player.play(name)
	return true


## Stop the running clip and hand the eyes back to the procedural blink.
func stop_animation() -> void:
	if _anim_player == null:
		return
	_anim_player.stop()
	_blink_suspended = false


func is_playing(name: String = "") -> bool:
	if _anim_player == null:
		return false
	if name.is_empty():
		return _anim_player.is_playing()
	return String(_anim_player.get_current_animation()) == name


func get_animation_names() -> Array:
	var names: Array = []
	if _animation_library != null:
		for key in _animation_library.get_animation_list():
			names.append(String(key))
	return names


func _build_animation_library() -> void:
	if _animation_library == null:
		return
	_animation_library.add_animation("idle", _make_idle_clip())
	_animation_library.add_animation("wave", _make_wave_clip())


func _new_clip(length: float, looped: bool) -> Animation:
	var clip := Animation.new()
	clip.length = length
	clip.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	return clip


func _add_position_track(anim: Animation, path: String) -> int:
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, path)
	return track


func _add_rotation_track(anim: Animation, path: String) -> int:
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, path)
	return track


func _add_value_track(anim: Animation, path: String) -> int:
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, path)
	return track


func _position_key(anim: Animation, track: int, time: float, y: float) -> void:
	anim.position_track_insert_key(track, time, Vector3(0.0, y, 0.0))


func _value_key(anim: Animation, track: int, time: float, value: float) -> void:
	anim.track_insert_key(track, time, value)


func _rotation_key(anim: Animation, track: int, time: float, euler: Vector3) -> void:
	anim.rotation_track_insert_key(track, time, Quaternion.from_euler(euler))


func _z_key(anim: Animation, track: int, time: float, degrees: float) -> void:
	_rotation_key(anim, track, time, Vector3(0.0, 0.0, deg_to_rad(degrees)))


## Slow breathing loop: torso stretch, a matching body bob (neck pivot and
## body move together so the head stays attached to the spine) and a small
## head sway, with the arms counter-swinging for balance.
func _make_idle_clip() -> Animation:
	var clip := _new_clip(IDLE_CLIP_LENGTH, true)
	var body := _add_position_track(clip, "Body")
	var neck := _add_position_track(clip, "NeckPivot")
	var breathe := _add_value_track(clip, "Body/Torso:scale/y")
	var head := _add_rotation_track(clip, "NeckPivot/Head")
	var left_arm := _add_rotation_track(clip, "ArmL/ArmRest/UpperArm")
	var right_arm := _add_rotation_track(clip, "ArmR/ArmRest/UpperArm")

	for i in 5:
		var t := float(i) * IDLE_CLIP_LENGTH * 0.25
		var lift := 0.012 if i % 2 == 1 else 0.0
		_position_key(clip, body, t, lift)
		_position_key(clip, neck, t, lift)
		_value_key(clip, breathe, t, 1.0 + lift * 1.2)
		var sway := 0.6 if i % 2 == 1 else 0.0
		if i == 3:
			sway = -0.6
		_z_key(clip, head, t, sway)
		_z_key(clip, left_arm, t, sway * 1.5)
		_z_key(clip, right_arm, t, -sway * 1.5)

	return clip


## One-shot wave with the right arm: shoulder raises the arm outward, the
## elbow folds the forearm up, and the wrist flicks back and forth.
func _make_wave_clip() -> Animation:
	var clip := _new_clip(WAVE_CLIP_LENGTH, false)
	var shoulder := _add_rotation_track(clip, "ArmR")
	var elbow := _add_rotation_track(clip, "ArmR/ArmRest/Forearm")
	var wrist := _add_rotation_track(clip, "ArmR/ArmRest/Hand")
	var upper := _add_rotation_track(clip, "ArmR/ArmRest/UpperArm")
	var counter := _add_rotation_track(clip, "ArmL/ArmRest/UpperArm")
	var head := _add_rotation_track(clip, "NeckPivot/Head")

	var keys := [
		[0.00, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		[0.30, 68.0, 92.0, 4.0, 6.0, -5.0, -6.0],
		[0.55, 70.0, 116.0, -8.0, 8.0, -6.0, -8.0],
		[0.85, 70.0, 116.0, 10.0, 8.0, -6.0, -8.0],
		[1.10, 68.0, 96.0, -8.0, 6.0, -5.0, -6.0],
		[1.35, 66.0, 112.0, 10.0, 8.0, -6.0, -8.0],
		[1.60, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	]
	for row: Array in keys:
		_z_key(clip, shoulder, row[0], row[1])
		_z_key(clip, elbow, row[0], row[2])
		_z_key(clip, wrist, row[0], row[3])
		_z_key(clip, upper, row[0], row[4])
		_z_key(clip, counter, row[0], row[5])
		_rotation_key(clip, head, row[0], Vector3(0.0, deg_to_rad(row[6]), 0.0))

	return clip


# --- Blinking -----------------------------------------------------------

func _update_blink(delta: float) -> void:
	if _blink_active:
		_blink_time += delta
		var progress := _blink_time / BLINK_DURATION
		if progress >= 1.0:
			_blink_active = false
			_blink_time = 0.0
			_eye_group.scale.y = 1.0
		else:
			_eye_group.scale.y = lerpf(1.0, 0.08, sin(progress * PI))
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_active = true
			_blink_time = 0.0
			_blink_timer = randf_range(BLINK_MIN_TIME, BLINK_MAX_TIME)
