class_name Merchants

##Hauling goods between towns. A merchant sells his cargo where he is, buys the next one there, and is in another town some markets later: the
##farther, the more.


##Everybody who is going somewhere gets as far as they can before the next market.
static func travel(world : World) -> void:
	for agent in world.agents:
		if agent.destination == agent.place:
			continue
		var from : Town = world.towns[agent.place]
		var to : Town = world.towns[agent.destination]
		if not agent.is_travelling():
			agent.rounds_left = world.rounds_between(from, to)
		agent.rounds_left -= 1
		if not agent.is_travelling():
			if agent.job == Jobs.MERCHANT:
				agent.tool_life[Jobs.MERCHANT] = maxi(agent.tool_life[Jobs.MERCHANT] - world.cart_wear(from, to), 0)
			agent.place = agent.destination


static func can_haul(agent : Agent) -> bool:
	return agent.job == Jobs.MERCHANT and agent.tool_life[Jobs.MERCHANT] > 0


static func load_size(skill : float, settings : GameSettings) -> float:
	return settings.cart_load * lerpf(settings.untrained_output, 1.0, skill)


##Coins the job should bring in over the coming seasons.
static func prospects(agent : Agent, routes : Routes, world : World) -> float:
	var skill : float = agent.skill[Jobs.MERCHANT]
	var earned : float = 0.0
	var coins : float = _cargo_money(agent, world)
	for season in world.settings.planning_seasons:
		earned += maxf(routes.season_profit(world.towns[agent.town], load_size(skill, world.settings), coins + earned, agent.job == Jobs.MERCHANT), 0.0)
		skill += (1.0 - skill) * world.settings.skill_gain
	return earned


##Coins somebody would have left for cargo, once they have a cart and their next meal.
static func _cargo_money(agent : Agent, world : World) -> float:
	var home : Town = world.towns[agent.town]
	var meal : float = 0.0 if agent.stock[Goods.GRAIN] >= world.settings.meal else Trade.meal_money(agent, home, world.settings)
	var cart : float = 0.0 if agent.tool_life[Jobs.MERCHANT] > 0 else maxf(world.settings.cart_iron - agent.stock[Goods.IRON], 0.0) * home.price[Goods.IRON]
	return maxf(maxf(agent.coins - meal, 0.0) + agent.borrowed() - cart, 0.0)


##What a new cart should earn its owner, with the cargo they could pay for.
static func cart_gain(agent : Agent, routes : Routes, world : World) -> float:
	return _gain_with(_cargo_money(agent, world), agent, routes, world)


##The same for somebody who can pay for all the cargo there is to haul.
static func best_cart_gain(agent : Agent, routes : Routes, world : World) -> float:
	return _gain_with(INF, agent, routes, world)


static func _gain_with(coins : float, agent : Agent, routes : Routes, world : World) -> float:
	var haul : float = load_size(agent.skill[Jobs.MERCHANT], world.settings)
	return routes.season_profit(world.towns[agent.town], haul, coins, true) * world.settings.planning_seasons


##Offers the cargo, for no less than it should fetch elsewhere.
static func ask(agent : Agent, town : Town, asks : Array[Market.Order], routes : Routes, world : World) -> void:
	var origin : int = _origin_lord(agent, world)
	var kept : float = 1.0 - routes.tariff(town, agent.cargo.good, origin)
	if kept <= 0.0:
		return
	var elsewhere : float = routes.best_sale(town, agent.cargo.good, origin).value * world.settings.patience if can_haul(agent) else 0.0
	asks.append(Market.Order.new(elsewhere / kept, agent.cargo.amount, _sell.bind(agent, town, kept, world)))


static func _sell(units : float, price : float, agent : Agent, town : Town, kept : float, world : World) -> void:
	var lord : Lord = world.lord_of(town)
	var proceeds : float = units * price * kept
	var profit : float = proceeds - units * agent.cargo.unit_cost
	agent.cargo.amount = maxf(agent.cargo.amount - units, 0.0)
	agent.coins += proceeds
	agent.income += profit
	lord.tariff_income += units * price - proceeds
	lord.coffers += units * price - proceeds
	if _origin_lord(agent, world) != lord.id:
		lord.imports[agent.cargo.good] += units
	world.trade_log.add(agent.cargo.origin, town.id, agent.cargo.good, units, units * price, profit)


static func _origin_lord(agent : Agent, world : World) -> int:
	return world.lord_of(world.towns[agent.cargo.origin]).id


##Whether a merchant is out to buy the best deal's good.
static func is_buying(agent : Agent, deal : Dictionary) -> bool:
	return can_haul(agent) and agent.cargo.amount <= Market.DUST and deal.margin > 0.0


##Bids for a cartload of the best deal's good, unit by unit, so he gets as much of it as his coins allow. wanted is what he already bids for in this
##market, which they have to cover too.
static func bid(agent : Agent, town : Town, wanted : float, bids : Array[Market.Order], deal : Dictionary, world : World) -> void:
	var room : float = load_size(agent.skill[Jobs.MERCHANT], world.settings)
	while room > Market.DUST:
		var units : float = minf(room, 1.0)
		room -= units
		wanted += units
		bids.append(Market.Order.new(minf(deal.value, (agent.coins + agent.borrowed()) / wanted), units, _buy.bind(agent, deal.good, town.id)))


static func _buy(units : float, price : float, agent : Agent, good : int, origin : int) -> void:
	Trade.pay_with_loan(agent, units * price)
	agent.cargo.good = good
	agent.cargo.amount += units
	agent.cargo.unit_cost = price
	agent.cargo.origin = origin


##Decides on the next trip, with the latest prices. Everybody else goes home.
static func plan(world : World) -> void:
	var routes : Routes = Routes.new(world)
	for agent in world.agents:
		if agent.is_travelling():
			continue
		if agent.job != Jobs.MERCHANT:
			agent.destination = agent.town
			continue
		var here : Town = world.towns[agent.place]
		if not can_haul(agent):
			if agent.cargo.amount <= Market.DUST: #(there is no carrying it without a cart)
				agent.destination = _best_place_for_a_cart(agent, here, routes, world)
			continue
		if agent.cargo.amount > Market.DUST:
			agent.destination = routes.best_way(here, agent.cargo.good, _origin_lord(agent, world), agent.cargo.unit_cost)
		else:
			var deal : Dictionary = routes.best_deal(here)
			agent.missed_good = deal.good if is_buying(agent, deal) else Agent.NOWHERE
			agent.destination = routes.best_start(here, load_size(agent.skill[Jobs.MERCHANT], world.settings))


##The town with the cheapest iron for sale that a merchant without a cart can pay for, the nearest if there are several, or where he is if there is none.
static func _best_place_for_a_cart(agent : Agent, here : Town, routes : Routes, world : World) -> int:
	var missing : float = maxf(Jobs.tool_units(Jobs.MERCHANT, world.settings) - agent.stock[Goods.IRON], Market.DUST)
	var best : Town = here
	var best_price : float = INF
	for town in world.towns:
		var price : float = town.price[Goods.IRON]
		if town.offered[Goods.IRON] < missing or price > Trade.tool_limit(agent, town, missing, routes, world):
			continue
		if price < best_price or price == best_price and world.distance_between(here, town) < world.distance_between(here, best):
			best = town
			best_price = price
	return best.id


##Somebody who gives up hauling is back home, with what was left of the cargo.
static func retire(agent : Agent) -> void:
	agent.place = agent.town
	agent.destination = agent.town
	agent.rounds_left = 0
	agent.stock[agent.cargo.good] += agent.cargo.amount
	agent.cargo = Agent.Cargo.new()
