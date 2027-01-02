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

## Emitted after [signal wall_hit], with how bad it was. Not for hits while it flies.
signal wall_hit_judged(kind: WallHits.Kind)

## Emitted after a hit steep enough to end the chain. See [member GameSettings.crash_angle].
signal crashed

## Emitted when the car hits something hard while it flies. It can't be driven anymore.
signal wrecked

## The automatic gears changed. 1 is the first one.
signal gear_changed(gear: int, last_gear: int)

## Emitted when the car lands on its wheels after jumping from a ramp.
signal jump_landed(ramp: JumpRamp)

## Emitted when the car is placed somewhere else instead of driving there.
signal teleported

## Emitted after [signal teleported] when the race starts over, but not when the car
## comes back to a checkpoint.
signal started_over

## Who is driving. Without one, the car just coasts to a stop.
@export var input_source: CarInput

## How the car feels. Every car can share the same one.
@export var settings: GameSettings

# These rarely need a change. The ones that shape the game are in settings.
@export_group("Drift")
@export var drift_end_speed: float = 8.0     ## m/s. Going slower than this ends the drift.

@export_group("Steering")
@export var full_steer_speed: float = 8.0    ## m/s. Below this speed steering is reduced.

@export_group("Spin")
## The car must still be sliding at least this much when the handbrake is pulled again.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_min_slip: float = deg_to_rad(3.0)
@export var spin_braking: float = 60.0       ## How fast the rotation slows down after letting go, in rad/s per second.
@export var spin_settle: float = 8.0         ## How sharply it settles when landing. Lower = softer.
## Going past a half turn by less than this still settles on it.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var spin_overshoot: float = deg_to_rad(45.0)

@export_group("Walls")
@export var wall_min_impact: float = 2.0     ## Touching a wall slower than this, in m/s, is not a hit.
@export var wall_turn_speed: float = 6.0     ## How fast the car lines up with the wall, in rad/s.
@export_range(0.0, 0.5, 0.05) var wall_rebound: float = 0.2 ## Share of the speed it bounces back with after a slow head-on.

@export_group("Misc")
@export var gravity: float = 24.0
@export var tilt_response: float = 14.0      ## How fast the car lines up with a slope.

@export var free_rev_response: float = 7.0   ## How fast the engine revs up while the car is held at the start.

@export_group("UI")
## Optional. Moves the car when it goes over an edge.
@export var fall: CarFall
## Optional. Tracks turn them on at night.
@export var lights: CarLights
## Optional. Points this car earns by drifting.
@export var score: DriftScore
## Optional. Where this car is on the track.
@export var progress: TrackProgress
## Optional. The checkpoints this car has to cross.
@export var checkpoints: CheckpointProgress
## Optional. The race this car is running.
@export var race: RaceRun
## Optional. Where the player sees the car from.
@export var camera: ChaseCamera
## Optional HUD to show for this car. Its root must extend [CarHud].
## Leave empty for cars that shouldn't show anything (e.g. AI cars).
@export var hud_scene: PackedScene

## Waiting for the race to start: the engine revs, but the car stays where it is.
var is_held: bool = false

var _free_revs: float = 0.0        ## Revs while it is held.
var _gearbox: Gearbox
var _wall_hits: WallHits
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
var _ground_normal: Vector3 = Vector3.UP ## Smoothed. Keeps its last value in the air.
var _is_coming_down: bool = false  ## Just landed: the floor it remembers is the one it left.
var _spin_landing: float = INF     ## Spin angle where it will settle. INF while the handbrake is pulled.


func _ready() -> void:
	_travel_yaw = global_rotation.y
	_gearbox = Gearbox.new(settings)
	_gearbox.gear_changed.connect(gear_changed.emit)
	_wall_hits = WallHits.new(settings)
	settings.changed.connect(_check_settings)
	_check_settings()
	_spawn_hud()


func _physics_process(delta: float) -> void:
	if is_falling():
		_follow_fall(delta)
		return
	if is_held:
		_wait_for_start(delta)
		return
	var previous_speed := get_speed()
	_wall_hits.update(delta)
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
	if fall != null and not fall.can_stay(global_transform, _get_pull(commands)):
		_start_falling()
	commands_applied.emit(commands)
	drift_updated.emit(is_drifting(), get_slip_angle(), _drift_duration)
	_report_drift_chain()
	drift_speed_updated.emit(_gained_speed)
	spin_updated.emit(_is_spinning, _spin_half_turns)
	if get_speed() != previous_speed:
		speed_changed.emit(get_speed())


## Places the car standing still, to start the race over.
func reset_to(target: Transform3D) -> void:
	_appear_at(target, 0.0)
	started_over.emit()


## Brings the car back after a fall, already rolling. The race goes on.
func respawn_at(target: Transform3D) -> void:
	_appear_at(target, settings.respawn_speed * KMH_TO_MPS)


func _appear_at(target: Transform3D, speed: float) -> void:
	if fall != null:
		fall.stop()
	global_transform = target
	velocity = -global_basis.z * speed
	_free_revs = 0.0
	_speed = speed
	_gearbox.reset(speed)
	_wall_hits.reset()
	_travel_yaw = global_rotation.y
	_turn_rate = 0.0
	_drift_side = 0.0
	_drift_duration = 0.0
	_is_spinning = false
	_spin_half_turns = 0
	_recovery_rate = 0.0
	_ground_normal = global_basis.y
	_end_chain()
	speed_changed.emit(_speed)
	teleported.emit()


## How steep the ground is towards where the car travels, in radians. Negative = downhill.
func get_slope() -> float:
	return atan(_get_rise(Vector3.FORWARD.rotated(Vector3.UP, _travel_yaw), _ground_normal))


## True from the moment its weight goes past an edge. Nobody drives it until it
## lands on its wheels or is placed somewhere else.
func is_falling() -> bool:
	return fall != null and fall.is_active()


## Which side hangs over an edge while it can still be driven. See [method CarFall.get_hanging_side].
func get_hanging_side() -> Vector2:
	if fall == null or not is_touching_ground():
		return Vector2.ZERO
	return fall.get_hanging_side(global_transform)


## Use it instead of [method is_on_floor], which keeps its last value during a fall.
func is_touching_ground() -> bool:
	return is_on_floor() and not is_falling()


## Fastest it goes without drifting, in m/s.
func get_max_speed() -> float:
	return settings.max_speed * KMH_TO_MPS


## Revs of the engine, from 0 to 1.
func get_revs() -> float:
	if is_held:
		return maxf(_free_revs, Gearbox.IDLE_REVS)
	return _gearbox.get_revs(get_speed())


## The engine doesn't push because a gear is going in.
func is_shifting() -> bool:
	return _gearbox.is_shifting()


## 1 is the first gear. Also 1 backwards.
func get_gear() -> int:
	return _gearbox.gear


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
	while level < settings.drift_level_times.size() and _chain_duration >= settings.drift_level_times[level]:
		level += 1
	return level


## How close the chain is to its next level, from 0 to 1. Stays at 1 on the last one.
func get_level_progress() -> float:
	var level := get_drift_level()
	if level >= settings.drift_level_times.size():
		return 1.0
	var level_start := settings.drift_level_times[level - 1] if level > 0 else 0.0
	return inverse_lerp(level_start, settings.drift_level_times[level], _chain_duration)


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
	return _speed < -settings.max_reverse_speed * KMH_TO_MPS


## With impossible values the car waits, and the HUD says what to fix.
func _check_settings() -> void:
	var problems := settings.get_problems()
	for problem in problems:
		push_error("%s: %s" % [settings.resource_path, problem])
	set_physics_process(problems.is_empty())


func _wait_for_start(delta: float) -> void:
	var commands := _read_commands()
	_free_revs = lerpf(_free_revs, commands.throttle, 1.0 - exp(-free_rev_response * delta))
	_move(delta) # Without speed, it only rests on the ground.
	commands_applied.emit(commands)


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
	_gearbox.update(_speed, delta)

	if drive > 0.0 and _gearbox.is_shifting() and not is_drifting():
		pass # No push until the gear goes in, but the car keeps rolling.
	elif drive > 0.0:
		if _speed <= get_max_speed():
			_speed = _drive_towards(get_max_speed(), drive, delta)
		elif _is_extra_speed_fading():
			_speed = move_toward(_speed, get_max_speed(), settings.extra_speed_fade * KMH_TO_MPS * delta)
	elif drive < 0.0:
		_speed = _drive_towards(-settings.max_reverse_speed * KMH_TO_MPS, -drive, delta)
	else:
		_speed = move_toward(_speed, 0.0, settings.coast_drag * KMH_TO_MPS * delta)

	# In a drift the handbrake keeps the car sliding instead of slowing it down.
	if commands.handbrake and not is_drifting() and not _is_trying_to_drift(commands):
		_speed = move_toward(_speed, 0.0, settings.handbrake_drag * KMH_TO_MPS * delta)


## Speed above [member GameSettings.max_speed] always lasts as long as the chain.
func _is_extra_speed_fading() -> bool:
	return not settings.keep_extra_speed and _chain_drifts == 0


## Moves speed towards [param target_speed]. If the car is currently going
## the opposite way, it brakes to a stop first instead of accelerating.
## If it is already faster than that, it just coasts down to it.
## [param strength] (0 to 1) is how hard the pedal is pressed.
func _drive_towards(target_speed: float, strength: float, delta: float) -> float:
	var is_going_opposite_way := signf(_speed) == -signf(target_speed)
	if is_going_opposite_way:
		return move_toward(_speed, 0.0, settings.brake_force * KMH_TO_MPS * strength * delta)
	if absf(_speed) > absf(target_speed):
		return move_toward(_speed, target_speed, settings.coast_drag * KMH_TO_MPS * delta)
	# The engine pulls hard at first and less and less near the top speed.
	var pull := lerpf(settings.acceleration, settings.top_speed_acceleration, clampf(absf(_speed) / get_max_speed(), 0.0, 1.0))
	if target_speed > 0.0:
		pull *= _gearbox.get_pull(_speed)
	return move_toward(_speed, target_speed, pull * KMH_TO_MPS * strength * delta)


## Drifting makes the car faster little by little, with no top speed. Higher
## levels gain more. Spinning gains nothing.
func _gain_drift_speed(commands: CarCommands, delta: float) -> void:
	var drive := commands.throttle - commands.brake
	if not is_drifting() or _is_spinning or drive <= 0.0:
		return
	var gain := settings.drift_level_gains[get_drift_level()] * KMH_TO_MPS * drive * delta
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
	drift_chain_updated.emit(_chain_drifts, get_level_progress(), _redrift_time_left / settings.redrift_time)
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
	return commands.handbrake and absf(commands.steer) > settings.drift_min_turn and _speed >= settings.drift_min_speed * KMH_TO_MPS


func _is_turning_enough(steer_input: float) -> bool:
	return _turn_rate * signf(steer_input) >= _get_strongest_turn() * settings.drift_min_turn


## The harder the car was turning, the more the rear steps out.
func _start_drift() -> void:
	_drift_side = signf(_turn_rate)
	_slip_velocity = absf(_turn_rate) * settings.drift_kick
	_drift_duration = 0.0
	if _chain_drifts == 0:
		_gained_speed = 0.0
	_chain_drifts += 1
	_redrift_time_left = settings.redrift_time


## Letting go starts the countdown to continue the chain. The car keeps its path
## and turns to point along it.
## If the car ended up facing backwards, it keeps rolling that way in reverse.
func _end_drift() -> void:
	if absf(get_slip_angle()) > PI * 0.5:
		_travel_yaw = wrapf(_travel_yaw + PI, -PI, PI)
		_speed = -_speed
	_drift_side = 0.0
	_is_spinning = false
	_recovery_rate = absf(get_slip_angle()) / settings.drift_recovery_time
	_redrift_time_left = settings.redrift_time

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
	var widest := deg_to_rad(settings.drift_max_angle)
	var target := clampf(maxf(slip, steer_into * widest), deg_to_rad(settings.drift_min_angle), widest)
	# A spring without bounce, so the car has to build up its swing.
	var stiffness := settings.drift_open_speed
	var pull := (target - slip) * stiffness * stiffness
	_slip_velocity += (pull - 2.0 * stiffness * _slip_velocity) * delta
	slip += _slip_velocity * delta

	var opening := maxf(slip / widest, 0.0)
	var turn := maxf(lerpf(opening, steer_into, settings.drift_steer_share), opening * settings.drift_widest_turn) * settings.drift_turn
	_turn_towards(turn * _drift_side, delta)
	_travel_yaw = wrapf(_travel_yaw + _turn_rate * delta, -PI, PI)
	global_rotation.y = _travel_yaw + slip * _drift_side


## Pulling the handbrake again before the tires grip spins the car. Steering to
## the other side starts a drift to that side instead.
func _can_spin(steer_input: float) -> bool:
	var slip := get_slip_angle()
	var is_still_sliding := absf(slip) >= spin_min_slip
	var is_switching_sides := steer_input * slip < 0.0
	return is_still_sliding and not is_switching_sides and _speed >= settings.spin_min_speed * KMH_TO_MPS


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
	var target_velocity := settings.spin_rate
	var remaining := INF
	if not commands.handbrake:
		if is_inf(_spin_landing):
			_spin_landing = _pick_spin_landing()
		remaining = _spin_landing - _spin_angle
		# Slow down near the end, so the car settles instead of stopping dead.
		target_velocity = signf(remaining) * clampf(absf(remaining) * spin_settle, 1.0, settings.spin_rate)
	else:
		_spin_landing = INF

	var rate := settings.spin_acceleration if target_velocity > _spin_velocity else spin_braking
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
	return minf(settings.turn_speed * speed_factor, settings.grip / maxf(absf(_speed), 1.0))


## The car is heavy, so its path can't start or stop turning at once.
func _turn_towards(target_rate: float, delta: float) -> void:
	var is_turning_harder := target_rate * _turn_rate >= 0.0 and absf(target_rate) > absf(_turn_rate)
	var change := settings.turn_buildup if is_turning_harder else settings.turn_settle
	_turn_rate = move_toward(_turn_rate, target_rate, change * delta)


func _move(delta: float) -> void:
	var travel_direction := Vector3.FORWARD.rotated(Vector3.UP, _travel_yaw)
	var new_velocity := travel_direction * _speed
	# Following the slope, or a fast car would jump on every downhill.
	var was_on_floor := is_on_floor() and not _is_coming_down
	_is_coming_down = false
	new_velocity.y = _get_rise(new_velocity, get_floor_normal()) if was_on_floor else velocity.y - gravity * delta
	velocity = new_velocity
	move_and_slide()
	# Godot lets go of the floor when moving up, even a hair.
	if was_on_floor and not is_on_floor():
		apply_floor_snap()
	_tilt_with_ground(delta)

	if is_on_wall():
		_touch_wall(travel_direction * _speed)
	else:
		_speed = signf(_speed) * minf(absf(_speed), absf(velocity.dot(travel_direction)))


## Where the player tries to take the car: to the side it steers, and forward or back.
func _get_pull(commands: CarCommands) -> Vector3:
	var travelling := Basis(Vector3.UP, _travel_yaw)
	var to_side := -travelling.x * commands.steer * signf(_speed)
	var along := -travelling.z * (commands.throttle - commands.brake)
	return (to_side + along).limit_length(1.0)


func _start_falling() -> void:
	var turning := _spin_velocity * _drift_side if _is_spinning else _turn_rate
	fall.start(global_transform, velocity, Vector3.UP * turning)


## The drift and its chain wait as they were, in case the car lands.
func _follow_fall(delta: float) -> void:
	fall.advance(delta)
	global_transform = fall.global_transform
	velocity = fall.linear_velocity
	var forward := Vector3.FORWARD.rotated(Vector3.UP, _travel_yaw)
	_speed = velocity.dot(forward)
	speed_changed.emit(_speed)
	if fall.has_just_crashed():
		wall_hit.emit(fall.get_crash_point(), fall.get_crash_normal(), fall.get_crash_speed())
		_crash()
		wrecked.emit()
	if fall.has_landed():
		_land()


func _land() -> void:
	var ramp := fall.get_ramp()
	fall.stop()
	_ground_normal = global_basis.y
	_is_coming_down = true
	_recovery_rate = wall_turn_speed
	_keep_moving_where_it_flew()
	if ramp != null:
		jump_landed.emit(ramp)


## It may have bounced or slid to another direction in the air.
func _keep_moving_where_it_flew() -> void:
	var flat := Vector2(velocity.x, velocity.z)
	if flat.length() < 1.0:
		return
	_travel_yaw = atan2(-flat.x, -flat.y)
	_speed = flat.length()
	if absf(get_slip_angle()) > PI * 0.5 and not is_drifting(): # Rolling backwards.
		_travel_yaw = wrapf(_travel_yaw + PI, -PI, PI)
		_speed = -_speed


## Meters up for that horizontal movement over ground with that normal.
func _get_rise(movement: Vector3, normal: Vector3) -> float:
	return -(movement.x * normal.x + movement.z * normal.z) / normal.y


## Leans the whole car with the slope, without changing where it faces.
func _tilt_with_ground(delta: float) -> void:
	if not is_on_floor():
		return
	_ground_normal = _ground_normal.lerp(get_floor_normal(), 1.0 - exp(-tilt_response * delta)).normalized()
	var facing := Vector3.FORWARD.rotated(Vector3.UP, global_rotation.y)
	facing.y = _get_rise(facing, _ground_normal)
	global_basis = Basis.looking_at(facing, _ground_normal)


## [param movement] is how it was moving before touching it, without the height.
func _touch_wall(movement: Vector3) -> void:
	var speed := movement.length()
	if is_zero_approx(speed):
		_speed = 0.0
		return
	var wall := get_wall_normal()
	var normal := Vector3(wall.x, 0.0, wall.z).normalized()
	var impact_speed := -movement.dot(normal)
	var angle := asin(clampf(impact_speed / speed, 0.0, 1.0))
	var kind := WallHits.Kind.NONE
	if impact_speed >= wall_min_impact:
		kind = _wall_hits.count(angle, speed)
	if kind == WallHits.Kind.NONE:
		_lean_on_wall(movement, normal, angle)
		return

	wall_hit.emit(_find_contact_point(wall), wall, impact_speed)
	match kind:
		WallHits.Kind.SCRAPE:
			_follow_wall(movement, movement.slide(normal), speed * (1.0 - settings.scrape_speed_loss / 100.0))
		WallHits.Kind.CRASH when angle <= deg_to_rad(settings.head_on_angle):
			_follow_wall(movement, movement.slide(normal), speed * (1.0 - settings.crash_speed_loss / 100.0))
			_crash()
		WallHits.Kind.CRASH:
			_stop_sliding()
			_speed = -_speed * wall_rebound # Back the way it came.
			_crash()
		WallHits.Kind.HEAD_ON:
			_stop_sliding()
			_speed = 0.0
			_crash()
	wall_hit_judged.emit(kind)


## Touching a wall without hitting it only takes the speed that goes into it.
## It doesn't use the velocity left by Godot, which is 0 when the car touches two
## blocks of a curved wall in the same frame.
func _lean_on_wall(movement: Vector3, normal: Vector3, angle: float) -> void:
	if angle > deg_to_rad(settings.head_on_angle):
		_speed = signf(_speed) * maxf(velocity.dot(movement.normalized()), 0.0)
	else:
		var along := movement.slide(normal)
		_follow_wall(movement, along, along.length())


## The path turns along the wall, and the car lines up with it little by little.
func _follow_wall(movement: Vector3, along: Vector3, new_speed: float) -> void:
	var turn := movement.signed_angle_to(along, Vector3.UP)
	_travel_yaw = wrapf(_travel_yaw + turn, -PI, PI)
	if _is_spinning:
		_spin_angle -= turn * _drift_side # The wall changes the path, not the rotation.
	_recovery_rate = wall_turn_speed
	_speed = signf(_speed) * minf(new_speed, absf(_speed))


## A hit ends any drift or spin. Facing backwards, the car is now rolling in reverse.
func _stop_sliding() -> void:
	_drift_side = 0.0
	_is_spinning = false
	_turn_rate = 0.0
	if absf(get_slip_angle()) > PI * 0.5:
		_travel_yaw = wrapf(_travel_yaw + PI, -PI, PI)
		_speed = -_speed
	_recovery_rate = wall_turn_speed


func _find_contact_point(wall: Vector3) -> Vector3:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().is_equal_approx(wall):
			return get_slide_collision(i).get_position()
	return global_position


## The chain is lost. A drift that survives the hit starts a new one.
func _crash() -> void:
	_end_chain()
	if is_drifting():
		_chain_drifts = 1
		_gained_speed = 0.0
	crashed.emit()
