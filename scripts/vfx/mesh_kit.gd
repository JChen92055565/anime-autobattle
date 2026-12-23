class_name MeshKit
extends RefCounted
## Simple shapes shared by everything that needs one. Building a shape takes time,
## so each size is built once and handed out again: never change a mesh you get here.

static var _made := {}   # description of the shape -> Mesh


static func sphere(r: float, segments := 24, rings := 12) -> SphereMesh:
	var key := ["sphere", r, segments, rings]
	if not _made.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = segments
		m.rings = rings
		_made[key] = m
	return _made[key]


static func capsule(r: float, h: float) -> CapsuleMesh:
	var key := ["capsule", r, h]
	if not _made.has(key):
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		_made[key] = m
	return _made[key]


## top_r 0 makes a cone.
static func cylinder(top_r: float, bottom_r: float, h: float, segments: int) -> CylinderMesh:
	var key := ["cylinder", top_r, bottom_r, h, segments]
	if not _made.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top_r
		m.bottom_radius = bottom_r
		m.height = h
		m.radial_segments = segments
		_made[key] = m
	return _made[key]


static func quad(size: float) -> QuadMesh:
	var key := ["quad", size]
	if not _made.has(key):
		var m := QuadMesh.new()
		m.size = Vector2(size, size)
		_made[key] = m
	return _made[key]


static func box(size: Vector3) -> BoxMesh:
	var key := ["box", size]
	if not _made.has(key):
		var m := BoxMesh.new()
		m.size = size
		_made[key] = m
	return _made[key]


static func torus(inner: float, outer: float, rings := 64, ring_segments := 32) -> TorusMesh:
	var key := ["torus", inner, outer, rings, ring_segments]
	if not _made.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = rings
		m.ring_segments = ring_segments
		_made[key] = m
	return _made[key]
