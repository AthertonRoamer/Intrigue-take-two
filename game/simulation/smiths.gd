class_name Smiths

##Making plows, picks and war gear from iron, at home. Smiths buy iron at every market of the season and work it before the next, so a few coins go a
##long way. They make what earns most, but no more of each than they expect to sell.


##Has to be called whenever somebody in a town becomes a smith or stops being one, and at the start of a season, when they have learned more.
static func count(town : Town, world : World) -> void:
	town.smiths = 0
	town.smith_output = 0.0
	for agent in world.residents(town):
		if agent.job == Jobs.SMITH:
			town.smiths += 1
			town.smith_output += Work.output(agent, world)


##What a smith could sell of each good, at the next market if seasons is 0, or else in each of that many seasons: his part of what buyers in his town
##want. Others only count on what the smiths there can't make, so no more of them take it up than there is work for.
static func _market_shares(someone : Agent, seasons : int, world : World) -> Array[float]:
	var town : Town = world.towns[someone.town]
	var shares : Array[float] = Goods.none()
	var wanted : float = 0.0
	for good in Goods.FORGED:
		shares[good] = town.demand(good, seasons, world.settings.market_rounds)
		wanted += shares[good]
	var part : float = 1.0 / maxi(town.smiths, 1)
	if someone.job != Jobs.SMITH:
		part = maxf(1.0 - town.smith_output / maxf(wanted, Market.DUST), 0.0)
	for good in Goods.FORGED:
		shares[good] *= part
	return shares


##Goods that are worth making at certain prices, best first.
class Wares:
	var goods : Array = []
	var costs : Array[float] = Goods.none() #by good: coins for the iron in one
	var margins : Array[float] = Goods.none() #by good: coins one brings in beyond that

	func _init(price : Array[float], settings : GameSettings) -> void:
		for good : int in Goods.FORGED:
			var cost : float = (settings.gear_iron if good == Goods.GEAR else settings.tool_iron) * price[Goods.IRON]
			costs[good] = cost
			margins[good] = price[good] - cost
			if price[good] - cost > Market.DUST:
				var place : int = 0
				while place < goods.size() and margins[goods[place]] >= margins[good]:
					place += 1
				goods.insert(place, good)


##Coins for the iron in one.
static func iron_cost(good : int, price : Array[float], settings : GameSettings) -> float:
	return Goods.iron_in(good, settings) * price[Goods.IRON]


##Coins a season brings in, for somebody who can make this many things, and sell and pay the iron for only so much.
static func _earnings(output : float, shares : Array[float], money : float, wares : Wares) -> float:
	var earned : float = 0.0
	for good : int in wares.goods:
		var cost : float = maxf(wares.costs[good], Market.DUST)
		var made : float = minf(minf(output, shares[good]), money / cost)
		output -= made
		money -= made * cost
		earned += made * wares.margins[good]
	return earned


##Coins the job should bring in over the coming seasons, with the iron they can pay for.
static func prospects(agent : Agent, world : World) -> float:
	var shares : Array[float] = _market_shares(agent, world.settings.planning_seasons, world)
	var tool_cost : float = Work.missing_life(agent, Jobs.SMITH, world.settings) * Work.new_tool_cost(Jobs.SMITH, world.towns[agent.town], world.settings)
	var wares : Wares = Wares.new(world.towns[agent.town].usual_price, world.settings)
	if not wares.goods.any(func(good : int) -> bool: return shares[good] > 0.0):
		return 0.0
	return maxf(_prospects_with(agent, 1.0, shares, wares, world), _prospects_with(agent, world.settings.tool_boost, shares, wares, world) - tool_cost)


static func _prospects_with(agent : Agent, boost : float, shares : Array[float], wares : Wares, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var skill : float = Investments.expected_skill(agent, Jobs.SMITH, world)
	var money : float = _iron_money(agent, town, settings) + agent.stock[Goods.IRON] * town.usual_price[Goods.IRON]
	var earned : float = 0.0
	var turnovers : float = _turnovers(settings)
	for season in settings.planning_seasons:
		earned += _earnings(Work.bare_output(Jobs.SMITH, skill, settings) * boost, shares, (money + earned) * turnovers, wares)
		skill += (1.0 - skill) * settings.skill_gain
	return earned


##How often coins spent on iron come back in a season: what is bought at one market is sold at the next.
static func _turnovers(settings : GameSettings) -> float:
	return settings.market_rounds / 2.0


##Whether somebody has iron to work, or can buy some, and there is anybody to sell to.
static func has_work(agent : Agent, world : World) -> bool:
	var town : Town = world.towns[agent.town]
	if agent.stock[Goods.IRON] <= Market.DUST and _iron_money(agent, town, world.settings) <= Market.DUST:
		return false
	for good in Goods.FORGED:
		if town.usual_price[good] - iron_cost(good, town.usual_price, world.settings) > Market.DUST \
				and town.demand(good, world.settings.planning_seasons, world.settings.market_rounds) > Market.DUST:
			return true
	return false


static func _iron_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	return maxf(agent.coins - Trade.meal_money(agent, town, settings), 0.0)


##What a hammer should add to its owner's earnings over its whole life.
static func tool_gain(agent : Agent, world : World) -> float:
	var bare : float = Work.output_without_tool(agent, world)
	var shares : Array[float] = _market_shares(agent, world.settings.planning_seasons, world)
	var wares : Wares = Wares.new(world.towns[agent.town].usual_price, world.settings)
	return (_earnings(bare * world.settings.tool_boost, shares, INF, wares) - _earnings(bare, shares, INF, wares)) * world.settings.tool_seasons


##Coins a smith should earn this season.
static func season_earnings(agent : Agent, world : World) -> float:
	return _earnings(Work.output(agent, world), _market_shares(agent, world.settings.planning_seasons, world), INF, Wares.new(world.towns[agent.town].usual_price, world.settings))


##What to make until the next market, as far as what isn't sold yet leaves room for more: a list of [good, amount], best first.
static func _plan(agent : Agent, world : World) -> Array[Array]:
	var output : float = Work.output(agent, world) / world.settings.market_rounds
	var shares : Array[float] = _market_shares(agent, 0, world)
	var plan : Array[Array] = []
	for good : int in Wares.new(world.towns[agent.town].price, world.settings).goods:
		var amount : float = clampf(shares[good] - agent.stock[good], 0.0, output)
		output -= amount
		plan.append([good, amount])
	return plan


##Bids for the iron to work until the next market, for no more than the products should fetch, and what he can afford after his next meal. spare is iron he
##has already. Returns the units he still needs, or below 0 what is left over.
static func bid_for_iron(agent : Agent, town : Town, spare : float, bids : Market.Book, world : World) -> float:
	var money : float = _iron_money(agent, town, world.settings)
	var needed : float = -spare
	for item : Array in _plan(agent, world):
		var iron : float = Goods.iron_in(item[0], world.settings)
		var units : float = minf(item[1] * iron, needed + item[1] * iron) #without what he has
		needed += item[1] * iron
		if units > Market.DUST:
			bids.add(minf(town.price[item[0]] * world.settings.patience / iron, money / needed), units, Trade._buy.bind(Goods.IRON), agent)
	return needed


##Makes as much as there is iron for.
static func work(agent : Agent, world : World) -> void:
	var town : Town = world.towns[agent.town]
	var iron : float = agent.stock[Goods.IRON] - Work.tool_units(agent, world)
	for item : Array in _plan(agent, world):
		var good : int = item[0]
		var made : float = minf(item[1], iron / Goods.iron_in(good, world.settings))
		if made <= Market.DUST:
			continue
		var used : float = made * Goods.iron_in(good, world.settings)
		iron -= used
		agent.stock[Goods.IRON] = maxf(agent.stock[Goods.IRON] - used, 0.0)
		agent.stock[good] += made
		town.count_consumed(Goods.IRON, used)
		town.count_produced(good, made)
		agent.has_forged = true
