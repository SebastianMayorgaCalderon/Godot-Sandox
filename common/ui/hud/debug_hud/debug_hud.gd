extends CarHud
## HUD for prototyping: speed, the commands the car receives, the
## drift, the speed it gains, the minimap and the controls.

const MS_TO_KMH := 3.6

var _shown_half_turns: int = 0

@onready var _speed_label: Label = %SpeedLabel
@onready var _commands_label: Label = %CommandsLabel
@onready var _drift_label: Label = %DriftLabel
@onready var _chain_label: Label = %ChainLabel
@onready var _drift_ring: DriftRing = %DriftRing
@onready var _gained_speed_label: Label = %GainedSpeedLabel
@onready var _spin_label: Label = %SpinLabel
@onready var _spin_hide_timer: Timer = %SpinHideTimer
@onready var _minimap: Minimap = %Minimap


func _ready() -> void:
	_spin_hide_timer.timeout.connect(_spin_label.hide)


func bind_to_car(car: PlayerCarController) -> void:
	super(car)
	_minimap.car = car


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


func _format_steer(steer: float) -> String:
	if is_zero_approx(steer):
		return "centro"
	var side := "izquierda" if steer > 0.0 else "derecha"
	return "%s %d%%" % [side, roundi(absf(steer) * 100.0)]


func _format_button(is_pressed: bool) -> String:
	return "SÍ" if is_pressed else "no"
