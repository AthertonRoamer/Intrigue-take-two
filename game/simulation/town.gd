class_name Town

##A city or village, with its own market.

var id : int
var name : String
var region : int
var is_city : bool
var price : Array[float] = [0.0, 0.0] #by good
var traded : Array[float] = [0.0, 0.0] #by good: units sold at the markets of a whole season, up to the last one
var offered : Array[float] = [0.0, 0.0] #by good: units for sale there, sold or not
var produced : Array[float] = [0.0, 0.0] #by good: what its people made last season, wherever they worked
var consumed : Array[float] = [0.0, 0.0] #the same for what they ate, or made into equipment
var produced_in_all : Array[float] = [0.0, 0.0] #since the game began
var consumed_in_all : Array[float] = [0.0, 0.0]

var eaten_away : float = 0.0 #the part of the grain consumed last season that its people ate in other towns

var _sold : Array[Array] = [[], []] #by good: units sold at each of the last markets


func count_sold(good : int, units : float, rounds : int) -> void:
	_sold[good].append(units)
	if _sold[good].size() > rounds:
		_sold[good].pop_front()
	traded[good] = _sold[good].reduce(func(sum : float, sold : float) -> float: return sum + sold, 0.0)


func start_season() -> void:
	eaten_away = 0.0
	produced.fill(0.0)
	consumed.fill(0.0)


func count_produced(good : int, units : float) -> void:
	produced[good] += units
	produced_in_all[good] += units


func count_consumed(good : int, units : float) -> void:
	consumed[good] += units
	consumed_in_all[good] += units
