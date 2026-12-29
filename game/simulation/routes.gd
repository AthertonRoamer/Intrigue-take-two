class_name Routes

##What merchants can expect to earn between towns, going by the prices everywhere at the moment it is made.

var _world : World
var _prices : Array = [] #by town, then by good
var _sold : Array = [] #the same for the units sold
var _merchants : Dictionary = {} #destination and main good of a local deal -> how many merchants live where that is the best one
var _local_deals : Dictionary = {} #town -> the best deal for its people
var _sales : Dictionary = {} #town, good and origin -> what the best sale brings
var _deals : Dictionary = {} #town -> the best deal


func _init(world : World) -> void:
	_world = world
	_sold = world.towns.map(func(town : Town) -> Array[float]: return town.traded.duplicate())
	_prices = world.towns.map(func(town : Town) -> Array[float]: return town.price.duplicate())
	for agent in world.agents:
		if agent.job == Jobs.MERCHANT:
			count_merchant(world.towns[agent.town], 1)


##What a unit of a good brings at the best other town, after tariff and cart wear.
func best_sale(from : Town, good : int, origin : int) -> float:
	var key : Vector3i = Vector3i(from.id, good, origin)
	if not _sales.has(key):
		var best : float = 0.0
		for to in _world.towns:
			if to != from:
				best = maxf(best, _value(from, to, good, origin))
		_sales[key] = best
	return _sales[key]


##Where to take a cargo: {to, pace}. That is the town that makes the most of the time it takes to get there, or if there is nothing to gain, the one
##that pays best. The pace is the gain for each market held until then.
func best_way(from : Town, cargo : Agent.Cargo) -> Dictionary:
	var carried : Array = Goods.ALL.filter(cargo.holds)
	var best : Dictionary = {"to": from.id, "pace": 0.0}
	var best_paid : float = 0.0
	for to in _world.towns:
		if to == from:
			continue
		var paid : float = 0.0
		var cost : float = 0.0
		for good : int in carried:
			paid += maxf(_value(from, to, good, _world.lord_of(_world.towns[cargo.origin[good]]).id), 0.0) * cargo.amount[good]
			cost += cargo.unit_cost[good] * cargo.amount[good]
		var pace : float = maxf(paid - cost, 0.0) / _world.rounds_between(from, to)
		if pace > best.pace or best.pace == 0.0 and paid > best_paid:
			best = {"to": to.id, "pace": pace}
			best_paid = paid
	return best


##The best trip to make with goods from a town: {from, to, rounds, profit, main, value, margin}. The last two are by good, for one unit. The profit is
##that of a full cart, and the main good is what earns most of it. The best trip makes most in the time it takes.
func best_deal(from : Town) -> Dictionary:
	if not _deals.has(from.id):
		var best : Dictionary = {}
		for to in _world.towns:
			if to == from:
				continue
			var deal : Dictionary = _deal_between(from, to)
			if best.is_empty() or _pace(deal) > _pace(best):
				best = deal
		_deals[from.id] = best
	return _deals[from.id]


func _deal_between(from : Town, to : Town) -> Dictionary:
	var deal : Dictionary = {"from": from.id, "to": to.id, "rounds": _world.rounds_between(from, to), "profit": 0.0, "main": Agent.NOWHERE,
			"value": Goods.none(), "margin": Goods.none()}
	for good in Goods.ALL:
		deal.value[good] = maxf(_value(from, to, good, _world.lord_of(from).id), 0.0)
		if from.offered[good] > Market.DUST and (to.traded[good] > Market.DUST or to.wanted[good] > Market.DUST): #(otherwise nobody sells it, or nobody buys it)
			deal.margin[good] = maxf(deal.value[good] - _prices[from.id][good], 0.0)
	var load : Array[float] = best_load(deal, _world.settings.cart_load, INF, 1)
	var most : float = 0.0
	for good in Goods.ALL:
		var profit : float = deal.margin[good] * load[good]
		deal.profit += profit
		if profit > most:
			most = profit
			deal.main = good
	return deal


static func _pace(deal : Dictionary) -> float:
	return deal.profit / deal.rounds


##Units of each good to take on a trip, with so much room and so many coins. There is only so much for sale, and the buyers at the other end only take
##so much, which the merchants on that trip share. What earns most for its space goes first, or if coins are short, what earns most for its price if that
##is better. Goods before the first one are left out.
func best_load(deal : Dictionary, room : float, coins : float, sharing : float, first : int = 0) -> Array[float]:
	var by_space : Array = Goods.ALL.filter(func(good : int) -> bool: return good >= first and deal.margin[good] > 0.0)
	by_space.sort_custom(func(a : int, b : int) -> bool: return deal.margin[a] > deal.margin[b])
	var load : Array[float] = _fill(by_space, deal, room, coins, sharing)
	if by_space.size() < 2 or _cost(load, deal) < coins - Market.DUST:
		return load
	var by_price : Array = by_space.duplicate()
	by_price.sort_custom(func(a : int, b : int) -> bool: return deal.margin[a] * _prices[deal.from][b] > deal.margin[b] * _prices[deal.from][a])
	var cheaper : Array[float] = _fill(by_price, deal, room, coins, sharing)
	return cheaper if _profit(cheaper, deal) > _profit(load, deal) else load


func _fill(goods : Array, deal : Dictionary, room : float, coins : float, sharing : float) -> Array[float]:
	var load : Array[float] = Goods.none()
	for good : int in goods:
		var demand : float = maxf(_sold[deal.to][good] * _world.settings.import_share, _world.settings.cart_load) #(there is always room for one)
		var price : float = maxf(_prices[deal.from][good], Market.DUST)
		load[good] = minf(minf(room, coins / price), minf(demand, _world.towns[deal.from].offered[good]) / sharing)
		room -= load[good]
		coins = maxf(coins - load[good] * price, 0.0)
	return load


func _cost(load : Array[float], deal : Dictionary) -> float:
	var cost : float = 0.0
	for good in Goods.ALL:
		cost += load[good] * _prices[deal.from][good]
	return cost


static func _profit(load : Array[float], deal : Dictionary) -> float:
	var profit : float = 0.0
	for good in Goods.ALL:
		profit += load[good] * deal.margin[good]
	return profit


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
	return trips * _profit(best_load(deal, load_size, coins, _sharing(deal, is_merchant) * maxf(trips, 1.0)), deal) #(all trips of a season share what there is)


##What the cargo for one trip costs, for somebody who has the coins.
func cargo_cost(home : Town, load_size : float) -> float:
	var deal : Dictionary = local_deal(home)
	return _cost(best_load(deal, load_size, INF, _sharing(deal, true)), deal)


##Merchants after the same deal, once this one is too.
func _sharing(deal : Dictionary, is_merchant : bool) -> int:
	return maxi(_merchants.get(_deal_key(deal), 0) + int(not is_merchant), 1)


func _deal_key(deal : Dictionary) -> Vector2i:
	return Vector2i(deal.to, deal.main)


##Where to go with room for more: {to, pace}. That is the town whose best deal pays most for the time it takes, getting there included, or where he is
##if none pays.
func best_start(from : Town, room : float, may_stay : bool) -> Dictionary:
	var best : Dictionary = {"to": from.id, "pace": 0.0}
	for town in _world.towns:
		if town == from and not may_stay:
			continue
		var deal : Dictionary = best_deal(town)
		var pace : float = (deal.profit * room / _world.settings.cart_load - wear(from, town)) / (_world.rounds_between(from, town) + deal.rounds)
		if pace > best.pace:
			best = {"to": town.id, "pace": pace}
	return best


##Coins of cart used up on a trip.
func wear(from : Town, to : Town) -> float:
	var settings : GameSettings = _world.settings
	return _world.cart_wear(from, to) * settings.cart_iron * _prices[from.id][Goods.IRON] / settings.cart_regions


func tariff(to : Town, good : int, origin : int) -> float:
	var lord : Lord = _world.lord_of(to)
	return 0.0 if lord.id == origin else lord.tariff[good]
