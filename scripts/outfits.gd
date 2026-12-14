extends "res://scripts/wardrobe_parts.gd"
## The jacket or bodice moves with the chest. The lower garment hangs from
## a second pivot at the hips, independent of torso length and forward lean.
# Each material has a closed and an open surface with identical topology.
const SEAM := PI / 12.0
var _panels := {}
var contrast := _cloth("33405e")


func _belt(y: float, thickness: float, mat: Material, width := 0.14) -> void:
	part("Sash", M.profile([Vector4(width, y, width * 0.79, 0.003),
		Vector4(width, y + thickness, width * 0.79, 0.003)], 36, 0.84), mat)


func _buttons(x: float, start: float, count: int, mat: Material) -> void:
	for i in count:
		oval("Button", mat, Vector3(x, start - 0.039 * i, 0.106 - absf(x) * 0.12), Vector3(0.009, 0.009, 0.006))


func _collar(mat: Material, r := 0.101) -> void:
	part("Collar", M.torus(0.052, r), mat, Vector3(0, 0.277, 0), Vector3(1, 0.77, 0.91)).rotation.x = 0.22


func _lapels(mat: Material, end: float) -> void:
	for s: float in [-1, 1]:
		sweep("Lapel", mat, [Vector3(s * 0.082, 0.277, 0.071), Vector3(s * 0.068, 0.244, 0.104),
			Vector3(s * 0.04, end + 0.027, 0.105), Vector3(0, end, 0.107)], Vector4(0.017, 0.033, 0.012, 0.002), 0.33)


func _bow(pos: Vector3, mat: Material) -> void:
	for s: float in [-1, 1]:
		oval("Ribbon", mat, pos + Vector3(s * 0.026, 0, 0), Vector3(0.027, 0.018, 0.012)).rotation.z = s * 0.42
		bar("Tail", mat, pos, pos + Vector3(s * 0.022, -0.04, 0), 0.006)
	oval("Knot", gold, pos + Vector3(0, 0, 0.012), Vector3.ONE * 0.012)


func _flower(pos: Vector3, size: float, angle := 0.0) -> void:
	for i in 5:
		var a := i * TAU / 5
		oval("Petal", cream, pos + Vector3(sin(a), cos(a), 0).rotated(Vector3.UP, angle) * size,
			Vector3(0.52, 0.81, 0.35) * size).rotation = Vector3(0, angle, -a)
	oval("Heart", gold, pos + Vector3(0, 0, size * 0.32).rotated(Vector3.UP, angle), Vector3.ONE * 0.63 * size)


func _pockets(y: float, mat: Material) -> void:
	for s: float in [-1, 1]:
		var center := Vector3(0.068 * s, y, 0.093)
		box("Pocket", mat, center, Vector3(0.058, 0.048, 0.012)).rotation.y = s * 0.32
		box("Flap", light, center + Vector3(0, 0.018, 0.006), Vector3(0.062, 0.017, 0.012)).rotation.y = s * 0.32
		oval("Snap", silver, center + Vector3(0, 0.013, 0.015), Vector3.ONE * 0.005)


func top(parent: Node3D, id: String) -> void:
	# The fitted shirt and neck are already in place.
	root = parent
	if Catalog.has_skirt(id):
		_belt(0.024, 0.051, contrast, 0.145)
		_belt(0.071, 0.007, gold, 0.147)
	match id:
		"astral":
			_collar(shadow)
			_lapels(gold, 0.12)
			star(Vector3(0, 0.188, 0.111), 0.046, gold)
			for i in 3:
				jewel(Vector3(0, 0.146 - 0.028 * i, 0.107), 0.012, cream)
		"monk":
			_collar(contrast)
			for s: float in [-1, 1]:
				bar("Wrap", cream if s>0 else shadow, Vector3(-s * 0.075, 0.28, 0.084),
					Vector3(s * 0.094, 0.083, 0.107), 0.014)
			_belt(0.028, 0.058, leather, 0.149)
			_bow(Vector3(0.059, 0.071, 0.124), red)
		"oracle":
			_collar(gold, 0.127)
			for i in range(-4, 5):
				var a := i * 0.26
				jewel(Vector3(0.116 * sin(a), 0.202 + 0.033 * absf(a), 0.114 * cos(a)), 0.024, gem if i % 2 else gold, a)
			jewel(Vector3(0, 0.133, 0.101), 0.047, gold)
		"scholar":
			_lapels(cream, 0.18)
			_bow(Vector3(0, 0.24, 0.117), red)
			for s: float in [-1, 1]:
				box("Stole", contrast, Vector3(s * 0.067, 0.163, 0.094), Vector3(0.04, 0.21, 0.012)).rotation.y = s * 0.36
				star(Vector3(s * 0.067, 0.101, 0.103), 0.018, gold, s * 0.36)
		"ember":
			_collar(red, 0.119)
			for i in range(-2, 3):
				var x := i * 0.036
				var y := 0.23 - 0.017 * absf(i)
				sweep("Flame", gold if i % 2 else red, [Vector3(x, 0.084, 0.114), Vector3(x - 0.042, 0.115, 0.11),
					Vector3(x + 0.043, y - 0.012, 0.108), Vector3(x, y, 0.097)], Vector4(0.007, 0.028, 0.014, 0.001), 0.32)
		"ball":
			_collar(cream)
			for i in range(-5, 6):
				var a := i * 0.136
				oval("Pearl", cream, Vector3(0.123 * sin(a), 0.213 + 0.038 * a * a, 0.105 * cos(a)), Vector3.ONE * 0.008)
			_bow(Vector3(0, 0.069, 0.131), light)
		"garden":
			_collar(light)
			_flower(Vector3(0.062, 0.208, 0.097), 0.02)
			_bow(Vector3(-0.054, 0.062, 0.114), red)
		"sailor":
			_lapels(contrast, 0.167)
			_bow(Vector3(0, 0.197, 0.119), red)
			for s: float in [-1, 1]:
				_buttons(s * 0.044, 0.141, 2, gold)
		"ballet":
			_lapels(light, 0.201)
			for i in 3:
				for s: float in [-1, 1]:
					bar("Lacing", cream, Vector3(s * 0.036, 0.092 + i * 0.034, 0.107),
						Vector3(-s * 0.036, 0.126 + i * 0.034, 0.107), 0.003)
			_bow(Vector3(0, 0.086, 0.11), cream)
		"winter":
			_collar(cream, 0.133)
			for i in 3:
				oval("Pom", cream, Vector3(0, 0.211 - i * 0.049, 0.101), Vector3.ONE * 0.017)
		"aviator":
			_collar(cream, 0.129)
			_belt(0, 0.041, leather)
			bar("Zip", gold, Vector3(0, 0.038, 0.107), Vector3(0, 0.27, 0.1), 0.005)
			_pockets(0.104, leather)
			star(Vector3(0.068, 0.209, 0.097), 0.031, gold, 0.31)
		"denim":
			_lapels(light, 0.199)
			_pockets(0.187, shadow)
			_buttons(0, 0.19, 5, silver)
			_belt(0, 0.024, shadow)
		"varsity":
			_collar(contrast)
			_belt(0, 0.035, contrast)
			_belt(0.012, 0.006, cream, 0.141)
			_buttons(0, 0.24, 6, cream)
			star(Vector3(0.068, 0.209, 0.098), 0.037, cream, 0.32)
			for s: float in [-1, 1]:
				bar("Seam", cream, Vector3(s * 0.065, 0.067, 0.096), Vector3(s * 0.104, 0.116, 0.072), 0.006)
		"trench":
			_lapels(shadow, 0.137)
			_belt(0.05, 0.037, leather)
			box("Buckle", gold, Vector3(0, 0.069, 0.113), Vector3(0.045, 0.036, 0.009))
			for s: float in [-1, 1]:
				_buttons(s * 0.04, 0.193, 3, dark)
		"biker":
			_lapels(dark, 0.153)
			bar("Zipper", silver, Vector3(0.055, 0.019, 0.106), Vector3(-0.05, 0.247, 0.109), 0.005)
			_belt(0, 0.03, dark)
			for s: float in [-1, 1]:
				bar("ZipPocket", silver, Vector3(s * 0.083, 0.076, 0.087), Vector3(s * 0.052, 0.115, 0.104), 0.004)
				oval("Stud", silver, Vector3(s * 0.066, 0.243, 0.104), Vector3.ONE * 0.009)
		"paladin":
			_collar(gold)
			for i in 3:
				_belt(0.017 + i * 0.043, 0.037, silver, 0.142 - i * 0.003)
			oval("Breastplate", silver, Vector3(0, 0.198, 0.074), Vector3(0.125, 0.083, 0.047))
			star(Vector3(0, 0.2, 0.122), 0.055, gold)
			jewel(Vector3(0, 0.2, 0.14), 0.025, gem)
		"forester":
			_collar(shadow, 0.123)
			bar("Baldric", leather, Vector3(-0.084, 0.267, 0.089), Vector3(0.088, 0.043, 0.109), 0.017)
			_belt(0.021, 0.038, leather)
			box("Clasp", gold, Vector3(0, 0.042, 0.114), Vector3(0.043, 0.035, 0.01))
			oval("Leaf", leaf, Vector3(-0.046, 0.216, 0.117), Vector3(0.016, 0.04, 0.009)).rotation.z = -0.61
		"captain":
			_collar(contrast)
			for i in 4:
				var y := 0.107 + i * 0.04
				bar("Braid", gold, Vector3(-0.067, y, 0.104), Vector3(0.067, y, 0.104), 0.005)
			for s: float in [-1, 1]:
				_buttons(s * 0.068, 0.225, 4, gold)
			_belt(0.018, 0.043, red)
		"alchemist":
			_collar(cream)
			for s: float in [-1, 1]:
				bar("Strap", leather, Vector3(s * 0.056, 0.272, 0.082), Vector3(s * 0.064, 0.185, 0.106), 0.012)
			box("Apron", leather, Vector3(0, 0.097, 0.099), Vector3(0.159, 0.216, 0.021))
			for i in range(-1, 2):
				var x := i * 0.046
				oval("Vial", gem if i == 0 else red, Vector3(x, 0.12, 0.119), Vector3(0.019, 0.025, 0.014))
				bar("Cork", gold, Vector3(x, 0.144, 0.123), Vector3(x, 0.153, 0.123), 0.009)
		"bard":
			_collar(cream, 0.125)
			_lapels(contrast, 0.093)
			for i in range(-4, 5):
				oval("Ruff", cream, Vector3(i * 0.023, 0.259, 0.087 - 0.002 * i * i), Vector3(0.024, 0.029, 0.027))
			jewel(Vector3(0, 0.226, 0.12), 0.027, red)
			_buttons(0, 0.177, 4, gold)


func sleeve(arm: Dictionary, id: String, sleeve_length: float) -> void:
	root = arm.upper
	var end := minf(0.141, 0.242 * sleeve_length)
	if id in ["paladin", "captain", "ball", "garden", "bard", "winter"]:
		var mat := light
		match id:
			"paladin": mat = silver
			"captain": mat = gold
			"winter": mat = cream
		var puff := oval("Shoulder", mat, Vector3(0, -0.006, 0), Vector3(0.068, 0.061, 0.071))
		if id == "captain": puff.scale.y = 0.038
	if end < 0.04:
		return
	if id in ["varsity", "sailor", "aviator", "denim", "captain", "paladin"] or Catalog.has_skirt(id):
		var mat := gold if id in ["captain", "paladin", "oracle", "astral", "ember"] else cream
		var r := 0.055 if id != "winter" else 0.062
		part("Braid", M.torus(r - 0.007, r + 0.003), mat, Vector3(0, -end * 0.8, 0), Vector3(1, 1.52, 1.045))
	if id in Catalog.ROBES and sleeve_length > 0.65:
		root = arm.fore
		var y := 0.131 - sleeve_length * 0.242
		part("BellSleeve", M.profile([Vector4(0.069, y, 0.069, 0), Vector4(0.052, y * 0.5, 0.055, 0),
			Vector4(0.047, 0, 0.049, 0)]), fabric)
		part("BellEdge", M.torus(0.06, 0.071), gold, Vector3(0, y, 0))


func skirt(parent: Node3D, id: String, length: float) -> void:
	var pleats: MeshInstance3D = parent.get_node("Pleats")
	var opening := pleats.get_blend_shape_value(0) if pleats.mesh != null else 0.0
	parent.set_meta("style", id)
	# Build the trim in local space, then batch it with the moving cloth.
	root = Node3D.new()
	_cut_skirt(id, length)
	for ornament: MeshInstance3D in root.get_children():
		var angle := atan2(ornament.position.x, ornament.position.z / 0.899)
		var offset := _gather(wrapf(angle, SEAM - TAU, SEAM))
		var pair := _surfaces(ornament.material_override)
		pair[0].append_from(ornament.mesh, 0, ornament.transform)
		pair[1].append_from(ornament.mesh, 0, ornament.transform.rotated(Vector3.UP, offset))
	root.free()
	root = null
	if _panels.is_empty():
		pleats.mesh = null
		return
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("Part")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for mat in _panels:
		var closed: Array = _panels[mat][0].commit_to_arrays()
		var opened: Array = _panels[mat][1].commit_to_arrays()
		for channel in range(Mesh.ARRAY_COLOR, Mesh.ARRAY_MAX):
			opened[channel] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, closed, [opened])
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_panels.clear()
	pleats.mesh = mesh
	pleats.set_blend_shape_value(0, opening)


func _surfaces(mat: Material) -> Array:
	if not _panels.has(mat):
		var pair := [SurfaceTool.new(), SurfaceTool.new()]
		for surface in pair:
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_panels[mat] = pair
	return _panels[mat]


func _cut_skirt(id: String, length: float) -> void:
	if id == "trench" or id == "captain":
		_flare(0, -0.105, 0.139, 0.18, fabric, 0)
		_flare(-0.094, -0.112, 0.179, 0.185, shadow, 0)
		for s: float in [-1, 1]:
			oval("Button", gold, Vector3(0.041 * s, -0.057, 0.141), Vector3.ONE * 0.009)
		return
	if not Catalog.has_skirt(id):
		return
	var drop := lerpf(0.135, 0.314, length)
	var w := 0.201
	var folds := 0.027
	var trim := gold
	match id:
		"monk":
			trim = contrast
			w = 0.187
		"oracle":
			folds = 0.062
		"scholar":
			trim = cream
		"ember":
			trim = red
		"ball":
			w = 0.265
			folds = 0.052
		"garden":
			w = 0.231
			drop *= 0.72
			trim = cream
		"sailor":
			drop *= 0.57
			folds = 0.077
			trim = cream
		"ballet":
			drop *= 0.44
			w = 0.252
			trim = light
			folds = 0.08
		"winter":
			trim = cream
			w = 0.235
	_flare(-0.004, -drop, 0.147, w, fabric, folds)
	_flare(-drop + 0.014, -drop - 0.006, w + 0.001, w + 0.006, trim, folds)
	if id in ["astral", "sailor", "oracle", "winter"]:
		_flare(-drop + 0.036, -drop + 0.029, w - 0.003, w, trim, folds)
	if id in ["ball", "ballet"]:
		_flare(-0.003, -drop * 0.72, 0.148, w * 0.95, light, folds)
		_flare(-drop * 0.72 + 0.01, -drop * 0.72 - 0.005, w * 0.95, w * 0.98, cream, folds)
		_flare(-0.002, -drop * 0.46, 0.149, w * 0.845, fabric, folds)
	if id in ["astral", "oracle", "garden", "winter", "ember"]:
		for i in 12:
			var a := i * TAU / 12
			var r := lerpf(w, 0.147, 0.26 * drop / (drop - 0.004)) * (1.0 + folds) + 0.004
			var pos := Vector3(r * sin(a), -drop * 0.74, r * 0.899 * cos(a))
			if id == "garden":
				_flower(pos, 0.012, a)
			elif id in ["ember", "oracle"]:
				jewel(pos, 0.033, trim, a)
			else:
				star(pos, 0.021, trim, a, -atan2(w - 0.147, drop - 0.004))
	if id in ["scholar", "monk"]:
		for s: float in [-1, 1]:
			bar("Trim", contrast, Vector3(0.023 * s, 0.006, 0.116), Vector3(0.055 * s, -drop, 0.171), 0.011)


func _flare(y_top: float, y_bottom: float, top: float, bottom: float, mat: Material, folds: float) -> void:
	# Leave the hem hollow and duplicate the two edges of the right-front
	# seam. They meet at rest but can part independently of the back.
	const SIDES := 96
	var pair := _surfaces(mat)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for state in 2:
		var panel := SurfaceTool.new()
		panel.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 6:
			var t := j / 5.0
			for k in SIDES + 1:
				# A small overlap keeps the two seam edges distinct when
				# SurfaceTool welds vertices while generating normals.
				var a := SEAM + 0.002 - (TAU + 0.004) * k / SIDES
				var waist := j == 5 and y_top > -0.01 and folds > 0.0
				var r := top if waist else lerpf(bottom, top, t) * (1 + folds * cos(12 * a))
				var pos := Vector3(sin(a) * r, lerpf(y_bottom, y_top, t), cos(a) * r * (0.80 if waist else 0.899))
				if state:
					pos = pos.rotated(Vector3.UP, _gather(a))
				panel.add_vertex(pos)
				if k < SIDES and j < 5:
					var v := j * (SIDES + 1) + k
					for index in [v, v + 1, v + SIDES + 2, v, v + SIDES + 2, v + SIDES + 1]:
						panel.add_index(index)
		panel.generate_normals()
		pair[state].append_from(panel.commit(), 0, Transform3D.IDENTITY)


func _gather(angle: float) -> float:
	# Gather more fabric on the kicking side. The rear stays in place.
	if angle > SEAM - PI:
		return -0.42 * smoothstep(-1.68, SEAM, angle)
	return 0.94 * (1.0 - smoothstep(SEAM, 2.55, angle + TAU))
