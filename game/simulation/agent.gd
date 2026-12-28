class_name Agent

##One of the people.

const NOWHERE : int = -1

var id : int
var town : int
var job : int = Jobs.FARMER
var workplace : int = NOWHERE #a location point of the world
var coins : float
var stock : Array[float] = [0.0, 0.0] #by good
var skill : Array[float] = [0.0, 0.0] #by job, 0 to 1
var tool_life : Array[int] = [0, 0] #by job: seasons of work left in the equipment
var sentiment : float = 1.0
var income : float = 0.0 #coins earned at the last market
var hunger : float = 0.0 #share of the last meal that was missing


##How hard somebody works, or how much of their tax they pay: full when happy, down to the given share when not.
func willingness(when_unhappy : float) -> float:
	return lerpf(when_unhappy, 1.0, sentiment)
