class_name TradeLog

##How much merchants have sold between which towns.

var last_season : Dictionary = {} #Vector3i(from town, to town, good) -> {units, coins, profit}
var whole_game : Dictionary = {} #the same


func start_season() -> void:
	last_season = {}


##coins: what the buyers paid. profit: what the merchant kept of it after the tariff and what the goods had cost, cart wear not counted.
func add(from : int, to : int, good : int, units : float, coins : float, profit : float) -> void:
	for sales : Dictionary in [last_season, whole_game]:
		var route : Dictionary = sales.get_or_add(Vector3i(from, to, good), {"units": 0.0, "coins": 0.0, "profit": 0.0})
		route.units += units
		route.coins += coins
		route.profit += profit
