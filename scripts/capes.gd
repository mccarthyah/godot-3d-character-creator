extends "res://scripts/wardrobe_parts.gd"
## Two-sided panels, gathered shoulders and a scalloped or pointed hem.
const ANCHOR := 0.123
var _length := 0.0
var _width := 0.0
var _style := ""
var _flare := 0.0
var _flare_depth := 0.51


func build(parent: Node3D, mantle: Node3D, id: String, outfit: String, length: float) -> void:
	reset(mantle, id)
	reset(parent, id)
	_style = id
	if id == "none":
		return
	_flare = 0.0
	if Catalog.has_skirt(outfit):
		# Short, wide skirts reach their full radius nearer the waist.
		_flare_depth = lerpf(0.345, 0.51, length)
		_flare = 0.082
		if outfit in ["ball", "ballet", "winter", "garden"]:
			_flare += 0.056
		if outfit == "ballet":
			_flare_depth = lerpf(0.26, 0.33, length)
	_length = 0.526
	_width = 0.263
	var trim := gold
	match id:
		"scout":
			_length = 0.296
			_width = 0.222
			trim = leather
		"night":
			_width = 0.321
			trim = dark
		"star":
			trim = silver
		"petal":
			_length = 0.412
			trim = cream
	# Hinge the train at the nape. Clasps and shoulder pieces stay fitted
	# to the chest even when the hem swings up behind a kick.
	_panel(0, 0.944, fabric)
	_panel(0.944, 1.0, trim)
	root = mantle
	oval("Yoke", cream if id == "regal" else fabric, Vector3(0, 0.002, -0.103), Vector3(0.141, 0.026, 0.049))
	for s: float in [-1, 1]:
		oval("Mantle", cream if id == "regal" else fabric, Vector3(s * 0.102, 0.009, -0.012),
			Vector3(0.077, 0.043, 0.126)).rotation.z = -s * 0.28
		oval("Clasp", trim, Vector3(s * 0.099, -0.024, 0.103), Vector3(0.026, 0.026, 0.012))
		oval("Inlay", gem if id == "star" else fabric, Vector3(s * 0.099, -0.024, 0.113), Vector3.ONE * 0.012)
	if id == "regal":
		for i in range(-5, 6):
			oval("Fur", cream, Vector3(i * 0.026, 0, -0.104), Vector3(0.029, 0.047, 0.026))
	root = parent
	if id == "regal":
		for i in range(-1, 2):
			jewel(_point(i * 0.195, 0.54 + absf(i) * 0.07) + Vector3(0, 0, -0.012), 0.048, gold, PI)
	if id == "star":
		for i in 13:
			var t := 0.26 + 0.59 * i / 13
			var x := 0.78 * sin(i * 2.4)
			star(_point(x, t) + Vector3(0, 0, -0.009), 0.025 if i % 2 else 0.015, cream, PI)


func _point(u: float, t: float) -> Vector3:
	var cut := 0.0
	match _style:
		"scout": cut = 0.083 * absf(u)
		"petal": cut = 0.029 * (1.0 - cos(u * PI * 5))
		"night": cut = 0.079 * sqrt(absf(sin(u * 3 * PI)))
		"star": cut = 0.11 * absf(u)
		_: cut = 0.043 * u * u
	var folds := (0.008 + 0.009 * t) * cos(5 * PI * u)
	return Vector3(u * lerpf(0.129, _width, t), -_length * t + cut * t * t,
		ANCHOR - 0.138 - 0.126 * t + u * u * (0.022 + 0.041 * t) + folds
		- _flare * smoothstep(0.065, _flare_depth, t * _length))


func _panel(start: float, end: float, mat: StandardMaterial3D) -> void:
	const COLS := 60
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 10:
		for i in COLS + 1:
			st.add_vertex(_point(2.0 * i / COLS - 1.0, lerpf(start, end, j / 9.0)))
			if i == COLS or j == 9:
				continue
			var k := j * (COLS + 1) + i
			for index in [k, k + COLS + 1, k + 1, k + 1, k + COLS + 1, k + COLS + 2]:
				st.add_index(index)
	st.generate_normals()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	part("Train", st.commit(), mat)
