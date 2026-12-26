## HandGripBody: a device's shape, as something a hand can be asked to stay out of and close round.
##
## A shell is not a watertight solid, so "inside" is worked out from three sets of straight rays, one along each axis:
## a point is inside when it lies between the first and last thing met along all three. That keeps the gap between a
## Nintendo 64 pad's three prongs open, which a collision box does not. Plain numbers: built and asked on a worker.
class_name HandGripBody
extends RefCounted

const CELL := 0.004

var box := AABB()
var _tree := TriangleMesh.new()
var _cells := Vector3i.ZERO
## Per axis: the least and greatest coordinate met along it, one pair a column of the other two.
var _low: Array[PackedFloat32Array] = []
var _high: Array[PackedFloat32Array] = []


## `parts`: [transform into the wanted frame, vertices, indices] each. Null when there is nothing solid.
static func of(parts: Array) -> HandGripBody:
	var made := HandGripBody.new()
	var faces := PackedVector3Array()
	for part: Array in parts:
		var points: PackedVector3Array = (part[0] as Transform3D) * (part[1] as PackedVector3Array)
		var order: PackedInt32Array = part[2]
		var at := faces.size()
		faces.resize(at + order.size())
		for k in order.size():
			faces[at + k] = points[order[k]]
	if faces.size() < 3 or not made._tree.create_from_faces(faces):
		return null
	made.box = AABB(faces[0], Vector3.ZERO)
	for p in faces:
		made.box = made.box.expand(p)
	made._cells = Vector3i((made.box.size / CELL).ceil()).max(Vector3i.ONE)
	for axis in 3:
		made._scan(axis)
	return made


func _scan(axis: int) -> void:
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	var low := PackedFloat32Array()
	var high := PackedFloat32Array()
	low.resize(_cells[u] * _cells[v])
	high.resize(low.size())
	var along := Vector3.ZERO
	along[axis] = 1.0
	for i in _cells[u]:
		for k in _cells[v]:
			var from := box.position
			from[u] += (i + 0.5) * CELL
			from[v] += (k + 0.5) * CELL
			from[axis] = box.position[axis] - 0.01
			var near := _tree.intersect_ray(from, along)
			var at := i * _cells[v] + k
			if near.is_empty():
				low[at] = INF
				high[at] = -INF
				continue
			from[axis] = box.end[axis] + 0.01
			var far := _tree.intersect_ray(from, -along)
			low[at] = (near["position"] as Vector3)[axis]
			high[at] = (far["position"] as Vector3)[axis] if not far.is_empty() else low[at]
	_low.append(low)
	_high.append(high)


## How deep `p` is in the device (m), 0 outside it.
func depth(p: Vector3) -> float:
	if not box.has_point(p):
		return 0.0
	var cell := Vector3i((p - box.position) / CELL).clamp(Vector3i.ZERO, _cells - Vector3i.ONE)
	var least := INF
	for axis in 3:
		var at := cell[(axis + 1) % 3] * _cells[(axis + 2) % 3] + cell[(axis + 2) % 3]
		least = minf(least, minf(p[axis] - _low[axis][at], _high[axis][at] - p[axis]))
		if least <= 0.0:
			return 0.0
	return least


## How far `p` is from the device along `dir`, up to `most`; what is already in it is 0.
func gap(p: Vector3, dir: Vector3, most: float) -> float:
	var back := 0.02
	var hit := _tree.intersect_ray(p - dir * back, dir)
	return clampf((hit["position"] as Vector3).distance_to(p - dir * back) - back, 0.0, most) if not hit.is_empty() else most
