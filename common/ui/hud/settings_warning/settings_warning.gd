extends HudLayer
## Says which value of the settings file is impossible. It is not part of the
## help, because without it a car that doesn't move has no explanation.

var _settings: GameSettings

@onready var _problems_label: Label = %ProblemsLabel


func bind_to_car(car: PlayerCarController) -> void:
	_settings = car.settings
	_settings.changed.connect(_on_settings_changed)
	_on_settings_changed()


func _on_settings_changed() -> void:
	var problems := _settings.get_problems()
	_problems_label.visible = not problems.is_empty()
	_problems_label.text = "Check game_settings.tres:\n%s\n\nFix it, save and press T." % "\n".join(problems)
