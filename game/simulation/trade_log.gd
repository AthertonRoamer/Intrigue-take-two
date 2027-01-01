class_name TradeLog

##How much merchants have sold between which towns, and how often they went there.

var last_season : Dictionary = {} #Vector3i(from town, to town, good) -> {units, coins, profit}
var whole_game : Dictionary = {} #the same
var trips : Dictionary = {} #Vector3i(from market, to market, lord) -> times his merchants set out last season, with or without a cargo


func start_season() -> void:
	last_season = {}
	trips = {}


##lord: whose town the merchant lives in.
func add_trip(from : int, to : int, lord : int) -> void:
	var way : Vector3i = Vector3i(from, to, lord)
	trips[way] = trips.get(way, 0) + 1


##coins: what the buyers paid. profit: what the merchant kept of it after the tariff and what the goods had cost, cart wear not counted.
func add(from : int, to : int, good : int, units : float, coins : float, profit : float) -> void:
	for sales : Dictionary in [last_season, whole_game]:
		var route : Dictionary = sales.get_or_add(Vector3i(from, to, good), {"units": 0.0, "coins": 0.0, "profit": 0.0})
		route.units += units
		route.coins += coins
		route.profit += profit
