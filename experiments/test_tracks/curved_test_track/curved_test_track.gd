@tool
class_name CurvedTestTrack
extends RoadTrack
## Closed track with curves and solid walls on both sides.

const WALL_THICKNESS := 4.0
const STRIPE_SEGMENTS := 3   ## Segments painted with the same color.
const WALL_COLORS: Array[Color] = [Color(0.85, 0.15, 0.15), Color(0.9, 0.9, 0.92)]

@export_range(0.5, 5.0, 0.1, "suffix:m") var wall_height: float = 1.2:
	set(value):
		wall_height = value
		_rebuild()

@onready var _walls: StaticBody3D = %Walls
@onready var _walls_mesh: MeshInstance3D = %WallsMesh


func _is_out_of_bounds(point: Vector3) -> bool:
	return point.y < -5.0


func _build_sides(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	_remove_shapes(_walls)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP * wall_height
	for side: float in [-1.0, 1.0]:
		_add_wall_blocks(_walls, centers, rights, side, wall_height, WALL_THICKNESS)
		for i in centers.size():
			var next := _get_next(i, centers)
			var inner_a := centers[i] + rights[i] * side * road_width * 0.5
			var inner_b := centers[next] + rights[next] * side * road_width * 0.5
			var outer_a := inner_a + rights[i] * side * WALL_THICKNESS
			var outer_b := inner_b + rights[next] * side * WALL_THICKNESS

			var stripe := floori(float(i) / STRIPE_SEGMENTS) % WALL_COLORS.size()
			surface.set_color(WALL_COLORS[stripe])
			_add_quad(surface, -rights[i] * side, [inner_a, inner_b, inner_b + up, inner_a + up])
			_add_quad(surface, Vector3.UP, [inner_a + up, inner_b + up, outer_b + up, outer_a + up])
	_walls_mesh.mesh = surface.commit()
