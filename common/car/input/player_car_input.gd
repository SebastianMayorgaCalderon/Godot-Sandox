class_name PlayerCarInput
extends CarInput
## Drives a car with the player's keyboard or gamepad.


func get_commands() -> CarCommands:
	var commands := CarCommands.new()
	commands.throttle = Input.get_action_strength("accelerate")
	commands.brake = Input.get_action_strength("brake")
	commands.steer = Input.get_axis("steer_right", "steer_left")
	commands.drift = Input.is_action_pressed("drift")
	commands.handbrake = Input.is_action_pressed("handbrake")
	return commands
