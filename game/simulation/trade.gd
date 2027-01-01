class_name Trade

##What people, merchants and lords bid and ask at each market, in a town or a camp. Markets are held several times a season.


static func run(world : World, routes : Routes = Routes.new(world)) -> void:
	var traders : Array[Array] = [] #by good and town
	for good in Goods.ALL:
		traders.append(world.markets.map(func(_town : Town) -> Array: return []))
	for market in world.markets:
		market.soldiers = 0
	for agent in world.agents:
		world.markets[agent.place].soldiers += int(agent.job == Jobs.SOLDIER)
		if not agent.is_travelling():
			Merchants.unpack_meal(agent, world.settings)
			_go_to_markets(agent, traders, routes, world)
	for good in Goods.ALL: #grain first, so nobody spends their food money on equipment
		var results : Array[Dictionary] = []
		var markets : Array[Town] = world.markets if good == Goods.GRAIN else world.towns
		for town in markets:
			results.append(_hold_market(town, good, traders[good][town.id], routes, world))
		for town in markets: #only now, so nobody has heard today's prices from elsewhere
			town.price[good] = results[town.id].price
			town.count_sold(good, results[town.id].traded, world.settings.market_rounds)
			town.offered[good] = results[town.id].offered
			town.wanted[good] = results[town.id].wanted
	for market in world.markets:
		if market.is_camp and market.soldiers == 0:
			market.close()


##Everybody is there for grain, and in a camp for nothing else. In the other goods' markets only those who may buy or sell some, which saves most of the work.
static func _go_to_markets(agent : Agent, traders : Array[Array], routes : Routes, world : World) -> void:
	traders[Goods.GRAIN][agent.place].append(agent)
	if world.markets[agent.place].is_camp:
		return
	var stock : Array[float] = agent.stock
	var buys : int = Jobs.NONE #the good for their own work
	if agent.job == Jobs.SMITH:
		buys = Goods.IRON
	elif agent.tool_life[agent.job] == 0:
		buys = Jobs.TOOL_GOOD[agent.job]
	var hauls : bool = agent.job == Jobs.MERCHANT and (Merchants.can_haul(agent) or not agent.cargo.is_empty())
	var wants_horse : bool = Horses.wanted(agent, world) > Market.DUST
	if buys == Jobs.NONE and not hauls and stock[Goods.IRON] + stock[Goods.GEAR] + stock[Goods.PLOW] + stock[Goods.PICK] + stock[Goods.HORSE] <= Market.DUST and not wants_horse:
		return
	for good in range(Goods.GRAIN + 1, Goods.ALL.size()):
		if stock[good] > Market.DUST or good == buys or good == Goods.HORSE and wants_horse \
				or hauls and (agent.cargo.holds(good) or Merchants.is_buying(agent, good, routes.for_people_of(world.towns[agent.town]).best_deal(world.markets[agent.place]), world.settings)):
			traders[good][agent.place].append(agent)


static func _hold_market(town : Town, good : int, traders : Array, routes : Routes, world : World) -> Dictionary:
	var bids : Market.Book = Market.Book.new(true)
	var asks : Market.Book = Market.Book.new(false)
	var loading : Array[Agent] = [] #merchants who want it for their next trip
	var deals : Array[Routes.Deal] = [] #what that trip is
	var sharing : Dictionary = {} #deal -> how many of them are after it
	var wanted : Array[float] = [] #what they bid for besides that
	var buy : Callable = _buy.bind(good)
	var sell : Callable = _sell.bind(good)
	for agent : Agent in traders:
		var deal : Routes.Deal = routes.for_people_of(world.towns[agent.town]).best_deal(town) if agent.job == Jobs.MERCHANT else null
		var loads : bool = deal != null and Merchants.is_buying(agent, good, deal, world.settings)
		var units : float
		if good == Goods.GRAIN:
			units = _order_grain(agent, bids, asks, 0 if loads else world.settings.reserve_meals, world.settings, buy, sell) #(cargo comes before a store of meals)
		else:
			units = _order_for_work(agent, town, good, bids, asks, routes, world)
		if loads:
			loading.append(agent)
			deals.append(deal)
			sharing[deal] = sharing.get(deal, 0) + 1
			wanted.append(units)
		elif agent.job == Jobs.MERCHANT and agent.cargo.holds(good):
			Merchants.ask(agent, town, good, asks, routes, world)
	var lord : Lord = world.lord_of(town)
	if lord.city == town.id:
		town.ordered[good] = 0.0 if lord.trade_limit[good] <= 0.0 else clampf(lord.trade_amount[good], 0.0, lord.units_traded[good] + lord.coffers / lord.trade_limit[good])
		_order_for_lord(lord, good, world.markets_left, bids, asks)
	var own_bids : int = bids.size() #(the merchants' come last)
	var own_units : float = bids.units
	for i in loading.size():
		Merchants.bid(loading[i], town, good, wanted[i], bids, deals[i], sharing[deals[i]], routes, world)
	var result : Dictionary = Market.clear(bids, asks, town.price[good])
	result.offered = asks.units
	result.wanted = own_units - bids.bought_by_first(own_bids)
	return result


##People buy the meals they lack and offer the ones they have, each for what it is worth to them. The meal they are about to eat is worth all their
##money. Every further one is worth a part of it, less the bigger their store is. So prices follow how much money and grain there is around.
##The food of their horses is part of each meal. reserve is how many meals they want to keep in store. Returns the units bid for.
static func _order_grain(agent : Agent, bids : Market.Book, asks : Market.Book, reserve : int, settings : GameSettings, buy : Callable, sell : Callable) -> float:
	var size : float = settings.meal + Horses.feed(agent, settings)
	var held : float = agent.stock[Goods.GRAIN] / size
	var coins : float = agent.coins
	var wanted : float = 0.0
	for meal in maxi(ceili(held), reserve) + 1:
		var worth : float = coins * settings.food_share * pow(settings.patience, meal - settings.reserve_meals)
		var have : float = clampf(held - meal, 0.0, 1.0) * size
		var lack : float = size - have
		if have > Market.DUST and meal > 0:
			asks.add(worth, have, sell, agent)
		if lack > Market.DUST:
			wanted += lack
			var affordable : float = coins / wanted #so the purse covers this meal and all before it
			bids.add(affordable if meal == 0 else minf(worth, affordable), lack, buy, agent)
	return wanted


##Workers without equipment want it, or the iron to make it, for at most what it should earn them, and smiths want iron to work with. Everybody else
##sells what they have. Returns the units bid for.
static func _order_for_work(agent : Agent, town : Town, good : int, bids : Market.Book, asks : Market.Book, routes : Routes, world : World) -> float:
	if good == Goods.HORSE:
		return Horses.order(agent, town, bids, asks, routes, world)
	var settings : GameSettings = world.settings
	var for_tool : float = Work.tool_units(agent, world) if Jobs.TOOL_GOOD[agent.job] == good else 0.0
	var missing : float = for_tool - agent.stock[good]
	if missing > Market.DUST:
		_bid_for_tool(agent, town, good, missing, bids, routes, world)
		return missing
	if good == Goods.IRON and agent.job == Jobs.SMITH:
		missing = Smiths.bid_for_iron(agent, town, -missing, bids, world)
	if good in Goods.FORGED: #they undercut each other, but smiths want at least their iron back
		_offer(agent, good, -missing, 1.0, town.price[good] * settings.patience, Smiths.iron_cost(good, town.price, settings) if agent.job == Jobs.SMITH else 0.0, asks, settings)
	else:
		_offer(agent, good, -missing, settings.tool_iron, town.price[good], 0.0, asks, settings)
	return maxf(missing, 0.0)


##Whoever can't pay for a new plow or pick buys a worn one, so they bid for each season of its life apart. Iron is only of use if it is enough.
static func _bid_for_tool(agent : Agent, town : Town, good : int, missing : float, bids : Market.Book, routes : Routes, world : World) -> void:
	var pieces : int = ceili(missing * world.settings.tool_seasons) if Work.is_sold_ready(agent.job) else 1
	var money : float = equipment_money(agent, town, world.settings)
	var worth : float = equipment_gain(agent, routes, world) / Jobs.tool_units(agent.job, world.settings) if money > 0.0 else 0.0
	var worthwhile : int = mini(floori(money * pieces / maxf(missing * worth, Market.DUST)), pieces) if worth > 0.0 else 0 #they can pay what these are worth: all the same bid
	if worthwhile > 0:
		bids.add(worth, missing * worthwhile / pieces, _buy_equipment.bind(good), agent)
	for piece in range(worthwhile, pieces):
		var limit : float = maxf(minf(worth, money / (missing * (piece + 1) / pieces)), 0.0) #so the purse covers this piece and all before it
		if limit > 0.0 or piece == 0:
			bids.add(limit, missing / pieces, _buy_equipment.bind(good), agent)


##Offers what somebody doesn't need for a price, and each further batch for less, but never below the lowest price.
static func _offer(agent : Agent, good : int, spare : float, batch_size : float, price : float, lowest : float, asks : Market.Book, settings : GameSettings) -> void:
	var batch : int = 0
	while spare > Market.DUST:
		var amount : float = minf(spare, batch_size)
		asks.add(maxf(price * pow(settings.patience, batch), lowest), amount, _sell.bind(good), agent)
		spare -= amount
		batch += 1


##Coins that new equipment should earn its owner over its whole life.
static func equipment_gain(agent : Agent, routes : Routes, world : World) -> float:
	match agent.job:
		Jobs.MERCHANT:
			return Merchants.cart_gain(agent, routes, world)
		Jobs.SMITH:
			return Smiths.tool_gain(agent, world)
	return Work.tool_gain(agent, world) * world.towns[agent.town].price[Jobs.GOOD[agent.job]]


##Coins somebody would spend on equipment: their own that they don't need for a meal, and what they borrowed for it.
static func equipment_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	return maxf(agent.coins - meal_money(agent, town, settings), 0.0) + agent.borrowed()


##Borrowed coins go first.
static func pay_with_loan(agent : Agent, price : float) -> void:
	if agent.loan != null:
		var borrowed : float = minf(agent.loan.unspent, price)
		agent.loan.unspent -= borrowed
		price -= borrowed
	agent.coins = maxf(agent.coins - price, 0.0)


##What somebody lacks for new equipment last cost, in the lord's city or at home, or for a merchant anywhere. INF if none was for sale.
static func cost_of_new(agent : Agent, city : Town, world : World) -> float:
	var good : int = Jobs.TOOL_GOOD[agent.job]
	var missing : float = Jobs.tool_units(agent.job, world.settings) - agent.stock[good]
	var cost : float = INF
	var towns : Array[Town] = [city, world.towns[agent.town]]
	if agent.job == Jobs.MERCHANT:
		towns = world.towns
	for town in towns:
		if town.offered[good] >= missing:
			cost = minf(cost, missing * town.price[good])
	return cost


##What somebody keeps for the next meal when they buy equipment: its price. Only merchants don't save for one they couldn't have bought anyway,
##because a cart takes them to where there is food.
static func meal_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	var meal_price : float = town.price[Goods.GRAIN] * (settings.meal + Horses.feed(agent, settings))
	var can_have_meal : bool = town.traded[Goods.GRAIN] > Market.DUST and meal_price <= agent.coins
	return 0.0 if agent.job == Jobs.MERCHANT and not can_have_meal else meal_price


static func _buy(units : float, price : float, agent : Agent, good : int) -> void:
	agent.stock[good] += units
	agent.coins = maxf(agent.coins - units * price, 0.0) #(never below zero but for rounding)


static func _buy_equipment(units : float, price : float, agent : Agent, good : int) -> void:
	agent.stock[good] += units
	pay_with_loan(agent, units * price)


static func _sell(units : float, price : float, agent : Agent, good : int) -> void:
	agent.stock[good] = maxf(agent.stock[good] - units, 0.0)
	agent.coins += units * price
	agent.income += units * price


##This market's part of the lord's standing order, which is spread over the season, as far as his coffers or his stockpile go.
static func _order_for_lord(lord : Lord, good : int, markets_left : int, bids : Market.Book, asks : Market.Book) -> void:
	var limit : float = lord.trade_limit[good]
	var amount : float = (lord.trade_amount[good] - lord.units_traded[good]) / markets_left
	if amount > 0.0 and limit > 0.0:
		amount = minf(amount, lord.coffers / limit)
		if amount > Market.DUST:
			bids.add(limit, amount, _trade_for_lord.bind(good, 1.0), lord)
	elif amount < 0.0:
		amount = minf(-amount, lord.stockpile[good])
		if amount > Market.DUST:
			asks.add(limit, amount, _trade_for_lord.bind(good, -1.0), lord)


##direction: 1 when the lord buys, -1 when he sells.
static func _trade_for_lord(units : float, price : float, lord : Lord, good : int, direction : float) -> void:
	lord.units_traded[good] += units * direction
	lord.stockpile[good] = maxf(lord.stockpile[good] + units * direction, 0.0)
	lord.coffers = maxf(lord.coffers - units * price * direction, 0.0)
	lord.trade_income -= units * price * direction
