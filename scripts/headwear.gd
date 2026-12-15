extends "res://scripts/wardrobe_parts.gd"
## All dimensions are in head radii. The face points along +Z.
const HELMS := ["knight", "horned", "valkyrie", "samurai", "orbit"]
const CROWNS := ["royal", "sun", "ice", "laurel", "tiara"]


func build(parent: Node3D, id: String) -> void:
	reset(parent, id)
	if id in HELMS:
		_helmet(id)
	elif id in CROWNS:
		_crown(id)
	elif id in ["wizard", "witch", "jester", "toadstool", "dragon"]:
		_fantasy(id)
	elif id != "none":
		_everyday(id)


func _band(y: float, r: float, h: float, mat: Material) -> void:
	part("Band", M.profile([Vector4(r, y, r, -0.025), Vector4(r, y + h, r, -0.025)], 48), mat)


func _dome(mat: Material) -> void:
	part("Crown", M.profile([Vector4(1.115, 0.34, 1.11, -0.03), Vector4(1.107, 0.56, 1.09, -0.036),
		Vector4(1.015, 0.795, 1.01, -0.04), Vector4(0.845, 1.014, 0.835, -0.04),
		Vector4(0.615, 1.156, 0.61, -0.04), Vector4(0.32, 1.24, 0.32, -0.04),
		Vector4(0.035, 1.274, 0.035, -0.04)], 48), mat)


func _brim(radius: float, rise: float, lobes: int, mat: Material) -> void:
	# Curl the edge of the brim without deforming the band around the skull.
	var points := PackedVector3Array()
	for k in 4:
		for i in 72:
			var a := TAU * i / 72
			var edge := k == 1 or k == 2
			var r := radius if edge else 0.97
			var angle := a - PI / 2 if lobes == 3 else a
			var curl := rise * (0.5 + 0.5 * cos(angle * lobes)) if edge else 0.0
			points.append(Vector3(r * cos(a), 0.375 + curl + (0.067 if k >= 2 else 0.0), r * sin(a)))
	part("Brim", M._join_rings(points, 72), mat)


func _feather(origin: Vector3, s: float, mat: Material) -> void:
	var tip := origin + Vector3(0.5 * s, 0.89, -0.27)
	sweep("Plume", mat, [origin, origin + Vector3(0.05 * s, 0.42, 0), tip - Vector3(0.27 * s, 0.03, 0), tip],
		Vector4(0.026, 0.215, 0.153, 0.003), 0.32)
	bar("Quill", gold, origin, origin + Vector3(0.21 * s, 0.56, -0.04), 0.021)


func _helmet(id: String) -> void:
	var shell := silver
	var rim := gold
	match id:
		"samurai": shell = dark
		"horned": shell = shadow
		"orbit":
			shell = cream
			rim = fabric
	_dome(shell)
	_band(0.325, 1.14, 0.142, rim)
	for s: float in [-1, 1]:
		if id == "orbit":
			oval("Receiver", dark, Vector3(s * 1.065, -0.018, 0), Vector3(0.26, 0.456, 0.44))
			oval("EarHub", fabric, Vector3(s * 1.235, -0.018, 0), Vector3(0.14, 0.344, 0.335))
			oval("HubLight", gem, Vector3(s * 1.35, -0.018, 0), Vector3(0.048, 0.19, 0.19))
		else:
			oval("Guard", shell, Vector3(0.997 * s, 0, 0.22), Vector3(0.186, 0.61, 0.46)).rotation.z = -s * 0.13
			oval("Rivet", rim, Vector3(1.133 * s, 0.14, 0.37), Vector3.ONE * 0.095)
		if id == "horned":
			sweep("Horn", cream, [Vector3(s * 0.91, 0.69, 0), Vector3(s * 1.6, 0.62, 0),
				Vector3(s * 1.706, 1.27, 0), Vector3(s * 1.46, 1.62, 0)], Vector4(0.258, 0.214, 0.13, 0.003))
		elif id == "valkyrie":
			for i in 4:
				oval("Wing", cream if i % 2 == 0 else silver, Vector3(s * (1.22 + 0.042 * i), 0.42 + 0.205 * i, 0.15),
					Vector3(0.135, 0.42 + i * 0.09, 0.095)).rotation.z = -s * (1.22 - i * 0.19)
		elif id == "samurai":
			sweep("Crescent", gold, [Vector3(0, 0.5, 1.091), Vector3(s * 0.55, 0.55, 1.1),
				Vector3(s * 0.84, 1.19, 0.94), Vector3(s * 0.83, 1.57, 0.84)], Vector4(0.13, 0.17, 0.1, 0.004), 0.45)
			for i in 3:
				box("NeckPlate", fabric if i % 2 == 0 else dark, Vector3(s * (1.04 + i * 0.064), 0.14 - i * 0.216, -0.31),
					Vector3(0.174, 0.23, 1.17)).rotation.z = s * 0.31
	match id:
		"knight":
			sweep("Horsehair", fabric, [Vector3(0, 1.21, 0.47), Vector3(0, 1.97, 0.36),
				Vector3(0, 1.83, -0.96), Vector3(0, 0.78, -1.28)], Vector4(0.115, 0.344, 0.217, 0.029))
			for i in range(-3, 4):
				var x := i * 0.171
				oval("Vent", dark, Vector3(x, 0.69, 0.999 - x * x * 0.52), Vector3(0.037, 0.178, 0.047)).rotation.x = -0.4
		"orbit":
			bar("Antenna", dark, Vector3(1.17, 0.23, 0), Vector3(1.26, 1.21, 0), 0.039)
			oval("Beacon", red, Vector3(1.26, 1.21, 0), Vector3.ONE * 0.115)
			oval("Module", dark, Vector3(0, 0.702, 0.962), Vector3(0.435, 0.177, 0.105))
			for i in range(-1, 2):
				oval("Lamp", gem, Vector3(i * 0.183, 0.703, 1.062), Vector3.ONE * 0.058)
		_:
			jewel(Vector3(0, 0.495, 1.102), 0.212, fabric if id in ["samurai", "valkyrie"] else gem)


func _crown(id: String) -> void:
	var metal := silver if id in ["ice", "tiara"] else gold
	var inset := red if id == "royal" else fabric
	var base := 0.545
	if id == "royal":
		oval("Lining", fabric, Vector3(0, 0.674, -0.04), Vector3(1.025, 0.575, 1.02))
	if id == "laurel":
		_band(base, 1.055, 0.056, gold)
		for s: float in [-1, 1]:
			for i in 9:
				var a := s * (0.123 + i * 0.327)
				var blade := oval("Laurel", leaf if i % 2 == 0 else light, Vector3(sin(a) * 1.06, 0.697, cos(a) * 1.06),
					Vector3(0.135, 0.317, 0.058))
				blade.rotation = Vector3(-0.2, a, -s * 0.74)
		jewel(Vector3(0, 0.598, 1.105), 0.178, gold)
		return
	if id == "royal":
		oval("Velvet", fabric, Vector3(0, 0.932, 0), Vector3(0.96, 0.531, 0.96))
		for i in 6:
			var v := Vector3(sin(i * TAU / 6), 0, cos(i * TAU / 6))
			sweep("Arch", gold, [v * 1.03 + Vector3.UP * 0.784, v * 1.03 + Vector3.UP * 1.24,
				v * 0.54 + Vector3.UP * 1.5, Vector3.UP * 1.52], Vector4.ONE * 0.053)
		oval("Orb", gold, Vector3.UP * 1.583, Vector3.ONE * 0.135)
		jewel(Vector3.UP * 1.766, 0.162, red)
	_band(base - 0.055, 1.094, 0.176, metal)
	_band(base + 0.112, 1.105, 0.047, cream if id == "royal" else metal)
	var count := 16 if id == "sun" else 12
	for i in count:
		var a := TAU * i / count
		var dir := Vector3(sin(a), 0, cos(a))
		var h := 0.31 if i % 2 else 0.54
		if id == "ice": h *= 1.94
		if id == "sun": h *= 1.87
		if id == "tiara": h *= maxf(0.16, 1.19 - absf(wrapf(a, -PI, PI)))
		if id == "royal": h = 0.16
		var angle := atan(0.67 if id == "sun" else 0.17)
		var bottom := dir * 1.046 + Vector3.UP * (base + 0.081)
		var spike := part("Point", M.profile([Vector4(0.244, 0, 0.102, 0),
			Vector4(0.139, h * 0.42, 0.086, 0), Vector4(0.009, h, 0.012, 0)], 6), metal, bottom)
		spike.rotation = Vector3(angle, a, 0)
		if id != "sun":
			oval("Pearl", cream, bottom + spike.basis.y * h, Vector3.ONE * 0.047)
		jewel(dir * 1.102 + Vector3.UP * (base + 0.086), 0.157 if i % 2 == 0 else 0.093, inset, a)
	if id == "sun":
		star(Vector3(0, 0.88, 1.27), 0.304, gold)


func _fantasy(id: String) -> void:
	if id in ["wizard", "witch"]:
		var crooked := id == "witch"
		_brim(1.62 if crooked else 1.44, 0.132 if crooked else 0.056, 3, fabric)
		var pts := PackedVector3Array()
		for row: Vector3 in [Vector3(1.102, 0.43, 0), Vector3(1.076, 0.707, 0),
				Vector3(0.86, 1.06, 0), Vector3(0.622, 1.408, 0.032), Vector3(0.471, 1.723, 0.156),
				Vector3(0.272, 2.015, 0.382), Vector3(0.126, 2.116, 0.693), Vector3(0.012, 2.014, 1.065)]:
			for i in 48:
				var a := TAU * i / 48
				pts.append(Vector3(row.x * cos(a) + (row.z if crooked else 0),
					row.y if crooked else row.y + row.z * 0.38, row.x * sin(a)))
		part("Peak", M._join_rings(pts, 48), fabric)
		_band(0.49, 1.119, 0.201, dark if crooked else shadow)
		if crooked:
			box("Buckle", gold, Vector3(0, 0.59, 1.091), Vector3(0.447, 0.276, 0.064))
			box("Inset", dark, Vector3(0, 0.59, 1.134), Vector3(0.313, 0.136, 0.035))
			jewel(Vector3(1.075, 1.931, 0), 0.125, gold)
		else:
			star(Vector3(0, 0.826, 1.046), 0.263, gold, 0, -0.52)
			for i in 10:
				var a := i * 2.4
				var y := 1.106 + i * 0.098
				var r := 0.865 - (y - 1.106) * 0.631
				star(Vector3(sin(a) * r, y, cos(a) * r), 0.117, cream if i % 2 else gold, a, -0.56)
		return
	if id == "toadstool":
		oval("Gills", cream, Vector3(0, 0.514, 0), Vector3(1.508, 0.204, 1.446))
		part("Mushroom", M.profile([Vector4(1.48, 0.497, 1.422, 0), Vector4(1.526, 0.653, 1.48, 0),
			Vector4(1.384, 0.915, 1.352, 0), Vector4(1.068, 1.254, 1.058, 0), Vector4(0.69, 1.45, 0.69, 0),
			Vector4(0.3, 1.53, 0.3, 0), Vector4(0.025, 1.552, 0.025, 0)]), fabric)
		for i in 14:
			var a := TAU * i / 14
			var r := 1.362 if i % 2 else 0.924
			var size := 0.142 if i % 2 else 0.218
			var spot := oval("Spot", cream, Vector3(r * sin(a), 0.865 if i % 2 else 1.305, r * cos(a)),
				Vector3(size, size, 0.064))
			spot.rotation = Vector3(-0.55 if i % 2 else -1.04, a, 0)
		return
	_dome(fabric)
	if id == "jester":
		_band(0.36, 1.131, 0.18, gold)
		for i in range(-1, 2):
			var tip := Vector3(i * 1.47, 1.05 if i else 1.743, -0.27 if i else 0.72)
			sweep("BellCap", red if i<0 else (violet if i>0 else fabric), [Vector3(i * 0.56, 0.859, 0),
				Vector3(i * 0.866, 1.798, 0), Vector3(i * 1.47, 1.985, 0.2), tip], Vector4(0.466, 0.429, 0.211, 0.026))
			oval("Bell", gold, tip, Vector3.ONE * 0.149)
		return
	for s: float in [-1, 1]:
		sweep("DragonHorn", gold, [Vector3(s * 0.692, 0.888, 0), Vector3(s * 1.016, 1.146, 0),
			Vector3(s * 1.182, 1.354, -0.266), Vector3(s * 1.173, 1.747, -0.49)], Vector4(0.227, 0.18, 0.082, 0.003))
		oval("DragonEye", gold, Vector3(s * 0.529, 0.768, 0.861), Vector3(0.159, 0.167, 0.099))
		oval("Slit", dark, Vector3(s * 0.538, 0.768, 0.958), Vector3(0.047, 0.104, 0.023))
		oval("Nostril", shadow, Vector3(s * 0.161, 0.529, 1.369), Vector3(0.067, 0.044, 0.03))
		jewel(Vector3(s * 0.761, 0.32, 0.788), 0.143, cream)
	oval("Muzzle", light, Vector3(0, 0.51, 1.065), Vector3(0.52, 0.189, 0.31))
	for i in 5:
		var a := i * 0.44
		jewel(Vector3(0, 1.25 * cos(a), -1.12 * sin(a)), 0.282, shadow)


func _everyday(id: String) -> void:
	match id:
		"beanie":
			_dome(fabric)
			_band(0.32, 1.14, 0.302, shadow)
			for i in 44:
				var a := TAU * i / 44
				oval("Rib", fabric, Vector3(1.139 * sin(a), 0.475, 1.139 * cos(a) - 0.025),
					Vector3(0.048, 0.14, 0.048))
			oval("Pom", cream, Vector3.UP * 1.425, Vector3.ONE * 0.286)
		"topper":
			_brim(1.445, 0, 1, shadow)
			part("Silk", M.profile([Vector4(1.106, 0.407, 1.106, 0), Vector4(1.046, 0.88, 1.046, 0),
				Vector4(1.112, 1.706, 1.112, 0), Vector4(1.078, 1.778, 1.078, 0)]), fabric)
			_band(0.487, 1.136, 0.24, red)
			_band(0.721, 1.12, 0.039, gold)
		"western":
			_brim(1.73, 0.383, 2, fabric)
			part("Felt", M.profile([Vector4(1.124, 0.397, 1.123, 0), Vector4(1.003, 1.061, 1.05, 0),
				Vector4(0.888, 1.313, 0.938, 0), Vector4(0.78, 1.364, 0.85, 0), Vector4(0.58, 1.235, 0.69, 0)]), fabric)
			_band(0.628, 1.143, 0.165, leather)
			star(Vector3(0, 0.71, 1.123), 0.19, gold)
		"pirate":
			_dome(fabric)
			_brim(1.59, 0.729, 3, shadow)
			oval("Cockade", gold, Vector3(0, 0.823, 1.381), Vector3(0.234, 0.217, 0.072)).rotation.x = 0.69
			star(Vector3(0, 0.777, 1.443), 0.159, dark, 0.0, 0.69)
			_feather(Vector3(-0.924, 0.646, 0.527), -1, red)
		"ranger":
			_dome(fabric)
			_brim(1.41, 0.254, 1, fabric)
			_band(0.56, 1.119, 0.127, leather)
			_feather(Vector3(0.846, 0.619, 0.739), 1, red)
			oval("Pin", gold, Vector3(0.846, 0.619, 0.739), Vector3.ONE * 0.104)
