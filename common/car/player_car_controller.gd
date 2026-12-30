class_name PlayerCarController
extends CharacterBody3D
## Simple arcade driving for prototyping.
##
## Not physics-accurate on purpose: speed is a single signed number
## (+ forward, - reverse) pushed along the car's forward direction (-Z).
##
## The car never reads the keyboard or gamepad. It asks its
## [member input_source] for [CarCommands], so players, recordings and rivals
## all drive the same car with the same rules.

## Emitted whenever the speed changes. Signed m/s: + forward, - reverse.
signal speed_changed(speed_mps: float)

## Emitted every physics frame with the commands the car just followed.
signal commands_applied(commands: CarCommands)

## Who is driving. Without one, the car just coasts to a stop.
@export var input_source: CarInput

@export_group("Speed (m/s)")
@export var max_speed: float = 40.0          ## 40 m/s = 144 km/h
@export var max_reverse_speed: float = 10.0
@export var acceleration: float = 15.0
@export var brake_force: float = 30.0        ## Applied when pressing the opposite direction.
@export var coast_drag: float = 5.0          ## Applied when there is no input.
@export var handbrake_drag: float = 25.0

@export_group("Steering")
@export var turn_speed: float = 2.0          ## rad/s at full steering.
@export var full_steer_speed: float = 8.0    ## Below this speed steering is reduced.

@export_group("Misc")
@export var gravity: float = 20.0

@export_group("UI")
## Optional HUD to show for this car. Its root must extend [CarHud].
## Leave empty for cars that shouldn't show anything (e.g. AI cars).
@export var hud_scene: PackedScene

var _speed: float = 0.0


func _ready() -> void:
	_spawn_hud()


func _physics_process(delta: float) -> void:
	var previous_speed := _speed
	var commands := _read_commands()
	_update_speed(commands, delta)
	_steer(commands.steer, delta)
	_move(delta)
	commands_applied.emit(commands)
	if _speed != previous_speed:
		speed_changed.emit(_speed)


## Places the car somewhere else, standing still.
func reset_to(target: Transform3D) -> void:
	global_transform = target
	velocity = Vector3.ZERO
	_speed = 0.0
	speed_changed.emit(_speed)


func _read_commands() -> CarCommands:
	if input_source == null:
		return CarCommands.new()
	return input_source.get_commands()


func _spawn_hud() -> void:
	if hud_scene == null:
		return

	var instance := hud_scene.instantiate()
	var hud := instance as CarHud
	if hud == null:
		push_error("hud_scene '%s' root must extend CarHud." % hud_scene.resource_path)
		instance.free()
		return

	add_child(hud)
	hud.bind_to_car(self)


func _update_speed(commands: CarCommands, delta: float) -> void:
	var drive := commands.throttle - commands.brake

	if drive > 0.0:
		_speed = _drive_towards(max_speed, drive, delta)
	elif drive < 0.0:
		_speed = _drive_towards(-max_reverse_speed, -drive, delta)
	else:
		_speed = move_toward(_speed, 0.0, coast_drag * delta)

	if commands.handbrake:
		_speed = move_toward(_speed, 0.0, handbrake_drag * delta)


## Moves speed towards [param target_speed]. If the car is currently going
## the opposite way, it brakes to a stop first instead of accelerating.
## [param strength] (0 to 1) is how hard the pedal is pressed.
func _drive_towards(target_speed: float, strength: float, delta: float) -> float:
	var is_going_opposite_way := signf(_speed) == -signf(target_speed)
	if is_going_opposite_way:
		return move_toward(_speed, 0.0, brake_force * strength * delta)
	return move_toward(_speed, target_speed, acceleration * strength * delta)


## Steering scales with speed so the car can't spin in place,
## and flips when reversing like a real car.
func _steer(steer_input: float, delta: float) -> void:
	var speed_factor := clampf(absf(_speed) / full_steer_speed, 0.0, 1.0)
	var direction := signf(_speed)
	rotate_y(steer_input * turn_speed * speed_factor * direction * delta)


func _move(delta: float) -> void:
	var forward := -global_basis.z
	var new_velocity := forward * _speed
	new_velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	velocity = new_velocity
	move_and_slide()

	# Lose speed when hitting walls: keep only what survived the collision
	# along the forward direction.
	var speed_after_collision := absf(velocity.dot(forward))
	_speed = signf(_speed) * minf(absf(_speed), speed_after_collision)
