extends HudLayer
## The car itself: its speed, how much of it came from drifting, its engine and its gear.

const MS_TO_KMH := 3.6
const POP := 1.35                 ## How much bigger the gear gets for a moment when it changes.
const POP_TIME := 0.18

var _car: PlayerCarController

@onready var _speed_label: Label = %SpeedLabel
@onready var _gained_speed_label: Label = %GainedSpeedLabel
@onready var _gear_label: Label = %GearLabel
@onready var _rev_gauge: RevGauge = %RevGauge


func bind_to_car(car: PlayerCarController) -> void:
	_car = car
	car.speed_changed.connect(_on_speed_changed)
	# Every frame, because the engine also revs without moving.
	car.commands_applied.connect(func(_commands: CarCommands) -> void: _rev_gauge.revs = car.get_revs())
	car.drift_speed_updated.connect(_on_drift_speed_updated)
	car.gear_changed.connect(_on_gear_changed)


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = str(roundi(absf(speed_mps) * MS_TO_KMH))
	_gear_label.text = "R" if speed_mps < -0.5 else str(_car.get_gear())


func _on_gear_changed(_gear: int, _last_gear: int) -> void:
	create_tween().tween_property(_gear_label, "scale", Vector2.ONE, POP_TIME).from(Vector2.ONE * POP)


func _on_drift_speed_updated(gained_speed: float) -> void:
	var kmh := roundi(gained_speed * MS_TO_KMH)
	_gained_speed_label.text = "Drift +%d" % kmh if kmh > 0 else ""
