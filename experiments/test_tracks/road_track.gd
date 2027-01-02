@tool
class_name RoadTrack
extends TestTrack
## Track with a road built from the points of [code]%Centerline[/code]. Move those
## points in the editor and everything follows them.
##
## A closed line is a circuit, and an open one goes from one place to another.
## Each track adds what is beside its road in [method _build_sides].

const SEGMENT_LENGTH := 4.0  ## Meters. Shorter = smoother curves.
const RESPAWN_MARGIN := 4.0  ## Meters from the edge of the road where a car can come back.

@export_range(10.0, 80.0, 1.0, "suffix:m") var road_width: float = 40.0:
	set(value):
		road_width = value
		_rebuild()

var _spacing: float = SEGMENT_LENGTH ## Real meters between two sections of the road.
var _first_distance: float = 0.0     ## Of the first section. Negative = the road begins before the start.

@onready var _centerline: Path3D = %Centerline
@onready var _checkpoints: CheckpointRoute = %Checkpoints
@onready var _start_arch: TrackArch = %StartArch
@onready var _road_mesh: MeshInstance3D = %RoadMesh


func _ready() -> void:
	super()
	_centerline.curve_changed.connect(_rebuild)
	_rebuild()


## Override to add walls, edges or scenery. [param rights] points to the right of
## the road at each center.
func _build_sides(_centers: PackedVector3Array, _rights: PackedVector3Array) -> void:
	pass


## Meters from the center line to the edge. Override it if there is more ground beside the road.
func _get_drivable_half_width() -> float:
	return road_width * 0.5


func _rebuild() -> void:
	# Setters also run while the scene is loading, before the nodes exist.
	if not is_node_ready():
		return
	var centers := _sample_centerline()
	var rights := _get_right_directions(centers)
	_build_road(centers, rights)
	_build_sides(centers, rights)
	_start_arch.place(_centerline, road_width)
	_checkpoints.place(_centerline, road_width)
	if not Engine.is_editor_hint():
		_car.checkpoints.respawn_side_limit = road_width * 0.5 - RESPAWN_MARGIN
		_car.progress.half_width = _get_drivable_half_width()


func _is_circuit() -> bool:
	return _centerline.curve.closed


## Evenly spaced points. On a circuit, the last one connects with the first one.
func _sample_centerline() -> PackedVector3Array:
	var length := _centerline.curve.get_baked_length()
	var count := ceili(length / SEGMENT_LENGTH)
	_spacing = length / count
	var centers := PackedVector3Array()
	for i in count if _is_circuit() else count + 1:
		centers.append(_centerline.curve.sample_baked(length * i / count))
	return centers


func _get_right_directions(centers: PackedVector3Array) -> PackedVector3Array:
	var rights := PackedVector3Array()
	for i in centers.size():
		var ahead := centers[_get_next(i, centers)]
		var behind := centers[i - 1] if i > 0 or _is_circuit() else centers[0]
		rights.append((ahead - behind).cross(Vector3.UP).normalized())
	return rights


func _get_next(i: int, centers: PackedVector3Array) -> int:
	return (i + 1) % centers.size() if _is_circuit() else mini(i + 1, centers.size() - 1)


func _get_segment_count(centers: PackedVector3Array) -> int:
	return centers.size() if _is_circuit() else centers.size() - 1


func _build_road(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var half_width := road_width * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _get_segment_count(centers):
		var next := _get_next(i, centers)
		var start := _first_distance + i * _spacing
		var end := start + _spacing
		_add_quad(surface, Vector3.UP, [
			centers[i] - rights[i] * half_width, centers[i] + rights[i] * half_width,
			centers[next] + rights[next] * half_width, centers[next] - rights[next] * half_width,
		], [
			Vector2(-half_width, start), Vector2(half_width, start),
			Vector2(half_width, end), Vector2(-half_width, end),
		])
	_road_mesh.mesh = surface.commit()
	(_road_mesh.material_override as ShaderMaterial).set_shader_parameter("road_width", road_width)


## Solid blocks along one side of the road, so fast cars can't get through.
## [param side] is -1 for the left and 1 for the right.
func _add_wall_blocks(
		body: StaticBody3D, centers: PackedVector3Array, rights: PackedVector3Array,
		side: float, height: float, thickness: float
) -> void:
	var shapes_owner := body.create_shape_owner(body)
	var up := Vector3.UP * height
	for i in _get_segment_count(centers):
		var next := _get_next(i, centers)
		var inner_a := centers[i] + rights[i] * side * road_width * 0.5
		var inner_b := centers[next] + rights[next] * side * road_width * 0.5
		var outer_a := inner_a + rights[i] * side * thickness
		var outer_b := inner_b + rights[next] * side * thickness
		var block := ConvexPolygonShape3D.new()
		block.points = [
			inner_a, inner_b, outer_a, outer_b,
			inner_a + up, inner_b + up, outer_a + up, outer_b + up,
		]
		body.shape_owner_add_shape(shapes_owner, block)


func _remove_shapes(body: StaticBody3D) -> void:
	for owner_id in body.get_shape_owners():
		body.remove_shape_owner(owner_id)


## Adds a rectangle that is visible from the side [param normal] points to.
func _add_quad(
		surface: SurfaceTool, normal: Vector3, corners: Array[Vector3], uvs: Array[Vector2] = []
) -> void:
	# Godot shows the side where the corners go clockwise.
	var clockwise_normal := (corners[2] - corners[0]).cross(corners[1] - corners[0])
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if clockwise_normal.dot(normal) < 0.0:
		order.reverse()

	surface.set_normal(normal)
	for corner in order:
		if not uvs.is_empty():
			surface.set_uv(uvs[corner])
		surface.add_vertex(corners[corner])
