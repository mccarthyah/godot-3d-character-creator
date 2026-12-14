extends RefCounted
## Shared construction tools. Mesh instances reference a small palette so
## colour sliders can update the whole garment without rebuilding geometry.
const M = preload("res://scripts/mesh_factory.gd")
const Catalog = preload("res://scripts/wardrobe_catalog.gd")
var fabric := _cloth("198e95")
var shadow := _cloth("16466b")
var light := _cloth("68c5ca")
var gold := _metal("ffc358")
var silver := _metal("c2d9ef")
var dark := _cloth("232339")
var cream := _cloth("fff1ce")
var red := _cloth("b52e52")
var leaf := _cloth("388661")
var leather := _cloth("703b2d")
var violet := _cloth("6640a7")
var gem := _metal("45e3e9")
var sphere := M.sphere(1.0)
var root: Node3D


func _cloth(hex: String) -> StandardMaterial3D:
	return MaterialFactory.cloth(Color(hex), 0.75)


func _metal(hex: String) -> StandardMaterial3D:
	var mat := MaterialFactory.metal(Color(hex))
	mat.metallic = 0.37
	mat.roughness = 0.36
	return mat


func tint(color: Color) -> void:
	fabric.albedo_color = color
	shadow.albedo_color = color.darkened(0.34)
	light.albedo_color = color.lightened(0.23)


func reset(parent: Node3D, id: String) -> void:
	root = parent
	for child in root.get_children():
		child.free()
	root.set_meta("style", id)


func part(label: String, mesh: Mesh, mat: Material, pos := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.scale = size
	root.add_child(node, true)
	return node


func oval(label: String, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	return part(label, sphere, mat, pos, size)


func sweep(label: String, mat: Material, path: Array, widths: Vector4, flat := 1.0) -> MeshInstance3D:
	return part(label, M.sweep(path[0], path[1], path[2], path[3], widths, flat), mat)


func bar(label: String, mat: Material, a: Vector3, b: Vector3, radius: float) -> MeshInstance3D:
	var node := part(label, M.capsule(radius, a.distance_to(b) + radius * 2), mat, (a + b) * 0.5)
	node.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return node


func box(label: String, mat: Material, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(label, mesh, mat, pos)


func jewel(pos: Vector3, radius: float, mat: Material, angle := 0.0) -> void:
	var cut := M.profile([Vector4(0.02, -1, 0.01, 0), Vector4(0.73, 0, 0.41, 0), Vector4(0.02, 1, 0.01, 0)], 6)
	part("Jewel", cut, mat, pos, Vector3.ONE * radius).rotation.y = angle


func star(pos: Vector3, radius: float, mat: Material, angle := 0.0, pitch := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		st.add_vertex(Vector3(0, 0, 0.32))
		for j in [i, i + 1]:
			var a: float = j * PI / 5
			st.add_vertex(Vector3(sin(a), cos(a), 0) * (1.0 if j % 2 == 0 else 0.46))
	st.generate_normals()
	st.index()
	part("Star", st.commit(), mat, pos, Vector3.ONE * radius).rotation = Vector3(pitch, angle, 0)
