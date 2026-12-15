extends RefCounted
## The head and its features share a profile in head-local coordinates.
## Keep the skull above the eyes unchanged so existing hats and hair still fit.
const M = preload("res://scripts/mesh_factory.gd")
const POWER := 0.9
const BASE := [
	Vector4(0.09, -0.925, 0.10, 0.16), Vector4(0.34, -0.89, 0.37, 0.14),
	Vector4(0.55, -0.81, 0.56, 0.11), Vector4(0.72, -0.69, 0.70, 0.075),
	Vector4(0.845, -0.53, 0.81, 0.035), Vector4(0.925, -0.33, 0.875, 0),
	Vector4(0.947, -0.10, 0.90, -0.016), Vector4(0.96, 0.20, 0.91, -0.025),
	Vector4(0.924, 0.43, 0.88, -0.04), Vector4(0.835, 0.63, 0.79, -0.05),
	Vector4(0.68, 0.80, 0.66, -0.05), Vector4(0.48, 0.915, 0.48, -0.05),
	Vector4(0.25, 0.98, 0.25, -0.05), Vector4(0.04, 1, 0.04, -0.05)
]
# Half widths from chin to cheek, plus the chin extension.
const PROFILES := {
	"round": [0.10, 0.39, 0.62, 0.78, 0.904, 0.963, -0.060],
	"oval": [0.09, 0.30, 0.48, 0.64, 0.773, 0.888, 0.100],
	"square": [0.18, 0.54, 0.78, 0.87, 0.913, 0.938, 0.012],
	"heart": [0.06, 0.22, 0.39, 0.60, 0.804, 0.953, 0.018]
}
var _rows: Array = []
var _last: CharacterParams
var _skin: MeshInstance3D
var _eyes: Node3D
var _brows: Array[MeshInstance3D] = []
var _spots: Array[Node3D] = []
var _mouth: MeshInstance3D
var _teeth: MeshInstance3D
var _tongue: MeshInstance3D


func create(head: Node3D, eyes: Node3D, skin: Material, brow: Material, ink: Material) -> void:
	_eyes = eyes
	_skin = _part(head, "Face", skin)
	_brows = [_part(head, "BrowLeft", brow), _part(head, "BrowRight", brow)]
	_mouth = _part(head, "Mouth", ink)
	_teeth = _part(head, "Teeth", MaterialFactory.cloth(Color("fff8eb"), 0.65))
	_tongue = _part(head, "Tongue", MaterialFactory.cloth(Color("e46273"), 0.65))
	for child in head.get_children():
		if child.name.begins_with("Freckle"):
			_spots.append(child)


func _part(head: Node3D, label: String, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.material_override = material
	head.add_child(node)
	return node


func update(p: CharacterParams) -> bool:
	var shape := not _last or p.face_shape != _last.face_shape or p.jaw_width != _last.jaw_width \
			or p.chin_length != _last.chin_length
	if shape:
		_fit_skin(p)
	var eyes_changed := shape or p.eye_spacing != _last.eye_spacing or p.eye_size != _last.eye_size \
			or p.eye_shape != _last.eye_shape or p.eye_tilt != _last.eye_tilt
	if eyes_changed:
		_fit_eyes(p)
	if eyes_changed or p.brow_style != _last.brow_style or p.brow_height != _last.brow_height \
			or p.brow_thickness != _last.brow_thickness or p.brow_tilt != _last.brow_tilt:
		_fit_brows(p)
	if shape or p.mouth_style != _last.mouth_style or p.mouth_width != _last.mouth_width \
			or p.mouth_height != _last.mouth_height:
		_fit_mouth(p)
	# Character.set_params replaces its normalized copy on each edit.
	_last = p
	return shape


func _fit_skin(p: CharacterParams) -> void:
	_rows = BASE.duplicate()
	var profile: Array = PROFILES.get(p.face_shape, [])
	for i in 6:
		var row: Vector4 = BASE[i]
		var weight := smoothstep(0.33, 0.81, -row.y)
		if not profile.is_empty():
			row.x = profile[i]
			row.y -= weight * profile[6]
		row.x = minf(0.973, row.x * lerpf(1.0, p.jaw_width, weight))
		row.y -= weight * (p.chin_length - 1.0) * 0.54
		_rows[i] = row
	_skin.mesh = M.profile(_rows, 56, POWER)
	for dot in _spots:
		dot.position.z = _depth(dot.position.x, dot.position.y) + 0.006


## Move facial hair anchors with the underlying jaw. Below the chin, keep
## the width at the beard line and translate the hanging lengths together.
func jaw_point(point: Vector3) -> Vector3:
	var y := maxf(point.y, -0.75)
	for i in range(2, 7):
		var upper: Vector4 = BASE[i]
		if y > upper.y:
			continue
		var lower: Vector4 = BASE[i - 1]
		var t := inverse_lerp(lower.y, upper.y, y)
		var row: Vector4 = _rows[i - 1].lerp(_rows[i], t)
		point.x *= row.x / lerpf(lower.x, upper.x, t)
		var shift := row.y - y
		# Leave the gap below the mouth open even on very short chins.
		point.y += minf(shift, 0.04 + 0.08 * absf(point.x))
		break
	return point


func _depth(x: float, y: float) -> float:
	# Invert the same superellipse used by MeshFactory.profile.
	for i in range(1, _rows.size()):
		var upper: Vector4 = _rows[i]
		if y > upper.y:
			continue
		var lower: Vector4 = _rows[i - 1]
		var row := lower.lerp(upper, clampf(inverse_lerp(lower.y, upper.y, y), 0.0, 1.0))
		var ratio := minf(1.0, absf(x) / row.x)
		return row.w + row.z * pow(1.0 - pow(ratio, 2.0 / POWER), POWER * 0.5)
	return 0.0


func _fit_eyes(p: CharacterParams) -> void:
	var shape := Vector2.ONE
	var tilt := deg_to_rad(p.eye_tilt)
	match p.eye_shape:
		"round": shape = Vector2(1.12, 0.925)
		"almond":
			shape = Vector2(1.13, 0.68)
			tilt += 0.16
		"relaxed":
			shape = Vector2(1.0, 0.48)
			tilt -= 0.08
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var eye := _eyes.get_child(i) as Node3D
		var x := 0.358 * side * p.eye_spacing
		eye.position = Vector3(x, 0, _depth(x, _eyes.position.y) - 0.009)
		eye.rotation = Vector3(0, side * 0.31 * p.eye_spacing, side * tilt)
		eye.scale = Vector3(shape.x * p.eye_size, shape.y * p.eye_size, 1.0)


func _fit_brows(p: CharacterParams) -> void:
	for i in 2:
		var node := _brows[i]
		node.visible = p.brow_style != "none"
		if not node.visible:
			continue
		var side := -1.0 if i == 0 else 1.0
		var center := side * (0.358 * p.eye_spacing + 0.018)
		var height := 0.202 + 0.070 * p.brow_height + 0.16 * (p.eye_size - 1.0)
		var slope := tan(deg_to_rad(p.brow_tilt)) * 0.18
		var edge := func(u: float) -> Vector2:
			var t := u * side
			var y := height + slope * t
			match p.brow_style:
				"soft": y += 0.065 * (1.0 - t * t) - 0.012 * t
				"arched": y += 0.109 * (1.0 - t * t) + 0.025 * t
				"angled": y += 0.070 * t + 0.038 - 0.08 * absf(t - 0.48)
				"worried": y += 0.035 * (1.0 - t * t) - 0.081 * t
			var r := (0.011 + 0.031 * (1.0 - t * t) - 0.007 * t) * p.brow_thickness
			return Vector2(y - r, y + r)
		node.mesh = _band(center, 0.185, edge, 0.014)


func _fit_mouth(p: CharacterParams) -> void:
	var style := p.mouth_style
	var y := -0.532 + p.mouth_height * 0.066
	var half := (0.109 if style == "surprise" else 0.23) * p.mouth_width
	var edge := func(u: float) -> Vector2:
		var curve := 1.0 - u * u
		var center := y
		var radius := 0.007 + 0.017 * curve
		match style:
			"smile": center += 0.065 - 0.107 * curve
			"smirk": center += 0.066 * u - 0.047 * curve
			"frown": center -= 0.06 - 0.102 * curve
			"grin", "laugh":
				center += 0.052 - 0.067 * curve
				radius = 0.007 + (0.104 if style == "laugh" else 0.069) * curve
			"surprise": radius = 0.108 * sqrt(maxf(0.0, curve))
		return Vector2(center - radius, center + radius)
	_mouth.mesh = _band(0.0, half, edge, 0.012)
	_teeth.visible = style in ["grin", "laugh"]
	_tongue.visible = style == "laugh"
	if _teeth.visible:
		var teeth := func(u: float) -> Vector2:
			var top: float = edge.call(u * 0.88).y - 0.016
			return Vector2(top - 0.062 * (1.0 - u * u), top)
		_teeth.mesh = _band(0.0, half * 0.88, teeth, 0.021)
	if _tongue.visible:
		var tongue := func(u: float) -> Vector2:
			var bottom: float = edge.call(u * 0.68).x + 0.009
			return Vector2(bottom, bottom + 0.061 * (1.0 - u * u))
		_tongue.mesh = _band(0.0, half * 0.68, tongue, 0.021)


## Lay each strip across the cheek, including its vertical curvature.
func _band(center: float, half: float, edges: Callable, offset: float) -> ArrayMesh:
	const STEPS := 32
	const ROWS := 5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var u := 2.0 * i / STEPS - 1.0
		var x := center + half * u
		var limits: Vector2 = edges.call(u)
		for j in ROWS:
			var y := lerpf(limits.x, limits.y, float(j) / (ROWS - 1))
			surface.add_vertex(Vector3(x, y, _depth(x, y) + offset))
			if i < STEPS and j < ROWS - 1:
				var k := i * ROWS + j
				for index in [k, k + 1, k + ROWS, k + ROWS, k + 1, k + ROWS + 1]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()
