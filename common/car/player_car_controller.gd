class_name PlayerCarController
extends CharacterBody3D
## Simple arcade driving for prototyping.
##
## Not physics-accurate on purpose: speed is a single signed number
## (+ forward, - reverse) pushed along the direction the car travels.
##
## The car faces one way ([code]global_rotation.y[/code]) and travels another
## ([member _travel_yaw]). The difference is the slip angle: 0 when driving
## normally, and what makes a drift look and feel like a drift.
##
## The car never reads the keyboard or gamepad. It asks its
## [member input_source] for [CarCommands], so players, recordings and rivals
## all drive the same car with the same rules.

const KMH_TO_MPS := 1.0 / 3.6
const SPIN_LANDING_MARGIN := 0.02 ## Radians. Close enough to count as landed.

## Emitted whenever the speed changes. Signed m/s: + forward, - reverse.
signal speed_changed(speed_mps: float)

## Emitted every physics frame with the commands the car just followed.
signal commands_applied(commands: CarCommands)

## Emitted every physics frame. [param slip_angle] is in radians, + = facing
## left of the travel direction. [param duration] is in seconds and keeps the
## last drift's value after it ends.
signal drift_updated(is_drifting: bool, slip_angle: float, duration: float)

## Emitted when the drift reaches a new level, and with 0 when the chain ends.
signal drift_level_changed(level: int)

## Emitted every physics frame. A chain is a series of drifts with little time
## between them. [param drifts] is how many it has, [param level_progress] goes
## from 0 to 1 on the way to the next level, and [param redrift_left] goes from 1
## to 0 while the car isn't drifting.
signal drift_chain_updated(drifts: int, level_progress: float, redrift_left: float)

## Emitted every physics frame. [param gained_speed] is what the current chain
## has added, in m/s. Keeps the last chain's value after it ends.
signal drift_speed_updated(gained_speed: float)

## Emitted every physics frame. [param half_turns] counts the current spin and
## keeps the last spin's value after it ends.
signal spin_updated(is_spinning: bool, half_turns: int)

## Emitted when the car runs into a wall. [param impact_speed] is how fast it was
## going straight into it, in m/s: low when grazing it, high when head-on.
signal wall_hit(point: Vector3, normal: Vector3, impact_speed: float)

## Emitted after a hit steep enough to end the chain. See [member crash_angle].
signal crashed

## Emitted when the car is placed somewhere else instead of driving there.
signal teleported

## Who is driving. Without one, the car just coasts to a stop.
@export var input_source: CarInput

@export_group("Speed (m/s)")
@export var max_speed: float = 61.1          ## Without drifting. 61.1 m/s = 220 km/h
@export var max_reverse_speed: float = 10.0
@export var acceleration: float = 18.0       ## From a standstill.
@export var top_speed_acceleration: float = 6.0 ## What is left of it close to max_speed.
@export var brake_force: float = 30.0        ## Applied when pressing the opposite direction.
@export var coast_drag: float = 5.0          ## Applied when there is no input.
@export var handbrake_drag: float = 25.0

@export_group("Steering")
@export var turn_speed: float = 2.0          ## rad/s at full steering.
@export var full_steer_speed: float = 8.0    ## Below this speed steering is reduced.
## Hardest the tires can pull sideways without a drift, in m/s2. The faster the car goes, the wider it turns.
@export var grip: float = 45.0
@export var turn_buildup: float = 7.0        ## How fast a turn gets stronger, in rad/s per second. Lower = heavier.
@export var turn_settle: float = 14.0        ## How fast a turn stops or changes sides. Lower = keeps turning for longer.

@export_group("Drift")
@export var drift_min_speed: float = 13.9    ## Needed to start a drift. 13.9 m/s = 50 km/h
@export var drift_end_speed: float = 8.0     ## Going slower than this ends the drift.
## How hard the car must be turning to break loose, from 0 to 1. 1 = as hard as the tires allow.
@export_range(0.0, 1.0, 0.05) var drift_min_turn: float = 0.35
## Widest the car slides, holding the stick all the way into the drift.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var drift_angle: float = deg_to_rad(50.0)
@export var drift_kick: float = 1.5          ## How much of the turn throws the rear out at the start.
## Narrowest it slides, even without steering. Steering into the drift opens it from here.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var drift_min_angle: float = deg_to_rad(20.0)
@export var drift_swing: float = 6.0         ## How fast the slide opens. Lower = heavier.
@export var drift_turn: float = 1.6          ## How fast the path curves at the widest angle, in rad/s.
## How much of that curve comes from the stick. The rest comes from the angle of the car.
@export_range(0.0, 1.0, 0.05) var drift_steer_share: float = 0.4
## How much of the curve is left when steering against the drift. Always some, so nobody drifts in a straight line.
@export_range(0.05, 1.0, 0.05) var drift_widest_turn: float = 0.4
@export var drift_recovery_time: float = 0.4 ## Seconds the car takes to point along its path after a release.

@export_group("Drift speed")
## Seconds of drift needed for each level, adding up the whole chain. Time spent spinning doesn't count.
@export var drift_level_times: Array[float] = [1.5, 3.0, 5.5, 8.5]
## Speed gained while drifting, in km/h per second. The first value is for level 0.
@export var drift_level_gains: Array[float] = [10.0, 12.0, 14.0, 16.0, 18.0]
## While accelerating, the speed gained is never lost.
@export var keep_extra_speed: bool = true
@export var redrift_time: float = 0.4        ## Re-drift timer: seconds to start another drift and keep the level.
@export var extra_speed_fade: float = 15.0   ## km/h lost per second after a chain, down to max_speed.

@export_group("Spin")
@export var spin_min_speed: float = 27.8     ## Needed to spin. 27.8 m/s = 100 km/h
## The car must still be sliding at least this much when the handbrake is pulled again.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_min_slip: float = deg_to_rad(3.0)
@export var spin_rate: float = 7.5           ## Fastest rotation, in rad/s. 6.28 = one turn per second.
@export var spin_acceleration: float = 25.0  ## How fast the rotation builds up, in rad/s per second.
@export var spin_braking: float = 60.0       ## How fast the rotation slows down after letting go.
@export var spin_settle: float = 8.0         ## How sharply it settles when landing. Lower = softer.
## Going past a half turn by less than this still settles on it.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_overshoot: float = deg_to_rad(45.0)

@export_group("Walls")
## Hitting a wall at less than this angle turns the car along it. Steeper hits stop it.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var wall_glide_angle: float = deg_to_rad(45.0)
@export var wall_min_impact: float = 2.0     ## Touching a wall slower than this, in m/s, is not a hit.
@export var wall_turn_speed: float = 6.0     ## How fast the car lines up with the wall, in rad/s.
## Travelling into a wall at this angle or more is a crash. 0 = sliding along it, 90 = head-on.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var crash_angle: float = deg_to_rad(30.0)

@export_group("Misc")
@export var gravity: float = 20.0

@export_group("UI")
## Optional. Points this car earns by drifting.
@export var score: DriftScore
## Optional HUD to show for this car. Its root must extend [CarHud].
## Leave empty for cars that shouldn't show anything (e.g. AI cars).
@export var hud_scene: PackedScene

var _speed: float = 0.0
var _travel_yaw: float = 0.0       ## Direction of movement, in radians around Y.
var _turn_rate: float = 0.0        ## How fast the path is turning now, in rad/s. + = left.
var _drift_side: float = 0.0       ## Side the car faces: 1 = left, -1 = right, 0 = not drifting.
var _slip_velocity: float = 0.0    ## How fast the slide is opening, in rad/s. + = opening.
var _was_handbrake_pulled: bool = false
var _drift_duration: float = 0.0
var _chain_drifts: int = 0         ## Drifts in the current chain. 0 = no chain.
var _chain_duration: float = 0.0   ## Seconds drifted in the whole chain. Decides the level.
var _redrift_time_left: float = 0.0 ## Seconds left on the re-drift timer.
var _recovery_rate: float = 0.0    ## rad/s at which the slip angle closes after a drift.
var _drift_level: int = 0          ## Last level reported.
var _gained_speed: float = 0.0     ## Speed added by the current chain, in m/s.
var _is_spinning: bool = false
var _spin_velocity: float = 0.0    ## Current rotation, in rad/s towards the drift side.
var _spin_angle: float = 0.0       ## Like the slip angle, but keeps counting past 180 degrees.
var _spin_half_turns: int = 0      ## Half turns completed in the last spin.
var _spin_landing: float = INF     ## Spin angle where it will settle. INF while the handbrake is pulled.


func _ready() -> void:
	_travel_yaw = global_rotation.y
	_spawn_hud()


func _physics_process(delta: float) -> void:
	var previous_speed := get_speed()
	var commands := _read_commands()
	_update_drift_state(commands, delta)
	_update_chain(commands, delta)
	_update_speed(commands, delta)
	_gain_drift_speed(commands, delta)
	if _is_spinning:
		_rotate_spinning(commands, delta)
	elif is_drifting():
		_steer_drifting(commands.steer, delta)
	else:
		_steer_gripping(commands.steer, delta)
	_move(delta)
	commands_applied.emit(commands)
	drift_updated.emit(is_drifting(), get_slip_angle(), _drift_duration)
	_report_drift_chain()
	drift_speed_updated.emit(_gained_speed)
	spin_updated.emit(_is_spinning, _spin_half_turns)
	if get_speed() != previous_speed:
		speed_changed.emit(get_speed())


## Places the car somewhere else, standing still.
func reset_to(target: Transform3D) -> void:
	global_transform = target
	velocity = Vector3.ZERO
	_speed = 0.0
	_travel_yaw = global_rotation.y
	_turn_rate = 0.0
	_drift_side = 0.0
	_drift_duration = 0.0
	_is_spinning = false
	_spin_half_turns = 0
	_recovery_rate = 0.0
	_end_chain()
	speed_changed.emit(_speed)
	teleported.emit()


## Signed m/s: + forward, - reverse.
func get_speed() -> float:
	return _speed


func is_drifting() -> bool:
	return _drift_side != 0.0


func is_spinning() -> bool:
	return _is_spinning


## Half turns completed in the current spin, or in the last one after it ends.
func get_spin_half_turns() -> int:
	return _spin_half_turns


## Level earned by the current chain of drifts. 0 when there is no chain.
func get_drift_level() -> int:
	var level := 0
	while level < drift_level_times.size() and _chain_duration >= drift_level_times[level]:
		level += 1
	return level


## How close the chain is to its next level, from 0 to 1. Stays at 1 on the last one.
func get_level_progress() -> float:
	var level := get_drift_level()
	if level >= drift_level_times.size():
		return 1.0
	var level_start := drift_level_times[level - 1] if level > 0 else 0.0
	return inverse_lerp(level_start, drift_level_times[level], _chain_duration)


## Angle from where the car travels to where it faces, in radians. + = left.
func get_slip_angle() -> float:
	return angle_difference(_travel_yaw, global_rotation.y)


## Direction the car moves in, in radians around Y. In reverse, the car moves
## the opposite way.
func get_travel_yaw() -> float:
	return _travel_yaw


## True when rolling backwards faster than the reverse gear can go, like after
## half a spin.
func is_sliding_backwards() -> bool:
	return _speed < -max_reverse_speed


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
		if _speed <= max_speed:
			_speed = _drive_towards(max_speed, drive, delta)
		elif _is_extra_speed_fading():
			_speed = move_toward(_speed, max_speed, extra_speed_fade * KMH_TO_MPS * delta)
	elif drive < 0.0:
		_speed = _drive_towards(-max_reverse_speed, -drive, delta)
	else:
		_speed = move_toward(_speed, 0.0, coast_drag * delta)

	# In a drift the handbrake keeps the car sliding instead of slowing it down.
	if commands.handbrake and not is_drifting() and not _is_trying_to_drift(commands):
		_speed = move_toward(_speed, 0.0, handbrake_drag * delta)


## Speed above [member max_speed] always lasts as long as the chain.
func _is_extra_speed_fading() -> bool:
	return not keep_extra_speed and _chain_drifts == 0


## Moves speed towards [param target_speed]. If the car is currently going
## the opposite way, it brakes to a stop first instead of accelerating.
## If it is already faster than that, it just coasts down to it.
## [param strength] (0 to 1) is how hard the pedal is pressed.
func _drive_towards(target_speed: float, strength: float, delta: float) -> float:
	var is_going_opposite_way := signf(_speed) == -signf(target_speed)
	if is_going_opposite_way:
		return move_toward(_speed, 0.0, brake_force * strength * delta)
	if absf(_speed) > absf(target_speed):
		return move_toward(_speed, target_speed, coast_drag * delta)
	# The engine pulls hard at first and less and less near max_speed.
	var pull := lerpf(acceleration, top_speed_acceleration, clampf(absf(_speed) / max_speed, 0.0, 1.0))
	return move_toward(_speed, target_speed, pull * strength * delta)


## Drifting makes the car faster little by little, with no top speed. Higher
## levels gain more. Spinning gains nothing.
func _gain_drift_speed(commands: CarCommands, delta: float) -> void:
	var drive := commands.throttle - commands.brake
	if not is_drifting() or _is_spinning or drive <= 0.0:
		return
	var gain := drift_level_gains[get_drift_level()] * KMH_TO_MPS * drive * delta
	_speed += gain
	_gained_speed += gain


## The re-drift timer only runs between drifts, and waits while the next one is
## breaking loose. When it ends, so does the chain.
func _update_chain(commands: CarCommands, delta: float) -> void:
	if is_drifting() or _chain_drifts == 0 or _is_trying_to_drift(commands):
		return
	_redrift_time_left -= delta
	if _redrift_time_left <= 0.0:
		_end_chain()


func _end_chain() -> void:
	_chain_drifts = 0
	_chain_duration = 0.0
	_redrift_time_left = 0.0


func _report_drift_chain() -> void:
	drift_chain_updated.emit(_chain_drifts, get_level_progress(), _redrift_time_left / redrift_time)
	var level := get_drift_level()
	if level != _drift_level:
		_drift_level = level
		drift_level_changed.emit(level)


## Pulling the handbrake in a turn breaks the grip, and holding it keeps the car
## sliding. The turn is what throws the rear out: going straight, it only brakes.
func _update_drift_state(commands: CarCommands, delta: float) -> void:
	var just_pulled := commands.handbrake and not _was_handbrake_pulled
	_was_handbrake_pulled = commands.handbrake

	if is_drifting():
		# A spin always finishes its turn, even after letting go.
		var is_sliding := _is_spinning or commands.handbrake
		if is_sliding and _speed >= drift_end_speed:
			if not _is_spinning:
				_drift_duration += delta
				_chain_duration += delta
		else:
			_end_drift()
	elif just_pulled and _can_spin(commands.steer):
		_start_spin()
	elif _is_trying_to_drift(commands) and _is_turning_enough(commands.steer):
		_start_drift()


func _is_trying_to_drift(commands: CarCommands) -> bool:
	return commands.handbrake and absf(commands.steer) > drift_min_turn and _speed >= drift_min_speed


func _is_turning_enough(steer_input: float) -> bool:
	return _turn_rate * signf(steer_input) >= _get_strongest_turn() * drift_min_turn


## The harder the car was turning, the more the rear steps out.
func _start_drift() -> void:
	_drift_side = signf(_turn_rate)
	_slip_velocity = absf(_turn_rate) * drift_kick
	_drift_duration = 0.0
	if _chain_drifts == 0:
		_gained_speed = 0.0
	_chain_drifts += 1
	_redrift_time_left = redrift_time


## Letting go starts the countdown to continue the chain. The car keeps its path
## and turns to point along it.
## If the car ended up facing backwards, it keeps rolling that way in reverse.
func _end_drift() -> void:
	if absf(get_slip_angle()) > PI * 0.5:
		_travel_yaw = wrapf(_travel_yaw + PI, -PI, PI)
		_speed = -_speed
	_drift_side = 0.0
	_is_spinning = false
	_recovery_rate = absf(get_slip_angle()) / drift_recovery_time
	_redrift_time_left = redrift_time

	var is_too_slow_or_backwards := _speed < drift_end_speed
	if is_too_slow_or_backwards:
		_end_chain()


## A drift belongs to one side until the handbrake is released. Steering into it
## opens the slide and tightens the path. Steering against it only widens the
## path: the car never straightens or changes sides while drifting.
func _steer_drifting(steer_input: float, delta: float) -> void:
	# From here on, + is towards the side of the drift.
	var steer_into := steer_input * _drift_side
	var slip := get_slip_angle() * _drift_side
	var target := clampf(maxf(slip, steer_into * drift_angle), drift_min_angle, drift_angle)
	# A spring without bounce, so the car has to build up its swing.
	var pull := (target - slip) * drift_swing * drift_swing
	_slip_velocity += (pull - 2.0 * drift_swing * _slip_velocity) * delta
	slip += _slip_velocity * delta

	var opening := maxf(slip / drift_angle, 0.0)
	var turn := maxf(lerpf(opening, steer_into, drift_steer_share), opening * drift_widest_turn) * drift_turn
	_turn_towards(turn * _drift_side, delta)
	_travel_yaw = wrapf(_travel_yaw + _turn_rate * delta, -PI, PI)
	global_rotation.y = _travel_yaw + slip * _drift_side


## Pulling the handbrake again before the tires grip spins the car. Steering to
## the other side starts a drift to that side instead.
func _can_spin(steer_input: float) -> bool:
	var slip := get_slip_angle()
	var is_still_sliding := absf(slip) >= spin_min_slip
	var is_switching_sides := steer_input * slip < 0.0
	return is_still_sliding and not is_switching_sides and _speed >= spin_min_speed


## Continues the slide that was ending, so it keeps its level.
func _start_spin() -> void:
	_drift_side = signf(get_slip_angle())
	_is_spinning = true
	_turn_rate = 0.0
	_spin_velocity = 0.0
	_spin_angle = absf(get_slip_angle())
	_spin_landing = INF
	_spin_half_turns = 0


## The car rotates freely while it keeps sliding in a straight line.
## Holding the handbrake keeps it spinning. Letting go settles it on a half
## turn (rolling backwards) or a full turn (facing forward).
func _rotate_spinning(commands: CarCommands, delta: float) -> void:
	var target_velocity := spin_rate
	var remaining := INF
	if not commands.handbrake:
		if is_inf(_spin_landing):
			_spin_landing = _pick_spin_landing()
		remaining = _spin_landing - _spin_angle
		# Slow down near the end, so the car settles instead of stopping dead.
		target_velocity = signf(remaining) * clampf(absf(remaining) * spin_settle, 1.0, spin_rate)
	else:
		_spin_landing = INF

	var rate := spin_acceleration if target_velocity > _spin_velocity else spin_braking
	_spin_velocity = move_toward(_spin_velocity, target_velocity, rate * delta)
	_spin_angle += _spin_velocity * delta

	var has_landed := absf(_spin_landing - _spin_angle) < SPIN_LANDING_MARGIN
	if has_landed:
		_spin_angle = _spin_landing
	_spin_half_turns = maxi(_spin_half_turns, floori(_spin_angle / PI))
	global_rotation.y = _travel_yaw + _spin_angle * _drift_side
	if has_landed:
		_end_drift()


## The next half or full turn, or the last one if the car barely went past it.
func _pick_spin_landing() -> float:
	var angle_when_stopped := _spin_angle + _spin_velocity * _spin_velocity / (2.0 * spin_braking)
	var half_turns := ceilf((angle_when_stopped - spin_overshoot) / PI)
	return maxf(half_turns, 1.0) * PI


## Steering scales with speed so the car can't spin in place,
## and flips when reversing like a real car.
## The turn builds up instead of starting at once, and grip limits it at speed.
## Any slip angle left over from a drift closes by turning the car, never its path.
func _steer_gripping(steer_input: float, delta: float) -> void:
	_turn_towards(steer_input * _get_strongest_turn() * signf(_speed), delta)
	if is_zero_approx(_speed):
		_turn_rate = 0.0

	var slip := move_toward(get_slip_angle(), 0.0, _recovery_rate * delta)
	_travel_yaw = wrapf(_travel_yaw + _turn_rate * delta, -PI, PI)
	global_rotation.y = _travel_yaw + slip


## Fastest the car can turn without sliding at its current speed, in rad/s.
func _get_strongest_turn() -> float:
	var speed_factor := clampf(absf(_speed) / full_steer_speed, 0.0, 1.0)
	return minf(turn_speed * speed_factor, grip / maxf(absf(_speed), 1.0))


## The car is heavy, so its path can't start or stop turning at once.
func _turn_towards(target_rate: float, delta: float) -> void:
	var is_turning_harder := target_rate * _turn_rate >= 0.0 and absf(target_rate) > absf(_turn_rate)
	var change := turn_buildup if is_turning_harder else turn_settle
	_turn_rate = move_toward(_turn_rate, target_rate, change * delta)


func _move(delta: float) -> void:
	var travel_direction := Vector3.FORWARD.rotated(Vector3.UP, _travel_yaw)
	var new_velocity := travel_direction * _speed
	new_velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	velocity = new_velocity
	move_and_slide()

	var speed_after_collision := absf(velocity.dot(travel_direction))
	if is_on_wall():
		_report_wall_hit(new_velocity)
		speed_after_collision = _hit_wall(travel_direction * signf(_speed))
	_speed = signf(_speed) * minf(absf(_speed), speed_after_collision)


func _report_wall_hit(velocity_before: Vector3) -> void:
	var normal := get_wall_normal()
	var impact_speed := -velocity_before.dot(normal)
	if impact_speed < wall_min_impact:
		return
	var point := global_position
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().is_equal_approx(normal):
			point = get_slide_collision(i).get_position()
	wall_hit.emit(point, normal, impact_speed)

	var speed_before := Vector2(velocity_before.x, velocity_before.z).length()
	if impact_speed >= speed_before * sin(crash_angle):
		_crash()


## The chain is lost. A drift that survives the hit starts a new one.
func _crash() -> void:
	_end_chain()
	if is_drifting():
		_chain_drifts = 1
		_gained_speed = 0.0
	crashed.emit()


## Soft hits turn the path along the wall and lose little speed. Hard ones keep
## only the speed that survived along the old path. Returns the speed left.
func _hit_wall(moving_direction: Vector3) -> float:
	var sliding := Vector3(velocity.x, 0.0, velocity.z)
	var turn := moving_direction.signed_angle_to(sliding, Vector3.UP)
	if sliding.is_zero_approx() or absf(turn) > wall_glide_angle:
		return maxf(velocity.dot(moving_direction), 0.0)

	_travel_yaw = wrapf(_travel_yaw + turn, -PI, PI)
	if _is_spinning:
		_spin_angle -= turn * _drift_side # The wall changes the path, not the rotation.
	_recovery_rate = wall_turn_speed
	return sliding.length()
