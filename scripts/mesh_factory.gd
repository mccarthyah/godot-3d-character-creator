class_name MeshFactory
extends RefCounted
## Small library of runtime mesh builders.
##
## Profiles describe fitted garments and face contours. Tapered sweeps
## follow the curves of strands, facial details and trim.

const TAU := 6.283185307179586


## --- Primitive meshes -----------------------------------------------------

static func capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = maxf(radius, 0.001)
	# CapsuleMesh.height includes the hemispherical ends.
	mesh.height = maxf(height, mesh.radius * 2.0 + 0.002)
	mesh.radial_segments = 24
	mesh.rings = 8
	return mesh


static func sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = maxf(radius, 0.001)
	mesh.height = maxf(mesh.radius * 2.0, 0.002)
	mesh.radial_segments = 32
	mesh.rings = 20
	return mesh


static func torus(inner_radius: float, outer_radius: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(inner_radius, 0.001)
	mesh.outer_radius = maxf(outer_radius, mesh.inner_radius + 0.001)
	mesh.ring_segments = 12
	mesh.rings = 64
	return mesh


## Rounded, elliptical cross sections ordered from bottom to top.
## Each Vector4 holds half-width, height, half-depth and forward offset.
static func profile(rows: Array, segments: int = 36, power: float = 1.0) -> ArrayMesh:
	var points := PackedVector3Array()
	for row: Vector4 in rows:
		for k in segments:
			var angle := TAU * k / segments
			var x := cos(angle)
			var z := sin(angle)
			points.append(Vector3(row.x * signf(x) * pow(absf(x), power),
					row.y, row.w + row.z * signf(z) * pow(absf(z), power)))
	return _join_rings(points, segments)


## Sweep a tapered strand along a cubic curve. Use a transported frame so
## eyebrows, hair locks and cords stay smooth around a bend.
static func sweep(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		radii: Vector4, flatten: float = 1.0, steps: int = 16) -> ArrayMesh:
	const SIDES := 12
	var points := PackedVector3Array()
	var axis := Vector3.BACK
	if absf((b - a).normalized().dot(axis)) > 0.95:
		axis = Vector3.UP
	for i in steps + 1:
		var t := float(i) / steps
		var center := a.bezier_interpolate(b, c, d, t)
		var tangent := a.bezier_derivative(b, c, d, t).normalized()
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent).normalized()
		var r := bezier_interpolate(radii.x, radii.y, radii.z, radii.w, t)
		for j in SIDES:
			var angle := TAU * j / SIDES
			points.append(center + r * (across * cos(angle) + axis * sin(angle) * flatten))
	return _join_rings(points, SIDES)


static func _join_rings(points: PackedVector3Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		st.add_vertex(point)
	var last := points.size() - sides
	for i in last:
		var next := i + 1 if (i + 1) % sides else i + 1 - sides
		st.add_index(i)
		st.add_index(next)
		st.add_index(next + sides)
		st.add_index(i)
		st.add_index(next + sides)
		st.add_index(i + sides)
	# Give the end faces separate vertices to keep crisp, flat hems.
	st.set_smooth_group(1)
	for start: int in [0, last]:
		var base := points.size() if start == 0 else points.size() + sides
		for j in sides:
			st.add_vertex(points[start + j])
		for j in range(1, sides - 1):
			st.add_index(base)
			st.add_index(base + (j + 1 if start == 0 else j))
			st.add_index(base + (j if start == 0 else j + 1))
	st.generate_normals()
	return st.commit()


## --- Image helpers --------------------------------------------------------

## Creates a radial gradient image. [param inner] is the colour at the centre,
## [param outer] the colour at the edge and [param softness] controls how
## quickly the falloff happens (values below 1 tighten the gradient).
static func radial_image(size: int, inner: Color, outer: Color, softness: float = 1.0) -> Image:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := float(size) * 0.5
	var reach := maxf(softness, 0.001)
	for y in size:
		for x in size:
			var dx := float(x) + 0.5 - half
			var dy := float(y) + 0.5 - half
			var distance := sqrt(dx * dx + dy * dy) / half
			var t := clampf(distance / reach, 0.0, 1.0)
			image.set_pixel(x, y, inner.lerp(outer, t))
	return image
