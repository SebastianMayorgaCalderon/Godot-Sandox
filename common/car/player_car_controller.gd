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

## Emitted when a boost starts pushing the car. [param added_speed] is in m/s.
signal boost_released(level: int, added_speed: float)

## Emitted every physics frame. [param half_turns] counts the current spin and
## keeps the last spin's value after it ends.
signal spin_updated(is_spinning: bool, half_turns: int)

## Emitted when the car is placed somewhere else instead of driving there.
signal teleported

## Who is driving. Without one, the car just coasts to a stop.
@export var input_source: CarInput

@export_group("Speed (m/s)")
@export var max_speed: float = 61.1          ## Without boosts. 61.1 m/s = 220 km/h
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
## How far the car points away from where it travels.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var drift_angle: float = deg_to_rad(35.0)
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var drift_angle_tight: float = deg_to_rad(50.0) ## Steering into the drift.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var drift_angle_open: float = deg_to_rad(20.0)  ## Steering against the drift.
## How fast the path curves, in rad/s.
@export var drift_turn: float = 0.8
@export var drift_turn_tight: float = 1.6    ## Steering into the drift.
@export var drift_turn_open: float = 0.1     ## Steering against the drift.
@export var drift_response: float = 8.0      ## Higher = the car swings to its angle faster.
@export var drift_recovery_time: float = 0.3 ## Seconds to grip again after a release.

@export_group("Drift boost")
## Seconds of drift needed for each level, adding up the whole chain. Time spent spinning doesn't count.
@export var drift_level_times: Array[float] = [1.0, 2.5, 5.0, 8.0]
## Speed added by each level, in km/h. Needs one value per level.
@export var drift_level_boosts: Array[float] = [3.0, 5.0, 8.0, 12.0]
@export var boost_time: float = 0.1          ## Seconds a boost takes to arrive.
## The boost throws the car where the stick points: straight on without steering,
## and this far to the side with full steering.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var boost_aim_angle: float = deg_to_rad(40.0)
@export var boost_aim_time: float = 0.3      ## Seconds the car takes to point there.
@export var boost_kick: float = 80.0         ## Extra km/h that every boost starts with. It never adds up.
@export var boost_kick_time: float = 1.5     ## Seconds the kick takes to fade away.
## While accelerating, the kick and the extra speed never fade.
@export var keep_extra_speed: bool = true
@export var boost_min_drift: float = 0.5     ## Drifts shorter than this give no boost, even in a chain.
@export var redrift_time: float = 0.4        ## Re-drift timer: seconds to start another drift and keep the level.
@export var extra_speed_fade: float = 15.0   ## km/h lost per second after a chain, down to max_speed.

@export_group("Spin")
@export var spin_min_speed: float = 27.8     ## Needed to spin. 27.8 m/s = 100 km/h
## The car must still be sliding at least this much when the handbrake is pulled again.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_min_slip: float = deg_to_rad(3.0)
@export var spin_rate: float = 7.5           ## Fastest rotation, in rad/s. 6.28 = one turn per second.
@export var spin_acceleration: float = 25.0  ## How fast the rotation builds up, in rad/s per second.
@export var spin_braking: float = 60.0       ## How fast the rotation slows down after letting go.
## Going past a half turn by less than this still settles on it.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_overshoot: float = deg_to_rad(45.0)

@export_group("Walls")
## Hitting a wall at less than this angle turns the car along it. Steeper hits stop it.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var wall_glide_angle: float = deg_to_rad(45.0)
@export var wall_turn_speed: float = 6.0     ## How fast the car lines up with the wall, in rad/s.

@export_group("Misc")
@export var gravity: float = 20.0

@export_group("UI")
## Optional HUD to show for this car. Its root must extend [CarHud].
## Leave empty for cars that shouldn't show anything (e.g. AI cars).
@export var hud_scene: PackedScene

var _speed: float = 0.0
var _travel_yaw: float = 0.0       ## Direction of movement, in radians around Y.
var _turn_rate: float = 0.0        ## How fast the path is turning now, in rad/s. + = left.
var _drift_side: float = 0.0       ## 1 = left, -1 = right, 0 = not drifting.
var _drift_duration: float = 0.0
var _chain_drifts: int = 0         ## Drifts in the current chain. 0 = no chain.
var _chain_duration: float = 0.0   ## Seconds drifted in the whole chain. Decides the level.
var _redrift_time_left: float = 0.0 ## Seconds left on the re-drift timer.
var _recovery_rate: float = 0.0    ## rad/s at which the slip angle closes after a drift.
var _drift_level: int = 0          ## Last level reported.
var _boost_left: float = 0.0       ## Speed the current boost still has to add, in m/s.
var _kick_speed: float = 0.0       ## Temporary speed on top of _speed, in m/s.
var _aim_time_left: float = 0.0    ## Seconds left to point where the boost goes. 0 = not aiming.
var _aim_from_yaw: float = 0.0     ## Where the car was travelling when the boost was released.
var _boost_rate: float = 0.0       ## m/s added per second.
var _is_lining_up_with_wall: bool = false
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
	_update_chain(delta)
	_update_speed(commands, delta)
	_update_boost(commands, delta)
	if _is_spinning:
		_rotate_spinning(commands, delta)
	elif is_drifting():
		_steer_drifting(commands.steer, delta)
	elif _aim_time_left > 0.0:
		_aim_boost(commands.steer, delta)
	else:
		_steer_gripping(commands.steer, delta)
	_move(delta)
	commands_applied.emit(commands)
	drift_updated.emit(is_drifting(), get_slip_angle(), _drift_duration)
	_report_drift_chain()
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
	_is_lining_up_with_wall = false
	_spin_half_turns = 0
	_cancel_boost()
	_end_chain()
	speed_changed.emit(_speed)
	teleported.emit()


## Signed m/s: + forward, - reverse.
func get_speed() -> float:
	return _speed + _kick_speed


func is_drifting() -> bool:
	return _drift_side != 0.0


func is_spinning() -> bool:
	return _is_spinning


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
	if commands.handbrake and not is_drifting():
		_speed = move_toward(_speed, 0.0, handbrake_drag * delta)


## Speed above [member max_speed] lasts as long as the chain, and always until
## the last boost has fully arrived.
func _is_extra_speed_fading() -> bool:
	return not keep_extra_speed and _chain_drifts == 0 and _boost_left <= 0.0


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


func _update_boost(commands: CarCommands, delta: float) -> void:
	var is_braking := commands.brake > 0.0 or (commands.handbrake and not is_drifting())
	if is_braking:
		_cancel_boost()

	var added := minf(_boost_left, _boost_rate * delta)
	_speed += added
	_boost_left -= added
	var is_accelerating := commands.throttle > 0.0
	if not (keep_extra_speed and is_accelerating):
		_kick_speed = move_toward(_kick_speed, 0.0, boost_kick * KMH_TO_MPS / boost_kick_time * delta)


func _release_boost() -> void:
	var level := get_drift_level()
	if level == 0 or _drift_duration < boost_min_drift:
		return
	var added_speed := drift_level_boosts[level - 1] * KMH_TO_MPS
	_boost_left += added_speed
	_boost_rate = _boost_left / boost_time
	_kick_speed = boost_kick * KMH_TO_MPS
	_aim_time_left = boost_aim_time
	_aim_from_yaw = _travel_yaw
	boost_released.emit(level, added_speed)


func _cancel_boost() -> void:
	_boost_left = 0.0
	_kick_speed = 0.0
	_aim_time_left = 0.0


## The re-drift timer only runs between drifts. When it ends, so does the chain.
func _update_chain(delta: float) -> void:
	if is_drifting() or _chain_drifts == 0:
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


## Pulling the handbrake while steering breaks the grip, and holding it keeps
## the car sliding. The side is chosen at the start, so switching sides takes
## a release and a new pull.
func _update_drift_state(commands: CarCommands, delta: float) -> void:
	if is_drifting():
		# A spin always finishes its turn, even after letting go.
		if (commands.handbrake or _is_spinning) and _speed >= drift_end_speed:
			if not _is_spinning:
				_drift_duration += delta
				_chain_duration += delta
		else:
			_end_drift()
	elif commands.handbrake:
		if _can_spin(commands.steer):
			_start_spin()
		elif commands.steer != 0.0 and _speed >= drift_min_speed:
			_drift_side = signf(commands.steer)
			_aim_time_left = 0.0
			_drift_duration = 0.0
			_chain_drifts += 1
			_redrift_time_left = redrift_time


## Letting go gives the boost and starts the countdown to continue the chain.
## If the car ended up facing backwards, it keeps rolling that way in reverse.
func _end_drift() -> void:
	# A spin continues a drift that already gave its boost.
	var gives_boost := not _is_spinning
	if absf(get_slip_angle()) > PI * 0.5:
		_travel_yaw = wrapf(_travel_yaw + PI, -PI, PI)
		_speed = -_speed
	_drift_side = 0.0
	_is_spinning = false
	_recovery_rate = absf(get_slip_angle()) / drift_recovery_time
	_redrift_time_left = redrift_time

	var is_too_slow_or_backwards := _speed < drift_end_speed
	if is_too_slow_or_backwards:
		_cancel_boost()
		_end_chain()
	elif gives_boost:
		_release_boost()


## The path curves gently towards the drift side while the car swings out
## to its drift angle. Steering picks between the open and tight values.
func _steer_drifting(steer_input: float, delta: float) -> void:
	var steer_into := steer_input * _drift_side # 1 = into the drift, -1 = against it.
	var turn := _pick_by_steer(steer_into, drift_turn_open, drift_turn, drift_turn_tight)
	var angle := _pick_by_steer(steer_into, drift_angle_open, drift_angle, drift_angle_tight)

	# Same smoothing at any frame rate.
	var weight := 1.0 - exp(-drift_response * delta)
	var slip := lerpf(get_slip_angle(), angle * _drift_side, weight)

	_turn_towards(turn * _drift_side, delta)
	_travel_yaw = wrapf(_travel_yaw + _turn_rate * delta, -PI, PI)
	global_rotation.y = _travel_yaw + slip


## Pulling the handbrake again before the tires grip spins the car. Steering to
## the other side switches the drift instead.
func _can_spin(steer_input: float) -> bool:
	var slip := get_slip_angle()
	var is_still_sliding := absf(slip) >= spin_min_slip
	var is_switching_sides := steer_input * slip < 0.0
	return is_still_sliding and not is_switching_sides and _speed >= spin_min_speed


## Continues the slide that was ending, so it keeps its level.
func _start_spin() -> void:
	_drift_side = signf(get_slip_angle())
	_is_spinning = true
	_aim_time_left = 0.0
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
		target_velocity = signf(remaining) * clampf(absf(remaining) * drift_response, 1.0, spin_rate)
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


func _pick_by_steer(steer_into: float, open: float, neutral: float, tight: float) -> float:
	if steer_into >= 0.0:
		return lerpf(neutral, tight, steer_into)
	return lerpf(neutral, open, -steer_into)


## Steering scales with speed so the car can't spin in place,
## and flips when reversing like a real car. Any slip angle left over from
## a drift closes, so the car ends up travelling where it faces.
## The turn builds up instead of starting at once, and grip limits it at speed.
func _steer_gripping(steer_input: float, delta: float) -> void:
	if _is_lining_up_with_wall:
		_line_up_with_wall(delta)
	var slip := move_toward(get_slip_angle(), 0.0, _recovery_rate * delta)
	var speed_factor := clampf(absf(_speed) / full_steer_speed, 0.0, 1.0)
	var strongest_turn := minf(turn_speed * speed_factor, grip / maxf(absf(get_speed()), 1.0))
	var direction := signf(_speed)
	_turn_towards(steer_input * strongest_turn * direction, delta)
	if is_zero_approx(_speed):
		_turn_rate = 0.0
	rotate_y(_turn_rate * delta)
	_travel_yaw = wrapf(global_rotation.y - slip, -PI, PI)


## Turns both the path and the car towards the stick, so they arrive together
## and the car is gripping by then. The stick can still be moved on the way.
func _aim_boost(steer_input: float, delta: float) -> void:
	var step := minf(delta / _aim_time_left, 1.0)
	_aim_time_left = maxf(_aim_time_left - delta, 0.0)
	var target := _aim_from_yaw + steer_input * boost_aim_angle
	var slip := get_slip_angle() * (1.0 - step)
	_travel_yaw = wrapf(_travel_yaw + angle_difference(_travel_yaw, target) * step, -PI, PI)
	global_rotation.y = _travel_yaw + slip
	_turn_rate = 0.0
	_recovery_rate = absf(slip) / drift_recovery_time


## The car is heavy, so its path can't start or stop turning at once.
func _turn_towards(target_rate: float, delta: float) -> void:
	var is_turning_harder := target_rate * _turn_rate >= 0.0 and absf(target_rate) > absf(_turn_rate)
	var change := turn_buildup if is_turning_harder else turn_settle
	_turn_rate = move_toward(_turn_rate, target_rate, change * delta)


## The path already follows the wall, so here the car turns to its path instead
## of the path turning to the car.
func _line_up_with_wall(delta: float) -> void:
	var slip := move_toward(get_slip_angle(), 0.0, wall_turn_speed * delta)
	global_rotation.y = _travel_yaw + slip
	_recovery_rate = 0.0
	_is_lining_up_with_wall = not is_zero_approx(slip)


func _move(delta: float) -> void:
	var travel_direction := Vector3.FORWARD.rotated(Vector3.UP, _travel_yaw)
	var new_velocity := travel_direction * get_speed()
	new_velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	velocity = new_velocity
	move_and_slide()

	var speed_after_collision := absf(velocity.dot(travel_direction))
	if is_on_wall():
		speed_after_collision = _hit_wall(travel_direction * signf(get_speed()))
	_speed = signf(_speed) * minf(absf(_speed), speed_after_collision)
	_kick_speed = clampf(speed_after_collision - absf(_speed), 0.0, _kick_speed)


## Soft hits turn the path along the wall and lose little speed. Hard ones keep
## only the speed that survived along the old path. Returns the speed left.
func _hit_wall(moving_direction: Vector3) -> float:
	var sliding := Vector3(velocity.x, 0.0, velocity.z)
	var turn := moving_direction.signed_angle_to(sliding, Vector3.UP)
	if sliding.is_zero_approx() or absf(turn) > wall_glide_angle:
		return maxf(velocity.dot(moving_direction), 0.0)

	_travel_yaw = wrapf(_travel_yaw + turn, -PI, PI)
	_aim_time_left = 0.0
	if _is_spinning:
		_spin_angle -= turn * _drift_side # The wall changes the path, not the rotation.
	_is_lining_up_with_wall = not is_drifting()
	return sliding.length()
