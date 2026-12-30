@tool
class_name FlatTestPlane
extends Node3D
## Huge empty floor to test speed and drifting in any direction.
##
## It is a [code]@tool[/code] script, so it also runs inside the editor:
## changing a value in the Inspector updates the floor right away.

## How close to the edge the car can get before going back to the start.
const EDGE_MARGIN := 10.0
const FLOOR_THICKNESS := 1.0

@export_range(100.0, 20000.0, 100.0, "suffix:m") var plane_size: float = 10000.0:
	set(value):
		plane_size = value
		_update_floor()

## Avoid small values: at 60 FPS, dots 1 m apart look frozen at 216 km/h.
@export_range(5.0, 100.0, 1.0, "suffix:m") var dot_spacing: float = 10.0:
	set(value):
		dot_spacing = value
		_update_floor()

## Painted guide without walls, to check that a drift would fit on a road.
@export_range(5.0, 200.0, 1.0, "suffix:m") var lane_width: float = 60.0:
	set(value):
		lane_width = value
		_update_floor()

@onready var _floor_mesh: MeshInstance3D = %FloorMesh
@onready var _floor_shape: CollisionShape3D = %FloorShape
@onready var _start: Marker3D = %Start
@onready var _car: PlayerCarController = %PlayerCar


func _ready() -> void:
	_update_floor()
	if not Engine.is_editor_hint():
		_car.reset_to(_start.global_transform)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if Input.is_action_just_pressed("reset_to_start") or _is_past_edge(_car.global_position):
		_car.reset_to(_start.global_transform)


func _is_past_edge(point: Vector3) -> bool:
	var limit := plane_size * 0.5 - EDGE_MARGIN
	return absf(point.x) > limit or absf(point.z) > limit


func _update_floor() -> void:
	# Setters also run while the scene is loading, before the nodes exist.
	if not is_node_ready():
		return

	(_floor_mesh.mesh as PlaneMesh).size = Vector2(plane_size, plane_size)
	(_floor_shape.shape as BoxShape3D).size = Vector3(plane_size, FLOOR_THICKNESS, plane_size)

	var material := _floor_mesh.material_override as ShaderMaterial
	material.set_shader_parameter("dot_spacing", dot_spacing)
	material.set_shader_parameter("lane_width", lane_width)
