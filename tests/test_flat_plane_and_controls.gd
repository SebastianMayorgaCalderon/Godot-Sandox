extends "res://tests/car_test.gd"
## Automatic checks for KAN-13 and KAN-14. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_flat_plane_and_controls.gd

const KEYBOARD_DEVICE := 16


func _run_tests() -> void:
	await _test_starts_still_on_the_floor()
	await _test_acceleration()
	await _test_coasting()
	await _test_reverse()
	await _test_half_throttle()
	await _test_steering_sides()
	await _test_handbrake()
	await _test_edges()
	await _test_real_controls()


func _test_starts_still_on_the_floor() -> void:
	await _ticks(30)
	_check("starts at the center", Vector2(_car.position.x, _car.position.z).length() < 0.1)
	_check("rests on the floor", _car.is_on_floor() and absf(_car.position.y) < 0.05, _car.position.y)
	_check("starts still", is_zero_approx(_speed), _speed)


func _test_acceleration() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	var seconds := await _seconds_until(func() -> bool: return _speed >= _car.get_max_speed() - 0.01)
	var distance := -_car.position.z
	_check("reaches 220 km/h in about 6.3 s", absf(seconds - 6.3) < 0.1, seconds)
	_check("needs about 221 m", absf(distance - 221.0) < 4.0, distance)
	await _ticks(300)
	_check("never passes max_speed", _speed <= _car.get_max_speed(), _speed)


func _test_coasting() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= _car.get_max_speed() - 0.01)
	_driver.commands.throttle = 0.0
	var seconds := await _seconds_until(func() -> bool: return is_zero_approx(_speed))
	_check("coasts to a stop in about 12.2 s", absf(seconds - 12.2) < 0.1, seconds)


func _test_reverse() -> void:
	await _restart()
	_driver.commands.brake = 1.0
	await _ticks(180)
	_check("reverses at 36 km/h", is_equal_approx(_speed, -10.0), _speed * 3.6)
	_check("moves backwards", _car.position.z > 5.0, _car.position.z)


func _test_half_throttle() -> void:
	var reached: Array[float] = []
	for throttle: float in [1.0, 0.5]:
		await _restart()
		_driver.commands.throttle = throttle
		await _ticks(10)
		reached.append(_speed)
	_check("half throttle accelerates half as fast", absf(reached[1] / reached[0] - 0.5) < 0.03, reached)


func _test_steering_sides() -> void:
	for steer: float in [1.0, -1.0]:
		await _restart()
		_driver.commands.throttle = 1.0
		_driver.commands.steer = steer
		await _ticks(60)
		# The car starts facing -Z, so left is -X.
		_check("steer %+d turns to the correct side" % steer, signf(_car.position.x) == -steer, _car.position.x)


func _test_handbrake() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= 30.0)
	_driver.commands.throttle = 0.0
	_driver.commands.handbrake = true
	var seconds := await _seconds_until(func() -> bool: return is_zero_approx(_speed))
	_check("handbrake stops from 108 km/h in about 1 s", absf(seconds - 1.0) < 0.1, seconds)


func _test_edges() -> void:
	# Turned to face each edge, 50 m before it, at the tuning limit of 302 km/h.
	var real_top_speed := _car.settings.max_speed
	_car.settings.max_speed = 302.4
	for degrees: float in [0.0, 90.0, 180.0, 270.0]:
		await _restart()
		var facing := Basis(Vector3.UP, deg_to_rad(degrees))
		_car.reset_to(Transform3D(facing, facing * Vector3(0.0, 0.05, -((_track as FlatTestPlane).plane_size * 0.5 - 50.0))))
		_driver.commands.throttle = 1.0
		await _ticks(30)
		_check("floor holds near the %d degree edge" % degrees, _car.is_on_floor(), _car.position.y)
		await _seconds_until(func() -> bool: return _car.position.length() < 100.0)
		_check("returns to the center from the %d degree edge" % degrees, _car.position.length() < 100.0, _car.position)
	_car.settings.max_speed = real_top_speed


## Sends real key and gamepad events through the project's input map.
func _test_real_controls() -> void:
	_car.input_source = _player_input
	await _restart()
	await _check_key("W accelerates", KEY_W, func() -> bool: return _last_commands.throttle == 1.0)
	await _check_key("S brakes", KEY_S, func() -> bool: return _last_commands.brake == 1.0)
	await _check_key("A steers left", KEY_A, func() -> bool: return _last_commands.steer == 1.0)
	await _check_key("D steers right", KEY_D, func() -> bool: return _last_commands.steer == -1.0)
	await _check_key("Space is the handbrake", KEY_SPACE, func() -> bool: return _last_commands.handbrake)

	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _ticks(2)
	_check("half trigger is about 50% throttle", absf(_last_commands.throttle - 0.5) < 0.05, _last_commands.throttle)
	_send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_send_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_send_axis(JOY_AXIS_LEFT_X, -1.0)
	_send_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _ticks(2)
	_check("left trigger brakes", _last_commands.brake == 1.0, _last_commands.brake)
	_check("left stick steers left", _last_commands.steer == 1.0, _last_commands.steer)
	_check("left bumper is the handbrake", _last_commands.handbrake)
	_send_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_send_axis(JOY_AXIS_LEFT_X, 0.0)
	_send_button(JOY_BUTTON_LEFT_SHOULDER, false)

	await _check_reset("R", func(pressed: bool) -> void: _send_key(KEY_R, pressed))
	await _check_reset("View button", func(pressed: bool) -> void: _send_button(JOY_BUTTON_BACK, pressed))


func _check_key(description: String, key: Key, condition: Callable) -> void:
	_send_key(key, true)
	await _ticks(2)
	_check(description, condition.call())
	_send_key(key, false)
	await _ticks(2)
	_check("%s only while held" % description, not condition.call())


func _check_reset(description: String, send: Callable) -> void:
	_car.reset_to(Transform3D(Basis(Vector3.UP, 1.0), Vector3(300.0, 0.05, 200.0)))
	_send_key(KEY_W, true)
	await _ticks(60)
	_send_key(KEY_W, false)
	send.call(true)
	await _ticks(2)
	send.call(false)
	_check("%s returns to the center" % description, _car.position.length() < 1.0, _car.position)
	_check("%s stops the car" % description, absf(_speed) < 0.5, _speed)
	_check("%s faces forward" % description, (-_car.basis.z).is_equal_approx(Vector3.FORWARD), -_car.basis.z)


func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.device = KEYBOARD_DEVICE
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _send_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
