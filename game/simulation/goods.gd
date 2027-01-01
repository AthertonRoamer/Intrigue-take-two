class_name Goods

##What is traded, and the jobs that make it. Plows and picks count by the life left in them: a half worn plow is half a plow.

enum {GRAIN, IRON, GEAR, PLOW, PICK, HORSE}

const ALL : Array[int] = [GRAIN, IRON, GEAR, PLOW, PICK, HORSE]
const FOR_LORDS : Array[int] = [GRAIN, IRON, GEAR, HORSE] #what lords buy, sell and put tariffs on
const FORGED : Array[int] = [GEAR, PLOW, PICK] #what smiths make
const NAMES : Array[String] = ["grain", "iron", "war gear", "plows", "picks", "horses"]


##An amount of 0 for every good.
static func none() -> Array[float]:
	var amounts : Array[float] = []
	amounts.resize(ALL.size())
	amounts.fill(0.0)
	return amounts


##Iron that goes into one, for what smiths make.
static func iron_in(good : int, settings : GameSettings) -> float:
	return settings.gear_iron if good == GEAR else settings.tool_iron
