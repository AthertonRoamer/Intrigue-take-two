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
			var value : float = _value(from, to, good, origin)
			if value > best.value:
				best = {"to": to.id, "value": value}
		_sales[key] = best
	return _sales[key]


##Where to take a cargo that cost this much for a unit: the town that makes the most of the time it takes to get there, or if there is nothing to
##gain, the one that pays best.
func best_way(from : Town, good : int, origin : int, unit_cost : float) -> int:
	var best : int = best_sale(from, good, origin).to
	var best_gain : float = 0.0
	for to in _world.towns:
		if to != from:
			var gain : float = (_value(from, to, good, origin) - unit_cost) / _world.rounds_between(from, to)
			if gain > best_gain:
				best = to.id
				best_gain = gain
	return best


##The best thing to buy in a town and sell elsewhere: {good, from, to, value, margin, rounds}, with the margin and value of one unit. That is the one
##that makes most in the time it takes.
func best_deal(from : Town) -> Dictionary:
	if not _deals.has(from.id):
		var best : Dictionary = {}
		for good in Goods.ALL:
			for to in _world.towns:
				if to == from:
					continue
				var value : float = maxf(_value(from, to, good, _world.lord_of(from).id), 0.0)
				var deal : Dictionary = {"good": good, "from": from.id, "to": to.id, "value": value, "margin": value - _prices[from.id][good],
						"rounds": _world.rounds_between(from, to)}
				if from.offered[good] <= Market.DUST: #(there is nothing to buy)
					deal.margin = minf(deal.margin, 0.0)
				if best.is_empty() or _pace(deal) > _pace(best):
					best = deal
		_deals[from.id] = best
	return _deals[from.id]


static func _pace(deal : Dictionary) -> float:
	return deal.margin / deal.rounds


##What a unit is worth in another town, after tariff and cart wear.
func _value(from : Town, to : Town, good : int, origin : int) -> float:
	return _prices[to.id][good] * (1.0 - tariff(to, good, origin)) - wear(from, to) / _world.settings.cart_load


##The best deal somebody living in a town could make, taking goods out or bringing them in.
func local_deal(home : Town) -> Dictionary:
	if not _local_deals.has(home.id):
		var best : Dictionary = best_deal(home)
		for from in _world.towns:
			var deal : Dictionary = best_deal(from)
			if from != home and deal.to == home.id and _pace(deal) > _pace(best):
				best = deal
		_local_deals[home.id] = best
	return _local_deals[home.id]


##Keeps count while people choose jobs: change is 1 for a new merchant, -1 for one who gives up.
func count_merchant(home : Town, change : int) -> void:
	var key : Vector2i = _deal_key(local_deal(home))
	_merchants[key] = _merchants.get(key, 0) + change


##Coins a merchant living in a town should earn in a season, with this many coins to buy cargo. Every trip is counted with an empty one back.
func season_profit(home : Town, load_size : float, coins : float, is_merchant : bool) -> float:
	var deal : Dictionary = local_deal(home)
	var trips : float = float(_world.settings.market_rounds) / (deal.rounds * 2)
	var affordable : float = coins / maxf(_prices[deal.from][deal.good], Market.DUST)
	return deal.margin * minf(minf(load_size, affordable) * trips, _market_share(deal, load_size, is_merchant) * minf(trips, 1.0))


##What the cargo for one trip costs, for somebody who has the coins.
func cargo_cost(home : Town, load_size : float) -> float:
	var deal : Dictionary = local_deal(home)
	return _prices[deal.from][deal.good] * minf(load_size, _market_share(deal, load_size, true)) if deal.margin > 0.0 else 0.0


##Units a season for each of the merchants after the same deal. There is only so much for sale, and the buyers at the other end only take so much.
func _market_share(deal : Dictionary, load_size : float, is_merchant : bool) -> float:
	var sharing : int = _merchants.get(_deal_key(deal), 0) + int(not is_merchant)
	var demand : float = maxf(_sold[deal.to][deal.good] * _world.settings.import_share, load_size) #(there is always room for one)
	return minf(demand, _world.towns[deal.from].offered[deal.good]) / sharing


func _deal_key(deal : Dictionary) -> Vector2i:
	return Vector2i(deal.to, deal.good)


##Where to go with an empty cart: the town whose best deal pays most for the time it takes, getting there included, or nowhere if none pays.
func best_start(from : Town, load_size : float) -> int:
	var best : int = from.id
	var best_profit : float = 0.0
	for town in _world.towns:
		var deal : Dictionary = best_deal(town)
		var profit : float = (deal.margin * load_size - wear(from, town)) / (_world.rounds_between(from, town) + deal.rounds)
		if profit > best_profit:
			best = town.id
			best_profit = profit
	return best


##Coins of cart used up on a trip.
func wear(from : Town, to : Town) -> float:
	var settings : GameSettings = _world.settings
	return _world.cart_wear(from, to) * settings.cart_iron * _prices[from.id][Goods.IRON] / settings.cart_regions


func tariff(to : Town, good : int, origin : int) -> float:
	var lord : Lord = _world.lord_of(to)
	return 0.0 if lord.id == origin else lord.tariff[good]
