extends HudLayer
## Everything that earns points: the drift, its level, spins, checkpoints and the total.

const CHECKPOINT_TIME := 1.2 ## Seconds its points stay on screen.

var _shown_half_turns: int = 0
var _checkpoint_tween: Tween

@onready var _score_display: ScoreDisplay = %ScoreDisplay
@onready var _drift_ring: DriftRing = %DriftRing
@onready var _spin_label: Label = %SpinLabel
@onready var _spin_points_label: Label = %SpinPointsLabel
@onready var _spin_hide_timer: Timer = %SpinHideTimer
@onready var _checkpoint_label: Label = %CheckpointLabel


func _ready() -> void:
	_spin_hide_timer.timeout.connect(_spin_label.hide)
	_spin_hide_timer.timeout.connect(_spin_points_label.hide)


func bind_to_car(car: PlayerCarController) -> void:
	_score_display.settings = car.settings
	car.drift_level_changed.connect(_on_drift_level_changed)
	car.drift_chain_updated.connect(_on_drift_chain_updated)
	car.spin_updated.connect(_on_spin_updated)
	if car.score:
		car.score.score_updated.connect(_score_display.show_score)
		car.score.points_banked.connect(_score_display.bank)
		car.score.points_lost.connect(_score_display.lose)
		car.score.spin_points_earned.connect(_on_spin_points_earned)
		car.score.checkpoint_points_earned.connect(_show_bonus.bind("CHECKPOINT"))
		car.score.jump_points_earned.connect(_show_bonus.bind("JUMP"))


func _on_drift_level_changed(level: int) -> void:
	_drift_ring.level = level
	_score_display.level = level


func _on_drift_chain_updated(drifts: int, level_progress: float, redrift_left: float) -> void:
	_drift_ring.visible = drifts > 0
	_drift_ring.progress = level_progress
	_drift_ring.redrift_left = redrift_left


## The counter stays on screen for a moment after the spin ends.
func _on_spin_updated(is_spinning: bool, half_turns: int) -> void:
	if is_spinning:
		_spin_hide_timer.start()
	if half_turns != _shown_half_turns:
		_shown_half_turns = half_turns
		_spin_label.text = "%d°" % (half_turns * 180)
		_spin_label.visible = half_turns > 0
		_spin_points_label.visible = half_turns > 0


func _on_spin_points_earned(points: float) -> void:
	_spin_points_label.text = "+%s" % ScoreDisplay.format_points(roundi(points))


func _show_bonus(points: float, is_at_risk: bool, reason: String) -> void:
	var text := "%s  +%s" % [reason, ScoreDisplay.format_points(roundi(points))]
	_checkpoint_label.text = text + (" to the drift" if is_at_risk else "")
	if _checkpoint_tween:
		_checkpoint_tween.kill()
	_checkpoint_tween = create_tween()
	_checkpoint_tween.tween_property(_checkpoint_label, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_checkpoint_tween.parallel().tween_property(_checkpoint_label, "modulate:a", 1.0, 0.1).from(0.0)
	_checkpoint_tween.tween_interval(CHECKPOINT_TIME)
	_checkpoint_tween.tween_property(_checkpoint_label, "modulate:a", 0.0, 0.3)
