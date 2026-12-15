extends "res://scripts/wardrobe_parts.gd"
## Boot shafts pivot with the shin. Soles stay level with the animated feet.
const BOOTS := ["hiking", "pirate", "snow", "armour"]


func build(leg: Dictionary, id: String, side: float, width: float, skin: Material, accent: Material) -> void:
	reset(leg.boot, id)
	root.position.y = leg.foot.position.y
	root.scale.x = width
	if id in BOOTS:
		_boot(id, side)
	reset(leg.foot, id)
	var classic := id == "sneakers"
	var sporty := id in ["sneakers", "high_tops", "runners"]
	var sole := cream if sporty else dark
	if id in ["royal", "elf"]:
		sole = gold
	var thick := id in ["snow", "hiking", "high_tops"]
	var rim := -0.04 if thick else -0.046
	part("Sole", M.profile([Vector4(0.052, -0.069, 0.092, 0.035),
		Vector4(0.062, -0.066, 0.103, 0.035), Vector4(0.064, -0.056, 0.106, 0.035),
		Vector4(0.063, rim, 0.105, 0.035)], 36, 0.69), sole)
	if id == "sandals":
		_sandals(skin)
		return
	var low := id in ["loafers", "royal", "elf", "runners"]
	if id not in BOOTS:
		var sock := cream if sporty else skin
		part("Sock", M.capsule(0.037, 0.116), sock, Vector3(0, 0.016, 0), Vector3(width, 1, 1))
		if sporty:
			part("SockBand", M.torus(0.034, 0.041), accent if classic else shadow,
				Vector3(0, 0.044, 0), Vector3(width, 1, 1))
	var top := 0.006 if low else 0.024
	part("Sneaker" if classic else "Upper", M.profile([Vector4(0.062, -0.047, 0.104, 0.035),
		Vector4(0.063, -0.036, 0.103, 0.035), Vector4(0.058, -0.016, 0.091, 0.028),
		Vector4(0.055, top - 0.01, 0.068, 0.01), Vector4(0.054, top, 0.056, 0)], 36, 0.76), fabric)
	if sporty:
		part("Ankle", M.torus(0.035, 0.056), accent if classic else light,
			Vector3(0, top, 0), Vector3(1, 0.78, 1.03))
		if id != "runners":
			oval("Toe", cream, Vector3(0, -0.037, 0.098), Vector3(0.060, 0.026, 0.045))
		_laces(cream, -0.007 if low else 0.0)
	match id:
		"high_tops":
			_band(0.014, 0.057, 0.057, fabric)
			_band(0.051, 0.062, 0.058, cream)
			oval("Patch", dark, Vector3(side * 0.056, 0.022, 0), Vector3(0.004, 0.026, 0.026))
			star(Vector3(side * 0.061, 0.022, 0), 0.022, cream, side * PI / 2)
		"runners":
			for i in 3:
				var z := 0.06 - 0.027 * i
				bar("Stripe", cream, Vector3(side * 0.054, -0.006, z - 0.023),
					Vector3(side * 0.063, -0.043, z), 0.006)
		"hiking":
			_laces(gold, 0.0)
			oval("ToeCap", shadow, Vector3(0, -0.03, 0.102), Vector3(0.062, 0.027, 0.044))
		"armour":
			for i in 3:
				oval("Plate", silver, Vector3(0, -0.029 + i * 0.015, 0.108 - i * 0.032),
					Vector3(0.063, 0.021, 0.042)).rotation.x = 0.23
		"loafers":
			_buckle(gold, leather)
		"royal":
			_buckle(cream, gold)
			jewel(Vector3(0, 0.017, 0.083), 0.026, red)
		"elf":
			sweep("Curl", fabric, [Vector3(0, -0.032, 0.094), Vector3(0, -0.027, 0.17),
				Vector3(0, 0.002, 0.193), Vector3(0, 0.042, 0.171)], Vector4(0.052, 0.043, 0.016, 0.003), 0.58)
			oval("Bell", gold, Vector3(0, 0.044, 0.171), Vector3.ONE * 0.018)
			for i in 9:
				var a := TAU * i / 9
				jewel(Vector3(0.05 * sin(a), 0.007, 0.054 * cos(a)), 0.025, light, a)


func _boot(id: String, side: float) -> void:
	var h := 0.078 if id == "hiking" else 0.123
	var mat := shadow if id == "armour" else fabric
	part("Shaft", M.profile([Vector4(0.049, -0.012, 0.05, 0), Vector4(0.055, 0.036, 0.063, 0),
		Vector4(0.056, h, 0.063, -0.002)]), mat)
	match id:
		"hiking":
			_band(h - 0.022, h, 0.06, shadow)
			for i in 2:
				bar("Lace", gold, Vector3(-0.025, 0.03 + i * 0.02, 0.062),
					Vector3(0.025, 0.03 + i * 0.02, 0.062), 0.004)
		"pirate":
			part("Fold", M.profile([Vector4(0.06, h - 0.046, 0.069, 0),
				Vector4(0.069, h, 0.078, 0)]), light)
			_band(0.035, 0.059, 0.06, dark)
			box("Buckle", gold, Vector3(0.022 * side, 0.047, 0.063), Vector3(0.043, 0.028, 0.01))
			box("Inset", dark, Vector3(0.022 * side, 0.047, 0.069), Vector3(0.025, 0.014, 0.003))
		"snow":
			for i in 12:
				var a := TAU * i / 12
				oval("Fleece", cream, Vector3(0.055 * sin(a), h, 0.061 * cos(a)), Vector3(0.02, 0.026, 0.021))
			for i in 2:
				_band(0.034 + 0.04 * i, 0.044 + 0.04 * i, 0.058, shadow)
		"armour":
			oval("Greave", silver, Vector3(0, 0.076, 0.048), Vector3(0.057, 0.076, 0.032))
			jewel(Vector3(0, 0.088, 0.08), 0.035, gold)
			_band(h - 0.013, h, 0.059, gold)


func _band(y: float, end: float, r: float, mat: Material) -> void:
	part("Band", M.profile([Vector4(r, y, r + 0.007, 0), Vector4(r, end, r + 0.007, 0)]), mat)


func _laces(mat: Material, offset: float) -> void:
	for i in 3:
		var p := Vector3(0, 0.016 - i * 0.010 + offset, 0.072 + i * 0.016)
		bar("Lace", mat, p - Vector3.RIGHT * 0.029, p + Vector3.RIGHT * 0.029, 0.0048)


func _buckle(mat: Material, band: Material) -> void:
	oval("Strap", band, Vector3(0, -0.006, 0.078), Vector3(0.058, 0.012, 0.022))
	bar("Bit", mat, Vector3(-0.026, 0.006, 0.078), Vector3(0.026, 0.006, 0.078), 0.005)
	for s in [-1, 1]:
		oval("Stud", mat, Vector3(s * 0.026, 0.006, 0.078), Vector3.ONE * 0.009)


func _sandals(skin: Material) -> void:
	oval("Foot", skin, Vector3(0, -0.026, 0.039), Vector3(0.053, 0.03, 0.094))
	oval("Ankle", skin, Vector3(0, 0.009, 0), Vector3(0.036, 0.055, 0.038))
	for i in 2:
		var z := 0.033 + i * 0.053
		sweep("Strap", fabric, [Vector3(-0.058, -0.043, z), Vector3(-0.065, 0.026, z),
			Vector3(0.065, 0.026, z), Vector3(0.058, -0.043, z)], Vector4.ONE * 0.016, 0.47)
	part("AnkleStrap", M.torus(0.032, 0.044), fabric, Vector3(0, 0.024, 0))
