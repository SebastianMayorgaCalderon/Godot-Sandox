class_name RaceTime
## How times are written everywhere in the game.


## Like 01'45"592: minutes, seconds and thousandths.
static func format(seconds: float) -> String:
	var thousandths := floori(seconds * 1000.0)
	return "%02d'%02d\"%03d" % [thousandths / 60000, thousandths / 1000 % 60, thousandths % 1000]
