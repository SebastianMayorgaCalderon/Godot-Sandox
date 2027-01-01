extends HudLayer
## The controls and the data for testing. Hidden until H is pressed, and a hint
## says so for a moment.

const HINT_TIME := 8.0 ## Seconds.

var _settings: GameSettings

@onready var _help: Control = %Help
@onready var _hint_label: Label = %HintLabel
@onready var _commands_label: Label = %CommandsLabel
@onready var _drift_label: Label = %DriftLabel
@onready var _chain_label: Label = %ChainLabel
@onready var _version_label: Label = %VersionLabel
@onready var _controls_label: Label = %ControlsLabel
@onready var _controls_text: String = _controls_label.text


func _ready() -> void:
	create_tween().tween_callback(_hint_label.hide).set_delay(HINT_TIME)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hud"):
		_help.visible = not _help.visible
		_hint_label.hide()


func bind_to_car(car: PlayerCarController) -> void:
	_settings = car.settings
	_settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	car.commands_applied.connect(_on_commands_applied)
	car.drift_updated.connect(_on_drift_updated)
	car.drift_chain_updated.connect(_on_drift_chain_updated)


func _on_settings_changed() -> void:
	_controls_label.text = _controls_text.format({
		drift_min_speed = roundi(_settings.drift_min_speed),
		spin_min_speed = roundi(_settings.spin_min_speed),
	})
	# The time tells that T worked, even if nothing else looks different.
	_version_label.text = "Version: %s  (read at %s)" % [_settings.version_name, Time.get_time_string_from_system()]


func _on_commands_applied(commands: CarCommands) -> void:
	_commands_label.text = "\n".join([
		"Throttle: %d%%" % roundi(commands.throttle * 100.0),
		"Brake: %d%%" % roundi(commands.brake * 100.0),
		"Steering: %s" % _format_steer(commands.steer),
		"Handbrake: %s" % ("YES" if commands.handbrake else "no"),
	])


func _on_drift_updated(is_drifting: bool, slip_angle: float, duration: float) -> void:
	if is_drifting:
		_drift_label.text = "DRIFT %d°  %.1f s" % [roundi(absf(rad_to_deg(slip_angle))), duration]
	else:
		_drift_label.text = "Last drift: %.1f s" % duration


func _on_drift_chain_updated(drifts: int, _level_progress: float, _redrift_left: float) -> void:
	_chain_label.text = "Chain: %d" % drifts


func _format_steer(steer: float) -> String:
	if is_zero_approx(steer):
		return "center"
	var side := "left" if steer > 0.0 else "right"
	return "%s %d%%" % [side, roundi(absf(steer) * 100.0)]
