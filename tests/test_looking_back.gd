extends "res://tests/car_test.gd"
## The rear-view mirror and looking back with R3. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_looking_back.gd

const HOLD := 32 ## Frames. A bit more than half a second.

var _camera: ChaseCamera
var _mirror: Control


func _run_tests() -> void:
	_camera = _car.camera
	_mirror = _car.find_child("Mirror", true, false)
	await _test_mirror()
	await _test_short_press()
	await _test_long_press()
	await _test_looking_around()
	await _test_near_a_wall()
	await _test_starting_over()
	_test_buttons()


func _test_mirror() -> void:
	print("\nMirror")
	await _drive()
	var view: Camera3D = _car.find_child("ViewCamera", true, false)
	_check("is on the screen", _mirror.is_visible_in_tree())
	_check("looks back", _get_ahead(view) < -0.95, _get_ahead(view))
	_check("from behind the car", (view.global_position - _car.global_position).dot(-_car.global_basis.z) < -2.4)
	_check("at the same world", view.get_world_3d() == _car.get_world_3d())
	_check("with left and right like a real one", (_mirror.get_node("Picture") as TextureRect).flip_h)
	_check("and the screen looks ahead", _get_ahead(_camera) > 0.9, _get_ahead(_camera))


func _test_short_press() -> void:
	print("\nShort press")
	await _drive()
	await _hold(15)
	_check("does nothing", not _camera.is_looking_back and _mirror.visible)


func _test_long_press() -> void:
	print("\nLong press")
	await _drive()
	var speed := _speed
	await _hold(HOLD)
	_check("looks back", _camera.is_looking_back and _get_ahead(_camera) < -0.9, _get_ahead(_camera))
	_check("with the car in front of it", -_camera.global_basis.z.dot(_camera.global_position - _car.global_position) < 0.0)
	_check("without the mirror", not _mirror.visible)
	_check("and the car keeps driving the same", _speed >= speed and not _car.is_sliding_backwards(), _speed)
	await _ticks(60)
	_check("it stays after letting go", _camera.is_looking_back)
	await _hold(HOLD * 4)
	_check("holding again, even for long, looks ahead", not _camera.is_looking_back and _get_ahead(_camera) > 0.9 and _mirror.visible)


func _test_looking_around() -> void:
	print("\nRight stick")
	for back: bool in [false, true]:
		await _drive()
		_camera.is_looking_back = back
		var view := "looking back" if back else "looking ahead"
		await _ticks(2)
		var normal := _camera.global_basis
		for side: String in ["look_left", "look_right", "look_up", "look_down"]:
			Input.action_press(side)
			await _ticks(90)
			var local := normal.inverse() * -_camera.global_basis.z
			var moved: float = {look_left = -local.x, look_right = local.x, look_up = local.y, look_down = -local.y}[side]
			_check("%s, %s moves it that way" % [view, side], moved > 0.1, moved)
			_check("but never enough to see the other side", signf(_get_ahead(_camera)) == (-1.0 if back else 1.0) and absf(_get_ahead(_camera)) > 0.6, _get_ahead(_camera))
			_check("nor to touch the ground", _camera.global_position.y > _car.global_position.y + 1.0, _camera.global_position.y)
			Input.action_release(side)
			await _ticks(90)
			_check("and it comes back", _camera.global_basis.z.angle_to(normal.z) < 0.02)


func _test_near_a_wall() -> void:
	print("\nNext to a wall")
	await _restart()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.0, 20.0, 60.0)
	wall.add_child(shape)
	wall.position = Vector3(-3.5, 0.0, 0.0)
	_track.add_child(wall)
	Input.action_press("look_right")
	await _ticks(90)
	_check("the camera stays on this side", _camera.global_position.x > -3.0, _camera.global_position.x)
	Input.action_release("look_right")
	wall.free()
	await _ticks(90)


func _test_starting_over() -> void:
	print("\nPlaces")
	await _drive()
	await _hold(HOLD)
	_car.respawn_at(Transform3D.IDENTITY)
	await _ticks(2)
	_check("after a fall it still looks back", _camera.is_looking_back)
	await _restart()
	_check("starting over looks ahead", not _camera.is_looking_back and _mirror.visible)


func _test_buttons() -> void:
	print("\nButtons")
	var stick := InputEventJoypadButton.new()
	stick.button_index = JOY_BUTTON_RIGHT_STICK
	_check("R3 does it", stick.is_action(&"look_back"))


func _drive() -> void:
	await _restart()
	_car._speed = 30.0
	_driver.commands.throttle = 1.0
	await _ticks(5)


func _hold(ticks: int) -> void:
	Input.action_press("look_back")
	await _ticks(ticks)
	Input.action_release("look_back")
	await _ticks(2)


## 1 = looks where the car goes, -1 = looks back.
func _get_ahead(camera: Camera3D) -> float:
	return -camera.global_basis.z.dot(-_car.global_basis.z)
