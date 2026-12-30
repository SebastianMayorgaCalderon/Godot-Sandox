extends CarHud
## HUD for prototyping: speed, the commands the car receives, the
## drift and the controls.

const MS_TO_KMH := 3.6

@onready var _speed_label: Label = %SpeedLabel
@onready var _commands_label: Label = %CommandsLabel
@onready var _drift_label: Label = %DriftLabel


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = "%d km/h" % roundi(absf(speed_mps) * MS_TO_KMH)


func _on_commands_applied(commands: CarCommands) -> void:
	_commands_label.text = "\n".join([
		"Acelerador: %d%%" % roundi(commands.throttle * 100.0),
		"Freno: %d%%" % roundi(commands.brake * 100.0),
		"Giro: %s" % _format_steer(commands.steer),
		"Botón de drift: %s" % _format_button(commands.drift),
		"Freno de mano: %s" % _format_button(commands.handbrake),
	])


func _on_drift_updated(is_drifting: bool, slip_angle: float, duration: float) -> void:
	if is_drifting:
		var side := "izquierda" if slip_angle > 0.0 else "derecha"
		_drift_label.text = "DERRAPE %s %d°  %.1f s" % [side, roundi(absf(rad_to_deg(slip_angle))), duration]
	else:
		_drift_label.text = "Último derrape: %.1f s" % duration


func _format_steer(steer: float) -> String:
	if is_zero_approx(steer):
		return "centro"
	var side := "izquierda" if steer > 0.0 else "derecha"
	return "%s %d%%" % [side, roundi(absf(steer) * 100.0)]


func _format_button(is_pressed: bool) -> String:
	return "SÍ" if is_pressed else "no"
