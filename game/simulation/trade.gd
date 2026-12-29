class_name Trade

##What people, merchants and lords bid and ask at each town's market. Markets are held several times a season.


static func run(world : World) -> void:
	var visitors : Array[Array] = []
	for town in world.towns:
		visitors.append([])
	for agent in world.agents:
		if not agent.is_travelling():
			visitors[agent.place].append(agent)
	var routes : Routes = Routes.new(world)
	for good in Goods.ALL: #grain first, so nobody spends their food money on equipment
		var results : Array[Dictionary] = []
		for town in world.towns:
			results.append(_hold_market(town, good, visitors[town.id], routes, world))
		for town in world.towns: #only now, so nobody has heard today's prices from another town
			town.price[good] = results[town.id].price
			town.count_sold(good, results[town.id].traded, world.settings.market_rounds)
			town.offered[good] = results[town.id].offered
			town.wanted[good] = results[town.id].wanted


static func _hold_market(town : Town, good : int, visitors : Array, routes : Routes, world : World) -> Dictionary:
	var bids : Array[Market.Order] = []
	var cargo_bids : Array[Market.Order] = []
	var asks : Array[Market.Order] = []
	var deal : Dictionary = routes.best_deal(town)
	var is_loading : Callable = Merchants.is_buying.bind(good, deal, world.settings)
	var loading : int = visitors.filter(is_loading).size()
	for agent : Agent in visitors:
		var wanted : float
		match good:
			Goods.GRAIN:
				wanted = _order_grain(agent, bids, asks, 0 if is_loading.call(agent) else world.settings.reserve_meals, world.settings) #(cargo comes before a store of meals)
			_:
				wanted = _order_for_work(agent, town, good, bids, asks, routes, world)
		if agent.cargo.holds(good):
			Merchants.ask(agent, town, good, asks, routes, world)
		elif is_loading.call(agent):
			Merchants.bid(agent, town, good, wanted, cargo_bids, deal, loading, routes, world)
	var lord : Lord = world.lord_of(town)
	if lord.city == town.id:
		town.ordered[good] = 0.0 if lord.trade_limit[good] <= 0.0 else clampf(lord.trade_amount[good], 0.0, lord.units_traded[good] + lord.coffers / lord.trade_limit[good])
		_order_for_lord(lord, good, world.markets_left, bids, asks)
	var result : Dictionary = Market.clear(bids + cargo_bids, asks, town.price[good])
	result.offered = asks.reduce(func(sum : float, ask : Market.Order) -> float: return sum + ask.quantity, 0.0)
	result.wanted = bids.reduce(func(sum : float, bid : Market.Order) -> float: return sum + bid.quantity - bid.filled, 0.0)
	return result


##People buy the meals they lack and offer the ones they have, each for what it is worth to them. The meal they are about to eat is worth all their
##money. Every further one is worth a part of it, less the bigger their store is. So prices follow how much money and grain there is around.
##reserve is how many meals they want to keep in store. Returns the units bid for.
static func _order_grain(agent : Agent, bids : Array[Market.Order], asks : Array[Market.Order], reserve : int, settings : GameSettings) -> float:
	var held : float = agent.stock[Goods.GRAIN] / settings.meal
	var wanted : float = 0.0
	for meal in maxi(ceili(held), reserve) + 1:
		var worth : float = agent.coins * settings.food_share * pow(settings.patience, meal - settings.reserve_meals)
		var have : float = clampf(held - meal, 0.0, 1.0) * settings.meal
		var lack : float = settings.meal - have
		if have > Market.DUST and meal > 0:
			asks.append(Market.Order.new(worth, have, _sell.bind(agent, Goods.GRAIN)))
		if lack > Market.DUST:
			wanted += lack
			var affordable : float = agent.coins / wanted #so the purse covers this meal and all before it
			bids.append(Market.Order.new(affordable if meal == 0 else minf(worth, affordable), lack, _buy.bind(agent, Goods.GRAIN)))
	return wanted


##Workers without equipment want it, or the iron to make it, for at most what it should earn them, and smiths want iron to work with. Everybody else
##sells what they have. Returns the units bid for.
static func _order_for_work(agent : Agent, town : Town, good : int, bids : Array[Market.Order], asks : Array[Market.Order], routes : Routes, world : World) -> float:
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
static func _bid_for_tool(agent : Agent, town : Town, good : int, missing : float, bids : Array[Market.Order], routes : Routes, world : World) -> void:
	var pieces : int = ceili(missing * world.settings.tool_seasons) if Work.is_sold_ready(agent.job) else 1
	var worth : float = equipment_gain(agent, routes, world) / Jobs.tool_units(agent.job, world.settings)
	var money : float = equipment_money(agent, town, world.settings)
	for piece in pieces:
		var limit : float = maxf(minf(worth, money / (missing * (piece + 1) / pieces)), 0.0) #so the purse covers this piece and all before it
		if limit > 0.0 or piece == 0:
			bids.append(Market.Order.new(limit, missing / pieces, _buy_equipment.bind(agent, good)))


##Offers what somebody doesn't need for a price, and each further batch for less, but never below the lowest price.
static func _offer(agent : Agent, good : int, spare : float, batch_size : float, price : float, lowest : float, asks : Array[Market.Order], settings : GameSettings) -> void:
	var batch : int = 0
	while spare > Market.DUST:
		var amount : float = minf(spare, batch_size)
		asks.append(Market.Order.new(maxf(price * pow(settings.patience, batch), lowest), amount, _sell.bind(agent, good)))
		spare -= amount
		batch += 1


##The most somebody would pay in a town for each unit that is missing for their equipment.
static func tool_limit(agent : Agent, town : Town, missing : float, routes : Routes, world : World) -> float:
	var affordable : float = equipment_money(agent, town, world.settings) / missing
	return maxf(minf(equipment_gain(agent, routes, world) / Jobs.tool_units(agent.job, world.settings), affordable), 0.0)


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
	for town in world.towns:
		if (town == city or town.id == agent.town or agent.job == Jobs.MERCHANT) and town.offered[good] >= missing:
			cost = minf(cost, missing * town.price[good])
	return cost


##What somebody keeps for the next meal when they buy equipment: its price. Only merchants don't save for one they couldn't have bought anyway,
##because a cart takes them to where there is food.
static func meal_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	var meal_price : float = town.price[Goods.GRAIN] * settings.meal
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
static func _order_for_lord(lord : Lord, good : int, markets_left : int, bids : Array[Market.Order], asks : Array[Market.Order]) -> void:
	var limit : float = lord.trade_limit[good]
	var amount : float = (lord.trade_amount[good] - lord.units_traded[good]) / markets_left
	if amount > 0.0 and limit > 0.0:
		amount = minf(amount, lord.coffers / limit)
		if amount > Market.DUST:
			bids.append(Market.Order.new(limit, amount, _trade_for_lord.bind(lord, good, 1.0)))
	elif amount < 0.0:
		amount = minf(-amount, lord.stockpile[good])
		if amount > Market.DUST:
			asks.append(Market.Order.new(limit, amount, _trade_for_lord.bind(lord, good, -1.0)))


##direction: 1 when the lord buys, -1 when he sells.
static func _trade_for_lord(units : float, price : float, lord : Lord, good : int, direction : float) -> void:
	lord.units_traded[good] += units * direction
	lord.stockpile[good] = maxf(lord.stockpile[good] + units * direction, 0.0)
	lord.coffers = maxf(lord.coffers - units * price * direction, 0.0)
	lord.trade_income -= units * price * direction
