extends RefCounted
## Bake local joint transforms once. All distances are fractions of the avatar's
## height so exported AnimationPlayers work without the creator or an IK script.

const HIP := "Rig/Hips"
const CHEST := HIP + "/Chest"
const NECK := CHEST + "/Body/NeckPivot"
const RIGHT_HIP := HIP + "/LegR/LegRest"
const PART := HIP + "/SkirtPivot/Skirt/Pleats:Part"
const THIGH := 0.167
const SHIN := 0.165
const ANKLE := 0.069
const STANCE := 0.018
const HIP_Y := 0.4005
const REST_ARM := -0.23
const KICKS := ["low_kick", "mid_kick", "high_kick"]
const STRIKES := ["jab", "cross", "hook", "uppercut"] + KICKS
const ONE_SHOTS := ["jump", "wave", "crouch"] + STRIKES
const DURATIONS := {
	"idle": 4.0, "walk": 1.0, "jump": 1.05, "crouch": 1.5, "wave": 1.6,
	"fight_idle": 1.65, "jab": 0.43, "cross": 0.56, "hook": 0.62, "uppercut": 0.66,
	"low_kick": 0.68, "mid_kick": 0.78, "high_kick": 0.90
}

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
		var samples := 40 if key in ["walk", "jump"] or key in STRIKES else 32
		for i in samples + 1:
			var phase := float(i) / samples
			_pose(key, phase, phase * _clip.length)
		library.add_animation(key, _clip)
	return library


## Keep the animation library usable on outfits without a lower garment.
## Only the final, optional blend shape track changes when swapping styles.
static func fit_hem(library: AnimationLibrary, enabled: bool) -> void:
	for key: StringName in library.get_animation_list():
		var clip := library.get_animation(key)
		var track := clip.find_track(PART, Animation.TYPE_BLEND_SHAPE)
		if not enabled:
			if track >= 0:
				clip.remove_track(track)
			continue
		if track >= 0:
			continue
		track = clip.add_track(Animation.TYPE_BLEND_SHAPE)
		clip.track_set_path(track, PART)
		clip.blend_shape_track_insert_key(track, 0, 0)
		# Part the front pleat before the knee rises. Keep it clear
		# through the retraction and close it on return to guard.
		if key in KICKS:
			for i in range(1, 40):
				var phase := i / 40.0
				var weight := smoothstep(0.015, 0.225, phase) * (1.0 - smoothstep(0.82, 0.995, phase))
				clip.blend_shape_track_insert_key(track, clip.length * phase, weight)
		clip.blend_shape_track_insert_key(track, clip.length, 0)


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
	if key == "fight_idle" or key in STRIKES:
		_fight_pose(key, phase, t)
		return
	_clip.position_track_insert_key(_track(RIGHT_HIP, Animation.TYPE_POSITION_3D), t, Vector3.ZERO)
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
			# A complete squat: lower under control, hold briefly, then rise
			# back upright. The curve starts and ends at zero so the return
			# pose matches the neutral stance.
			var descend := smoothstep(0.02, 0.24, phase)
			var rise := smoothstep(0.36, 0.84, phase)
			bend = descend * (1.0 - rise)
			breath = 0.002 * (1.0 - cos(cycle))
			reach = 0.95 * bend
			elbow = 0.56 * bend
			spread = 0.12 * bend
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
	# Keep the hem off the floor and give bent knees room inside long skirts.
	var stride_flex := absf(swing) * 0.3 + (0.18 if key == "walk" else 0.0)
	var flex := bend + tuck * 6.0
	var skirt := HIP + "/SkirtPivot"
	_rotate(skirt, t, Quaternion(Vector3.RIGHT, -0.36 * flex))
	_clip.position_track_insert_key(_track(skirt, Animation.TYPE_POSITION_3D), t,
		Vector3(0, 0.032, 0.018 * flex + 0.014 * stride_flex))
	_clip.scale_track_insert_key(_track(skirt, Animation.TYPE_SCALE_3D), t,
		Vector3(1, 1.0 - 0.39 * bend, 1.0 + 0.49 * flex + stride_flex))
	var flutter := 0.025 * sin(cycle) + 0.14 * swing + lift * 1.4
	_rotate(CHEST + "/CapePivot", t, Quaternion.from_euler(Vector3(0.053 + flutter, 0, swing * 0.1)))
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


## All attacks start and end in the same pose as frame zero of fight_idle.
## The shared time curves keep the weight shift ahead of the striking limb.
func _fight_pose(key: String, phase: float, t: float) -> void:
	var kick := key in KICKS
	var guard := key == "fight_idle"
	var cycle := phase * TAU
	var sway := sin(cycle) if guard else 0.0
	var bounce := sin(cycle * 2.0) if guard else 0.0
	var load_up := 0.0
	var drive := 0.0
	var lift := 0.0
	var snap := 0.0
	var height := 0.0
	if kick:
		height = KICKS.find(key) * 0.5
		load_up = _pulse(phase, 0.0, 0.13, 0.33)
		lift = _pulse(phase, 0.08, 0.35, 0.95, 0.69)
		snap = _pulse(phase, 0.33, 0.51, 0.76, 0.55)
		drive = _pulse(phase, 0.015, 0.36, 1.0, 0.66)
	elif not guard:
		var fast := key == "jab"
		load_up = _pulse(phase, 0.0, 0.14 if fast else 0.24, 0.45)
		drive = _pulse(phase, 0.10 if fast else 0.2, 0.40 if fast else 0.49, 0.99)
		snap = _pulse(phase, 0.13 if fast else 0.25, 0.43 if fast else 0.53, 0.94, 0.56)

	var hips := Vector3(0.006 * sway, 0.357 + 0.004 * bounce, 0.007 * sway)
	var chest := Vector3(0.095 + 0.012 * bounce, 0.29 + 0.036 * sway, -0.013 * sway)
	var lead := key in ["jab", "hook"]
	var direction := 1.0 if lead else -1.0
	if kick:
		hips += Vector3(-0.072 * drive, 0.022 * drive - 0.023 * load_up, 0.058 * drive)
		chest += Vector3(0.085 * load_up - (0.21 + 0.28 * height) * drive,
			-0.48 * drive, 0.14 * drive)
	elif not guard:
		var uppercut := key == "uppercut"
		var twist := 0.34 if key == "jab" else (0.65 if lead else 0.84)
		hips += Vector3(direction * (0.017 * drive - 0.013 * load_up),
			(0.01 * drive if uppercut else 0.0) - (0.049 if uppercut else 0.014) * load_up,
			0.029 * drive - 0.014 * load_up)
		chest += Vector3(0.11 * load_up + (-0.12 if uppercut else 0.079) * drive,
			direction * (twist * drive - 0.20 * load_up), direction * (0.12 * load_up - 0.09 * drive))

	# Lead with the kicking hip so the thigh clears the sash on high kicks.
	var lead_hip := Vector3(0.016, -0.014, 0.064) * height * lift
	_clip.position_track_insert_key(_track(RIGHT_HIP, Animation.TYPE_POSITION_3D), t, lead_hip)
	var torso := Quaternion.from_euler(chest)
	_clip.position_track_insert_key(_track(HIP, Animation.TYPE_POSITION_3D), t, hips)
	_clip.position_track_insert_key(_track(CHEST, Animation.TYPE_POSITION_3D), t, Vector3.ZERO)
	_rotate(CHEST, t, torso)
	_rotate(NECK, t, Quaternion.from_euler(Vector3(0.105 - chest.x * 0.88, -chest.y * 0.87, -chest.z * 0.64)))
	var skirt := HIP + "/SkirtPivot"
	_rotate(skirt, t, Quaternion.from_euler(Vector3(-0.065 + 0.065 * lift, 0, -0.045 * lift)))
	_clip.position_track_insert_key(_track(skirt, Animation.TYPE_POSITION_3D), t,
		Vector3(0, 0.032, 0.01 + 0.008 * lift))
	_clip.scale_track_insert_key(_track(skirt, Animation.TYPE_SCALE_3D), t,
		Vector3(1, 0.91 - 0.16 * lift, 1.18))
	_rotate(CHEST + "/CapePivot", t, Quaternion.from_euler(Vector3(
		0.11 + 0.026 * sway + lift * 0.46 + snap * 0.09, -chest.y * 0.15, -chest.z)))

	for side: String in ["L", "R"]:
		var s := -1.0 if side == "L" else 1.0
		_fight_arm(side, s, t, torso, key, load_up, snap, lift, bounce)
		var foot := Vector3(s * 0.047, ANKLE, -s * 0.085)
		var target := foot - hips
		if kick and side == "R" and lift > 0.0:
			# Interpolate the ankle target, not the joint angles. The latter
			# can swing the toe through the floor before the foot lifts.
			var chamber := -1.51 - height * 0.74
			var extension := -1.18 - height * 1.33
			var swing := lerpf(chamber, extension, snap)
			var shin := swing + lerpf(1.84, 0.105, snap)
			var reach := Vector3.DOWN.rotated(Vector3.RIGHT, swing) * THIGH
			reach += Vector3.DOWN.rotated(Vector3.RIGHT, shin) * SHIN
			var pitch := lerpf(0.22, -0.69 - 0.65 * height, snap) * lift
			_leg(side, s, t, target.lerp(reach, lift), pitch, lift)
		else:
			_leg(side, s, t, target, 0.0)


func _pulse(phase: float, start: float, peak: float, end: float, hold := 0.0) -> float:
	return smoothstep(start, peak, phase) * (1.0 - smoothstep(maxf(peak, hold), end, phase))


func _fight_arm(side: String, s: float, t: float, torso: Quaternion, key: String,
		load_up: float, snap: float, lift: float, bounce: float) -> void:
	# Express arm directions in character space so the free glove stays in
	# front of the face even when the shoulders turn through a strike.
	var left := side == "L"
	var upper := Vector3(s * 0.17, -0.52 + 0.04 * bounce, 0.86)
	var lower := Vector3(-s * 0.33, 0.77 - 0.035 * bounce, 0.60)
	if not left:
		upper = Vector3(0.26, -0.36 + 0.035 * bounce, 0.94)
		lower = Vector3(-0.43, 0.70, 0.67)
	var active := (left and key in ["jab", "hook"]) or (not left and key in ["cross", "uppercut"])
	var twist := 0.0
	if key in KICKS:
		upper = upper.lerp(Vector3(s * 0.89, -0.35, 0.38 if left else -0.41), lift)
		lower = lower.lerp(Vector3(s * 0.4, 0.48 if left else -0.72, 0.7), lift)
	elif active:
		match key:
			"jab", "cross":
				upper = upper.lerp(Vector3(s * 0.34, -0.87, 0.4), load_up * 0.53)
				upper = upper.lerp(Vector3(-s * 0.19, 0.16, 1), snap)
				lower = lower.lerp(Vector3(-s * 0.36, 0.27, 1), snap)
				twist = -s * 1.35 * snap
			"hook":
				upper = upper.lerp(Vector3(-0.89, -0.38, 0.22), load_up)
				upper = upper.lerp(Vector3(-0.61 + 0.53 * snap, 0.36, 0.93), snap)
				lower = lower.lerp(Vector3(0.97, 0.16, 0.43), snap)
				twist = 0.86 * snap
			"uppercut":
				upper = upper.lerp(Vector3(0.41, -0.93, -0.11), load_up)
				lower = lower.lerp(Vector3(-0.25, 0.18, 1), load_up)
				upper = upper.lerp(Vector3(-0.24, 0.28, 0.96), snap)
				lower = lower.lerp(Vector3(-0.29, 0.95, 0.55), snap)
				twist = 0.69 * snap
	else:
		upper += Vector3(s * 0.24, -0.15, 0.15) * snap
		lower += Vector3(s * 0.22, 0, 0.2) * snap

	var arm := CHEST + "/Arm" + side
	var fore := arm + "/ArmRest/UpperArm/Forearm"
	var rest := Quaternion.from_euler(Vector3(0.13, 0, s * 0.18))
	var shoulder := Quaternion(Vector3.DOWN, upper.normalized())
	var elbow := Quaternion(Vector3.DOWN, shoulder.inverse() * lower.normalized())
	_rotate(arm, t, torso.inverse() * shoulder * rest.inverse())
	_rotate(fore, t, elbow)
	_rotate(fore + "/Hand", t, Quaternion(Vector3.DOWN, twist))


func _leg(side: String, s: float, t: float, target: Vector3, pitch: float,
		lift := 0.0) -> void:
	# Solve the two links in the plane of the foot. Counter-rotate the ankle
	# so the sole stays level even as the knee flexes and the hips shift.
	var span := clampf(target.length(), 0.001 + absf(THIGH - SHIN), THIGH + SHIN)
	var knee := acos(clampf((span * span - THIGH * THIGH - SHIN * SHIN) / (2 * THIGH * SHIN), -1, 1))
	var roll := atan2(target.x, -target.y)
	# A raised leg passes above the hip. Keep the knee in the same plane
	# across that crossing, with a signed vertical component for the solver.
	var vertical := Vector2(target.x, target.y).length()
	if lift > 0.0:
		roll = lerpf(atan2(target.x, maxf(-target.y, 0.04)), 0.09, lift)
		vertical = -target.y
	var forward := atan2(target.z, vertical)
	var fold := atan2(SHIN * sin(knee), THIGH + SHIN * cos(knee))
	var thigh := Quaternion(Vector3.BACK, roll) * Quaternion(Vector3.RIGHT, -forward - fold)
	var shin := Quaternion(Vector3.RIGHT, knee)
	var shoe := Quaternion(Vector3.UP, 0.12 * s) * Quaternion(Vector3.RIGHT, pitch)
	var path := HIP + "/Leg" + side + "/LegRest/Thigh"
	_rotate(path, t, thigh)
	_rotate(path + "/Shin", t, shin)
	_rotate(path + "/Shin/Foot", t, (thigh * shin).inverse() * shoe)
