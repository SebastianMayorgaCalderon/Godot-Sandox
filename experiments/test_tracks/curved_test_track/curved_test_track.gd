@tool
class_name CurvedTestTrack
extends TestTrack
## Closed track with curves and solid walls, built from the points of
## [code]%Centerline[/code].
##
## Move those points in the editor to change the track: the road and the walls
## follow them.

const SEGMENT_LENGTH := 4.0  ## Meters. Shorter = smoother curves.
const WALL_THICKNESS := 4.0
const STRIPE_SEGMENTS := 3   ## Segments painted with the same color.
const WALL_COLORS: Array[Color] = [Color(0.85, 0.15, 0.15), Color(0.9, 0.9, 0.92)]

@export_range(10.0, 80.0, 1.0, "suffix:m") var road_width: float = 40.0:
	set(value):
		road_width = value
		_rebuild()

@export_range(0.5, 5.0, 0.1, "suffix:m") var wall_height: float = 1.2:
	set(value):
		wall_height = value
		_rebuild()

@onready var _centerline: Path3D = %Centerline
@onready var _checkpoints: CheckpointRoute = %Checkpoints
@onready var _start_arch: TrackArch = %StartArch
@onready var _road_mesh: MeshInstance3D = %RoadMesh
@onready var _walls: StaticBody3D = %Walls
@onready var _walls_mesh: MeshInstance3D = %WallsMesh


func _ready() -> void:
	super()
	_centerline.curve_changed.connect(_rebuild)
	_rebuild()


func _is_out_of_bounds(point: Vector3) -> bool:
	return point.y < -5.0


func _rebuild() -> void:
	# Setters also run while the scene is loading, before the nodes exist.
	if not is_node_ready():
		return
	var centers := _sample_centerline()
	var rights := _get_right_directions(centers)
	_build_road(centers, rights)
	_build_walls(centers, rights)
	_start_arch.place(_centerline, road_width)
	_checkpoints.place(_centerline, road_width)


## Evenly spaced points. The last one connects with the first one.
func _sample_centerline() -> PackedVector3Array:
	var length := _centerline.curve.get_baked_length()
	var count := ceili(length / SEGMENT_LENGTH)
	var centers := PackedVector3Array()
	for i in count:
		centers.append(_centerline.curve.sample_baked(length * i / count))
	return centers


func _get_right_directions(centers: PackedVector3Array) -> PackedVector3Array:
	var rights := PackedVector3Array()
	for i in centers.size():
		var forward := centers[(i + 1) % centers.size()] - centers[i - 1]
		rights.append(forward.cross(Vector3.UP).normalized())
	return rights


func _build_road(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var half_width := road_width * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in centers.size():
		var next := (i + 1) % centers.size()
		var start := i * SEGMENT_LENGTH
		var end := start + SEGMENT_LENGTH
		_add_quad(surface, Vector3.UP, [
			centers[i] - rights[i] * half_width, centers[i] + rights[i] * half_width,
			centers[next] + rights[next] * half_width, centers[next] - rights[next] * half_width,
		], [
			Vector2(-half_width, start), Vector2(half_width, start),
			Vector2(half_width, end), Vector2(-half_width, end),
		])
	_road_mesh.mesh = surface.commit()
	(_road_mesh.material_override as ShaderMaterial).set_shader_parameter("road_width", road_width)


## Every segment is a solid block, so fast cars can't get through.
func _build_walls(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	for owner_id in _walls.get_shape_owners():
		_walls.remove_shape_owner(owner_id)
	var shapes_owner := _walls.create_shape_owner(_walls)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP * wall_height
	for side: float in [-1.0, 1.0]:
		for i in centers.size():
			var next := (i + 1) % centers.size()
			var inner_a := centers[i] + rights[i] * side * road_width * 0.5
			var inner_b := centers[next] + rights[next] * side * road_width * 0.5
			var outer_a := inner_a + rights[i] * side * WALL_THICKNESS
			var outer_b := inner_b + rights[next] * side * WALL_THICKNESS

			var stripe := floori(float(i) / STRIPE_SEGMENTS) % WALL_COLORS.size()
			surface.set_color(WALL_COLORS[stripe])
			_add_quad(surface, -rights[i] * side, [inner_a, inner_b, inner_b + up, inner_a + up])
			_add_quad(surface, Vector3.UP, [inner_a + up, inner_b + up, outer_b + up, outer_a + up])

			var block := ConvexPolygonShape3D.new()
			block.points = [
				inner_a, inner_b, outer_a, outer_b,
				inner_a + up, inner_b + up, outer_a + up, outer_b + up,
			]
			_walls.shape_owner_add_shape(shapes_owner, block)
	_walls_mesh.mesh = surface.commit()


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
