class_name Trade

##What people bid and ask at their town's market, and settling the deals.


static func run(world : World) -> void:
	for agent in world.agents:
		agent.income = 0.0
	for town in world.towns:
		var people : Array[Agent] = world.residents(town)
		for good in Goods.ALL: #grain first, so nobody spends their food money on equipment
			_hold_market(town, good, people, world)


static func _hold_market(town : Town, good : int, people : Array[Agent], world : World) -> void:
	var bids : Array[Market.Order] = []
	var asks : Array[Market.Order] = []
	for agent in people:
		if good == Goods.GRAIN:
			_order_grain(agent, bids, asks, world.settings)
		else:
			_order_iron(agent, town, bids, asks, world.settings)
	var result : Dictionary = Market.clear(bids, asks, town.price[good])
	town.price[good] = result.price
	town.traded[good] = result.traded
	for bid in bids:
		var buyer : Agent = world.agents[bid.agent]
		buyer.stock[good] += bid.filled
		buyer.coins = maxf(buyer.coins - bid.filled * result.price, 0.0) #(never below zero but for rounding)
	for ask in asks:
		var seller : Agent = world.agents[ask.agent]
		seller.stock[good] = maxf(seller.stock[good] - ask.filled, 0.0)
		seller.coins += ask.filled * result.price
		seller.income += ask.filled * result.price


##People buy the meals they lack and offer the ones they have, each for what it is worth to them. The meal they are about to eat is worth all their
##money. Every further one is worth a part of it, less the bigger their store is. So prices follow how much money and grain there is around.
static func _order_grain(agent : Agent, bids : Array[Market.Order], asks : Array[Market.Order], settings : GameSettings) -> void:
	var held : float = agent.stock[Goods.GRAIN] / settings.meal
	var wanted : float = 0.0
	for meal in maxi(ceili(held), settings.reserve_meals) + 1:
		var worth : float = agent.coins * settings.food_share * pow(settings.patience, meal - settings.reserve_meals)
		var have : float = clampf(held - meal, 0.0, 1.0) * settings.meal
		var lack : float = settings.meal - have
		if have > Market.DUST and meal > 0:
			asks.append(Market.Order.new(agent.id, worth, have))
		if lack > Market.DUST:
			wanted += lack
			var affordable : float = agent.coins / wanted #so the purse covers this meal and all before it
			bids.append(Market.Order.new(agent.id, affordable if meal == 0 else minf(worth, affordable), lack))


##Only workers without equipment want iron, for at most what the equipment should earn them. Everybody else sells what they have.
static func _order_iron(agent : Agent, town : Town, bids : Array[Market.Order], asks : Array[Market.Order], settings : GameSettings) -> void:
	var needed : float = settings.tool_iron if agent.tool_life[agent.job] == 0 else 0.0
	var spare : float = agent.stock[Goods.IRON] - needed
	if spare < -Market.DUST:
		var gain : float = Work.tool_gain(agent, settings) * town.price[Jobs.GOOD[agent.job]] / settings.tool_iron
		var spare_coins : float = maxf(agent.coins - town.price[Goods.GRAIN] * settings.meal, 0.0) #keeps the next meal's money
		bids.append(Market.Order.new(agent.id, minf(gain, spare_coins / -spare), -spare))
	var batch : int = 0
	while spare > Market.DUST:
		var amount : float = minf(spare, settings.tool_iron)
		asks.append(Market.Order.new(agent.id, town.price[Goods.IRON] * pow(settings.patience, batch), amount))
		spare -= amount
		batch += 1
