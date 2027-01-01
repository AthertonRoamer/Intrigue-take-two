class_name Routes

##What merchants can expect to earn between towns, going by the prices everywhere at the moment it is made: the latest ones for a trip, or the usual
##ones for choosing a job, because a gap between two prices rarely lasts. Camps count as towns here, except that nobody lives in one.

var _world : World
var _prices : Array[PackedFloat64Array] = [] #by town, then by good
var _sold : Array[PackedFloat64Array] = [] #the same for the units sold
var _takes : PackedFloat64Array = PackedFloat64Array() #by town: units it takes at most. Only few people eat in a camp
var _kept : Array[Array] = [] #by lord and good: what goods from his land bring in each town after its tariff
var _rounds : Array[PackedInt32Array] = [] #by town, then by destination: markets until somebody arrives
var _wears : Array[PackedFloat64Array] = [] #the same for the coins of cart used up
var _merchants : Dictionary = {} #destination and main good of a local deal -> how many merchants live where that is the best one
var _local_deals : Array[Deal] = [] #by town: the best deal for its people, or null until somebody asks
var _deals : Array[Deal] = [] #by town: the best deal, or null until somebody asks
var _is_closed : PackedByteArray = PackedByteArray() #by town: whether its lord and that of these merchants ban trade. Empty if that goes for none
var _by_lord : Dictionary = {} #lord -> the routes open to merchants from his land, if a ban closes some
var _starts : Dictionary = {} #town -> what it takes to start the best deal of each other one
var _sales : Dictionary = {} #town, good and origin -> what the best sale brings


##A trip with goods from one town to another. Lists are by good, for one unit.
class Deal:
	var from : int
	var to : int
	var rounds : int
	var profit : float = 0.0 #of a full cart
	var main : int = Agent.NOWHERE #the good that earns most of it
	var value : PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0]) #what it brings there
	var margin : PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0]) #what is earned on it
	var price : PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0]) #what it costs here
	var most : PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0]) #units there are to haul, for everybody together
	var by_space : Array = [] #the goods worth taking, those that earn most for their space first
	var by_price : Array = [] #the same, those that earn most for their price first

	func pace() -> float:
		return profit / rounds


func _init(world : World, by_usual_prices : bool = false, open_to_all : Routes = null, closed : PackedByteArray = PackedByteArray()) -> void:
	_world = world
	if open_to_all != null:
		_leave_out(closed, open_to_all)
		return
	var merchants : PackedInt32Array = PackedInt32Array() #by home
	merchants.resize(world.towns.size())
	for agent in world.agents:
		if agent.job == Jobs.MERCHANT:
			merchants[agent.town] += 1
	for town in world.markets:
		_prices.append(PackedFloat64Array(town.usual_price if by_usual_prices else town.price))
		_sold.append(PackedFloat64Array(town.traded))
		_takes.append(town.wanted[Goods.GRAIN] + town.traded[Goods.GRAIN] * world.settings.import_share if town.is_camp else INF)
	for from in world.markets:
		_add_ways(from)
	for lord in world.lords:
		_kept.append(Goods.ALL.map(func(good : int) -> PackedFloat64Array: return _kept_everywhere(good, lord.id)))
	_local_deals.resize(world.towns.size())
	_deals.resize(world.markets.size())
	for lord in world.lords:
		_close_land(lord)
	for town in world.towns:
		count_merchant(town, merchants[town.id])


##What is left for merchants from a lord's land where a ban keeps them out of another's. Nothing is worth anything there.
func _close_land(lord : Lord) -> void:
	var is_closed : PackedByteArray = PackedByteArray(_world.markets.map(func(town : Town) -> int: return int(_world.is_trade_banned(lord.id, _world.region_lord[town.region]))))
	if is_closed.has(1):
		_by_lord[lord.id] = Routes.new(_world, false, self, is_closed)


##Makes these the same routes as those open to all, without the closed towns.
func _leave_out(closed : PackedByteArray, open_to_all : Routes) -> void:
	_is_closed = closed
	_prices = open_to_all._prices
	_sold = open_to_all._sold
	_takes = open_to_all._takes
	_rounds = open_to_all._rounds
	_wears = open_to_all._wears
	_deals.resize(_world.markets.size())
	for by_good : Array in open_to_all._kept:
		_kept.append(by_good.map(func(kept : PackedFloat64Array) -> PackedFloat64Array:
			var open : PackedFloat64Array = kept.duplicate()
			for town in open.size():
				if closed[town] == 1:
					open[town] = 0.0
			return open))


func _add_ways(from : Town) -> void:
	var settings : GameSettings = _world.settings
	var wear : float = settings.cart_iron * _prices[from.id][Goods.IRON] / settings.cart_regions
	var rounds : PackedInt32Array = PackedInt32Array()
	var wears : PackedFloat64Array = PackedFloat64Array()
	for to in _world.markets:
		rounds.append(_world.rounds_between(from, to))
		wears.append(_world.cart_wear(from, to) * wear)
	_rounds.append(rounds)
	_wears.append(wears)


func _kept_everywhere(good : int, origin : int) -> PackedFloat64Array:
	var kept : PackedFloat64Array = PackedFloat64Array()
	for town in _world.markets:
		kept.append(_prices[town.id][good] * (1.0 - tariff(town, good, origin)))
	return kept


##The routes open to merchants who live in a town.
func for_people_of(home : Town) -> Routes:
	return _by_lord.get(_world.region_lord[home.region], self)


##What a unit of a good brings at the best other town, after tariff and cart wear.
func best_sale(from : Town, good : int, origin : int) -> float:
	var key : Vector3i = Vector3i(from.id, good, origin)
	if not _sales.has(key):
		var best : float = 0.0
		for to in _world.markets:
			if to != from:
				best = maxf(best, _value(from.id, to.id, good, origin))
		_sales[key] = best
	return _sales[key]


##Where to take a cargo: {to, pace}. That is the town that makes the most of the time it takes to get there, or if there is nothing to gain, the one
##that pays best. The pace is the gain for each market held until then.
func best_way(from : Town, cargo : Agent.Cargo) -> Dictionary:
	var cost : float = 0.0
	var paid : PackedFloat64Array = PackedFloat64Array() #by town
	paid.resize(_world.markets.size())
	var wears : PackedFloat64Array = _wears[from.id]
	var cart_load : float = _world.settings.cart_load
	for good in Goods.ALL:
		if cargo.holds(good):
			var amount : float = cargo.amount[good]
			cost += cargo.unit_cost[good] * amount
			var kept : PackedFloat64Array = _kept[_world.lord_of(_world.markets[cargo.origin[good]]).id][good]
			for to in paid.size():
				paid[to] += maxf(kept[to] - wears[to] / cart_load, 0.0) * minf(amount, _takes[to])
	var best : int = from.id
	var best_pace : float = 0.0
	var best_paid : float = 0.0
	var rounds : PackedInt32Array = _rounds[from.id]
	for to in paid.size():
		var pace : float = maxf(paid[to] - cost, 0.0) / rounds[to]
		if (pace > best_pace or best_pace == 0.0 and paid[to] > best_paid) and to != from.id:
			best = to
			best_pace = pace
			best_paid = paid[to]
	return {"to": best, "pace": best_pace}


##The best trip to make with goods from a town. It makes most in the time it takes.
func best_deal(from : Town) -> Deal:
	if _deals[from.id] == null:
		_deals[from.id] = _find_deal(from) if not is_closed(from) else _no_deal(from)
	return _deals[from.id]


func is_closed(town : Town) -> bool:
	return not _is_closed.is_empty() and _is_closed[town.id] == 1


func _no_deal(from : Town) -> Deal:
	var deal : Deal = Deal.new()
	deal.from = from.id
	deal.to = from.id
	deal.rounds = 1
	return deal


func _find_deal(from : Town) -> Deal:
	var for_sale : Array = Goods.ALL.filter(func(good : int) -> bool: return from.offered[good] > Market.DUST)
	var best : Deal = null
	for to in _world.markets:
		if to != from and (best == null or _could_beat(best, from, to, for_sale)):
			var deal : Deal = _deal_between(from, to)
			if best == null or deal.pace() > best.pace():
				best = deal
	return best


##Whether a cart full of what earns most would make a better trip. Most towns are ruled out by that.
func _could_beat(best : Deal, from : Town, to : Town, for_sale : Array) -> bool:
	var most : float = 0.0
	for good : int in for_sale:
		most = maxf(most, _kept[_world.region_lord[from.region]][good][to.id] - _prices[from.id][good])
	return most * _world.settings.cart_load / _rounds[from.id][to.id] > best.pace()


func _deal_between(from : Town, to : Town) -> Deal:
	var deal : Deal = Deal.new()
	deal.from = from.id
	deal.to = to.id
	deal.rounds = _rounds[from.id][to.id]
	var origin : int = _world.region_lord[from.region]
	for good in Goods.ALL:
		deal.price[good] = maxf(_prices[from.id][good], Market.DUST)
		deal.most[good] = minf(maxf(_sold[to.id][good] * _world.settings.import_share, _world.settings.cart_load), minf(from.offered[good], _takes[to.id])) #(there is always room for one cart in a town)
		deal.value[good] = maxf(_value(from.id, to.id, good, origin), 0.0)
		if from.offered[good] > Market.DUST and (to.traded[good] > Market.DUST or to.wanted[good] > Market.DUST): #(otherwise nobody sells it, or nobody buys it)
			deal.margin[good] = maxf(deal.value[good] - _prices[from.id][good], 0.0)
	_work_out_profit(deal)
	return deal


func _work_out_profit(deal : Deal) -> void:
	deal.by_space = Goods.ALL.filter(func(good : int) -> bool: return deal.margin[good] > 0.0)
	if deal.by_space.size() > 1:
		deal.by_space.sort_custom(func(a : int, b : int) -> bool: return deal.margin[a] > deal.margin[b])
		deal.by_price = deal.by_space.duplicate()
		deal.by_price.sort_custom(func(a : int, b : int) -> bool: return deal.margin[a] * deal.price[b] > deal.margin[b] * deal.price[a])
	var load : Array[float] = best_load(deal, _world.settings.cart_load, INF, 1)
	var most : float = 0.0
	for good : int in deal.by_space:
		var profit : float = deal.margin[good] * load[good]
		deal.profit += profit
		if profit > most:
			most = profit
			deal.main = good


##Units of each good to take on a trip, with so much room and so many coins. There is only so much for sale, and the buyers at the other end only take
##so much, which the merchants on that trip share. What earns most for its space goes first, or if coins are short, what earns most for its price if that
##is better. Goods before the first one are left out.
func best_load(deal : Deal, room : float, coins : float, sharing : float, first : int = 0) -> Array[float]:
	var load : Array[float] = _fill(deal.by_space, deal, room, coins, sharing, first)
	if deal.by_price.is_empty() or _cost(load, deal) < coins - Market.DUST:
		return load
	var cheaper : Array[float] = _fill(deal.by_price, deal, room, coins, sharing, first)
	return cheaper if _profit(cheaper, deal) > _profit(load, deal) else load


##What the best load would earn.
func _best_profit(deal : Deal, room : float, coins : float, sharing : float) -> float:
	var profit : float = _profit_of_filling(deal.by_space, deal, room, coins, sharing)
	return profit if deal.by_price.is_empty() else maxf(profit, _profit_of_filling(deal.by_price, deal, room, coins, sharing))


func _profit_of_filling(goods : Array, deal : Deal, room : float, coins : float, sharing : float) -> float:
	var profit : float = 0.0
	for good : int in goods:
		var units : float = minf(minf(room, coins / deal.price[good]), deal.most[good] / sharing)
		room -= units
		coins -= units * deal.price[good]
		profit += units * deal.margin[good]
	return profit


func _fill(goods : Array, deal : Deal, room : float, coins : float, sharing : float, first : int) -> Array[float]:
	var load : Array[float] = Goods.none()
	for good : int in goods:
		if good >= first:
			load[good] = minf(minf(room, coins / deal.price[good]), deal.most[good] / sharing)
			room -= load[good]
			coins = maxf(coins - load[good] * deal.price[good], 0.0)
	return load


static func _cost(load : Array[float], deal : Deal) -> float:
	var cost : float = 0.0
	for good : int in Goods.ALL:
		cost += load[good] * deal.price[good]
	return cost


static func _profit(load : Array[float], deal : Deal) -> float:
	var profit : float = 0.0
	for good : int in Goods.ALL:
		profit += load[good] * deal.margin[good]
	return profit


##What a unit is worth in another town, after tariff and cart wear.
func _value(from : int, to : int, good : int, origin : int) -> float:
	return _kept[origin][good][to] - _wears[from][to] / _world.settings.cart_load


##The best deal somebody living in a town could make, taking goods out or bringing them in.
func local_deal(home : Town) -> Deal:
	if _local_deals[home.id] == null:
		var routes : Routes = for_people_of(home)
		var best : Deal = routes.best_deal(home)
		for from in _world.towns:
			var deal : Deal = routes.best_deal(from)
			if from != home and deal.to == home.id and deal.pace() > best.pace():
				best = deal
		_local_deals[home.id] = best
	return _local_deals[home.id]


##Keeps count while people choose jobs: change is 1 for a new merchant, -1 for one who gives up.
func count_merchant(home : Town, change : int) -> void:
	if change != 0:
		var key : Vector2i = _deal_key(local_deal(home))
		_merchants[key] = _merchants.get(key, 0) + change


##Coins a merchant living in a town should earn in a season, with this many coins to buy cargo. Every trip is counted with an empty one back.
func season_profit(home : Town, load_size : float, coins : float, is_merchant : bool) -> float:
	var deal : Deal = local_deal(home)
	if deal.profit <= 0.0:
		return 0.0
	var trips : float = float(_world.settings.market_rounds) / (deal.rounds * 2)
	return trips * _best_profit(deal, load_size, coins, _sharing(deal, is_merchant) * maxf(trips, 1.0)) #(all trips of a season share what there is)


##The most any merchant living there could earn in a season: with a master's cart, coins enough, and nobody else after the same goods.
func most_season_profit(home : Town) -> float:
	var deal : Deal = local_deal(home)
	return deal.profit * _world.settings.market_rounds / (deal.rounds * 2)


##What the cargo for one trip costs, for somebody who has the coins.
func cargo_cost(home : Town, load_size : float) -> float:
	var deal : Deal = local_deal(home)
	return _cost(best_load(deal, load_size, INF, _sharing(deal, true)), deal)


##Merchants after the same deal, once this one is too.
func _sharing(deal : Deal, is_merchant : bool) -> int:
	return maxi(_merchants.get(_deal_key(deal), 0) + int(not is_merchant), 1)


func _deal_key(deal : Deal) -> Vector2i:
	return Vector2i(deal.to, deal.main)


##The best deals of all towns for somebody who has to get there first: lists by town.
class Starts:
	var profits : PackedFloat64Array = PackedFloat64Array() #of a full cart
	var rounds : PackedInt32Array = PackedInt32Array() #the way there included


func _starts_from(from : Town) -> Starts:
	if not _starts.has(from.id):
		var starts : Starts = Starts.new()
		for town in _world.markets:
			var deal : Deal = best_deal(town)
			starts.profits.append(deal.profit)
			starts.rounds.append(_rounds[from.id][town.id] + deal.rounds)
		_starts[from.id] = starts
	return _starts[from.id]


##Where to go with room for more: {to, pace}. That is the town whose best deal pays most for the time it takes, getting there included, or where he is
##if none pays.
func best_start(from : Town, room : float, may_stay : bool) -> Dictionary:
	var starts : Starts = _starts_from(from)
	var wears : PackedFloat64Array = _wears[from.id]
	var share : float = room / _world.settings.cart_load
	var best : int = from.id
	var best_pace : float = 0.0
	for town in starts.profits.size():
		var pace : float = (starts.profits[town] * share - wears[town]) / starts.rounds[town]
		if pace > best_pace and (may_stay or town != from.id):
			best = town
			best_pace = pace
	return {"to": best, "pace": best_pace}


##The share of a sale that goes to the lord there. Where trade is banned that is all of it, so nobody offers anything.
func tariff(to : Town, good : int, origin : int) -> float:
	var lord : Lord = _world.lord_of(to)
	if lord.id == origin:
		return 0.0
	return 1.0 if _world.is_trade_banned(lord.id, origin) else lord.tariff[good]
