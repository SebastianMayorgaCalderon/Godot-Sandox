extends "res://tests/car_test.gd"
## The settings file: its values make sense, changes reach everything that uses
## them, and mistakes are explained. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_settings.gd

const REAL_SETTINGS := "res://game_settings.tres"
const TEMP_SETTINGS := "user://test_settings.tres"

var _file: GameSettings  ## The game reads it again after every change.


func _run_tests() -> void:
	_test_real_file()
	_test_explains_mistakes()
	_file = load(RULES_SETTINGS).duplicate()
	ResourceSaver.save(_file, TEMP_SETTINGS)
	_car.settings.resource_path = TEMP_SETTINGS
	await _test_reaches_everything()
	await _test_mistake_while_playing()
	await _test_unreadable_file()
	DirAccess.remove_absolute(TEMP_SETTINGS)


func _test_real_file() -> void:
	print("\nThe real file")
	var real: GameSettings = load(REAL_SETTINGS)
	_check("has no problems", real.get_problems().is_empty(), real.get_problems())
	_check("has a version name", not real.version_name.is_empty(), real.version_name)
	var text := FileAccess.get_file_as_string(REAL_SETTINGS)
	for setting in real._get_setting_names():
		if real.get(setting) != GameSettings.new().get(setting):
			_check("%s is written in it" % setting, ("\n%s = " % setting) in text)
	var car: PlayerCarController = load("res://common/car/player_car.tscn").instantiate()
	_check("the car uses it", car.settings == real)
	car.free()


func _test_explains_mistakes() -> void:
	print("\nMistakes")
	for case: Array in [
		["redrift_time", -1.0], ["max_speed", 0.0], ["drift_min_angle", 60.0], ["crash_angle", 120.0], ["crash_angle", 80.0], ["head_on_angle", 95.0], ["scrape_speed_loss", 110.0], ["drift_steer_share", 2.0],
		["drift_level_times", [1.0, 5.0, 2.0, 8.0] as Array[float]], ["drift_level_times", [1.0, 2.0] as Array[float]],
		["level_multipliers", [] as Array[int]], ["points_wait_times", [-1.0, 1.0, 1.0, 1.0, 1.0] as Array[float]],
	]:
		var settings: GameSettings = load(RULES_SETTINGS).duplicate()
		settings.set(case[0], case[1])
		var problems := settings.get_problems()
		_check("%s = %s is explained once" % case, problems.size() == 1 and case[0] in problems[0], problems)


func _test_reaches_everything() -> void:
	print("\nReading it again while playing")
	await _drift_for(0.5)
	_let_go()
	await _ticks(60)
	_check("0.4 s of combo time: after 1 s it is over", _car._chain_drifts == 0)

	_file.redrift_time = 1.5
	_file.drift_level_times = [2.5, 3.0, 5.0, 8.0]
	_file.level_multipliers = [1, 7, 8, 9, 20]
	_file.points_wait_times = [3.0, 3.0, 3.0, 3.0, 3.0]
	_file.drift_min_speed = 80.0
	_file.max_speed = 180.0
	_file.version_name = "Long combo"
	ResourceSaver.save(_file, TEMP_SETTINGS)
	_check("nothing changes before pressing T", _car.settings.redrift_time == 0.4)
	await _press_reload()
	_check("the HUD shows the version", "Long combo" in _get_text("VersionLabel"), _get_text("VersionLabel"))
	_check("and the new speeds in the controls", "80 km/h" in _get_text("ControlsLabel"))

	await _drift_for(2.4)
	_check("the first level takes longer", _car.get_drift_level() == 0 and _car.score.get_multiplier() == 1)
	await _ticks(12)
	_check("and has its new multiplier", _car.get_drift_level() == 1 and _car.score.get_multiplier() == 7, _car.score.get_multiplier())
	_check("the top speed is new", _car.get_max_speed() * 3.6 == 180.0)
	_let_go()
	await _ticks(60)
	_check("after 1 s the combo is still alive", _car._chain_drifts == 1 and _car.get_drift_level() == 1)
	await _ticks(60)
	_check("after 2 s it is over", _car._chain_drifts == 0)
	_check("the points wait 3 s by the car", _get_text("TotalLabel") == "0", _get_text("TotalLabel"))
	await _ticks(180)
	_check("then reach the total", _get_text("TotalLabel") != "0", _get_text("TotalLabel"))


func _test_mistake_while_playing() -> void:
	print("\nA mistake while playing")
	_file.redrift_time = -1.0
	ResourceSaver.save(_file, TEMP_SETTINGS)
	await _press_reload()
	var problems := _car.find_child("ProblemsLabel", true, false) as Label
	_check("the HUD says which one", problems.visible and "redrift_time" in problems.text, problems.text)
	_check("and the car waits", not _car.is_physics_processing())
	_file.redrift_time = 0.4
	ResourceSaver.save(_file, TEMP_SETTINGS)
	await _press_reload()
	_check("fixing it continues the game", not problems.visible and _car.is_physics_processing())


func _test_unreadable_file() -> void:
	print("\nA broken file")
	var file := FileAccess.open(TEMP_SETTINGS, FileAccess.WRITE)
	file.store_string("this is not a resource")
	file.close()
	await _press_reload()
	_check("keeps the old values", _car.settings.max_speed == 180.0 and _car.is_physics_processing(), _car.settings.max_speed)


func _press_reload() -> void:
	Input.action_press("reload_settings")
	await _ticks(2)
	Input.action_release("reload_settings")
	await _ticks(2)


func _drift_for(seconds: float) -> void:
	await _restart()
	_car._speed = 150.0 / 3.6
	_driver.commands.throttle = 1.0
	_driver.commands.handbrake = true
	_driver.commands.steer = 1.0
	await _seconds_until(_car.is_drifting)
	await _ticks(roundi(seconds * 60.0) - 1)


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0


func _get_text(label: String) -> String:
	return (_car.find_child(label, true, false) as Label).text
