class_name CarFall
extends RigidBody3D
## Decides when the car goes over an edge, and moves it while it falls.
##
## With some wheels hanging it can still be driven. Its weight decides: once the
## center of mass is past the edge it falls, but a player who pulls back towards
## the road gets a little more reach to save it.
##
## Then this body takes over with real physics. Slow cars tip over the edge, and
## fast ones fly off in an arc. The engine is in front, so the nose leads the way
## down, like the tip of a dart. Cars that go over by one side roll instead. Its mass is
## the one of a muscle car.
##
## Leaving a [JumpRamp] fast enough is a jump, not a fall: the car flies straight, ready
## to land. If it comes down short of the road, it starts to tumble.

const RAY_ABOVE := 0.5            ## Meters over the car's base where the ray for the ground starts.
const WHEELS: Array[Vector3] = [
	Vector3(-0.8, 0.0, -1.5), Vector3(0.8, 0.0, -1.5), Vector3(-0.8, 0.0, 1.5), Vector3(0.8, 0.0, 1.5),
]
const PULL_NEEDED := 0.3          ## Of 1. How much of what the player does has to go towards the road.
const AIR := 0.6                  ## Half the density of the air, in kg/m3.
## Drag area of each side of a car, in m2: the sides, the roof and floor, and the nose and tail.
const DRAG_AREAS := Vector3(5.0, 9.0, 0.8)
const JUMP_TILT := 0.35           ## Radians. The nose goes up and down with the jump, up to this.
const JUMP_BALANCE := 5.0         ## How fast the car gets straight during a jump.
const MISSED_JUMP := 2.0          ## Meters below the landing where the jump is lost.
const GROUND_LAYER := 1          ## Physics layer of everything cars can drive on.
const SCENERY_LAYER := 2         ## Rocks and cliffs: only flying cars hit them. Drivers have smoother walls.
const EDGE_TIME := 0.15           ## Seconds touching the edge it leaves, which is not a crash.
const MIN_TIME := 0.1             ## Seconds before it can land, so it doesn't flicker on the edge.

@export var car: PlayerCarController
@export var front_weight: float = 0.3    ## Meters from the middle of the car to its center of mass. 0.3 = 60% in front.
## Meters past the edge where pulling back towards the road still saves the car.
@export var save_reach: float = 0.7
## How strongly the nose turns to where the car flies, in rad/s per second, at [member nose_pull_speed].
@export var nose_pull: float = 3.0
@export var nose_drop: float = 18.0       ## Higher = the nose points further below where the car flies.
@export var nose_pull_speed: float = 30.0 ## m/s. Slower than this it pulls less.
## How fast it rolls when it goes over by one side, in rad/s, and what it adds for each m/s it slides out.
@export var side_roll: float = 4.0
@export var side_roll_per_speed: float = 0.12
## How fast it starts to tip, in rad/s, when the nose or the tail goes over first.
@export var edge_tip: float = 0.8
@export var ground_reach: float = 1.2    ## Ground further below than this, in meters, doesn't hold the car.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_landing_tilt: float = deg_to_rad(30.0)
@export_group("Crash")
@export var crash_speed: float = 9.0     ## Hitting something faster than this, in m/s straight into it, wrecks the car.
@export_range(0.0, 1.0) var crash_speed_left: float = 0.35 ## Part of the speed left after that. The rest goes into the metal.
@export var wreck_time: float = 1.3      ## Seconds a wreck is seen before the car comes back.

@export_group("")
@export var give_up_time: float = 4.0    ## Seconds. After this the car is lost, wherever it is.

var _is_active: bool = false
var _time: float = 0.0
var _wreck_time: float = -1.0      ## Seconds since the crash. Negative = no crash.
var _has_just_crashed: bool = false
var _crash_point: Vector3
var _crash_normal: Vector3
var _crash_speed: float = 0.0
var _last_velocity: Vector3        ## Before touching anything.
var _nose_weight: float = 1.0      ## 1 = the nose leads the way down, 0 = it only rolls.
var _friction: float = 0.0
var _ground: Object                ## What was last under the center of mass.
var _ignored_ramp: JumpRamp
var _ramp: JumpRamp                ## Null when it isn't jumping.


func _ready() -> void:
	top_level = true # The car follows this body, not the other way around.
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.4, -front_weight)
	physics_material_override = physics_material_override.duplicate() # Each car changes its own.
	_friction = physics_material_override.friction
	linear_damp_mode = DAMP_MODE_REPLACE # It has its own air drag.
	gravity_scale = 0.0 # The car has its own gravity.
	add_collision_exception_with(car)
	stop()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _is_active:
		return
	_look_for_crash(state)
	if _ramp != null and state.transform.origin.y < _ramp.get_landing().y - MISSED_JUMP:
		_ramp = null
		physics_material_override.friction = _friction
	if _ramp != null:
		_fly_straight(state)
		return
	var flying := state.linear_velocity
	# The air slows down the sides with more area the most, and light cars more than heavy ones.
	var facing := state.transform.basis
	var through_air := facing.inverse() * flying
	var drag := facing * (through_air * through_air.abs() * DRAG_AREAS) * AIR / mass
	state.linear_velocity += (Vector3.DOWN * car.gravity - drag) * state.step

	var pull := _nose_weight * nose_pull * clampf(flying.length() / nose_pull_speed, 0.0, 1.0)
	var nose_target := (flying + Vector3.DOWN * nose_drop).normalized()
	state.angular_velocity += (-facing.z).cross(nose_target) * pull * state.step


## A clean landing is not a crash, however high the jump was.
func _look_for_crash(state: PhysicsDirectBodyState3D) -> void:
	var before := _last_velocity
	_last_velocity = state.linear_velocity
	if _wreck_time >= 0.0 or _time < EDGE_TIME:
		return
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		var speed := -before.dot(normal)
		var is_landing := normal.y > 0.7 and state.transform.basis.y.angle_to(normal) < max_landing_tilt
		if speed < crash_speed or is_landing:
			continue
		_ramp = null
		_wreck_time = 0.0
		_has_just_crashed = true
		_crash_point = state.get_contact_collider_position(i)
		_crash_normal = normal
		_crash_speed = speed
		physics_material_override.friction = 0.9
		state.linear_velocity = before.slide(normal) * crash_speed_left
		_last_velocity = state.linear_velocity
		return


## Like a toy car: it always comes down on its wheels.
func _fly_straight(state: PhysicsDirectBodyState3D) -> void:
	state.linear_velocity += Vector3.DOWN * JumpRamp.GRAVITY * state.step
	var flying := state.linear_velocity
	var flat := Vector3(flying.x, 0.0, flying.z)
	var tilt := clampf(atan2(flying.y, flat.length()), -JUMP_TILT, JUMP_TILT)
	var facing := Vector3(-state.transform.basis.z.x, 0.0, -state.transform.basis.z.z).normalized()
	var target := Basis.looking_at(facing * cos(tilt) + Vector3.UP * sin(tilt))
	var turn := (target * state.transform.basis.inverse()).get_rotation_quaternion()
	state.angular_velocity = turn.get_axis() * turn.get_angle() * JUMP_BALANCE if turn.get_angle() > 0.001 else Vector3.ZERO


func start(from: Transform3D, moving: Vector3, turning: Vector3) -> void:
	_is_active = true
	_time = 0.0
	global_transform = from
	collision_mask = GROUND_LAYER | SCENERY_LAYER
	_wreck_time = -1.0
	_has_just_crashed = false
	_ignore_ramp(null)
	freeze = false
	_ramp = _ground as JumpRamp if is_instance_valid(_ground) else null
	if _ramp != null and not _ramp.is_fast_enough(moving):
		_ramp = null
	physics_material_override.friction = 0.0 if _ramp != null else _friction # Landing a jump costs no speed.
	_ignore_ramp(_ramp)
	linear_velocity = _ramp.get_launch(from.origin, moving, car.settings.jump_boost / 3.6) if _ramp != null else moving
	angular_velocity = turning + _get_tip(from, moving)
	_last_velocity = linear_velocity


## Towards the side that hangs. Hanging by the left or the right, the car rolls.
func _get_tip(from: Transform3D, moving: Vector3) -> Vector3:
	var side := get_hanging_side(from)
	var sideways := absf(side.x) / maxf(absf(side.x) + absf(side.y), 0.01)
	_nose_weight = 1.0 - sideways
	var to_side := from.basis.x * signf(side.x)
	var roll := side_roll + side_roll_per_speed * maxf(moving.dot(to_side), 0.0)
	var outwards := (moving * Vector3(1.0, 0.0, 1.0)).normalized()
	return Vector3.UP.cross(to_side) * roll * sideways + Vector3.UP.cross(outwards) * edge_tip * _nose_weight


## A car in the air can't trip over the ramp it just left.
func _ignore_ramp(ramp: JumpRamp) -> void:
	if is_instance_valid(_ignored_ramp):
		remove_collision_exception_with(_ignored_ramp)
	_ignored_ramp = ramp
	if ramp != null:
		add_collision_exception_with(ramp)


func stop() -> void:
	_is_active = false
	freeze = true
	collision_mask = 0


## Call it every physics frame while falling.
func advance(delta: float) -> void:
	_time += delta
	if _wreck_time >= 0.0:
		_wreck_time += delta


func is_active() -> bool:
	return _is_active


## The ramp of the current jump, or null.
func get_ramp() -> JumpRamp:
	return _ramp if _is_active else null


func is_jumping() -> bool:
	return _is_active and _ramp != null


## It has been falling or lying somewhere for too long to go on.
func is_lost() -> bool:
	return _is_active and (_time > give_up_time or _wreck_time > wreck_time)


func is_wrecked() -> bool:
	return _is_active and _wreck_time >= 0.0


## True only once for each crash.
func has_just_crashed() -> bool:
	var value := _has_just_crashed
	_has_just_crashed = false
	return value


func get_crash_point() -> Vector3:
	return _crash_point


func get_crash_normal() -> Vector3:
	return _crash_normal


## How fast it went straight into what it hit, in m/s.
func get_crash_speed() -> float:
	return _crash_speed


## On its wheels over the road, like after barely clipping an edge.
func has_landed() -> bool:
	return _time > MIN_TIME and not is_wrecked() and global_basis.y.angle_to(Vector3.UP) < max_landing_tilt \
			and is_held_by_ground(global_transform)


## Which side of the car hangs in the air, from -1 to 1. X = right, Y = back. Zero on the road.
func get_hanging_side(place: Transform3D) -> Vector2:
	var side := Vector2.ZERO
	for wheel in WHEELS:
		if not _has_ground_below(place * wheel):
			side += Vector2(signf(wheel.x), signf(wheel.z)) * 0.5
	return side


## False when the car goes over. [param pull] is where the player tries to take it, up to 1 long.
func can_stay(place: Transform3D, pull: Vector3) -> bool:
	if is_held_by_ground(place):
		return true
	var side := get_hanging_side(place)
	var to_road := -(place.basis * Vector3(side.x, 0.0, side.y)).normalized()
	return pull.dot(to_road) > PULL_NEEDED and _has_ground_below(_get_weight_place(place) + to_road * save_reach)


## True while there is ground under the center of mass.
func is_held_by_ground(place: Transform3D) -> bool:
	var hit := _find_ground_below(_get_weight_place(place))
	if not hit.is_empty():
		_ground = hit.collider
	return not hit.is_empty()


func _get_weight_place(place: Transform3D) -> Vector3:
	return place * Vector3(0.0, 0.0, -front_weight)


func _has_ground_below(point: Vector3) -> bool:
	return not _find_ground_below(point).is_empty()


func _find_ground_below(point: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * RAY_ABOVE, point + Vector3.DOWN * ground_reach, GROUND_LAYER, [car.get_rid(), get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)
