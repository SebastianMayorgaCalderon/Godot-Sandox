class_name FinishDriver
extends CarInput
## Takes the wheel after the finish: brakes until the car stops, following the road.

const LOOK_AHEAD_TIME := 0.5       ## Seconds.
const MIN_LOOK_AHEAD := 12.0       ## Meters.
const STEERING := 3.0              ## Steering for each radian away from the road.
const STOPPED := 1.0               ## m/s. Slower than this it only rolls.

@export var car: PlayerCarController
@export var progress: TrackProgress


func get_commands() -> CarCommands:
	var commands := CarCommands.new()
	var speed := car.get_speed()
	if absf(speed) < STOPPED:
		return commands
	commands.brake = 1.0 if speed > 0.0 else 0.0
	commands.throttle = 1.0 if speed < 0.0 else 0.0 # Sliding backwards, the engine is what stops it.
	if speed > 0.0:
		var target := progress.get_point_ahead(maxf(speed * LOOK_AHEAD_TIME, MIN_LOOK_AHEAD)) - car.global_position
		var error := angle_difference(car.get_travel_yaw(), atan2(-target.x, -target.z))
		commands.steer = clampf(error * STEERING, -1.0, 1.0)
	return commands
