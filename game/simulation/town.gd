class_name Town

##A city or village, with its own market.

var id : int
var name : String
var region : int
var is_city : bool
var price : Array[float] = [0.0, 0.0] #by good
var traded : Array[float] = [0.0, 0.0] #by good: units sold at the last market
var produced : Array[float] = [0.0, 0.0] #by good: what its people made last season, wherever they worked
var consumed : Array[float] = [0.0, 0.0] #the same for what they ate, or made into equipment
var produced_in_all : Array[float] = [0.0, 0.0] #since the game began
var consumed_in_all : Array[float] = [0.0, 0.0]


func start_season() -> void:
	produced.fill(0.0)
	consumed.fill(0.0)


func count_produced(good : int, units : float) -> void:
	produced[good] += units
	produced_in_all[good] += units


func count_consumed(good : int, units : float) -> void:
	consumed[good] += units
	consumed_in_all[good] += units
