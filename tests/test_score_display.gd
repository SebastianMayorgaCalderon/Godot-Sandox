extends "res://tests/test_score.gd"
## Automatic checks for the score on screen. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_score_display.gd

var _display: ScoreDisplay


func _run_tests() -> void:
	_score = _car.score
	_display = _car.find_children("*", "ScoreDisplay", true, false)[0]
	_car.settings.drift_level_gains = [0.0, 0.0, 0.0, 0.0, 0.0]
	await _test_grows_with_level()
	await _test_points_fly_to_the_total()
	await _test_last_level_is_bigger()
	await _test_two_flights()
	await _test_crash()
	await _test_reset_while_flying()


func _test_grows_with_level() -> void:
	print("\nGrows with the level")
	var last := 0
	for case: Array in [[0.5, 0], [2.0, 1], [3.5, 2], [6.0, 3], [9.0, 4]]:
		await _drift_for(case[0])
		var multiplier := _find("MultiplierLabel") as Label
		var font_size := multiplier.get_theme_font_size("font_size")
		_check("level %d is bigger than the last one" % case[1], font_size > last, font_size)
		_check("with its color", (_find("AtRisk") as Control).modulate == DriftPalette.get_level_color(case[1]))
		last = font_size
	_let_go()
	await _ticks(60)
	_check("nothing at risk, nothing shown", not (_find("AtRisk") as Control).visible)


func _test_points_fly_to_the_total() -> void:
	print("\nFlying points")
	await _drift_for(3.5)
	_let_go()
	await _ticks(4)
	var flying := _get_flying()
	_check("letting go sends them flying", flying.size() == 1 and flying[0].text == "+" + ScoreDisplay.format_points(_score.get_total()), flying.size())
	_check("they start next to the car", flying[0].get_global_rect().get_center().distance_to((_find("AtRisk") as Control).get_global_rect().get_center()) < 160.0)
	_check("the total waits for them", _get_text("TotalLabel") == "0", _get_text("TotalLabel"))
	await _ticks(18) # Moving out of the way.
	var start := (flying[0] as Label).get_global_rect().get_center()
	await _ticks(18)
	_check("they stay by the car for more than half a second", _get_flying().size() == 1 and (_get_flying()[0] as Label).get_global_rect().get_center().distance_to(start) < 2.0 and _get_text("TotalLabel") == "0")
	var closest := INF
	var total := _find("TotalLabel") as Label
	while not _get_flying().is_empty():
		closest = minf(closest, absf(_get_flying()[0].get_global_rect().get_center().y - total.get_global_rect().get_center().y))
		await _ticks(1)
	_check("they reach the total", closest < 40.0, closest)
	await _ticks(90)
	_check("which counts up to the exact score", _get_text("TotalLabel") == ScoreDisplay.format_points(_score.get_total()), _get_text("TotalLabel"))


func _test_last_level_is_bigger() -> void:
	print("\nX20")
	var flash := _find("Flash") as ColorRect
	for case: Array in [[6.0, false], [9.0, true]]:
		await _drift_for(case[0])
		_let_go()
		await _ticks(4)
		_check("%.1f s: the screen lights up is %s" % case, (flash.color.a > 0.05) == case[1], flash.color.a)
		await _ticks(60)
		_check("and is clear again", flash.color.a < 0.01, flash.color.a)
		await _ticks(60)


func _test_two_flights() -> void:
	print("\nTwo drifts in a row")
	await _drift_for(9.0)
	_let_go()
	await _ticks(6)
	_pull(RIGHT)
	await _ticks(12)
	_let_go()
	await _ticks(4)
	var both := _get_flying()
	_check("both fly at the same time", both.size() == 2, both.size())
	await _ticks(12)
	_check("the first one makes room for the second", not both[0].get_global_rect().intersects(both[1].get_global_rect()))
	await _ticks(10)
	_pull(LEFT)
	await _ticks(8)
	var at_risk := (_find("PointsLabel") as Label).get_global_rect()
	var covers := _get_flying().any(func(label: Label) -> bool: return label.get_global_rect().intersects(at_risk))
	_check("without covering the points of the next drift", _car.is_drifting() and not covers)
	_let_go()
	await _ticks(180)
	_check("and the total is exact", _get_text("TotalLabel") == ScoreDisplay.format_points(_score.get_total()) and _score.get_total() > 0, _get_text("TotalLabel"))


func _test_crash() -> void:
	print("\nCrash")
	await _drift_for(3.0)
	_car._crash()
	await _ticks(4)
	var flying := _get_flying()
	_check("the points fall in red", flying.size() == 1 and "Crash" in flying[0].text and flying[0].modulate.r > flying[0].modulate.g * 2.0)
	_let_go()
	await _ticks(180)
	_check("and disappear", _get_flying().is_empty())


func _test_reset_while_flying() -> void:
	print("\nReset")
	await _drift_for(3.0)
	_let_go()
	await _ticks(4)
	await _restart()
	_check("going back to the start clears it", _get_flying().is_empty() and _get_text("TotalLabel") == "0", _get_text("TotalLabel"))
	await _ticks(90)
	_check("and nothing arrives later", _get_text("TotalLabel") == "0", _get_text("TotalLabel"))


func _find(node_name: String) -> Node:
	return _display.find_child(node_name, true, false)


func _get_flying() -> Array:
	return _find("Flying").get_children().filter(func(label: Node) -> bool: return not label.is_queued_for_deletion())
