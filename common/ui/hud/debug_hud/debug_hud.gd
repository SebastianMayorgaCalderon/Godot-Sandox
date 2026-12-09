extends CarHud
## Minimal HUD for prototyping: speed in km/h in the top-left corner.

const MS_TO_KMH := 3.6

@onready var _speed_label: Label = %SpeedLabel


func _on_speed_changed(speed_mps: float) -> void:
	_speed_label.text = "%d km/h" % roundi(absf(speed_mps) * MS_TO_KMH)
