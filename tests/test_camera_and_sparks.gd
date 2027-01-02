extends "res://tests/car_test.gd"
## The view opens with speed, the sparks show the drift level, and H hides the HUD.
##   godot --headless --fixed-fps 60 --path . -s tests/test_camera_and_sparks.gd

const LEFT := 1.0

var _camera: ChaseCamera
var _sparks: Array[Node]


func _run_tests() -> void:
	_camera = _car.get_node("Camera3D")
	_sparks = _car.get_node("DriftSparks").find_children("*", "GPUParticles3D")
	await _test_view_opens_with_speed()
	await _test_shake()
	await _test_sparks_show_level()
	await _test_when_there_are_sparks()
	await _test_spark_textures()
	await _test_tire_smoke()
	await _test_light_trails()
	await _test_speed_screen()
	await _test_wall_impact()
	await _test_hiding_hud()
	await _test_shake_key()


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
		await _drive_at(_car.get_max_speed())
		_hold_drift()
		await _ticks(roundi(case[0] * 60.0))
		var level: int = case[1]
		for wheel: GPUParticles3D in _sparks:
			var color := (wheel.process_material as ParticleProcessMaterial).color
			_check("level %d throws hot metal" % level, wheel.emitting and ring.level == level and color == Color.WHITE, color.to_html(false))
		_check("and more sparks than the last one", _sparks[0].amount_ratio > last_amount, _sparks[0].amount_ratio)
		last_amount = _sparks[0].amount_ratio


func _test_when_there_are_sparks() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
	await _ticks(2)
	_check("they stop on release", not _sparks[0].emitting)
	await _ticks(40)
	_check("and go back to the first amount when the chain ends", is_equal_approx(_sparks[0].amount_ratio, _car.get_node("DriftSparks").level_amounts[0]), _sparks[0].amount_ratio)
	_check("without their light on the road", not (_car.get_node("DriftSparks/Glow") as Light3D).visible)
	await _drive_at(_car.get_max_speed())
	await _ticks(30)
	_check("none when driving straight", not _sparks[0].emitting)
	_hold_drift()
	await _ticks(30)
	_check("there are when drifting, with their light", _sparks[0].emitting and (_car.get_node("DriftSparks/Glow") as Light3D).visible)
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


func _test_tire_smoke() -> void:
	print("\nTire smoke")
	var wheel: GPUParticles3D = _car.get_node("TireSmoke/RearLeft")
	await _drive_at(_car.get_max_speed())
	await _ticks(20)
	_check("none when driving straight", not wheel.emitting)
	_hold_drift()
	await _ticks(20)
	_check("there is when drifting", wheel.emitting)
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
	await _ticks(30)
	_check("it stops when the car grips", not wheel.emitting)


## The plane has no walls, so this adds one across the road.
func _test_light_trails() -> void:
	print("\nLight trails")
	var trails: LightTrails = _car.get_node("LightTrails")
	_check("one for each tail light", trails._lights.size() == 2 and trails._lights[0].x < -0.2 and trails._lights[1].x > 0.2 and trails._lights[0].z > 1.5, trails._lights)
	for case: Array in [["fast and drifting", 200.0, true, true], ["fast without drifting", 200.0, false, false], ["slow and drifting", 90.0, true, false]]:
		await _drive_at(case[1] / 3.6)
		_driver.commands.handbrake = case[2]
		_driver.commands.steer = LEFT if case[2] else 0.0
		await _ticks(25)
		_check("%s: %s" % [case[0], "yes" if case[3] else "no"], (trails._strength > 0.3) == case[3], trails._strength)
	await _restart()
	_check("they go away with the car", trails._strength < 0.01, trails._strength)


func _test_speed_screen() -> void:
	print("\nBlur and speed lines")
	var screen: SpeedScreen = _car.get_node("SpeedScreen")
	var last_blur := -1.0
	var last_lines := -1.0
	for case: Array in [[100.0, 0], [150.0, 1], [200.0, 2], [250.0, 3]]:
		await _drive_at(case[0] / 3.6)
		_car.settings.max_speed = case[0]
		await _ticks(120)
		_check("%.0f km/h is level %d" % case, screen._level == case[1] and screen.visible == (case[1] > 0), screen._level)
		_check("with more blur and lines than the one before", screen._blur > last_blur and screen._lines > last_lines, [screen._blur, screen._lines])
		last_blur = screen._blur
		last_lines = screen._lines
	screen._update_level(screen.levels[2].from_speed - screen.margin + 1.0)
	_check("slowing down a little keeps the level", screen._level == 3, screen._level)
	screen._update_level(screen.levels[2].from_speed - screen.margin - 1.0)
	_check("and a bit more loses it", screen._level == 2, screen._level)
	screen._flash = 0.0
	screen._update_level(screen.levels[2].from_speed)
	_check("a flash announces a new level", screen._level == 3 and screen._flash == 1.0)
	var point: Vector2 = screen._material.get_shader_parameter("vanishing_point")
	_check("they come out of where the car goes", absf(point.x - 0.5) < 0.05 and point.y > 0.1 and point.y < 0.6, point)
	_check("under the HUD and the old console colors", screen.layer < (root.get_node("RetroScreen") as CanvasLayer).layer)
	await _press_shake()
	await _ticks(90)
	_check("V turns the blur off, but not the lines", screen._blur < 0.01 and screen._lines > 0.5, [screen._blur, screen._lines])
	await _press_shake()
	_car.settings.max_speed = RULES_TOP_SPEED
	await _restart()
	_check("starting over clears everything", not screen.visible and screen._blur < 0.01)


func _test_wall_impact() -> void:
	print("\nWall impact")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400.0, 4.0, 4.0)
	wall.add_child(shape)
	_track.add_child(wall)
	wall.global_position = Vector3(0.0, 0.0, -30.0)

	var hits: Array[float] = []
	_car.wall_hit.connect(func(_point: Vector3, _normal: Vector3, impact: float) -> void: hits.append(impact))
	var burst: GPUParticles3D = _car.get_node("WallImpact/Sparks")
	var amounts: Array[float] = []
	# Head-on, and gliding along the wall.
	for degrees: float in [0.0, 80.0]:
		hits.clear()
		await _restart()
		_car.reset_to(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(0.0, 0.05, -20.0)))
		_car._speed = 30.0
		_driver.commands.throttle = 1.0
		await _seconds_until(func() -> bool: return not hits.is_empty())
		amounts.append(burst.amount_ratio)
		var expected := 30.0 * cos(deg_to_rad(degrees))
		_check("%.0f degrees from head-on: reports the hit" % degrees, absf(hits[0] - expected) < 2.5, hits[0])
		_check("the burst is on the wall", absf((_car.get_node("WallImpact") as Node3D).global_position.z + 28.0) < 0.5)
		await _ticks(90)
		_check("staying against the wall is not another hit", hits.size() <= 2, hits)
	_check("harder hits throw more", amounts[0] > amounts[1] * 1.5, amounts)
	wall.free()


func _get_spark_texture() -> Texture2D:
	return ((_sparks[0].draw_pass_1 as QuadMesh).material as StandardMaterial3D).albedo_texture


func _test_hiding_hud() -> void:
	print("\nHUD")
	var hud: CarHud = _car.find_children("*", "CarHud", true, false)[0]
	var help: Control = hud.get_node("HelpLayer")
	await _press_h()
	_check("H shows the help", help.get_node("%Help").visible)
	for layer: Control in hud.get_children():
		_check("and leaves %s" % layer.name, layer == help or layer.is_visible_in_tree())
	await _press_h()
	_check("H hides it again", not help.get_node("%Help").visible)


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


func _test_shake_key() -> void:
	print("\nShake key")
	var camera: ChaseCamera = _car.get_node("Camera3D")
	await _drive_at(130.0)
	await _ticks(10)
	_check("it shakes at 468 km/h", camera._get_shake() != Vector3.ZERO)
	await _press_shake()
	_check("V turns it off", camera._get_shake() == Vector3.ZERO)
	await _press_shake()
	await _ticks(5)
	_check("V turns it on again", camera._get_shake() != Vector3.ZERO)


func _press_shake() -> void:
	var event := InputEventAction.new()
	event.action = &"toggle_shake"
	event.pressed = true
	Input.parse_input_event(event)
	await _ticks(2)
