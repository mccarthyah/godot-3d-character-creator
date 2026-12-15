extends "res://scripts/wardrobe_parts.gd"
## Head-local curves follow the jaw and leave a gap around the smile.

func tint(color: Color) -> void:
	fabric.albedo_color = color
	shadow.albedo_color = color.darkened(0.18)
	light.albedo_color = color.lightened(0.06)


func build(parent: Node3D, id: String, jaw_point: Callable) -> void:
	reset(parent, id)
	if id == "none":
		return
	for s: float in [-1, 1]:
		if id not in ["chops", "goatee"]:
			_moustache(s, id)
		if id in ["chops", "trimmed", "full", "braids", "wizard"]:
			_sideburn(s, id, jaw_point)
	var lower_start := parent.get_child_count()
	if id in ["goatee", "van_dyke"]:
		sweep("Point", fabric, [Vector3(0, -0.636, 0.806), Vector3(0, -0.817, 0.773),
			Vector3(0, -0.985, 0.732), Vector3(0, -1.125, 0.819)], Vector4(0.049, 0.313, 0.148, 0.008), 0.61)
		for s: float in [-1, 1]:
			sweep("Chin", shadow, [Vector3(s * 0.233, -0.578, 0.771), Vector3(s * 0.21, -0.749, 0.755),
				Vector3(s * 0.155, -0.964, 0.688), Vector3(0, -1.069, 0.794)], Vector4(0.01, 0.127, 0.068, 0.004))
	if id in ["trimmed", "full", "braids", "wizard"]:
		_beard(id)
	# The moustache stays aligned with the nose. Shift the lower beard,
	# braids and chin tufts as a group to keep their joins intact.
	var anchor := Vector3(0, -0.75, 0)
	var offset: Vector3 = jaw_point.call(anchor) - anchor
	for i in range(lower_start, parent.get_child_count()):
		parent.get_child(i).position += offset


func _moustache(s: float, id: String) -> void:
	var start := Vector3(0, -0.418, 0.9)
	var slim := id in ["van_dyke", "handlebar", "trimmed"]
	var end := Vector3(s * 0.386, -0.502, 0.809)
	if id in ["wizard", "braids", "full"]:
		end = Vector3(s * 0.592, -0.645, 0.827)
	if id == "handlebar":
		end = Vector3(s * 0.452, -0.48, 0.804)
		sweep("Curl", fabric, [end, Vector3(s * 0.64, -0.469, 0.808),
			Vector3(s * 0.567, -0.237, 0.805), Vector3(s * 0.474, -0.363, 0.827)],
			Vector4(0.056, 0.058, 0.036, 0.002))
	if id == "horseshoe":
		end = Vector3(s * 0.296, -0.504, 0.84)
		sweep("Ends", fabric, [end, Vector3(s * 0.343, -0.58, 0.81),
			Vector3(s * 0.38, -0.72, 0.702), Vector3(s * 0.378, -0.782, 0.636)],
			Vector4(0.076, 0.102, 0.082, 0.05))
	var tip := 0.056 if id == "handlebar" else (0.076 if id == "horseshoe" else 0.006)
	var widths := Vector4(0.036, 0.092, 0.074, tip) if slim else Vector4(0.052, 0.134, 0.122, tip)
	sweep("Moustache", fabric, [start, Vector3(s * 0.12, -0.37, 0.937),
		Vector3(s * 0.224, -0.456, 0.917), end], widths, 0.86)


func _sideburn(s: float, id: String, jaw_point: Callable) -> void:
	var narrow := id == "trimmed"
	var end := Vector3(s * 0.469, -0.713, 0.634)
	if id == "chops":
		end = Vector3(s * 0.558, -0.636, 0.639)
	var widths := Vector4(0.042, 0.058, 0.12, 0.076) if narrow else Vector4(0.042, 0.098, 0.202, 0.135)
	end = jaw_point.call(end)
	sweep("Sideburn", fabric, [Vector3(s * 0.888, -0.023, 0.391),
		jaw_point.call(Vector3(s * 0.923, -0.341, 0.366)),
		jaw_point.call(Vector3(s * 0.724, -0.626, 0.547)), end], widths)
	if id != "chops":
		sweep("Jaw", fabric, [end, jaw_point.call(Vector3(s * 0.351, -0.747, 0.758)),
			jaw_point.call(Vector3(s * 0.22, -0.802, 0.721)), jaw_point.call(Vector3(0, -0.775, 0.734))],
			Vector4.ONE * (0.097 if narrow else 0.167))


func _beard(id: String) -> void:
	if id == "trimmed":
		oval("Chin", fabric, Vector3(0, -0.776, 0.665), Vector3(0.342, 0.136, 0.148))
		return
	var long := id == "wizard"
	var length := 0.955 if long else 0.46
	oval("Beard", shadow, Vector3(0, -0.818, 0.55), Vector3(0.533, 0.223, 0.349))
	oval("SoulPatch", fabric, Vector3(0, -0.738, 0.843), Vector3(0.158, 0.108, 0.076))
	for i in range(-3, 4):
		var x := i / 3.0
		var y := -0.689 - length * (1.0 - 0.36 * x * x)
		var tip := Vector3(x * (0.287 if long else 0.461), y, 1.042 if long else 0.76)
		sweep("Lock", fabric if i % 2 == 0 else light, [Vector3(x * 0.45, -0.69, 0.773 - 0.13 * x * x),
			Vector3(x * 0.58, -0.85, 0.963), Vector3(x * 0.32 + 0.093, y + 0.124, 0.74), tip],
			Vector4(0.043, 0.247, 0.171, 0.008), 0.8)
	if id == "braids":
		for s: float in [-1, 1]:
			for i in 6:
				var knot := oval("Braid", fabric if i % 2 else shadow,
					Vector3(s * 0.357, -0.758 - i * 0.08, 0.921), Vector3(0.094, 0.119, 0.087))
				knot.rotation.z = s * (0.64 if i % 2 else -0.64)
			part("Ring", M.torus(0.062, 0.118), gold, Vector3(s * 0.357, -1.174, 0.887), Vector3(1, 1.6, 1))
			oval("Tassel", fabric, Vector3(s * 0.357, -1.269, 0.891), Vector3(0.076, 0.125, 0.068))
