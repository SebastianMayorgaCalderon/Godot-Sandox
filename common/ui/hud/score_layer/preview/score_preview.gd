extends Control
## Plays the score effects without driving, to work on how they look.
## Open this scene and press F6.

const POINTS: Array[int] = [60, 250, 600, 1400, 3200] ## At risk on each level.
const GROW_TIME := 0.7

@export var settings: GameSettings

var _total: int = 0

@onready var _display: ScoreDisplay = %ScoreDisplay
@onready var _buttons: Container = %Buttons


func _ready() -> void:
	_display.settings = settings
	for level in POINTS.size():
		_add_button("Level %d  X%d" % [level, settings.level_multipliers[level]], _play_drift.bind(level))
	_add_button("Two in a row", _play_two)
	_add_button("Crash", _play_crash)
	_add_button("Back to the start", _start_over)


func _play_drift(level: int) -> void:
	await _grow(level)
	_bank(level)


func _play_two() -> void:
	await _play_drift(3)
	await _play_drift(4)


func _play_crash() -> void:
	await _grow(2)
	_display.lose(POINTS[2])
	_display.show_score(0.0, 1, _total)


func _start_over() -> void:
	_total = 0
	_display.show_score(0.0, 1, 0)


func _grow(level: int) -> void:
	_display.level = level
	var show_points := func(points: float) -> void: _display.show_score(points, settings.level_multipliers[level], _total)
	var tween := create_tween()
	tween.tween_method(show_points, POINTS[level] * 0.5, float(POINTS[level]), GROW_TIME)
	await tween.finished


func _bank(level: int) -> void:
	var multiplier := settings.level_multipliers[level]
	var earned := POINTS[level] * multiplier
	_total += earned
	_display.bank(POINTS[level], multiplier, earned)
	_display.show_score(0.0, multiplier, _total)


## One effect at a time, so the buttons rest while it plays.
func _add_button(text: String, play: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func() -> void:
		_set_buttons_disabled(true)
		await play.call()
		_set_buttons_disabled(false))
	_buttons.add_child(button)


func _set_buttons_disabled(disabled: bool) -> void:
	for button: Button in _buttons.get_children():
		button.disabled = disabled
