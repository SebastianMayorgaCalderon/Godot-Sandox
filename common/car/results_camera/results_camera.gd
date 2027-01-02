class_name ResultsCamera
extends Camera3D
## Shows off the car after the finish, going from one angle to the next. The first one
## is like the cover of an old street racing game: low, tilted and close to a rear wheel.

const SOLID_LAYERS := 1 | 2        ## Ground and scenery.
const WALL_GAP := 0.4              ## Meters.

@export var car: PlayerCarController
## In the order they are shown. After the last one, the first one comes back.
@export var shots: Array[CameraShot] = []
@export var shot_time: float = 4.0 ## Seconds of each one.

var _time: float = 0.0


func _ready() -> void:
	top_level = true
	set_physics_process(false)
	car.race.result_ready.connect(_start)
	car.started_over.connect(_stop)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_time += delta
	var shot := shots[floori(_time / shot_time) % shots.size()]
	var part := fposmod(_time, shot_time) / shot_time - 0.5 # The chosen place is in the middle of the movement.
	var target := car.global_transform * shot.look_at
	var place := car.global_transform * (shot.from + shot.movement * part)
	look_at_from_position(_avoid_walls(target, place), target)
	rotate_object_local(Vector3.BACK, deg_to_rad(shot.tilt))
	fov = shot.fov
	h_offset = shot.side_shift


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
