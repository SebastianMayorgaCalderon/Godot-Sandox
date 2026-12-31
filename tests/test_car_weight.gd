extends "res://tests/car_test.gd"
## The car feels heavy: turns build up, speed makes them wider, and the body
## moves on its suspension.
##   godot --headless --fixed-fps 60 --path . -s tests/test_car_weight.gd

const LEFT := 1.0

var _body: Node3D
var _front_wheel: Node3D
var _model: CarModel


func _run_tests() -> void:
	_body = _car.get_node("CarModel/%Body")
	_model = _car.get_node("CarModel")
	_front_wheel = _model._front_wheels[0]
	await _test_turning()
	await _test_wider_at_speed()
	await _test_acceleration_fades()
	await _test_body()
	await _test_front_wheels()
	await _test_rolling()
	await _test_vehicles()


func _test_turning() -> void:
	print("\nTurning")
	await _drive_at(20.0)
	_driver.commands.steer = LEFT
	await _ticks(2)
	var first := _car._turn_rate
	await _ticks(28)
	var full := _car._turn_rate
	_check("a turn builds up", first < full * 0.3, [first, full])
	_check("and gets to all the grip allows", absf(full - minf(_car.settings.turn_speed, _car.settings.grip / _speed)) < 0.03, full)
	_driver.commands.steer = 0.0
	await _ticks(3)
	_check("it takes a moment to straighten", _car._turn_rate > 0.5, _car._turn_rate)
	await _ticks(30)
	_check("then drives straight", is_zero_approx(_car._turn_rate), _car._turn_rate)


func _test_wider_at_speed() -> void:
	print("\nTightest curve without drifting")
	var last_radius := 0.0
	for kmh: float in [72.0, 144.0, 227.0]:
		await _drive_at(kmh / 3.6)
		_driver.commands.steer = LEFT
		await _ticks(40)
		var radius := _speed / _car._turn_rate
		_check("%.0f km/h is wider than the last one" % kmh, radius > last_radius, "%.0f m radius" % radius)
		last_radius = radius
	var grip_turn := _car._turn_rate
	_driver.commands.handbrake = true
	await _ticks(40)
	_check("drifting turns tighter than gripping at 227 km/h", _car._turn_rate > grip_turn * 1.5, [_car._turn_rate, grip_turn])


func _test_acceleration_fades() -> void:
	print("\nAcceleration")
	await _drive_at(2.0)
	var slow := await _measure_gain()
	await _drive_at(_car.get_max_speed() * 0.9)
	var fast := await _measure_gain()
	_check("pulls harder at low speed", slow > fast * 2.0, [slow, fast])


func _measure_gain() -> float:
	var before := _speed
	await _ticks(10)
	return (_speed - before) / (10 * TICK)


func _test_body() -> void:
	print("\nBody")
	await _restart()
	await _ticks(60)
	_check("level when still", _body.rotation_degrees.length() < 0.05, _body.rotation_degrees)
	_driver.commands.throttle = 1.0
	await _ticks(20)
	_check("nose goes up when accelerating", _body.rotation_degrees.x > 1.0, _body.rotation_degrees.x)

	await _drive_at(40.0)
	await _ticks(60)
	_driver.commands.steer = LEFT
	await _ticks(30)
	_check("leans right in a left curve", _body.rotation_degrees.z < -2.0, _body.rotation_degrees.z)
	_driver.commands.steer = 0.0
	_driver.commands.throttle = 0.0
	_driver.commands.brake = 1.0
	await _ticks(20)
	_check("nose goes down when braking", _body.rotation_degrees.x < -1.0, _body.rotation_degrees.x)

	var most := 0.0
	await _drive_at(160.0)
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	for i in 90:
		await _ticks(1)
		most = maxf(most, _body.rotation_degrees.length())
	_check("never leans too much, even at 576 km/h", most > 4.0 and most < 11.0, most)

	_car.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	_driver.commands = CarCommands.new()
	await _ticks(3)
	_check("a reset leaves it level", _body.rotation_degrees.length() < 0.2, _body.rotation_degrees)


func _test_front_wheels() -> void:
	print("\nFront wheels")
	await _drive_at(20.0)
	_driver.commands.steer = LEFT
	await _ticks(30)
	_check("turn with the steering", _front_wheel.rotation.y > 0.3, _front_wheel.rotation.y)
	await _drive_at(40.0)
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	await _ticks(60)
	_check("countersteer in a drift", _front_wheel.rotation.y < -0.3, _front_wheel.rotation.y)


func _test_rolling() -> void:
	print("\nRolling")
	await _drive_at(3.0)
	var before := _front_wheel.rotation.x
	var start := _car.global_position
	await _ticks(5)
	var rolled := -angle_difference(before, _front_wheel.rotation.x) * _model._wheel_radius[_front_wheel]
	var driven := start.distance_to(_car.global_position)
	_check("wheels roll as far as the car drives", absf(rolled - driven) < 0.05, [rolled, driven])
	await _drive_at(40.0)
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	await _ticks(10)
	var rear := _model._rear_wheels[0]
	before = rear.rotation.x
	await _ticks(5)
	_check("the handbrake locks the rear ones", is_equal_approx(before, rear.rotation.x))


## Every vehicle that can be chosen has to work with the car as it is.
func _test_vehicles() -> void:
	print("\nVehicles")
	await _restart()
	var first := _model.vehicle
	for vehicle in TestTrack.VEHICLES:
		await _press_next_vehicle()
		await _ticks(2)
		var box := _get_model_box()
		var fits := box.position.y > -0.05 and box.position.y < 0.1 and box.size.z < 5.5 and box.size.x < 2.6
		_check("fits the car", fits and _model._front_wheels.size() == 2 and _model._rear_wheels.size() == 2, \
				[_model.vehicle.resource_path.get_file(), box.size.snappedf(0.01), snappedf(box.position.y, 0.01)])
		_check("front wheels are in front", _model._front_wheels[0].position.z < 0.0 and _model._rear_wheels[0].position.z > 0.0)
	_check("goes around to the first one", _model.vehicle == first)


func _press_next_vehicle() -> void:
	Input.action_press("next_vehicle")
	await _ticks(2)
	Input.action_release("next_vehicle")
	await _ticks(1)


func _get_model_box() -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var part := _model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


func _drive_at(speed: float) -> void:
	await _restart()
	_car._speed = speed
	_driver.commands.throttle = 1.0
	await _ticks(2)
