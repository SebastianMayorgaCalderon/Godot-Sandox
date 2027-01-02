extends "res://tests/car_test.gd"
## The layers of the HUD don't need each other, and the preview plays every score
## effect. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_hud.gd

const HUD := preload("res://common/ui/hud/car_hud.tscn")
const PREVIEW := preload("res://common/ui/hud/score_layer/preview/score_preview.tscn")


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_2"]


func _run_tests() -> void:
	await _test_layers()
	_test_retro_screen()
	await _test_without_one_layer()
	await _test_warning_without_help()
	await _test_one_crash_message()
	await _test_preview()


func _test_layers() -> void:
	print("\nLayers")
	var hud: CarHud = _car.find_children("*", "CarHud", true, false)[0]
	var window := hud.get_viewport().get_visible_rect().size
	for layer in hud.get_children():
		_check("%s is a layer and fills the screen" % layer.name, layer is HudLayer and (layer as Control).size.is_equal_approx(window), (layer as Control).size)
		_check("without taking the clicks", (layer as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE)


func _test_retro_screen() -> void:
	print("\nOld console look")
	_check("the letters are not blurry", root.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, root.canvas_item_default_texture_filter)
	var retro: CanvasLayer = root.get_node("RetroScreen")
	root.size = Vector2i(1920, 1440)
	retro.is_on = true
	_check("one pixel for every three of the screen", is_equal_approx(root.scaling_3d_scale, 1.0 / 3.0), root.scaling_3d_scale)
	_check("it is under the HUD", retro.layer < 0)
	retro.is_on = false
	_check("L brings back every pixel", root.scaling_3d_scale == 1.0 and not retro.visible, root.scaling_3d_scale)
	retro.is_on = true


## Drives, drifts, crosses a checkpoint and crashes with every other layer.
func _test_without_one_layer() -> void:
	print("\nWithout one layer")
	_car.find_children("*", "CarHud", true, false)[0].free()
	for name: String in ["MirrorLayer", "RaceLayer", "CarLayer", "ScoreLayer", "ResultsLayer", "HelpLayer", "SettingsWarning"]:
		var hud: CarHud = HUD.instantiate()
		hud.get_node(name).free()
		_car.add_child(hud)
		hud.bind_to_car(_car)
		await _restart()
		_car._speed = 40.0
		_driver.commands.throttle = 1.0
		_driver.commands.steer = 1.0
		_driver.commands.handbrake = true
		await _ticks(20)
		_car.checkpoints.checkpoint_crossed.emit(0)
		_driver.commands = CarCommands.new()
		await _ticks(10)
		_car.settings.emit_changed()
		_check("the rest works without %s" % name, hud.get_child_count() == 6 and _car.score.get_total() > 0)
		if name != "CarLayer":
			_check("and shows the speed", (hud.find_child("SpeedLabel", true, false) as Label).text != "0")
		if name != "ScoreLayer":
			_check("and the points", (hud.find_child("LastPointsLabel", true, false) as Label).text != "")
		if name != "RaceLayer":
			_check("and the lap", "Lap 1" in (hud.find_child("ProgressLabel", true, false) as Label).text)
		hud.free()


func _test_warning_without_help() -> void:
	print("\nProblems in the settings")
	var hud: CarHud = HUD.instantiate()
	_car.add_child(hud)
	hud.bind_to_car(_car)
	(hud.get_node("HelpLayer") as Control).hide()
	var good := _car.settings.max_speed
	_car.settings.max_speed = -1.0
	_car.settings.emit_changed()
	var warning := hud.find_child("ProblemsLabel", true, false) as Label
	_check("are shown with the help hidden", warning.is_visible_in_tree() and "max_speed" in warning.text, warning.text)
	_car.settings.max_speed = good
	_car.settings.emit_changed()
	_check("and go away", not warning.visible)


func _test_one_crash_message() -> void:
	print("\nDrifting into a wall and pushing against it")
	await _restart()
	var flying: Control = _car.find_child("Flying", true, false)
	var messages: Array[String] = []
	var most := 0
	_car._speed = 60.0
	_driver.commands.throttle = 1.0
	_driver.commands.steer = 1.0
	_driver.commands.handbrake = true
	for i in 120:
		await _ticks(1)
		most = maxi(most, flying.get_child_count())
		for label: Label in flying.get_children():
			if label.text not in messages:
				messages.append(label.text)
	_check("one message at a time", most == 1, most)
	_check("the first one has the points", messages[0].begins_with("Crash! -1"), messages)
	_check("and none is for 0 points", "Crash! -0" not in messages)


func _test_preview() -> void:
	print("\nPreview of the score effects")
	var preview := PREVIEW.instantiate()
	root.add_child(preview)
	await _ticks(2)
	var flying: Control = preview.find_child("Flying", true, false)
	for button: Button in preview.get_node("%Buttons").get_children():
		if button.text == "Back to the start":
			continue
		button.pressed.emit()
		var most := 0
		for i in 200:
			await _ticks(1)
			most = maxi(most, flying.get_child_count())
		_check("%s plays" % button.text, most == (2 if button.text == "Two in a row" else 1) and not button.disabled, most)
		await _ticks(60)
		_check("and leaves nothing behind", flying.get_child_count() == 0)
	var total: Label = preview.find_child("TotalLabel", true, false)
	_check("the total is exact", total.text == ScoreDisplay.format_points(preview._total) and preview._total > 0, total.text)
	preview._start_over()
	await _ticks(5)
	_check("and can start over", total.text == "0", total.text)
	preview.free()
