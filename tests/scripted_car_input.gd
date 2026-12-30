extends CarInput
## Test driver: the car follows whatever [member commands] says.

var commands := CarCommands.new()


func get_commands() -> CarCommands:
	return commands
