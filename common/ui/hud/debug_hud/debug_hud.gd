extends CarHud
## HUD for prototyping: speed, the commands the car receives, the
## drift, the speed it gains, the score, the place on the track, the minimap and
## the controls.

const MS_TO_KMH := 3.6
const CHECKPOINT_TIME := 1.2 ## Seconds its points stay on screen.

var _shown_half_turns: int = 0
var _checkpoint_tween: Tween

@onready var _speed_label: Label = %SpeedLabel
@onready var _commands_label: Label = %CommandsLabel
@onready var _drift_label: Label = %DriftLabel
@onready var _chain_label: Label = %ChainLabel
@onready var _drift_ring: DriftRing = %DriftRing
@onready var _gained_speed_label: Label = %GainedSpeedLabel
@onready var _spin_label: Label = %SpinLabel
@onready var _spin_points_label: Label = %SpinPointsLabel
@onready var _spin_hide_timer: Timer = %SpinHideTimer
@onready var _score_display: ScoreDisplay = %ScoreDisplay
@onready var _minimap: Minimap = %Minimap
@onready var _progress_label: Label = %ProgressLabel
@onready var _wrong_way_label: Label = %WrongWayLabel
@onready var _checkpoint_label: Label = %CheckpointLabel
@onready var _version_label: Label = %VersionLabel
@onready var _problems_label: Label = %ProblemsLabel
@onready var _controls_label: Label = %ControlsLabel
@onready var _controls_text: String = _controls_label.text


func _ready() -> void:
	_spin_hide_timer.timeout.connect(_spin_label.hide)
	_spin_hide_timer.timeout.connect(_spin_points_label.hide)


func bind_to_car(car: PlayerCarController) -> void:
	super(car)
	_minimap.car = car


func _on_settings_changed(settings: GameSettings) -> void:
	_score_display.settings = settings
	_controls_label.text = _controls_text.format({
		drift_min_speed = roundi(settings.drift_min_speed),
		spin_min_speed = roundi(settings.spin_min_speed),
	})
	# The time tells that T worked, even if nothing else looks different.
	_version_label.text = "Versión: %s  (leída a las %s)" % [settings.version_name, Time.get_time_string_from_system()]
	var problems := settings.get_problems()
	_problems_label.visible = not problems.is_empty()
	_problems_label.text = "Revisa game_settings.tres:\n%s\n\nCorrígelo, guarda y presiona T." % "\n".join(problems)


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = "%d km/h" % roundi(absf(speed_mps) * MS_TO_KMH)


func _on_commands_applied(commands: CarCommands) -> void:
	_commands_label.text = "\n".join([
		"Acelerador: %d%%" % roundi(commands.throttle * 100.0),
		"Freno: %d%%" % roundi(commands.brake * 100.0),
		"Giro: %s" % _format_steer(commands.steer),
		"Freno de mano: %s" % _format_button(commands.handbrake),
	])


func _on_drift_updated(is_drifting: bool, slip_angle: float, duration: float) -> void:
	if is_drifting:
		_drift_label.text = "DERRAPE %d°  %.1f s" % [roundi(absf(rad_to_deg(slip_angle))), duration]
	else:
		_drift_label.text = "Último derrape: %.1f s" % duration


func _on_drift_level_changed(level: int) -> void:
	_drift_ring.level = level
	_score_display.level = level


func _on_drift_chain_updated(drifts: int, level_progress: float, redrift_left: float) -> void:
	_chain_label.text = "Cadena: %d" % drifts
	_drift_ring.visible = drifts > 0
	_drift_ring.progress = level_progress
	_drift_ring.redrift_left = redrift_left


func _on_drift_speed_updated(gained_speed: float) -> void:
	_gained_speed_label.text = "Ganado derrapando: +%d km/h" % roundi(gained_speed * MS_TO_KMH)


## The counter stays on screen for a moment after the spin ends.
func _on_spin_updated(is_spinning: bool, half_turns: int) -> void:
	if is_spinning:
		_spin_hide_timer.start()
	if half_turns != _shown_half_turns:
		_shown_half_turns = half_turns
		_spin_label.text = "%d°" % (half_turns * 180)
		_spin_label.visible = half_turns > 0
		_spin_points_label.visible = half_turns > 0


func _on_score_updated(at_risk: float, multiplier: int, total: int) -> void:
	_score_display.show_score(at_risk, multiplier, total)


func _on_points_banked(at_risk: float, multiplier: int, earned: int) -> void:
	_score_display.bank(at_risk, multiplier, earned)


func _on_points_lost(at_risk: float) -> void:
	_score_display.lose(at_risk)


func _on_spin_points_earned(points: float) -> void:
	_spin_points_label.text = "+%s" % ScoreDisplay.format_points(roundi(points))


func _on_checkpoint_points_earned(points: float, is_at_risk: bool) -> void:
	var text := "CHECKPOINT  +%s" % ScoreDisplay.format_points(roundi(points))
	_checkpoint_label.text = text + (" al derrape" if is_at_risk else "")
	if _checkpoint_tween:
		_checkpoint_tween.kill()
	_checkpoint_tween = create_tween()
	_checkpoint_tween.tween_property(_checkpoint_label, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_checkpoint_tween.parallel().tween_property(_checkpoint_label, "modulate:a", 1.0, 0.1).from(0.0)
	_checkpoint_tween.tween_interval(CHECKPOINT_TIME)
	_checkpoint_tween.tween_property(_checkpoint_label, "modulate:a", 0.0, 0.3)


func _on_progress_updated(lap: int, lap_distance: float, side_distance: float) -> void:
	_progress_label.show()
	_progress_label.text = "Vuelta %d    %d m    a %d m del centro" % [lap, floori(lap_distance), roundi(side_distance)]


func _on_wrong_way_changed(is_wrong_way: bool) -> void:
	_wrong_way_label.visible = is_wrong_way


func _format_steer(steer: float) -> String:
	if is_zero_approx(steer):
		return "centro"
	var side := "izquierda" if steer > 0.0 else "derecha"
	return "%s %d%%" % [side, roundi(absf(steer) * 100.0)]


func _format_button(is_pressed: bool) -> String:
	return "SÍ" if is_pressed else "no"
