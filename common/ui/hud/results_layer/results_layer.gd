extends HudLayer
## Time and score after the finish. Hidden until then.

const WAIT := 0.6    ## Seconds, to see the car cross the line first.
const FADE := 0.25

var _tween: Tween

@onready var _panel: Control = %Panel
@onready var _time_label: Label = %ResultTimeLabel
@onready var _score_label: Label = %ResultScoreLabel


func bind_to_car(car: PlayerCarController) -> void:
	if car.race == null:
		return
	car.race.finished.connect(_on_finished)
	car.started_over.connect(_on_started_over)


func _on_finished(time: float, score: int) -> void:
	_time_label.text = RaceTime.format(time)
	_score_label.text = ScoreDisplay.format_points(score)
	_panel.modulate.a = 0.0
	_panel.show()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, FADE).set_delay(WAIT)


func _on_started_over() -> void:
	if _tween:
		_tween.kill()
	_panel.hide()
