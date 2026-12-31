extends "res://tests/car_test.gd"
## The car feels heavy: turns build up, speed makes them wider, and the body
## moves on its suspension.
##   godot --headless --fixed-fps 60 --path . -s tests/test_car_weight.gd

const LEFT := 1.0

var _body: Node3D
var _front_wheel: Node3D


func _run_tests() -> void:
	_body = _car.get_node("CarModel/%Body")
	_front_wheel = _car.get_node("CarModel/%FrontLeftWheel")
	await _test_turning()
	await _test_wider_at_speed()
	await _test_acceleration_fades()
	await _test_body()
	await _test_front_wheels()


func _test_turning() -> void:
	print("\nTurning")
	await _drive_at(20.0)
	_driver.commands.steer = LEFT
	await _ticks(2)
	var first := _car._turn_rate
	await _ticks(28)
	var full := _car._turn_rate
	_check("a turn builds up", first < full * 0.3, [first, full])
	_check("and gets to all the grip allows", absf(full - minf(_car.turn_speed, _car.grip / _speed)) < 0.03, full)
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
	await _drive_at(_car.max_speed * 0.9)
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


func _drive_at(speed: float) -> void:
	await _restart()
	_car._speed = speed
	_driver.commands.throttle = 1.0
	await _ticks(2)
