extends "res://tests/car_test.gd"
## The view opens with speed, the sparks show the drift level, and H hides the HUD.
##   godot --headless --fixed-fps 60 --path . -s tests/test_camera_and_sparks.gd

const LEFT := 1.0

var _camera: ChaseCamera
var _sparks: Array[Node]


func _run_tests() -> void:
	_camera = _car.get_node("Camera3D")
	_sparks = _car.get_node("DriftSparks").get_children()
	await _test_view_opens_with_speed()
	await _test_shake()
	await _test_sparks_show_level()
	await _test_when_there_are_sparks()
	await _test_spark_textures()
	await _test_hiding_hud()


func _test_view_opens_with_speed() -> void:
	print("\nView")
	var last := 0.0
	for kmh: float in [0.0, 144.0, 220.0, 300.0, 500.0]:
		await _drive_at(kmh / 3.6)
		var view := _camera._get_target_fov()
		_check("%.0f km/h is wider than the last one" % kmh, view > last + 3.0, view)
		last = view
	await _drive_at(500.0)
	await _ticks(180)
	_check("the camera gets there", _camera.fov > last - 1.0, _camera.fov)
	_check("never wider than its limit", _camera.fov <= _camera.fastest_fov, _camera.fov)

	await _drive_at(80.0)
	await _ticks(120)
	_hold_drift()
	var biggest_jump := 0.0
	var before := _camera.fov
	for i in 120:
		if i == 60:
			_driver.commands.handbrake = false
		await _ticks(1)
		biggest_jump = maxf(biggest_jump, absf(_camera.fov - before))
		before = _camera.fov
	_check("the view never jumps in a drift or its release", biggest_jump < 0.2, biggest_jump)


func _test_shake() -> void:
	print("\nShake")
	_check("none at 200 km/h", await _measure_shake(200.0) < 0.0001)
	var shake := await _measure_shake(450.0)
	_check("a little at 450 km/h", shake > 0.002 and shake < 0.06, shake)
	_camera.shake_strength = 0.0
	_check("can be turned off", await _measure_shake(450.0) < 0.0001)
	_camera.shake_strength = 1.0


## Biggest movement of the camera, in meters, driving straight.
func _measure_shake(kmh: float) -> float:
	await _drive_at(kmh / 3.6)
	var biggest := 0.0
	for i in 60:
		await _ticks(1)
		biggest = maxf(biggest, absf(_camera.global_position.x - _car.global_position.x))
	return biggest


func _test_sparks_show_level() -> void:
	print("\nSparks")
	var ring: DriftRing = _car.find_child("DriftRing", true, false)
	var last_amount := 0.0
	for case: Array in [[0.5, 0], [1.5, 1], [3.0, 2], [5.5, 3], [8.5, 4]]:
		await _drive_at(_car.max_speed)
		_hold_drift()
		await _ticks(roundi(case[0] * 60.0))
		var level: int = case[1]
		for wheel: GPUParticles3D in _sparks:
			var color := (wheel.process_material as ParticleProcessMaterial).color
			_check("level %d has its color" % level, wheel.emitting and ring.level == level
					and color.is_equal_approx(DriftPalette.get_level_color(level)), color.to_html(false))
		_check("and more sparks than the last one", _sparks[0].amount_ratio > last_amount, _sparks[0].amount_ratio)
		last_amount = _sparks[0].amount_ratio


func _test_when_there_are_sparks() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
	await _ticks(2)
	_check("they stop on release", not _sparks[0].emitting)
	await _ticks(40)
	var color := (_sparks[0].process_material as ParticleProcessMaterial).color
	_check("and go back to the first color when the chain ends", color.is_equal_approx(DriftPalette.get_level_color(0)), color)
	await _drive_at(_car.max_speed)
	await _ticks(30)
	_check("none when driving straight", not _sparks[0].emitting)
	_hold_drift()
	await _ticks(30)
	_check("there are when drifting", _sparks[0].emitting)
	await _restart()
	_check("none after a reset", not _sparks[0].emitting)


## Art can replace the plain sparks from the Inspector.
func _test_spark_textures() -> void:
	print("\nSpark textures")
	var sparks: DriftSparks = _car.get_node("DriftSparks")
	var textures: Array[Texture2D] = []
	for i in 5:
		textures.append(PlaceholderTexture2D.new())
	var process := _sparks[0].process_material as ParticleProcessMaterial

	sparks.level_textures = [textures[0]]
	for level: int in [0, 4]:
		sparks._show_level(level)
		_check("one texture is used on level %d" % level, _get_spark_texture() == textures[0])
		_check("painted with the level's color", process.color.is_equal_approx(DriftPalette.get_level_color(level)), process.color)

	sparks.level_textures = textures
	sparks.tint_textures = false
	sparks._show_level(3)
	_check("five textures: each level has its own", _get_spark_texture() == textures[3])
	_check("without tint they keep their colors", process.color == Color.WHITE, process.color)

	sparks.level_textures = []
	sparks.tint_textures = true
	sparks._show_level(0)
	_check("without textures the plain sparks come back", _sparks[0].draw_pass_1 == sparks.plain_mesh)

	var other_car: Node = load("res://common/car/player_car.tscn").instantiate()
	_check("two cars don't share their color", other_car.get_node("DriftSparks/RearLeft").process_material != process)
	other_car.free()


func _get_spark_texture() -> Texture2D:
	return ((_sparks[0].draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_texture


func _test_hiding_hud() -> void:
	print("\nHUD")
	var hud: CarHud = _car.find_children("*", "CarHud", true, false)[0]
	await _press_h()
	_check("H hides it", not hud.visible)
	await _press_h()
	_check("H shows it again", hud.visible)


func _press_h() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.device = 16
		event.physical_keycode = KEY_H
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _hold_drift() -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = LEFT


func _drive_at(speed: float) -> void:
	await _restart()
	_car._speed = speed
	_driver.commands.throttle = 1.0 if speed > 0.0 else 0.0
	await _ticks(2)
