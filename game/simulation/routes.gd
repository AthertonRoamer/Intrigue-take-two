class_name Routes

##What merchants can expect to earn between towns, going by the prices everywhere at the moment it is made.

var _world : World
var _prices : Array = [] #by town, then by good
var _sold : Array = [] #the same for the units sold
var _merchants : Dictionary = {} #destination and good of a local deal -> how many merchants live where that is the best one
var _local_deals : Dictionary = {} #town -> the best deal for its people
var _sales : Dictionary = {} #town, good and origin -> the best sale
var _deals : Dictionary = {} #town -> the best deal


func _init(world : World) -> void:
	_world = world
	_sold = world.towns.map(func(town : Town) -> Array[float]: return town.traded.duplicate())
	_prices = world.towns.map(func(town : Town) -> Array[float]: return town.price.duplicate())
	for agent in world.agents:
		if agent.job == Jobs.MERCHANT:
			count_merchant(world.towns[agent.town], 1)


##The best place to take a good from a town: {to, value}, with the value of a unit there after tariff and cart wear.
func best_sale(from : Town, good : int, origin : int) -> Dictionary:
	var key : Vector3i = Vector3i(from.id, good, origin)
	if not _sales.has(key):
		var best : Dictionary = {"to": from.id, "value": 0.0}
		for to in _world.towns:
			if to == from:
				continue
			var value : float = _prices[to.id][good] * (1.0 - tariff(to, good, origin)) - wear(from, to) / _world.settings.cart_load
			if value > best.value:
				best = {"to": to.id, "value": value}
		_sales[key] = best
	return _sales[key]


##The best thing to buy in a town and sell elsewhere: {good, from, to, value, margin}, with the margin and value of one unit.
func best_deal(from : Town) -> Dictionary:
	if not _deals.has(from.id):
		var best : Dictionary = {}
		for good in Goods.ALL:
			var deal : Dictionary = best_sale(from, good, _world.lord_of(from).id).duplicate()
			deal.good = good
			deal.from = from.id
			deal.margin = deal.value - _prices[from.id][good]
			if best.is_empty() or deal.margin > best.margin:
				best = deal
		_deals[from.id] = best
	return _deals[from.id]


##The best deal somebody living in a town could make, taking goods out or bringing them in.
func local_deal(home : Town) -> Dictionary:
	if not _local_deals.has(home.id):
		var best : Dictionary = best_deal(home)
		for from in _world.towns:
			var deal : Dictionary = best_deal(from)
			if from != home and deal.to == home.id and deal.margin > best.margin:
				best = deal
		_local_deals[home.id] = best
	return _local_deals[home.id]


##Keeps count while people choose jobs: change is 1 for a new merchant, -1 for one who gives up.
func count_merchant(home : Town, change : int) -> void:
	var key : Vector2i = _deal_key(local_deal(home))
	_merchants[key] = _merchants.get(key, 0) + change


##Coins a merchant living in a town should earn on a trip, with this many coins to buy cargo.
func trip_profit(home : Town, load_size : float, coins : float, is_merchant : bool) -> float:
	return local_deal(home).margin * _trip_units(home, load_size, coins, is_merchant)


##What the cargo for such a trip costs, for somebody who has the coins.
func cargo_cost(home : Town, load_size : float) -> float:
	var deal : Dictionary = local_deal(home)
	return _prices[deal.from][deal.good] * _trip_units(home, load_size, INF, true) if deal.margin > 0.0 else 0.0


##There is only so much for sale, and the buyers at the other end only take so much. All merchants after the same deal share both.
func _trip_units(home : Town, load_size : float, coins : float, is_merchant : bool) -> float:
	var deal : Dictionary = local_deal(home)
	var sharing : int = _merchants.get(_deal_key(deal), 0) + int(not is_merchant)
	var demand : float = maxf(_sold[deal.to][deal.good] * _world.settings.import_share, load_size) #(there is always room for one)
	var supply : float = _world.towns[deal.from].offered[deal.good]
	var affordable : float = coins / maxf(_prices[deal.from][deal.good], Market.DUST)
	return minf(minf(load_size, affordable), minf(demand, supply) / sharing)


func _deal_key(deal : Dictionary) -> Vector2i:
	return Vector2i(deal.to, deal.good)


##Where to go with an empty cart: the town whose best deal pays most after getting there, or nowhere if none pays.
func best_start(from : Town, load_size : float) -> int:
	var best : int = from.id
	var best_profit : float = 0.0
	for town in _world.towns:
		var profit : float = best_deal(town).margin * load_size - wear(from, town)
		if profit > best_profit:
			best = town.id
			best_profit = profit
	return best


##Coins of cart used up on a trip.
func wear(from : Town, to : Town) -> float:
	var settings : GameSettings = _world.settings
	return _world.distance_between(from, to) * settings.cart_iron * _prices[from.id][Goods.IRON] / settings.cart_regions


func tariff(to : Town, good : int, origin : int) -> float:
	var lord : Lord = _world.lord_of(to)
	return 0.0 if lord.id == origin else lord.tariff[good]
