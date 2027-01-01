extends HudLayer
## The car itself: its speed and how much of it came from drifting.

const MS_TO_KMH := 3.6

@onready var _speed_label: Label = %SpeedLabel
@onready var _gained_speed_label: Label = %GainedSpeedLabel


func bind_to_car(car: PlayerCarController) -> void:
	car.speed_changed.connect(_on_speed_changed)
	car.drift_speed_updated.connect(_on_drift_speed_updated)


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = "%d km/h" % roundi(absf(speed_mps) * MS_TO_KMH)


func _on_drift_speed_updated(gained_speed: float) -> void:
	_gained_speed_label.text = "Gained drifting: +%d km/h" % roundi(gained_speed * MS_TO_KMH)
