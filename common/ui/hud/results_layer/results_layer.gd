extends HudLayer
## What the player did, beside the car, after the finish. Hidden until then.

const FADE := 0.25
const MPS_TO_KMH := 3.6
const RECORD_COLOR := Color(1.0, 0.85, 0.2)
const BEST_COLOR := Color(0.75, 0.78, 0.82)

var _race: RaceRun
var _tween: Tween

@onready var _panel: Control = %Panel
@onready var _score_label: Label = %ResultScoreLabel
@onready var _time_label: Label = %ResultTimeLabel
@onready var _split_label: Label = %SplitLabel
@onready var _speed_label: Label = %TopSpeedLabel
@onready var _combo_label: Label = %ComboLabel
@onready var _spins_label: Label = %SpinsLabel
@onready var _time_record_label: Label = %TimeRecordLabel
@onready var _score_record_label: Label = %ScoreRecordLabel


func bind_to_car(car: PlayerCarController) -> void:
	if car.race == null:
		return
	_race = car.race
	_race.finished.connect(_write)
	_race.result_ready.connect(_write_records)
	_race.result_ready.connect(_show)
	car.started_over.connect(_hide)


func _write(time: float, score: int) -> void:
	var stats := _race.stats
	_score_label.text = ScoreDisplay.format_points(score)
	_time_label.text = RaceTime.format(time)
	_split_label.text = RaceTime.format(stats.best_split) if stats.best_split >= 0.0 else "-"
	_speed_label.text = "%d km/h" % roundi(stats.top_speed * MPS_TO_KMH)
	_combo_label.text = "X%d  %d %s" % [stats.best_multiplier, stats.longest_chain, "drift" if stats.longest_chain == 1 else "drifts"]
	_spins_label.text = "%d  %d°" % [stats.spins, stats.spin_half_turns * 180] if stats.spins > 0 else "0"


## Later than the rest, when the race has already been compared with the best one.
func _write_records() -> void:
	var records := _race.records
	_time_record_label.visible = records != null
	_score_record_label.visible = records != null and not records.is_mixed
	if records == null:
		return
	if records.is_mixed:
		_write_record(_time_record_label, false, "", "Settings changed: no record")
		return
	var gap := "  " + RaceTime.format_gap(records.final_gap) if records.had_record else ""
	_write_record(_time_record_label, records.is_new_time, "TIME RECORD!" + gap, "Best %s%s" % [RaceTime.format(records.get_best().time), gap])
	_write_record(_score_record_label, records.is_new_score, "SCORE RECORD!", "Best " + ScoreDisplay.format_points(maxi(records.get_best().score, 0)))


func _write_record(label: Label, is_new: bool, new_text: String, best_text: String) -> void:
	label.text = new_text if is_new else best_text
	label.modulate = RECORD_COLOR if is_new else BEST_COLOR


func _show() -> void:
	_panel.modulate.a = 0.0
	_panel.show()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, FADE)


func _hide() -> void:
	if _tween:
		_tween.kill()
	_panel.hide()
