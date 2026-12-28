class_name Smiths

##Making war gear straight from iron, at home. Smiths buy the iron one season and work it the next, and only as much as they expect to sell.


##Sets of war gear for each smith of a town to sell in a season. someone counts as one, whatever they do now.
static func _market_share(someone : Agent, world : World) -> float:
	var smiths : int = 1
	for agent in world.agents:
		smiths += int(agent != someone and agent.job == Jobs.SMITH and agent.town == someone.town)
	return world.towns[someone.town].demand(Goods.GEAR) / smiths


##Coins a set brings in beyond the iron in it.
static func _margin(town : Town, settings : GameSettings) -> float:
	return town.price[Goods.GEAR] - settings.gear_iron * town.price[Goods.IRON]


##Coins the job should bring in over the coming seasons, with the iron they can pay for. The first season goes into buying it.
static func prospects(agent : Agent, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var tool_cost : float = Work.missing_life(agent, Jobs.SMITH, settings) * Jobs.iron_cost(Jobs.SMITH, settings) * town.price[Goods.IRON]
	return maxf(_earnings(agent, 1.0, world), _earnings(agent, settings.tool_boost, world) - tool_cost)


static func _earnings(agent : Agent, boost : float, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var iron_cost : float = maxf(settings.gear_iron * town.price[Goods.IRON], Market.DUST) #for one set
	var share : float = _market_share(agent, world)
	var skill : float = agent.skill[Jobs.SMITH]
	var money : float = _iron_money(agent, town, settings) + agent.stock[Goods.IRON] * town.price[Goods.IRON]
	var earned : float = 0.0
	for season in range(0 if agent.job == Jobs.SMITH else 1, settings.planning_seasons):
		var made : float = minf(minf(Work.bare_output(Jobs.SMITH, skill, settings) * boost, share), (money + earned) / iron_cost)
		earned += made * _margin(town, settings)
		skill += (1.0 - skill) * settings.skill_gain
	return earned


##Whether somebody has iron to work, or can buy some, and there is anybody to sell the gear to.
static func has_work(agent : Agent, world : World) -> bool:
	var town : Town = world.towns[agent.town]
	return town.demand(Goods.GEAR) > Market.DUST and (agent.stock[Goods.IRON] > Market.DUST or _iron_money(agent, town, world.settings) > Market.DUST)


static func _iron_money(agent : Agent, town : Town, settings : GameSettings) -> float:
	return maxf(agent.coins - Trade.meal_money(agent, town, settings), 0.0)


##What a hammer should add to its owner's earnings over its whole life.
static func tool_gain(agent : Agent, world : World) -> float:
	var bare : float = Work.output_without_tool(agent, world)
	var share : float = _market_share(agent, world)
	return (minf(bare * world.settings.tool_boost, share) - minf(bare, share)) * _margin(world.towns[agent.town], world.settings) * world.settings.tool_seasons


##Iron for next season's work, as far as the gear that isn't sold yet leaves room for more.
static func iron_wanted(agent : Agent, world : World) -> float:
	var room : float = _market_share(agent, world) - agent.stock[Goods.GEAR]
	return clampf(room, 0.0, Work.output(agent, world)) * world.settings.gear_iron


##The most a smith pays for each unit of it: no more than the gear should fetch, and what he can afford after his next meal.
static func iron_limit(agent : Agent, town : Town, units : float, settings : GameSettings) -> float:
	var affordable : float = _iron_money(agent, town, settings) / units
	return minf(town.price[Goods.GEAR] * settings.patience / settings.gear_iron, affordable)


##Makes as much as there is iron for, and returns whether there was any.
static func work(agent : Agent, world : World) -> bool:
	var iron : float = agent.stock[Goods.IRON] - Work.tool_iron(agent, world)
	var made : float = minf(Work.output(agent, world), iron / world.settings.gear_iron)
	if made <= Market.DUST:
		return false
	agent.stock[Goods.IRON] = maxf(agent.stock[Goods.IRON] - made * world.settings.gear_iron, 0.0)
	agent.stock[Goods.GEAR] += made
	world.towns[agent.town].count_consumed(Goods.IRON, made * world.settings.gear_iron)
	world.towns[agent.town].count_produced(Goods.GEAR, made)
	return true
