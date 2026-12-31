class_name CarHud
extends CanvasLayer
## Base class ("interface") for every car HUD scene.
##
## Any scene used as a car's [member PlayerCarController.hud_scene] must have
## a root node whose script extends this class. To make a new HUD:
##   1. Create a scene with a CanvasLayer root.
##   2. Give it a script that [code]extends CarHud[/code].
##   3. Override the [code]_on_*[/code] hooks you care about.
##
## The HUD only listens to the car's signals; the car never calls into
## a specific HUD, so HUD versions can be swapped freely.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hud"):
		visible = not visible


## Called once by the car right after the HUD is added to the tree.
func bind_to_car(car: PlayerCarController) -> void:
	car.speed_changed.connect(_on_speed_changed)
	car.commands_applied.connect(_on_commands_applied)
	car.drift_updated.connect(_on_drift_updated)
	car.drift_level_changed.connect(_on_drift_level_changed)
	car.drift_chain_updated.connect(_on_drift_chain_updated)
	car.drift_speed_updated.connect(_on_drift_speed_updated)
	car.spin_updated.connect(_on_spin_updated)
	car.settings.changed.connect(_on_settings_changed.bind(car.settings))
	_on_settings_changed(car.settings)
	if car.score:
		car.score.score_updated.connect(_on_score_updated)
		car.score.points_banked.connect(_on_points_banked)
		car.score.points_lost.connect(_on_points_lost)
		car.score.spin_points_earned.connect(_on_spin_points_earned)
		car.score.checkpoint_points_earned.connect(_on_checkpoint_points_earned)
	if car.progress:
		car.progress.progress_updated.connect(_on_progress_updated)
		car.progress.wrong_way_changed.connect(_on_wrong_way_changed)


## Override to display what depends on the settings. Called at the start and
## every time they are read again.
func _on_settings_changed(_settings: GameSettings) -> void:
	pass


## Override to display speed. [param speed_mps] is signed:
## positive = forward, negative = reverse.
func _on_speed_changed(_speed_mps: float) -> void:
	pass


## Override to display what the driver is asking the car to do.
## Called every physics frame.
func _on_commands_applied(_commands: CarCommands) -> void:
	pass


## Override to display the drift. Called every physics frame.
## [param slip_angle] is in radians, + = left. [param duration] is in seconds
## and keeps the last drift's value after it ends.
func _on_drift_updated(_is_drifting: bool, _slip_angle: float, _duration: float) -> void:
	pass


## Override to display the drift level. 0 = no level.
func _on_drift_level_changed(_level: int) -> void:
	pass


## Override to display the chain of drifts. Called every physics frame.
## [param level_progress] goes from 0 to 1 on the way to the next level.
## [param redrift_left] goes from 1 to 0 while the car isn't drifting.
func _on_drift_chain_updated(_drifts: int, _level_progress: float, _redrift_left: float) -> void:
	pass


## Override to display the speed gained by the chain, in m/s. Called every
## physics frame. Keeps the last chain's value after it ends.
func _on_drift_speed_updated(_gained_speed: float) -> void:
	pass


## Override to display how much the car has spun. Called every physics frame.
## [param half_turns] keeps the last spin's value after it ends.
func _on_spin_updated(_is_spinning: bool, _half_turns: int) -> void:
	pass


## Override to display the score. Called every physics frame.
## [param at_risk] is what the current drift has earned, still without multiplying.
func _on_score_updated(_at_risk: float, _multiplier: int, _total: int) -> void:
	pass


## Override to celebrate points that are now safe. [param earned] already
## includes the multiplier.
func _on_points_banked(_at_risk: float, _multiplier: int, _earned: int) -> void:
	pass


## Override to show that a crash took the points at risk.
func _on_points_lost(_at_risk: float) -> void:
	pass


## Override to show what the current spin has earned. Called on every half turn.
## [param points] is still without multiplying.
func _on_spin_points_earned(_points: float) -> void:
	pass


## Override to celebrate a checkpoint. With [param is_at_risk] the points joined
## the drift and will be multiplied. If not, they are already in the total.
func _on_checkpoint_points_earned(_points: float, _is_at_risk: bool) -> void:
	pass


## Override to display the lap and place on the track. Called every physics
## frame, only on tracks with a center line. [param lap_distance] is in meters.
func _on_progress_updated(_lap: int, _lap_distance: float, _side_distance: float) -> void:
	pass


## Override to warn that the car is going the wrong way.
func _on_wrong_way_changed(_is_wrong_way: bool) -> void:
	pass
