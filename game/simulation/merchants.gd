class_name Merchants

##Hauling goods between towns. A merchant sells his cargo where he is, buys the next one there, and is in another town some markets later: the
##farther, the more.


##Everybody who is going somewhere gets as far as they can before the next market.
static func travel(world : World) -> void:
	for agent in world.agents:
		if agent.destination == agent.place:
			continue
		var from : Town = world.markets[agent.place]
		var to : Town = world.markets[agent.destination]
		if not agent.is_travelling():
			agent.rounds_left = world.rounds_between(from, to)
			if agent.job == Jobs.MERCHANT:
				world.trade_log.add_trip(from.id, to.id, world.lord_of(world.towns[agent.town]).id)
		agent.rounds_left -= 1
		if not agent.is_travelling():
			if agent.job == Jobs.MERCHANT:
				agent.tool_life[Jobs.MERCHANT] = maxi(agent.tool_life[Jobs.MERCHANT] - world.cart_wear(from, to) * carts(agent, world.settings), 0)
			agent.place = agent.destination


static func can_haul(agent : Agent) -> bool:
	return agent.job == Jobs.MERCHANT and agent.tool_life[Jobs.MERCHANT] > 0


static func load_size(skill : float, settings : GameSettings) -> float:
	return settings.cart_load * lerpf(settings.untrained_output, 1.0, skill)


##Coins the job should bring in over the coming seasons.
static func prospects(agent : Agent, routes : Routes, world : World) -> float:
	var skill : float = Investments.expected_skill(agent, Jobs.MERCHANT, world)
	var earned : float = 0.0
	var coins : float = _cargo_money(agent, world)
	for season in world.settings.planning_seasons:
		if coins + earned <= 0.0:
			break #(no cargo without coins)
		earned += maxf(routes.season_profit(world.towns[agent.town], load_size(skill, world.settings) * carts(agent, world.settings), coins + earned, agent.job == Jobs.MERCHANT), 0.0)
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


##Offers what he carries of a good, for no less than it should fetch elsewhere.
static func ask(agent : Agent, town : Town, good : int, asks : Market.Book, routes : Routes, world : World) -> void:
	var origin : int = _origin_lord(agent, good, world)
	var kept : float = 1.0 - routes.tariff(town, good, origin)
	if kept <= 0.0:
		return
	var elsewhere : float = routes.for_people_of(world.towns[agent.town]).best_sale(town, good, origin) * world.settings.patience if can_haul(agent) else 0.0
	asks.add(elsewhere / kept, agent.cargo.amount[good], _sell.bind(town, good, kept, world), agent)


static func _sell(units : float, price : float, agent : Agent, town : Town, good : int, kept : float, world : World) -> void:
	var lord : Lord = world.lord_of(town)
	var proceeds : float = units * price * kept
	var profit : float = proceeds - units * agent.cargo.unit_cost[good]
	agent.cargo.amount[good] = maxf(agent.cargo.amount[good] - units, 0.0)
	agent.coins += proceeds
	agent.income += profit
	lord.tariff_income += units * price - proceeds
	lord.coffers += units * price - proceeds
	if _origin_lord(agent, good, world) != lord.id:
		lord.imports[good] += units
	world.trade_log.add(agent.cargo.origin[good], town.id, good, units, units * price, profit)


static func _origin_lord(agent : Agent, good : int, world : World) -> int:
	return world.lord_of(world.markets[agent.cargo.origin[good]]).id


##Takes what is missing of his next meal out of the grain he carries.
static func unpack_meal(agent : Agent, settings : GameSettings) -> void:
	var units : float = minf(settings.meal + Horses.feed(agent, settings) - agent.stock[Goods.GRAIN], agent.cargo.amount[Goods.GRAIN])
	if units > 0.0:
		agent.cargo.amount[Goods.GRAIN] -= units
		agent.stock[Goods.GRAIN] += units


##One, and another for each horse.
static func carts(agent : Agent, settings : GameSettings) -> int:
	return 1 + Horses.in_use(agent, Jobs.MERCHANT, settings)


##What one more horse should earn him in a season, with what it pulls.
static func horse_gain(agent : Agent, routes : Routes, world : World) -> float:
	var haul : float = load_size(agent.skill[Jobs.MERCHANT], world.settings)
	var carts_now : int = carts(agent, world.settings)
	var home : Town = world.towns[agent.town]
	return routes.season_profit(home, haul * (carts_now + 1), agent.coins, true) - routes.season_profit(home, haul * carts_now, agent.coins, true)


##How much more fits on his carts.
static func room(agent : Agent, settings : GameSettings) -> float:
	return load_size(agent.skill[Jobs.MERCHANT], settings) * carts(agent, settings) - agent.cargo.size() if can_haul(agent) else 0.0


##Whether a merchant is out to buy a good for the best trip from where he is. He doesn't add to what he still has of it from another town.
static func is_buying(agent : Agent, good : int, deal : Routes.Deal, settings : GameSettings) -> bool:
	return deal.margin[good] > 0.0 and not agent.cargo.holds(good) and room(agent, settings) > Market.DUST


##Bids for a good, unit by unit, so he gets as much of it as his coins allow. He leaves room and coins for the better goods whose market comes later.
##Only a meal's worth of grain comes before those: he can eat it on the way, or sell it there. wanted is what he already bids for in this market, which his coins have to cover too. sharing is how many merchants fill their carts here.
static func bid(agent : Agent, town : Town, good : int, wanted : float, bids : Market.Book, deal : Routes.Deal, sharing : int, routes : Routes, world : World) -> void:
	var space : float = room(agent, world.settings)
	var coins : float = agent.coins + agent.borrowed()
	var load : Array[float] = routes.best_load(deal, space, coins, sharing, good)
	for later in range(good + 1, load.size()):
		space -= load[later]
		coins -= load[later] * town.price[later]
	if good == Goods.GRAIN:
		var meal : float = world.settings.meal
		space = maxf(space, minf(room(agent, world.settings), meal))
		coins = maxf(coins, minf(agent.coins + agent.borrowed(), (wanted + meal) * town.price[good]))
	var buy : Callable = _buy.bind(good, town.id)
	var value : float = deal.value[good]
	var worthwhile : float = floorf(minf(space, coins / maxf(value, Market.DUST) - wanted)) #units he can pay as much for as they bring: all the same bid
	if worthwhile > 1.0:
		space -= worthwhile
		wanted += worthwhile
		bids.add(value, worthwhile, buy, agent)
	while space > Market.DUST:
		var units : float = minf(space, 1.0)
		space -= units
		wanted += units
		bids.add(maxf(minf(value, coins / wanted), 0.0), units, buy, agent)


static func _buy(units : float, price : float, agent : Agent, good : int, origin : int) -> void:
	Trade.pay_with_loan(agent, units * price)
	agent.cargo.amount[good] += units
	agent.cargo.unit_cost[good] = price
	agent.cargo.origin[good] = origin


##Those who may not trade where they are, or where they are going, because of a ban turn back home.
static func obey_bans(world : World) -> void:
	for agent in world.agents:
		if agent.job == Jobs.MERCHANT and world.is_trade_banned(world.lord_of(world.towns[agent.town]).id, world.lord_of(world.markets[agent.destination]).id):
			agent.destination = agent.town
			if agent.place == agent.town:
				agent.rounds_left = 0


##Decides on the next trip, with the latest prices. Everybody else goes home, except soldiers.
static func plan(world : World, routes : Routes = Routes.new(world)) -> void:
	var with_iron : Array[Town] = world.towns.filter(func(town : Town) -> bool: return town.offered[Goods.IRON] > Market.DUST)
	for agent in world.agents:
		if agent.is_travelling():
			continue
		if agent.job != Jobs.MERCHANT:
			if agent.job != Jobs.SOLDIER:
				agent.destination = agent.town
			continue
		var here : Town = world.markets[agent.place]
		if not can_haul(agent):
			if agent.cargo.is_empty(): #(there is no carrying it without a cart)
				agent.destination = _best_place_for_a_cart(agent, here, with_iron, routes, world)
			continue
		var open : Routes = routes.for_people_of(world.towns[agent.town])
		var start : Dictionary = open.best_start(here, room(agent, world.settings), agent.cargo.is_empty())
		if agent.cargo.is_empty():
			agent.missed_good = open.best_deal(here).main
			agent.destination = start.to
		else: #sell it, or take it along to where there is more to load
			var sale : Dictionary = open.best_way(here, agent.cargo)
			agent.destination = start.to if start.pace > sale.pace else sale.to


##The town with the cheapest iron for sale that a merchant without a cart can pay for, the nearest if there are several, or where he is if there is none.
static func _best_place_for_a_cart(agent : Agent, here : Town, with_iron : Array[Town], routes : Routes, world : World) -> int:
	var missing : float = maxf(Jobs.tool_units(Jobs.MERCHANT, world.settings) - agent.stock[Goods.IRON], Market.DUST)
	var worth : float = -1.0 #what a unit of iron would earn them, once somebody has to know
	var best : Town = here
	var best_price : float = INF
	for town in with_iron:
		if routes.for_people_of(world.towns[agent.town]).is_closed(town):
			continue
		var price : float = town.price[Goods.IRON]
		if price * missing > agent.coins + agent.borrowed() or town.offered[Goods.IRON] < missing or price > best_price or price * missing > Trade.equipment_money(agent, town, world.settings):
			continue
		if worth < 0.0:
			worth = Trade.equipment_gain(agent, routes, world) / Jobs.tool_units(Jobs.MERCHANT, world.settings)
		if price > worth:
			continue
		if price < best_price or world.distance_between(here, town) < world.distance_between(here, best):
			best = town
			best_price = price
	return best.id


##Somebody who gives up hauling is back home, with what was left of the cargo.
static func retire(agent : Agent) -> void:
	agent.place = agent.town
	agent.destination = agent.town
	agent.rounds_left = 0
	for good in Goods.ALL:
		agent.stock[good] += agent.cargo.amount[good]
	agent.cargo = Agent.Cargo.new()
