extends HudLayer
## The car itself: its speed, how much of it came from drifting, and its engine.

const MS_TO_KMH := 3.6

var _car: PlayerCarController

@onready var _speed_label: Label = %SpeedLabel
@onready var _gained_speed_label: Label = %GainedSpeedLabel
@onready var _rev_gauge: RevGauge = %RevGauge


func bind_to_car(car: PlayerCarController) -> void:
	_car = car
	car.speed_changed.connect(_on_speed_changed)
	car.drift_speed_updated.connect(_on_drift_speed_updated)


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = str(roundi(absf(speed_mps) * MS_TO_KMH))
	_rev_gauge.revs = _car.get_revs()


func _on_drift_speed_updated(gained_speed: float) -> void:
	var kmh := roundi(gained_speed * MS_TO_KMH)
	_gained_speed_label.text = "Drift +%d" % kmh if kmh > 0 else ""
