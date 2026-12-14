class_name MeshFactory
extends RefCounted
## Small library of runtime mesh builders.
##
## Limbs, hands and feet use Godot's parametric primitive meshes. The torso,
## clothing and hair use procedurally generated triangle meshes so the
## silhouette can react to sliders instead of being baked at import time.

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
	mesh.ring_segments = 32
	mesh.rings = 8
	return mesh


## --- Lathe ----------------------------------------------------------------

## Revolves a profile of (radius, height) samples around the Y axis.
## The profile must run from the bottom ring to the top ring.
static func lathe(profile: Array, segments: int = 36, cap_top: bool = true, cap_bottom: bool = true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_count := profile.size()
	if ring_count < 2:
		return mesh

	var verts := PackedVector3Array()
	verts.resize(ring_count * segments)
	for i in ring_count:
		var sample: Vector2 = profile[i]
		var y := float(sample.y)
		var radius := maxf(float(sample.x), 0.001)
		for k in segments:
			var angle := TAU * float(k) / float(segments)
			verts[i * segments + k] = Vector3(radius * cos(angle), y, radius * sin(angle))

	# Side quads. Rings are stored bottom-to-top; the winding below produces
	# outward-facing normals (verified against right-hand rule).
	for i in ring_count - 1:
		for k in segments:
			var k2 := (k + 1) % segments
			var a := i * segments + k
			var b := i * segments + k2
			var c := (i + 1) * segments + k2
			var d := (i + 1) * segments + k
			st.add_vertex(verts[a])
			st.add_vertex(verts[c])
			st.add_vertex(verts[b])
			st.add_vertex(verts[a])
			st.add_vertex(verts[d])
			st.add_vertex(verts[c])

	if cap_bottom:
		var center := Vector3(0.0, float(profile[0].y), 0.0)
		for k in segments:
			var k2 := (k + 1) % segments
			st.add_vertex(center)
			st.add_vertex(verts[k])
			st.add_vertex(verts[k2])

	if cap_top:
		var center := Vector3(0.0, float(profile[ring_count - 1].y), 0.0)
		var base := (ring_count - 1) * segments
		for k in segments:
			var k2 := (k + 1) % segments
			st.add_vertex(center)
			st.add_vertex(verts[base + k2])
			st.add_vertex(verts[base + k])

	st.generate_normals()
	st.commit(mesh)
	return mesh


## --- Sphere cap ----------------------------------------------------------

## Builds the upper part of a sphere between [param start_angle] and
## [param end_angle], measured from the north pole in radians.
## Used for hair bowls: the bottom rim is intentionally left open.
static func sphere_cap(radius: float, start_angle: float, end_angle: float, segments: int = 36, rings: int = 14) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var has_pole := start_angle <= 0.001
	var verts := PackedVector3Array()
	var ring_start := 0
	if has_pole:
		verts.append(Vector3(0.0, radius, 0.0))
		ring_start = 1

	var ring_count := rings + 1 - ring_start
	for j in ring_count:
		var index := j + ring_start
		var angle := start_angle + (end_angle - start_angle) * float(index) / float(rings)
		var ring_radius := maxf(radius * sin(angle), 0.0001)
		var y := radius * cos(angle)
		for k in segments:
			var theta := TAU * float(k) / float(segments)
			verts.append(Vector3(ring_radius * cos(theta), y, ring_radius * sin(theta)))

	if has_pole:
		for k in segments:
			var k2 := (k + 1) % segments
			# Pole fan: (pole, next, previous) so the triangles face up.
			st.add_vertex(verts[0])
			st.add_vertex(verts[1 + k2])
			st.add_vertex(verts[1 + k])

	for j in ring_count - 1:
		var upper := (1 if has_pole else 0) + j * segments
		var lower := upper + segments
		for k in segments:
			var k2 := (k + 1) % segments
			var a := upper + k
			var b := upper + k2
			var c := lower + k2
			var d := lower + k
			st.add_vertex(verts[a])
			st.add_vertex(verts[b])
			st.add_vertex(verts[c])
			st.add_vertex(verts[a])
			st.add_vertex(verts[c])
			st.add_vertex(verts[d])

	st.generate_normals()
	st.commit(mesh)
	return mesh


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
