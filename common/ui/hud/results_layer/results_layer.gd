extends HudLayer
## What the player did, beside the car, after the finish. Hidden until then.

const FADE := 0.25
const MPS_TO_KMH := 3.6

var _race: RaceRun
var _tween: Tween

@onready var _panel: Control = %Panel
@onready var _score_label: Label = %ResultScoreLabel
@onready var _time_label: Label = %ResultTimeLabel
@onready var _split_label: Label = %SplitLabel
@onready var _speed_label: Label = %TopSpeedLabel
@onready var _combo_label: Label = %ComboLabel
@onready var _spins_label: Label = %SpinsLabel


func bind_to_car(car: PlayerCarController) -> void:
	if car.race == null:
		return
	_race = car.race
	_race.finished.connect(_on_finished)
	_race.result_ready.connect(_show)
	car.started_over.connect(_hide)


func _on_finished(time: float, score: int) -> void:
	var stats := _race.stats
	_score_label.text = ScoreDisplay.format_points(score)
	_time_label.text = RaceTime.format(time)
	_split_label.text = RaceTime.format(stats.best_split) if stats.best_split >= 0.0 else "-"
	_speed_label.text = "%d km/h" % roundi(stats.top_speed * MPS_TO_KMH)
	_combo_label.text = "X%d  %d %s" % [stats.best_multiplier, stats.longest_chain, "drift" if stats.longest_chain == 1 else "drifts"]
	_spins_label.text = "%d  %d°" % [stats.spins, stats.spin_half_turns * 180] if stats.spins > 0 else "0"


func _show() -> void:
	_panel.modulate.a = 0.0
	_panel.show()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, FADE)


func _hide() -> void:
	if _tween:
		_tween.kill()
	_panel.hide()
