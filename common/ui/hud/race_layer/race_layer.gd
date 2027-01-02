extends HudLayer
## The race: countdown, time, gap to the best race at each checkpoint, lap, what is left, warnings and minimap. Empty on tracks
## without a center line.

const GO_TIME := 0.8       ## Seconds the start stays on screen.
const MISSED_TIME := 2.5   ## Seconds.
const GAP_TIME := 2.0      ## Seconds.
const AHEAD_COLOR := Color(0.35, 1.0, 0.45)
const BEHIND_COLOR := Color(1.0, 0.3, 0.3)

var _progress: TrackProgress
var _run: RaceRun
var _start_tween: Tween
var _missed_tween: Tween
var _gap_tween: Tween

@onready var _minimap: Minimap = %Minimap
@onready var _race: Control = %Race
@onready var _time_label: Label = %TimeLabel
@onready var _progress_label: Label = %ProgressLabel
@onready var _remaining_label: Label = %RemainingLabel
@onready var _wrong_way_label: Label = %WrongWayLabel
@onready var _start_label: Label = %StartLabel
@onready var _missed_label: Label = %MissedLabel
@onready var _gap_label: Label = %GapLabel


func bind_to_car(car: PlayerCarController) -> void:
	_minimap.car = car
	if car.race:
		_run = car.race
		_run.countdown_changed.connect(_on_countdown_changed)
		_run.checkpoint_missed.connect(_on_checkpoint_missed)
		car.started_over.connect(_missed_label.hide)
		if _run.records:
			_run.records.gap_updated.connect(_on_gap_updated)
			car.started_over.connect(_gap_label.hide)
	if car.progress:
		_progress = car.progress
		_progress.progress_updated.connect(_on_progress_updated)
		_progress.wrong_way_changed.connect(_on_wrong_way_changed)


func _on_progress_updated(lap: int, _lap_distance: float, _side_distance: float) -> void:
	_race.show()
	_time_label.text = RaceTime.format(_run.get_time() if _run else 0.0)
	_progress_label.text = "Lap %d/%d" % [mini(lap, _run.laps), _run.laps] if _run else "Lap %d" % lap
	_progress_label.visible = _progress.is_circuit()
	_remaining_label.text = str(ceili(_progress.get_remaining()))


func _on_wrong_way_changed(is_wrong_way: bool) -> void:
	_wrong_way_label.visible = is_wrong_way
	if is_wrong_way:
		_gap_label.hide() # They use the same place.


func _on_countdown_changed(number: int) -> void:
	_start_label.text = str(number) if number > 0 else "GO!"
	_start_label.modulate.a = 1.0
	_start_label.show()
	if _start_tween:
		_start_tween.kill()
	_start_tween = create_tween()
	_start_tween.tween_property(_start_label, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 1.8).set_ease(Tween.EASE_OUT)
	if number == 0:
		_start_tween.tween_property(_start_label, "modulate:a", 0.0, GO_TIME)
		_start_tween.tween_callback(_start_label.hide)


func _on_gap_updated(gap: float) -> void:
	_gap_label.text = RaceTime.format_gap(gap)
	_gap_label.modulate = AHEAD_COLOR if gap <= 0.0 else BEHIND_COLOR
	_gap_label.show()
	if _gap_tween:
		_gap_tween.kill()
	_gap_tween = create_tween()
	_gap_tween.tween_property(_gap_label, "scale", Vector2.ONE, 0.15).from(Vector2.ONE * 1.4).set_ease(Tween.EASE_OUT)
	_gap_tween.tween_callback(_gap_label.hide).set_delay(GAP_TIME)


func _on_checkpoint_missed() -> void:
	_missed_label.show()
	if _missed_tween:
		_missed_tween.kill()
	_missed_tween = create_tween()
	_missed_tween.tween_callback(_missed_label.hide).set_delay(MISSED_TIME)
