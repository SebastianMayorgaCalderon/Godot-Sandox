class_name SkidMarks
extends MultiMeshInstance3D
## Leaves two tire marks on the floor while the car slides sideways.
##
## Each mark is one flat quad per wheel and physics frame. Once
## [member max_marks] is reached, new marks replace the oldest ones.

const WHEELS: Array[Vector3] = [Vector3(-0.8, 0.0, 1.5), Vector3(0.8, 0.0, 1.5)]
const HEIGHT_ABOVE_FLOOR := 0.02

@export var car: PlayerCarController
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
@export var mark_width: float = 0.3
@export var max_marks: int = 6000            ## 6000 = the last 50 seconds of drifting.

var _last_points: Array[Vector3] = []        ## Empty while the car isn't sliding.
var _next_mark: int = 0


func _ready() -> void:
	top_level = true # Marks stay on the floor instead of moving with the car.
	global_transform = Transform3D.IDENTITY
	multimesh.instance_count = max_marks
	multimesh.visible_instance_count = 0


func _physics_process(_delta: float) -> void:
	if not car.is_touching_ground() or absf(car.get_slip_angle()) < min_slip_angle:
		_last_points.clear()
		return

	var points: Array[Vector3] = []
	for wheel in WHEELS:
		points.append(car.global_transform * wheel + Vector3.UP * HEIGHT_ABOVE_FLOOR)
	for i in _last_points.size():
		_add_mark(_last_points[i], points[i])
	_last_points = points


func _add_mark(from: Vector3, to: Vector3) -> void:
	var along := to - from
	if along.length() < 0.01:
		return
	# This order keeps the mark facing up. Swapped, it would only show from below.
	var across := Vector3.UP.cross(along).normalized() * mark_width
	var mark := Transform3D(Basis(across, Vector3.UP, along), (from + to) * 0.5)
	multimesh.set_instance_transform(_next_mark, mark)
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next_mark + 1)
	_next_mark = (_next_mark + 1) % max_marks
