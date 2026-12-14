extends RefCounted
## Procedural parts share materials. Recolouring an outfit or changing an
## accessory doesn't require building the body again.

const M = preload("res://scripts/mesh_factory.gd")
var _ball := M.sphere(1.0)
var _skin := MaterialFactory.skin(Color.WHITE)
var _warm := MaterialFactory.skin(Color.WHITE)
var _freckles := MaterialFactory.skin(Color.WHITE)
var _hair := MaterialFactory.hair(Color.WHITE)
var _locks := MaterialFactory.hair(Color.WHITE)
var _brow := MaterialFactory.hair(Color.WHITE)
var _iris := MaterialFactory.eye(Color.WHITE)
var _ink := MaterialFactory.cloth(Color("231827"), 0.8)
var _white := MaterialFactory.eye_white()
var _pupil := MaterialFactory.pupil()
var _glint := MaterialFactory.glint()
var _top := MaterialFactory.cloth(Color.WHITE, 0.82)
var _rib := MaterialFactory.cloth(Color.WHITE, 0.9)
var _panel := MaterialFactory.cloth(Color.WHITE, 0.78)
var _pants := MaterialFactory.cloth(Color.WHITE, 0.89)
var _cuff := MaterialFactory.cloth(Color.WHITE, 0.81)
var _cream := MaterialFactory.cloth(Color("fff3d9"), 0.76)
var _gold := MaterialFactory.cloth(Color("ffac36"), 0.5)
var _rubber := MaterialFactory.cloth(Color("293147"), 0.86)
var _hair_root: Node3D
var _glasses: Node3D
var _cap: Node3D
var _hat_mount: Node3D
var _beard_mount: Node3D
var _beard := preload("res://scripts/facial_hair.gd").new()
var _gloves := preload("res://scripts/gloves.gd").new()
var _shoes := preload("res://scripts/footwear.gd").new()
var _hats := preload("res://scripts/headwear.gd").new()
var _hat := ""
var clothes := preload("res://scripts/outfits.gd").new()
var capes := preload("res://scripts/capes.gd").new()
var _style := ""
var _capped := false
var _crowned := false


func update_look(p: CharacterParams) -> void:
	_skin.albedo_color = p.skin
	_warm.albedo_color = p.skin.lerp(Color("cf5649"), 0.29)
	_freckles.albedo_color = p.skin.darkened(0.32)
	_hair.albedo_color = p.hair_color
	_locks.albedo_color = p.hair_color.lightened(0.055)
	_brow.albedo_color = p.hair_color.darkened(0.32)
	_iris.albedo_color = p.eye_color
	_top.albedo_color = p.top_color
	_rib.albedo_color = p.top_color.darkened(0.22)
	_panel.albedo_color = p.top_color.lightened(0.10)
	_pants.albedo_color = p.bottom_color
	_cuff.albedo_color = p.bottom_color.lightened(0.10)
	_glasses.visible = p.accessory == "glasses"
	_hats.tint(p.hat_color)
	_shoes.tint(p.shoe_color)
	_gloves.tint(p.glove_color)
	_beard.tint(p.beard_color)
	if _beard_mount.get_meta("style", "") != p.facial_hair:
		_beard.build(_beard_mount, p.facial_hair)
	clothes.tint(p.top_color)
	clothes.contrast.albedo_color = p.bottom_color
	capes.tint(p.cape_color)
	if _hat != p.hat:
		_hat = p.hat
		_cap.visible = _hat == "cap"
		_hats.build(_hat_mount, _hat)
	var crowned := _hat in ["sun", "ice", "tiara", "laurel"]
	var capped := _hat != "none" and not crowned
	if _style != p.hair_style or _capped != capped or _crowned != crowned:
		_crowned = crowned
		_style = p.hair_style
		_capped = capped
		_make_hair()
		if crowned:
			# Tuck the fringe and curls inside the open band.
			for lock in _hair_root.get_children():
				if lock.name.begins_with("Ponytail") or lock.name.begins_with("Tie") \
						or lock.name.begins_with("Nape") or lock.name.begins_with("Temple") \
						or lock.name.begins_with("Fringe") or lock.name.begins_with("Layer"):
					continue
				var fit := Vector3(0.90, 1.0, 0.87)
				lock.position *= fit
				lock.scale *= fit


func group(parent: Node, label: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	return node


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		if child is MeshInstance3D:
			child.free()


func _part(parent: Node, label: String, mesh: Mesh, mat: Material,
		pos := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.scale = size
	parent.add_child(node, true)
	return node


func _oval(parent: Node, label: String, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	return _part(parent, label, _ball, mat, pos, size)


func _curve(parent: Node, label: String, mat: Material, path: Array,
		radii: Vector4, flatten := 1.0) -> MeshInstance3D:
	return _part(parent, label, M.sweep(path[0], path[1], path[2], path[3], radii, flatten), mat)


func make_face(head: Node3D) -> Node3D:
	# A broad forehead, cheeks, a short jaw and a slightly forward chin.
	_part(head, "Face", M.profile([
		Vector4(0.09, -0.925, 0.10, 0.16), Vector4(0.34, -0.89, 0.37, 0.14),
		Vector4(0.55, -0.81, 0.56, 0.11), Vector4(0.72, -0.69, 0.70, 0.075),
		Vector4(0.845, -0.53, 0.81, 0.035), Vector4(0.925, -0.33, 0.875, 0),
		Vector4(0.947, -0.10, 0.90, -0.016), Vector4(0.96, 0.20, 0.91, -0.025),
		Vector4(0.924, 0.43, 0.88, -0.04), Vector4(0.835, 0.63, 0.79, -0.05),
		Vector4(0.68, 0.80, 0.66, -0.05), Vector4(0.48, 0.915, 0.48, -0.05),
		Vector4(0.25, 0.98, 0.25, -0.05), Vector4(0.04, 1, 0.04, -0.05)
	], 56, 0.9), _skin)
	var eyes := group(head, "Eyes")
	eyes.position.y = -0.108
	_freckles.metallic_specular = 0.0
	_warm.metallic_specular = 0.15
	_glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint.albedo_color = Color.WHITE
	for s: float in [-1.0, 1.0]:
		_oval(head, "Ear", _skin, Vector3(0.935 * s, -0.185, 0), Vector3(0.153, 0.211, 0.134))
		_oval(head, "InnerEar", _warm, Vector3(0.99 * s, -0.19, 0.088), Vector3(0.072, 0.115, 0.046))
		var eye := group(eyes, "Left" if s < 0 else "Right")
		eye.position = Vector3(0.358 * s, 0, 0.826)
		eye.rotation.y = s * 0.31
		_oval(eye, "Lash", _ink, Vector3(0, 0.016, 0.003), Vector3(0.176, 0.215, 0.054))
		_oval(eye, "White", _white, Vector3(0, -0.005, 0.014), Vector3(0.17, 0.205, 0.062))
		_oval(eye, "IrisRing", _ink, Vector3(-s * 0.012, 0.005, 0.044), Vector3(0.135, 0.177, 0.059))
		_oval(eye, "Iris", _iris, Vector3(-s * 0.012, -0.004, 0.059), Vector3(0.123, 0.16, 0.052))
		_oval(eye, "Pupil", _pupil, Vector3(-s * 0.013, 0.023, 0.081), Vector3(0.099, 0.13, 0.044))
		_oval(eye, "Catchlight", _glint, Vector3(-0.053, 0.086, 0.12), Vector3.ONE * 0.041)
		_oval(eye, "Spark", _glint, Vector3(0.048, -0.057, 0.119), Vector3.ONE * 0.016)
		_curve(head, "Brow", _brow, [Vector3(s * 0.195, 0.205, 0.878), Vector3(s * 0.285, 0.284, 0.87),
			Vector3(s * 0.46, 0.295, 0.80), Vector3(s * 0.56, 0.185, 0.738)], Vector4(0.017, 0.068, 0.048, 0.004))
		for spot: Vector3 in [Vector3(0.476, -0.374, 0.773), Vector3(0.56, -0.408, 0.708), Vector3(0.617, -0.348, 0.691)]:
			spot.x *= s
			_oval(head, "Freckle", _freckles, spot, Vector3(0.019, 0.019, 0.012)).rotation.y = s * 0.56
	_oval(head, "Nose", _warm, Vector3(0, -0.285, 0.878), Vector3(0.098, 0.076, 0.094))
	_curve(head, "Smile", _ink, [Vector3(-0.224, -0.474, 0.837), Vector3(-0.14, -0.606, 0.866),
		Vector3(0.135, -0.615, 0.866), Vector3(0.235, -0.461, 0.837)], Vector4(0.009, 0.03, 0.03, 0.008))
	_hair_root = group(head, "Hair")
	_make_accessories(head)
	return eyes


func _make_accessories(head: Node3D) -> void:
	_glasses = group(head, "Glasses")
	for s: float in [-1.0, 1.0]:
		var rim := _part(_glasses, "Frame", M.torus(0.24, 0.274), _rubber, Vector3(s * 0.355, -0.104, 1.004))
		rim.rotation = Vector3(PI/2, s * 0.22, 0)
		_curve(_glasses, "Temple", _rubber, [Vector3(s * 0.61, -0.06, 0.95), Vector3(s * 0.92, 0.01, 0.66),
			Vector3(s * 1.01, 0.02, 0.29), Vector3(s * 0.98, -0.015, 0)], Vector4.ONE * 0.022)
		_oval(_glasses, "Hinge", _gold, Vector3(s * 0.612, -0.061, 0.958), Vector3.ONE * 0.033)
	_curve(_glasses, "Bridge", _rubber, [Vector3(-0.114, -0.06, 1.06), Vector3(-0.04, 0.005, 1.08),
		Vector3(0.04, 0.005, 1.08), Vector3(0.114, -0.06, 1.06)], Vector4.ONE * 0.021)
	_hat_mount = group(head, "Headwear")
	_beard_mount = group(head, "FacialHair")
	_cap = group(head, "Cap")
	_part(_cap, "Crown", M.profile([Vector4(1.103, 0.34, 1.096, -0.04), Vector4(1.10, 0.54, 1.091, -0.04),
		Vector4(1.006, 0.79, 0.99, -0.045), Vector4(0.77, 0.996, 0.78, -0.05), Vector4(0.47, 1.13, 0.46, -0.05),
		Vector4(0.07, 1.197, 0.07, -0.05)]), _hats.fabric)
	_oval(_cap, "Button", _hats.shadow, Vector3(0, 1.20, -0.05), Vector3(0.09, 0.05, 0.09))
	_oval(_cap, "Visor", _hats.shadow, Vector3(0, 0.374, 0.808), Vector3(0.91, 0.056, 0.653)).rotation.x = 0.08
	_oval(_cap, "Patch", _cream, Vector3(0, 0.699, 0.994), Vector3(0.18, 0.174, 0.046)).rotation.x = -0.34
	_oval(_cap, "Sun", _gold, Vector3(0, 0.70, 1.03), Vector3(0.106, 0.103, 0.027)).rotation.x = -0.34

func _make_hair() -> void:
	_clear(_hair_root)
	if _style == "bald":
		return
	var root := _hair_root
	var long_hair := _style in ["long", "bob"]
	# Wrap around the back of the skull and leave the entire face clear.
	_oval(root, "Nape", _hair, Vector3(0, 0.092, -0.355), Vector3(1.005, 0.994, 0.723))
	for s: float in [-1.0, 1.0]:
		_oval(root, "Temple", _hair, Vector3(s * 0.858, 0.33, 0.104), Vector3(0.172, 0.47, 0.487)).rotation.z = s * 0.11
		_curve(root, "Sideburn", _hair, [Vector3(s * 0.755, 0.50, 0.38), Vector3(s * 0.95, 0.37, 0.40),
			Vector3(s * 0.90, 0.06, 0.413), Vector3(s * 0.87, -0.156, 0.372)], Vector4(0.137, 0.172, 0.101, 0.012))
	if long_hair:
		var end := -1.56 if _style == "long" else -0.79
		for i in range(-5, 6):
			var a := i * 0.267
			var x := sin(a)
			var z := -cos(a)
			_curve(root, "Layer", _locks if i % 3 == 0 else _hair,
				[Vector3(x * 0.71, 0.68, z * 0.65), Vector3(x * 1.03, 0.03, z * 1.01),
				Vector3(x * 0.95, end * 0.83, z * 0.96), Vector3(x * 0.92, end+0.09 * cos(i * 1.9), z * 0.76)],
				Vector4(0.163, 0.236, 0.25, 0.056))
		for s: float in [-1.0, 1.0]:
			_curve(root, "Fringe", _hair, [Vector3(s * 0.58, 0.665, 0.54), Vector3(s * 1.02, 0.366, 0.45),
				Vector3(s * 1.01, end * 0.74, 0.39), Vector3(s * 0.776, end * 0.94, 0.383)], Vector4(0.18, 0.265, 0.20, 0.006))
	if _style == "ponytail":
		_curve(root, "Ponytail", _hair, [Vector3(0, 0.55, -0.85), Vector3(0, 1.02, -1.55),
			Vector3(0, -0.56, -1.29), Vector3(0, -1.03, -1.56)], Vector4(0.17, 0.66, 0.32, 0.012))
		_oval(root, "Tie", _gold, Vector3(0, 0.595, -0.969), Vector3(0.282, 0.268, 0.142))
	if _capped:
		for piece in root.get_children():
			if not piece.name.begins_with("Ponytail") and not piece.name.begins_with("Tie"):
				piece.scale *= Vector3(0.96, 0.93, 0.96)
		return
	_oval(root, "Crown", _hair, Vector3(0, 0.56, -0.012), Vector3(1.028, 0.61, 0.963))
	if _style == "curly":
		for i in 30:
			var a := i * 2.39996
			var polar := 0.245 + 1.12 * sqrt(float(i)/30.0)
			var r := 0.262 + 0.036 * sin(i * 1.61)
			_oval(root, "Curl", _locks if i % 4 == 0 else _hair,
				Vector3(cos(a) * sin(polar) * 0.928, 0.255+0.832 * cos(polar), sin(a) * sin(polar) * 0.911),
				Vector3(r, r * 1.05, r))
		return
	# Asymmetrical swept fringe with overlapping, individually tapered locks.
	_curve(root, "Sweep", _hair, [Vector3(0.53, 0.73, 0.506), Vector3(0.267, 0.71, 0.924),
		Vector3(-0.48, 0.60, 0.913), Vector3(-0.826, 0.249, 0.558)], Vector4(0.22, 0.40, 0.195, 0.009), 0.77)
	_curve(root, "Quiff", _locks, [Vector3(0.573, 0.768, 0.42), Vector3(0.182, 1.325, 0.574),
		Vector3(-0.34, 0.62, 0.954), Vector3(-1.021, 0.57, 0.391)], Vector4(0.15, 0.456, 0.32, 0.008), 0.92)
	_curve(root, "Part", _hair, [Vector3(0.36, 0.862, 0.54), Vector3(0.738, 1.074, 0.53),
		Vector3(0.93, 0.404, 0.523), Vector3(0.851, 0.195, 0.452)], Vector4(0.115, 0.385, 0.18, 0.008))
	_curve(root, "Crest", _hair, [Vector3(0.41, 0.91, 0.125), Vector3(0.03, 1.323, 0.241),
		Vector3(-0.43, 1.184, 0.378), Vector3(-0.753, 1.174, 0.29)], Vector4(0.156, 0.257, 0.106, 0.003))


func make_top(root: Node3D, outfit: String) -> void:
	_clear(root)
	_part(root, "Neck", M.capsule(0.05, 0.16), _skin, Vector3(0, 0.308, 0))
	_part(root, "Hoodie" if outfit == "hoodie" else "Bodice", M.profile([
		Vector4(0.116, 0, 0.081, 0), Vector4(0.129, 0.016, 0.089, 0.001),
		Vector4(0.138, 0.035, 0.099, 0.002), Vector4(0.134, 0.085, 0.097, 0.006),
		Vector4(0.129, 0.121, 0.093, 0.005), Vector4(0.132, 0.169, 0.094, 0.003),
		Vector4(0.143, 0.221, 0.101, 0), Vector4(0.145, 0.251, 0.094, -0.003),
		Vector4(0.133, 0.27, 0.084, -0.005), Vector4(0.068, 0.292, 0.068, 0)
	], 40, 0.84), _top)
	if outfit != "hoodie":
		clothes.top(root, outfit)
		return
	_part(root, "Waistband", M.profile([Vector4(0.123, -0.004, 0.088, 0),
		Vector4(0.13, 0.001, 0.093, 0), Vector4(0.131, 0.019, 0.094, 0.001),
		Vector4(0.128, 0.021, 0.092, 0.001)], 36, 0.84), _rib)
	_oval(root, "Hood", _rib, Vector3(0, 0.252, -0.081), Vector3(0.129, 0.068, 0.067)).rotation.x = -0.42
	_part(root, "Collar", M.torus(0.063, 0.125), _top, Vector3(0, 0.284, -0.005),
		Vector3(1, 0.85, 0.89)).rotation.x = 0.26
	_part(root, "Pocket", M.profile([Vector4(0.088, 0.032, 0.017, 0.087),
		Vector4(0.092, 0.064, 0.02, 0.088), Vector4(0.06, 0.106, 0.017, 0.086),
		Vector4(0.056, 0.116, 0.017, 0.086)], 36, 0.7), _panel)
	for s: float in [-1.0, 1.0]:
		_curve(root, "Binding", _rib, [Vector3(s * 0.09, 0.058, 0.094), Vector3(s * 0.077, 0.064, 0.10),
			Vector3(s * 0.062, 0.091, 0.10), Vector3(s * 0.057, 0.11, 0.097)], Vector4.ONE * 0.0035)
		var end := 0.153 if s > 0 else 0.167
		_oval(root, "Eyelet", _rib, Vector3(0.029 * s, 0.262, 0.103), Vector3.ONE * 0.009)
		_curve(root, "Drawstring", _cream, [Vector3(0.029 * s, 0.262, 0.105), Vector3(0.038 * s, 0.224, 0.121),
			Vector3(0.017 * s, 0.203, 0.11), Vector3(0.025 * s, end, 0.109)], Vector4.ONE * 0.0037)
		_part(root, "Tip", M.capsule(0.0046, 0.017), _gold, Vector3(s * 0.025, end, 0.109))
	_oval(root, "Patch", _cream, Vector3(0.079, 0.204, 0.090), Vector3(0.026, 0.026, 0.004)).rotation.y = 0.39
	_oval(root, "Sun", _gold, Vector3(0.085, 0.211, 0.092), Vector3(0.010, 0.010, 0.004)).rotation.y = 0.39
	_curve(root, "Peak", _rubber, [Vector3(0.062, 0.197, 0.101), Vector3(0.076, 0.216, 0.098),
		Vector3(0.076, 0.199, 0.099), Vector3(0.098, 0.197, 0.087)], Vector4(0.001, 0.009, 0.007, 0.001), 0.38)


func make_arm(arm: Dictionary, s: float, p: CharacterParams) -> void:
	var outfit := p.outfit
	var length := p.sleeve_length
	# Leave the cuff visible below a flared sleeve, even at full length.
	if outfit in CharacterParams.Wardrobe.ROBES and p.gloves != "none":
		length = minf(length, _gloves.sleeve_limit(p.gloves))
	_clear(arm.upper)
	_clear(arm.fore)
	_part(arm.upper, "Upper", M.capsule(0.036, 0.201), _skin, Vector3(0, -0.065, 0))
	_part(arm.fore, "ForearmSkin", M.profile([Vector4(0.024, -0.128, 0.025, 0),
		Vector4(0.026, -0.092, 0.027, 0), Vector4(0.035, -0.045, 0.035, 0),
		Vector4(0.036, 0, 0.036, 0), Vector4(0.03, 0.018, 0.03, 0)]), _skin)
	var drop := length * 0.242
	if length > 0.025:
		var end := minf(drop, 0.141)
		_part(arm.upper, "Sleeve", M.profile([
			Vector4(0.046, -end, 0.048, 0), Vector4(0.050, -end * 0.76, 0.053, 0),
			Vector4(0.053, -end * 0.38, 0.057, 0), Vector4(0.054, 0, 0.058, 0),
			Vector4(0.047, 0.023, 0.053, 0), Vector4(0.032, 0.037, 0.042, 0),
			Vector4(0.014, 0.043, 0.025, 0)]), _top)
		if end > 0.095 and outfit == "hoodie":
			_part(arm.upper, "Stripe", M.profile([Vector4(0.0535, -0.079, 0.0575, 0),
				Vector4(0.054, -0.065, 0.058, 0)]), _cream)
			_part(arm.upper, "Piping", M.profile([Vector4(0.054, -0.059, 0.058, 0),
				Vector4(0.0545, -0.054, 0.0585, 0)]), _gold)
		var cuff_parent: Node3D = arm.upper
		var cuff_y := -drop
		if drop > 0.141:
			# A rounded elbow closes the outside of the sleeve at full flexion.
			_oval(arm.fore, "Elbow", _top, Vector3.ZERO, Vector3(0.046, 0.047, 0.048))
			cuff_parent = arm.fore
			cuff_y = 0.131 - drop
			_part(arm.fore, "LowerSleeve", M.profile([Vector4(0.039, cuff_y, 0.041, 0),
				Vector4(0.047, cuff_y * 0.72, 0.048, 0), Vector4(0.046, 0, 0.048, 0),
				Vector4(0.043, 0.026, 0.044, 0)]), _top)
		var r := 0.048 - 0.01 * smoothstep(0.14, 0.242, drop)
		_part(cuff_parent, "Ribbing", M.profile([Vector4(r, -0.013, r+0.002, 0),
			Vector4(r+0.002, -0.011, r+0.004, 0), Vector4(r+0.002, 0.009, r+0.004, 0)]),
			_rib, Vector3(0, cuff_y, 0))
	if outfit != "hoodie":
		clothes.sleeve(arm, outfit, length)


func make_hand(arm: Dictionary, side: float, style: String) -> void:
	_gloves.build(arm.hand, style, side, _skin)


func make_leg(leg: Dictionary, width: float, side: float, p: CharacterParams) -> void:
	var under_skirt := CharacterParams.Wardrobe.has_skirt(p.outfit)
	var length := p.bottom_length
	_shoes.build(leg, p.footwear, side, width, _skin, _top)
	# Fold tall boots down beneath ankle-length hems to clear the swinging shin.
	var long_hem := p.outfit in CharacterParams.Wardrobe.ROBES or p.outfit in ["ball", "winter"]
	leg.boot.scale.y = 1.0 - 0.72 * smoothstep(0.55, 1.0, length) if long_hem else 1.0
	_clear(leg.thigh)
	_clear(leg.shin)
	var stretch := Vector3(width, 1, 1)
	# Skirt length is independent of the fitted leggings underneath.
	if under_skirt:
		stretch *= Vector3(0.87, 1, 0.83)
	var hem := 0.305 if under_skirt else lerpf(0.113, 0.305, length)
	var knee := minf(0.178, hem)
	# Taper the concealed waistband so it stays inside the skirt during bends.
	var fit := 0.65 if under_skirt else 1.0
	_part(leg.thigh, "Trousers", M.profile([
		Vector4(0.052, -knee, 0.059, 0), Vector4(0.058, -knee * 0.7, 0.067, 0),
		Vector4(0.066 * fit, -0.036, 0.077 * fit, -0.002), Vector4(0.067 * fit, 0.022, 0.082 * fit, -0.002),
		Vector4(0.047 * fit, 0.05 * fit, 0.065 * fit, 0)], 32, 0.9), _pants, Vector3.ZERO, stretch)
	if hem < 0.206:
		_part(leg.thigh, "Knee", M.capsule(0.043, 0.191), _skin, Vector3(0, -0.114, 0), stretch)
	if hem < 0.30:
		_part(leg.shin, "Calf", M.profile([Vector4(0.032, -0.167, 0.033, 0),
			Vector4(0.034, -0.105, 0.035, 0), Vector4(0.043, -0.052, 0.045, -0.004),
			Vector4(0.043, 0, 0.044, 0)]), _skin, Vector3.ZERO, stretch)
	if hem > 0.178:
		# The two trouser sections separate at the front during a deep bend.
		_oval(leg.shin, "Knee", _pants, Vector3.ZERO, Vector3(0.052, 0.056, 0.059) * stretch)
		var lower := 0.167-hem
		_part(leg.shin, "LowerLeg", M.profile([Vector4(0.048, lower, 0.05, 0),
			Vector4(0.051, lower * 0.68, 0.055, -0.003), Vector4(0.051, 0, 0.058, 0),
			Vector4(0.051, 0.021, 0.054, 0)]), _pants, Vector3.ZERO, stretch)
	if not under_skirt and (p.footwear not in _shoes.BOOTS or hem < 0.204):
		var end := -hem if hem <= 0.178 else 0.167-hem
		_part(leg.thigh if hem <= 0.178 else leg.shin, "TurnUp", M.profile([
			Vector4(0.054, -0.012, 0.059, 0), Vector4(0.056, -0.009, 0.062, 0),
			Vector4(0.057, 0.012, 0.063, 0), Vector4(0.054, 0.014, 0.059, 0)]), _cuff, Vector3(0, end, 0), stretch)
