class_name Goods

##What is traded, and the jobs that make it.

enum {GRAIN, IRON, GEAR}

const ALL : Array[int] = [GRAIN, IRON, GEAR]
const NAMES : Array[String] = ["grain", "iron", "war gear"]


##An amount of 0 for every good.
static func none() -> Array[float]:
	var amounts : Array[float] = []
	amounts.resize(ALL.size())
	amounts.fill(0.0)
	return amounts
