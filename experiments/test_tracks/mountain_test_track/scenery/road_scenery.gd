@tool
class_name RoadScenery
extends Node3D
## What stands beside the mountain road: a concrete wall under the rock, trees over
## the drop, and a steel gallery that covers a part of the road. Only to be seen:
## the track adds what is solid.

const WALL_HEIGHT := 1.15
const WALL_INWARDS := 0.12        ## Meters over the edge of the road, so the rock doesn't cover it.
const WALL_TOP := 0.45
const PANEL_LENGTH := 6.0         ## Meters of road for each panel of the texture.
const BEAM := 0.3
const THIN_BEAM := 0.14

@export_group("Gallery")
@export var gallery_start: float = 2710.0  ## Meters from the start.
@export var gallery_length: float = 132.0
@export var gallery_height: float = 10.0

@export_group("Trees")
@export_range(0.0, 1.0) var tree_chance: float = 0.5 ## In each place where one fits.
@export var tree_height: float = 13.0
@export var ramp_margin: float = 45.0      ## Meters before and after a jump without trees.

@onready var _walls: MeshInstance3D = %Walls
@onready var _trees: MultiMeshInstance3D = %Trees
@onready var _steel: MultiMeshInstance3D = %Steel


## The track calls it. [param first] and [param spacing] tell the distance of each center.
func place(centers: PackedVector3Array, rights: PackedVector3Array, half_width: float, edge: float, first: float, spacing: float, ramps: Array[Node]) -> void:
	var gallery := get_gallery_sections(first, spacing, centers.size())
	_build_walls(centers, rights, half_width, spacing, gallery)
	_build_gallery(centers, rights, half_width, gallery)
	_place_trees(centers, rights, edge, first, spacing, ramps, gallery)


## X is the first road section of the gallery and Y the last one.
func get_gallery_sections(first: float, spacing: float, count: int) -> Vector2i:
	var start := clampi(roundi((gallery_start - first) / spacing), 0, count - 1)
	return Vector2i(start, mini(start + roundi(gallery_length / spacing), count - 1))


func _build_walls(centers: PackedVector3Array, rights: PackedVector3Array, half_width: float, spacing: float, gallery: Vector2i) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in centers.size() - 1:
		_add_wall_piece(surface, centers, rights, i, -1.0, half_width, spacing)
		if i >= gallery.x and i < gallery.y:
			_add_wall_piece(surface, centers, rights, i, 1.0, half_width, spacing)
	_walls.mesh = surface.commit()


func _add_wall_piece(surface: SurfaceTool, centers: PackedVector3Array, rights: PackedVector3Array, i: int, side: float, half_width: float, spacing: float) -> void:
	var inner := half_width - WALL_INWARDS
	var lines: Array[PackedVector3Array] = []
	for at: int in [i, i + 1]:
		var out := rights[at] * side
		lines.append(PackedVector3Array([
			centers[at] + out * inner, centers[at] + out * (inner + 0.06) + Vector3.UP * WALL_HEIGHT,
			centers[at] + out * (inner + WALL_TOP) + Vector3.UP * WALL_HEIGHT, centers[at] + out * (inner + WALL_TOP),
		]))
	var along := Vector2(i * spacing, (i + 1) * spacing) / PANEL_LENGTH
	var heights: Array[Vector2] = [Vector2(1.0, 0.04), Vector2(0.04, 0.0), Vector2(0.0, 1.0)]
	var normals: Array[Vector3] = [-rights[i] * side, Vector3.UP, rights[i] * side]
	for part in 3:
		var corners: Array[Vector3] = [lines[0][part], lines[1][part], lines[1][part + 1], lines[0][part + 1]]
		var uvs: Array[Vector2] = [
			Vector2(along.x, heights[part].x), Vector2(along.y, heights[part].x),
			Vector2(along.y, heights[part].y), Vector2(along.x, heights[part].y),
		]
		var clockwise := (corners[2] - corners[0]).cross(corners[1] - corners[0]).dot(normals[part]) > 0.0
		surface.set_normal(normals[part])
		for corner: int in ([0, 1, 2, 0, 2, 3] if clockwise else [3, 2, 0, 2, 1, 0]):
			surface.set_uv(uvs[corner])
			surface.add_vertex(corners[corner])


## A frame every two road sections, joined by long beams, with bars on its sides and roof.
func _build_gallery(centers: PackedVector3Array, rights: PackedVector3Array, half_width: float, gallery: Vector2i) -> void:
	var beams: Array[Transform3D] = []
	var wall := Vector3.UP * WALL_HEIGHT
	var top := Vector3.UP * gallery_height
	var out := half_width + 0.15
	for i in range(gallery.x, gallery.y, 2):
		var next := mini(i + 2, gallery.y)
		var left := centers[i] - rights[i] * out
		var right := centers[i] + rights[i] * out
		var left_next := centers[next] - rights[next] * out
		var right_next := centers[next] + rights[next] * out
		var peak := centers[i] + top + Vector3.UP * 2.0
		var peak_next := centers[next] + top + Vector3.UP * 2.0
		for side: Array in [[left, left_next], [right, right_next]]:
			beams.append(_make_beam(side[0], side[0] + top, BEAM))
			beams.append(_make_beam(side[0] + top, peak, BEAM))
			beams.append(_make_beam(side[0] + top, side[1] + top, BEAM))
			beams.append(_make_beam(side[0] + wall, side[1] + top, THIN_BEAM))
			for part: float in [0.3, 0.55, 0.8]:
				beams.append(_make_beam(side[0] + top * part, side[1] + top * part, THIN_BEAM))
			for part: float in [0.33, 0.66]:
				beams.append(_make_beam((side[0] + top).lerp(peak, part), (side[1] + top).lerp(peak_next, part), THIN_BEAM))
			for part: float in [0.25, 0.5, 0.75]:
				var foot: Vector3 = (side[0] as Vector3).lerp(side[1], part)
				beams.append(_make_beam(foot + wall, foot + top, THIN_BEAM))
				beams.append(_make_beam(foot + top, peak.lerp(peak_next, part), THIN_BEAM))
		beams.append(_make_beam(left + top, right + top, THIN_BEAM))
		beams.append(_make_beam(peak, peak_next, BEAM))
	_steel.multimesh.instance_count = beams.size()
	for i in beams.size():
		_steel.multimesh.set_instance_transform(i, beams[i])


func _make_beam(from: Vector3, to: Vector3, thickness: float) -> Transform3D:
	var direction := to - from
	var up := Vector3.UP if absf(direction.normalized().y) < 0.95 else Vector3.RIGHT
	return Transform3D(Basis.looking_at(direction, up) * Basis.from_scale(Vector3(thickness, thickness, direction.length())), (from + to) * 0.5)


## They grow on the cliff, so only their tops are seen from the road. It is always the same forest.
func _place_trees(centers: PackedVector3Array, rights: PackedVector3Array, edge: float, first: float, spacing: float, ramps: Array[Node], gallery: Vector2i) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var places: Array[Transform3D] = []
	for i in range(0, centers.size(), 2):
		var distance := first + i * spacing
		# Always the same amount of random numbers, so moving a ramp doesn't change the other trees.
		var is_here := random.randf() < tree_chance
		var size := random.randf_range(0.75, 1.15) * tree_height
		var out := random.randf_range(3.5, 7.0)
		var sink := random.randf_range(0.5, 0.68)
		if not is_here or (i >= gallery.x and i <= gallery.y):
			continue
		var is_in_jump := ramps.any(func(ramp: JumpRamp) -> bool:
			return distance > ramp.distance - ramp_margin and distance < ramp.landing_distance + ramp_margin)
		if is_in_jump:
			continue
		var middle := centers[i] + rights[i] * (edge + out) + Vector3.UP * size * (0.5 - sink)
		places.append(Transform3D(Basis.from_scale(Vector3(size * 0.67, size, 1.0)), middle))
	_trees.multimesh.instance_count = places.size()
	for i in places.size():
		_trees.multimesh.set_instance_transform(i, places[i])
