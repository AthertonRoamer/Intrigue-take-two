class_name Smiths

##Making plows, picks and war gear from iron, at home. Smiths buy iron at every market of the season and work it before the next, so a few coins go a
##long way. They make what earns most, but no more of each than they expect to sell.


##What a smith could sell of each good, at the next market if seasons is 0, or else in each of that many seasons: his part of what buyers in his town
##want. Others only count on what the smiths there can't make, so no more of them take it up than there is work for.
static func _market_shares(someone : Agent, seasons : int, world : World) -> Array[float]:
	var smiths : Array[Agent] = world.residents(world.towns[someone.town]).filter(func(agent : Agent) -> bool: return agent.job == Jobs.SMITH)
	var part : float = 1.0 / maxi(smiths.size(), 1)
	if someone.job != Jobs.SMITH:
		var wanted : float = Goods.FORGED.reduce(func(sum : float, good : int) -> float: return sum + _demand(good, someone, seasons, world), 0.0)
		var made : float = smiths.reduce(func(sum : float, smith : Agent) -> float: return sum + Work.output(smith, world), 0.0)
		part = maxf(1.0 - made / maxf(wanted, Market.DUST), 0.0)
	var shares : Array[float] = Goods.none()
	for good in Goods.FORGED:
		shares[good] = _demand(good, someone, seasons, world) * part
	return shares


static func _demand(good : int, someone : Agent, seasons : int, world : World) -> float:
	return world.towns[someone.town].demand(good, seasons, world.settings.market_rounds)


##Coins for the iron in one.
static func iron_cost(good : int, price : Array[float], settings : GameSettings) -> float:
	return Goods.iron_in(good, settings) * price[Goods.IRON]


##Coins one brings in beyond that.
static func _margin(good : int, price : Array[float], settings : GameSettings) -> float:
	return price[good] - iron_cost(good, price, settings)


##Goods that are worth making at these prices, best first.
static func _worth_making(price : Array[float], settings : GameSettings) -> Array:
	var goods : Array = Goods.FORGED.filter(func(good : int) -> bool: return _margin(good, price, settings) > Market.DUST)
	goods.sort_custom(func(a : int, b : int) -> bool: return _margin(a, price, settings) > _margin(b, price, settings))
	return goods


##Coins a season brings in, for somebody who can make this many things, and sell and pay the iron for only so much.
static func _earnings(output : float, shares : Array[float], money : float, price : Array[float], settings : GameSettings) -> float:
	var earned : float = 0.0
	for good : int in _worth_making(price, settings):
		var cost : float = maxf(iron_cost(good, price, settings), Market.DUST)
		var made : float = minf(minf(output, shares[good]), money / cost)
		output -= made
		money -= made * cost
		earned += made * _margin(good, price, settings)
	return earned


##Coins the job should bring in over the coming seasons, with the iron they can pay for.
static func prospects(agent : Agent, world : World) -> float:
	var shares : Array[float] = _market_shares(agent, world.settings.planning_seasons, world)
	var tool_cost : float = Work.missing_life(agent, Jobs.SMITH, world.settings) * Work.new_tool_cost(Jobs.SMITH, world.towns[agent.town], world.settings)
	return maxf(_prospects_with(agent, 1.0, shares, world), _prospects_with(agent, world.settings.tool_boost, shares, world) - tool_cost)


static func _prospects_with(agent : Agent, boost : float, shares : Array[float], world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var skill : float = agent.skill[Jobs.SMITH]
	var money : float = _iron_money(agent, town, settings) + agent.stock[Goods.IRON] * town.usual_price[Goods.IRON]
	var earned : float = 0.0
	for season in settings.planning_seasons:
		earned += _earnings(Work.bare_output(Jobs.SMITH, skill, settings) * boost, shares, (money + earned) * _turnovers(settings), town.usual_price, settings)
		skill += (1.0 - skill) * settings.skill_gain
	return earned


##How often coins spent on iron come back in a season: what is bought at one market is sold at the next.
static func _turnovers(settings : GameSettings) -> float:
	return settings.market_rounds / 2.0


##Whether somebody has iron to work, or can buy some, and there is anybody to sell to.
static func has_work(agent : Agent, world : World) -> bool:
	var town : Town = world.towns[agent.town]
	return _worth_making(town.usual_price, world.settings).any(func(good : int) -> bool: return _demand(good, agent, world.settings.planning_seasons, world) > Market.DUST) \
			and (agent.stock[Goods.IRON] > Market.DUST or _iron_money(agent, town, world.settings) > Market.DUST)


static func _iron_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	return maxf(agent.coins - Trade.meal_money(agent, town, settings), 0.0)


##What a hammer should add to its owner's earnings over its whole life.
static func tool_gain(agent : Agent, world : World) -> float:
	var bare : float = Work.output_without_tool(agent, world)
	return (_season_earnings(agent, bare * world.settings.tool_boost, world) - _season_earnings(agent, bare, world)) * world.settings.tool_seasons


##Coins a smith should earn this season.
static func season_earnings(agent : Agent, world : World) -> float:
	return _season_earnings(agent, Work.output(agent, world), world)


static func _season_earnings(agent : Agent, output : float, world : World) -> float:
	return _earnings(output, _market_shares(agent, world.settings.planning_seasons, world), INF, world.towns[agent.town].usual_price, world.settings)


##What to make until the next market, as far as what isn't sold yet leaves room for more: a list of [good, amount], best first.
static func _plan(agent : Agent, world : World) -> Array[Array]:
	var output : float = Work.output(agent, world) / world.settings.market_rounds
	var shares : Array[float] = _market_shares(agent, 0, world)
	var plan : Array[Array] = []
	for good : int in _worth_making(world.towns[agent.town].price, world.settings):
		var amount : float = clampf(shares[good] - agent.stock[good], 0.0, output)
		output -= amount
		plan.append([good, amount])
	return plan


##Bids for the iron to work until the next market, for no more than the products should fetch, and what he can afford after his next meal. spare is iron he
##has already. Returns the units he still needs, or below 0 what is left over.
static func bid_for_iron(agent : Agent, town : Town, spare : float, bids : Array[Market.Order], world : World) -> float:
	var money : float = _iron_money(agent, town, world.settings)
	var needed : float = -spare
	for item : Array in _plan(agent, world):
		var iron : float = Goods.iron_in(item[0], world.settings)
		var units : float = minf(item[1] * iron, needed + item[1] * iron) #without what he has
		needed += item[1] * iron
		if units > Market.DUST:
			bids.append(Market.Order.new(minf(town.price[item[0]] * world.settings.patience / iron, money / needed), units, Trade._buy.bind(agent, Goods.IRON)))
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
