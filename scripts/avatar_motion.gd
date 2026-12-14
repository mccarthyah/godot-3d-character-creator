extends RefCounted
## Bake local joint transforms once. All distances are fractions of the avatar's
## height so exported AnimationPlayers work without the creator or an IK script.

const HIP := "Rig/Hips"
const CHEST := HIP + "/Chest"
const NECK := CHEST + "/Body/NeckPivot"
const THIGH := 0.167
const SHIN := 0.165
const ANKLE := 0.069
const STANCE := 0.018
const HIP_Y := 0.4005
const REST_ARM := -0.23
const DURATIONS := {"idle": 4.0, "walk": 1.0, "jump": 1.05, "crouch": 2.4, "wave": 1.6}
const ONE_SHOTS := ["jump", "wave"]

var _clip: Animation
var _tracks := {}


func build() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for key: String in DURATIONS:
		_clip = Animation.new()
		_tracks.clear()
		_clip.length = DURATIONS[key]
		if key not in ONE_SHOTS:
			_clip.loop_mode = Animation.LOOP_LINEAR
		var samples := 40 if key in ["walk", "jump"] else 32
		for i in samples + 1:
			var phase := float(i) / samples
			_pose(key, phase, phase * _clip.length)
		library.add_animation(key, _clip)
	return library


func _track(path: String, type: Animation.TrackType) -> int:
	var id := path + str(type)
	if not _tracks.has(id):
		var index := _clip.add_track(type)
		_clip.track_set_path(index, NodePath(path))
		_tracks[id] = index
	return _tracks[id]


func _rotate(path: String, t: float, rotation: Quaternion) -> void:
	_clip.rotation_track_insert_key(_track(path, Animation.TYPE_ROTATION_3D), t, rotation)


func _pose(key: String, phase: float, t: float) -> void:
	var cycle := TAU * phase
	var hips := Vector3(0, HIP_Y, 0)
	var chest := Vector3.ZERO
	var head := Vector3.ZERO
	var breath := 0.0
	var swing := 0.0
	var lift := 0.0
	var tuck := 0.0
	var bend := 0.0
	var reach := 0.0
	var elbow := 0.0
	var spread := 0.0
	var wave := 0.0

	match key:
		"idle":
			breath = 0.0032 * (1.0 - cos(2.0 * cycle))
			chest = Vector3(-breath * 2, 0.034 * sin(cycle), 0.022 * sin(cycle))
			head = Vector3(breath * 3, -0.065 * sin(cycle), -0.033 * sin(cycle))
			spread = breath * 5
		"walk":
			# Double support at contact. The pelvis rises over the planted foot.
			hips.y -= 0.011 + 0.019 * pow(cos(cycle - 0.25), 2)
			hips.x = -0.016 * sin(cycle)
			chest = Vector3(0.072, 0.10 * cos(cycle), 0.038 * sin(cycle))
			head = Vector3(-0.052, -chest.y * 0.8, -chest.z * 0.67)
			swing = 0.44 * cos(cycle - 0.14)
			elbow = 0.16
		"crouch":
			bend = 1.0
			breath = 0.002 * (1.0 - cos(cycle))
			reach = 0.95
			elbow = 0.56
			spread = 0.12
		"jump":
			# Compression, extension, ballistic flight and a cushioned landing.
			var windup := smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.18, 0.30, phase))
			var land := smoothstep(0.72, 0.81, phase) * (1.0 - smoothstep(0.81, 1.0, phase))
			var air := clampf((phase - 0.30) / 0.42, 0, 1)
			var arc := 4.0 * air * (1.0 - air)
			var throw_arms := smoothstep(0.165, 0.405, phase) * (1.0 - smoothstep(0.52, 0.83, phase))
			bend = 0.78 * windup + 0.66 * land
			lift = 0.137 * arc
			tuck = 0.054 * arc * arc
			reach = 2.04 * throw_arms - 0.68 * windup + 0.56 * land
			elbow = 0.23 * throw_arms + 0.22 * land
			spread = 0.32 * throw_arms + 0.11 * land
			head.x = 0.08 * windup - 0.115 * throw_arms
		"wave":
			wave = smoothstep(0, 0.22, phase) * (1.0 - smoothstep(0.79, 1.0, phase))
			head = Vector3(0, -0.125, 0.06) * wave

	hips += Vector3(0, lift - 0.125 * bend, -0.095 * bend)
	chest.x += 0.46 * bend
	head.x -= 0.36 * bend
	_clip.position_track_insert_key(_track(HIP, Animation.TYPE_POSITION_3D), t, hips)
	_clip.position_track_insert_key(_track(CHEST, Animation.TYPE_POSITION_3D), t, Vector3.UP * breath)
	_rotate(CHEST, t, Quaternion.from_euler(chest))
	_rotate(NECK, t, Quaternion.from_euler(head))
	for side: String in ["L", "R"]:
		var s := -1.0 if side == "L" else 1.0
		var arm := CHEST + "/Arm" + side
		var fore := arm + "/ArmRest/UpperArm/Forearm"
		var raise_arm := wave if side == "R" else 0.0
		var flick := sin(cycle * 3.0) * raise_arm
		var shoulder := -reach - s * swing
		_rotate(arm, t, Quaternion.from_euler(Vector3(shoulder, 0, s * spread + 1.32 * raise_arm)))
		_rotate(fore, t, Quaternion.from_euler(Vector3(REST_ARM - elbow - 0.26 * s * swing, 0,
				1.46 * raise_arm + 0.21 * flick)))
		_rotate(fore + "/Hand", t, Quaternion(Vector3.BACK, flick * 0.27))
		var ankle := Vector3(STANCE * s, ANKLE + lift + tuck, -0.34 * tuck)
		var pitch := tuck * 6.0
		if key == "walk":
			# Both feet travel backwards at the same speed on the ground.
			# A short recovery arc brings each shoe back for heel strike.
			var step := fposmod(phase + (0.0 if side == "L" else 0.5), 1.0)
			var stride := 0.116
			if step <= 0.56:
				ankle.z = lerpf(stride, -stride, step / 0.56)
			else:
				var u := (step - 0.56) / 0.44
				var clearance := sin(PI * u)
				ankle.z = lerpf(-stride, stride, smoothstep(0, 1, u))
				ankle.y += 0.065 * clearance
				pitch = clearance * (0.22 + 0.24 * cos(PI * u))
		_leg(side, s, t, ankle - hips, pitch)


func _leg(side: String, s: float, t: float, target: Vector3, pitch: float) -> void:
	# Solve the two links in the plane of the foot. Counter-rotate the ankle
	# so the sole stays level even as the knee flexes and the hips shift.
	var span := clampf(target.length(), 0.001 + absf(THIGH - SHIN), THIGH + SHIN)
	var knee := acos(clampf((span * span - THIGH * THIGH - SHIN * SHIN) / (2 * THIGH * SHIN), -1, 1))
	var roll := atan2(target.x, -target.y)
	var forward := atan2(target.z, Vector2(target.x, target.y).length())
	var fold := atan2(SHIN * sin(knee), THIGH + SHIN * cos(knee))
	var thigh := Quaternion(Vector3.BACK, roll) * Quaternion(Vector3.RIGHT, -forward - fold)
	var shin := Quaternion(Vector3.RIGHT, knee)
	var shoe := Quaternion(Vector3.UP, 0.12 * s) * Quaternion(Vector3.RIGHT, pitch)
	var path := HIP + "/Leg" + side + "/LegRest/Thigh"
	_rotate(path, t, thigh)
	_rotate(path + "/Shin", t, shin)
	_rotate(path + "/Shin/Foot", t, (thigh * shin).inverse() * shoe)
