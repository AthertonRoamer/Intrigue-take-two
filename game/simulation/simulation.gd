class_name Simulation

##Turns one season into the next. Everything happens in the fixed order below, whoever's orders arrived first.


##orders: lord id -> that lord's list of orders.
static func advance(world : World, orders : Dictionary) -> void:
	var before : Dictionary = Stats.collect(world)
	for lord in world.lords:
		lord.start_season()
		for order in orders.get(lord.id, []):
			Orders.apply(order, lord)
		Armies.limit_wage(lord)
		Armies.dismiss(lord, world)
	for town in world.towns:
		town.start_season()
	world.trade_log.start_season()
	Loans.lend(world)
	Work.choose(world)
	Armies.pay(world)
	Work.produce(world)
	for agent in world.agents:
		agent.income = 0.0
	for round in world.settings.market_rounds:
		var routes : Routes = Routes.new(world)
		if round > 0:
			Merchants.plan(world, routes)
		world.markets_left = world.settings.market_rounds - round
		Merchants.travel(world)
		Equipment.sell(world)
		Trade.run(world, routes)
		_take_up_tools(world)
		Work.forge(world)
	for town in world.towns:
		town.remember_season(world.settings.market_memory)
	Armies.equip(world)
	_eat(world)
	_collect_taxes(world)
	Loans.collect(world)
	Merchants.plan(world)
	Loans.plan_visits(world)
	Equipment.plan_visits(world)
	_update_sentiment(world)
	Armies.march(world)
	for lord in world.lords:
		var wage : float = lord.wage
		Armies.limit_wage(lord)
		lord.wage_lost = wage - lord.wage
	var after : Dictionary = Stats.collect(world)
	world.reports = world.lords.map(func(lord : Lord) -> Array[String]: return Report.write(world, lord, before, after))
	world.history.append(after)
	world.season += 1


static func _take_up_tools(world : World) -> void:
	for agent in world.agents:
		if agent.tool_life[agent.job] == 0 and agent.stock[Jobs.TOOL_GOOD[agent.job]] > Market.DUST:
			Work.take_up_tool(agent, world.markets_left == 1, world)


static func _eat(world : World) -> void:
	for agent in world.agents:
		var eaten : float = minf(agent.stock[Goods.GRAIN], world.settings.meal)
		agent.stock[Goods.GRAIN] -= eaten
		world.towns[agent.town].count_consumed(Goods.GRAIN, eaten)
		if agent.place != agent.town:
			world.towns[agent.town].eaten_away += eaten
		agent.hunger = 1.0 - eaten / world.settings.meal


##A share of what people earned at the market after costs, or less if they are unhappy.
static func _collect_taxes(world : World) -> void:
	for lord in world.lords:
		lord.last_tax_rate = lord.tax_rate
	for agent in world.agents:
		var lord : Lord = world.lord_of(world.towns[agent.town])
		var tax : float = minf(maxf(agent.income, 0.0) * lord.tax_rate * agent.willingness(world.settings.unhappy_pay), agent.coins)
		agent.coins -= tax
		lord.coffers += tax
		lord.tax_income += tax


static func _update_sentiment(world : World) -> void:
	var settings : GameSettings = world.settings
	for agent in world.agents:
		var tax_rate : float = world.lord_of(world.towns[agent.town]).tax_rate
		var mood : float = clampf(1.0 - tax_rate * settings.tax_grief - agent.hunger * settings.hunger_grief, 0.0, 1.0)
		agent.sentiment = lerpf(agent.sentiment, mood, settings.mood_speed)
