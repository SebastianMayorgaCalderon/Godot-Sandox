class_name ResultsCamera
extends Camera3D
## Shows off the car after the finish: low, tilted and close to a rear wheel, like
## the cover of an old street racing game. Its place in the car scene doesn't
## matter, because it uses the numbers below.

const SOLID_LAYERS := 1 | 2        ## Ground and scenery.
const WALL_GAP := 0.4              ## Meters.

@export var car: PlayerCarController

@export_group("Place")
@export var offset: Vector3 = Vector3(-3.9, 0.75, 2.5)    ## From the car. -X = its left side, +Z = behind.
@export var look_at_offset: Vector3 = Vector3(0.35, 0.55, 0.1) ## Point of the car in the middle of the view.
@export_range(-30.0, 30.0, 1.0, "radians_as_degrees") var tilt: float = deg_to_rad(-9.0)
## Moves the car to the left of the screen, to leave room for the data.
@export var side_shift: float = 0.9

@export_group("Movement")
@export_range(0.0, 30.0, 1.0, "radians_as_degrees") var swing: float = deg_to_rad(7.0) ## It goes slowly around the car.
@export var swing_time: float = 14.0       ## Seconds to go and come back.

var _time: float = 0.0


func _ready() -> void:
	top_level = true
	h_offset = side_shift
	set_physics_process(false)
	car.race.result_ready.connect(_start)
	car.started_over.connect(_stop)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_time += delta
	var turn := Basis(Vector3.UP, swing * sin(TAU * _time / swing_time))
	var target := car.global_transform * look_at_offset
	var place := car.global_transform * (turn * offset)
	look_at_from_position(_avoid_walls(target, place), target)
	rotate_object_local(Vector3.BACK, tilt)


func _start() -> void:
	_time = 0.0
	set_physics_process(true)
	_physics_process(0.0)
	make_current()


func _stop() -> void:
	if not current:
		return
	set_physics_process(false)
	car.camera.make_current()


func _avoid_walls(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID_LAYERS, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position + to.direction_to(from) * WALL_GAP if hit else to
