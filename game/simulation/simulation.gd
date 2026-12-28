class_name Simulation

##Turns one season into the next. Everything happens in the fixed order below, whoever's orders arrived first.


##orders: lord id -> that lord's list of orders.
static func advance(world : World, orders : Dictionary) -> void:
	var before : Dictionary = Stats.collect(world)
	for lord in world.lords:
		lord.start_season()
		for order in orders.get(lord.id, []):
			Orders.apply(order, lord)
		Armies.dismiss_extra(lord, world)
	for town in world.towns:
		town.start_season()
	world.trade_log.start_season()
	Loans.lend(world)
	Work.choose(world)
	Work.produce(world)
	for agent in world.agents:
		agent.income = 0.0
	for round in world.settings.market_rounds:
		if round > 0:
			Merchants.plan(world)
		world.markets_left = world.settings.market_rounds - round
		Merchants.travel(world)
		Equipment.sell(world)
		Trade.run(world)
		_make_tools(world)
	Armies.equip(world)
	_eat(world)
	_collect_taxes(world)
	Armies.pay(world)
	Loans.collect(world)
	Merchants.plan(world)
	Loans.plan_visits(world)
	Equipment.plan_visits(world)
	_update_sentiment(world)
	Armies.march(world)
	var after : Dictionary = Stats.collect(world)
	world.reports = world.lords.map(func(lord : Lord) -> Array[String]: return Report.write(world, lord, before, after))
	world.history.append(after)
	world.season += 1


static func _make_tools(world : World) -> void:
	for agent in world.agents:
		var iron : float = Work.tool_iron(agent, world)
		if iron > 0.0 and agent.stock[Goods.IRON] >= iron - Market.DUST:
			agent.stock[Goods.IRON] = maxf(agent.stock[Goods.IRON] - iron, 0.0)
			world.towns[agent.town].count_consumed(Goods.IRON, iron)
			agent.equip(Jobs.tool_life(agent.job, world.settings))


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
