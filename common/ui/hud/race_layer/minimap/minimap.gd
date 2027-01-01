class_name Minimap
extends Control
## Round map with the car always in the center. It turns so that up is always
## where the camera looks, and the arrow shows where the car faces.
##
## Draws every [Path3D] in the group [constant ROAD_GROUP] and every [TrackArch].
## The highlighted arch stays on the edge when it is too far. Hidden without roads.

const ROAD_GROUP := &"minimap_road"

@export var car: Node3D
@export_range(50.0, 1000.0, 10.0, "suffix:m") var view_radius: float = 350.0 ## Distance from the car to the edge.
@export_range(5.0, 100.0, 1.0, "suffix:m") var road_width: float = 40.0 ## Same as the track, so the car looks inside the road.
@export var road_color: Color = Color(0.95, 0.96, 0.95)
@export var background_color: Color = Color(0.0, 0.02, 0.03, 0.3)
@export var road_outline_color: Color = Color(0.0, 0.0, 0.0, 0.9)
@export_range(0.0, 30.0, 1.0, "suffix:m") var road_outline: float = 14.0
@export var border_color: Color = Color(0.92, 0.94, 0.97, 0.25)
@export var border_width: float = 2.0
@export var arch_size: float = 4.0 ## Radius in pixels.
@export var highlighted_arch_size: float = 9.0

@onready var _mask: Control = %Mask       ## Hides everything outside the circle.
@onready var _roads: Node2D = %Roads      ## In world meters: X = world X, Y = world Z.
@onready var _arches: Control = %Arches
@onready var _arrow: Polygon2D = %Arrow


func _ready() -> void:
	_mask.draw.connect(_draw_mask)
	_arches.draw.connect(_draw_arches)
	_add_roads()
	visible = _roads.get_child_count() > 0


func _process(_delta: float) -> void:
	if car == null or not visible:
		return
	var camera := get_viewport().get_camera_3d()
	var view_yaw := camera.global_rotation.y if camera != null else car.global_rotation.y
	var center := size * 0.5
	var pixels_per_meter := _get_radius() / view_radius

	_roads.transform = Transform2D(view_yaw, Vector2.ONE * pixels_per_meter, 0.0, center) \
			.translated_local(-_to_map(car.global_position))
	_arches.queue_redraw()
	_arrow.position = center
	_arrow.rotation = angle_difference(car.global_rotation.y, view_yaw)


func _draw() -> void:
	draw_circle(size * 0.5, _get_radius(), background_color)
	draw_arc(size * 0.5, _get_radius(), 0.0, TAU, 64, border_color, border_width, true)


func _draw_mask() -> void:
	_mask.draw_circle(size * 0.5, _get_radius(), Color.WHITE)


func _draw_arches() -> void:
	var center := size * 0.5
	for arch: TrackArch in get_tree().get_nodes_in_group(TrackArch.GROUP):
		var from_center := _roads.transform * _to_map(arch.global_position) - center
		if arch.is_highlighted:
			from_center = from_center.limit_length(_get_radius() - highlighted_arch_size)
			_arches.draw_circle(center + from_center, highlighted_arch_size + 2.0, Color.BLACK)
			_arches.draw_circle(center + from_center, highlighted_arch_size, arch.color)
		elif from_center.length() < _get_radius() - arch_size:
			_arches.draw_circle(center + from_center, arch_size, arch.color)


func _add_roads() -> void:
	for road: Path3D in get_tree().get_nodes_in_group(ROAD_GROUP):
		var points := PackedVector2Array()
		for point in road.curve.tessellate():
			points.append(_to_map(road.to_global(point)))
		_add_line(points, road_width + road_outline * 2.0, road_outline_color)
		_add_line(points, road_width, road_color)


func _add_line(points: PackedVector2Array, width: float, color: Color) -> void:
	var line := Line2D.new()
	line.points = points
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_roads.add_child(line)


func _get_radius() -> float:
	return minf(size.x, size.y) * 0.5 - border_width


## Seen from above: world X goes right and world Z goes down.
func _to_map(world_position: Vector3) -> Vector2:
	return Vector2(world_position.x, world_position.z)
