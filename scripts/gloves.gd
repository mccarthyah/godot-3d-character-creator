extends "res://scripts/wardrobe_parts.gd"
## The same palm, thumb and finger geometry supports skin and fitted gloves.

func sleeve_limit(id: String) -> float:
	match id:
		"armour", "mage": return 0.77
		"space", "wraps": return 0.84
	return 0.91


func build(hand: Node3D, id: String, s: float, skin: Material) -> void:
	reset(hand, id)
	var bare := id == "none"
	var open := id in ["fingerless", "wraps"]
	var mitten := id in ["mittens", "boxing", "paws"]
	var mat := skin if bare else fabric
	var size := 1.0 if bare else 1.12
	if mitten:
		size = 1.34 if id == "mittens" else 1.62
	oval("Palm", mat, Vector3(0, -0.023, 0.003), Vector3(0.031, 0.04, 0.035) * size)
	oval("Thumb", skin if open else mat, Vector3(-s * 0.019, -0.017, 0.033) * size,
		Vector3(0.017, 0.028, 0.018) * size).rotation.x = -0.49
	if not mitten:
		for i in 3:
			var p := Vector3(0, -0.048, 0.020 * (i - 1))
			var r := Vector3(0.021, 0.023 if i == 1 else 0.021, 0.012)
			oval("Finger", skin if open else mat, p * size, r * size)
			if open:
				oval("FingerBand", shadow, p * size + Vector3.UP * 0.009, r * Vector3(1.32, 0.55, 1.23))
	if bare:
		return
	_cuff(-0.009, 0.016, 0.041, shadow)
	var angle := s * PI / 2
	match id:
		"leather":
			_cuff(0.003, 0.012, 0.043, leather)
			for i in range(-1, 2):
				var x := s * (0.036 - absf(i) * 0.003)
				var z := 0.003 + i * 0.014
				sweep("Seam", light, [Vector3(x * 0.94, -0.012, z), Vector3(x, -0.024, z),
					Vector3(x, -0.034, z), Vector3(x * 0.89, -0.047, z)], Vector4.ONE * 0.002)
			oval("Snap", gold, Vector3(s * 0.043, 0.008, 0), Vector3.ONE * 0.006)
		"fingerless":
			for i in range(-1, 2):
				oval("Stud", silver, Vector3(s * 0.032, -0.032, 0.003 + i * 0.016), Vector3.ONE * 0.006)
		"mittens":
			_fluff(cream)
			star(Vector3(s * 0.042, -0.034, 0.003), 0.023, cream, angle)
		"boxing":
			_cuff(-0.003, 0.026, 0.05, dark)
			_cuff(0.004, 0.019, 0.052, cream)
			oval("Padding", fabric, Vector3(0, -0.057, 0.004), Vector3(0.051, 0.04, 0.06))
			oval("Badge", gold, Vector3(s * 0.053, 0.012, 0), Vector3.ONE * 0.009)
		"armour":
			for i in 3:
				_cuff(i * 0.021 - 0.006, i * 0.021 + 0.013, 0.046 + i * 0.004, silver)
				oval("Plate", silver, Vector3(s * 0.027, -0.039, 0.003 + (i - 1) * 0.022),
					Vector3(0.014, 0.026, 0.014))
			jewel(Vector3(s * 0.05, 0.026, 0), 0.023, gold, angle)
		"mage":
			_cuff(0.0, 0.058, 0.05, fabric)
			for y: float in [0.0, 0.051]:
				_cuff(y, y + 0.008, 0.052, gold)
			star(Vector3(s * 0.051, 0.028, 0), 0.021, gold, angle)
			jewel(Vector3(s * 0.035, -0.027, 0), 0.02, gem, angle)
		"lace":
			_fluff(light)
			for i in 5:
				oval("Pearl", cream, Vector3(s * 0.034, -0.024, 0) +
					Vector3(0, sin(i * TAU / 5), cos(i * TAU / 5)) * 0.013, Vector3.ONE * 0.007)
			oval("Centre", gold, Vector3(s * 0.036, -0.024, 0), Vector3.ONE * 0.007)
		"wraps":
			_cuff(-0.031, 0.039, 0.042, shadow)
			for i in 6:
				_cuff(-0.037 + i * 0.013, -0.025 + i * 0.013, 0.043 + i * 0.0015,
					light if i % 2 else fabric).rotation.z = s * (0.16 if i % 2 else -0.16)
		"paws":
			_fluff(shadow)
			oval("Pad", cream, Vector3(s * 0.05, -0.032, 0), Vector3(0.009, 0.023, 0.027))
			for i in range(-1, 2):
				oval("Toe", light, Vector3(0, -0.076, 0.003 + i * 0.034), Vector3(0.037, 0.025, 0.021))
				oval("Bean", cream, Vector3(s * 0.036, -0.076, 0.003 + i * 0.034), Vector3.ONE * 0.011)
		"space":
			_cuff(-0.006, 0.041, 0.051, cream)
			_cuff(0.027, 0.036, 0.053, fabric)
			box("Screen", dark, Vector3(s * 0.05, 0.01, 0), Vector3(0.014, 0.028, 0.052))
			for i in range(-1, 2):
				oval("Light", red if i == 1 else gem, Vector3(s * 0.057, 0.01, i * 0.015), Vector3.ONE * 0.005)


func _cuff(y: float, end: float, r: float, mat: Material) -> MeshInstance3D:
	return part("Cuff", M.profile([Vector4(r, y, r, 0), Vector4(r, end, r, 0)]), mat)


func _fluff(mat: Material) -> void:
	for i in 10:
		var a := TAU * i / 10
		oval("Frill", mat, Vector3(sin(a) * 0.04, 0.007, cos(a) * 0.04), Vector3(0.016, 0.02, 0.016))
