class_name Simulation

##Turns one season into the next. Everything happens in the fixed order below, whoever's orders arrived first.


##orders: lord id -> that lord's list of orders.
static func advance(world : World, orders : Dictionary) -> void:
	for step in steps(world, early_orders(orders)):
		step.call()
	finish(world, orders)


##The orders that matter before the end of a season. Without any change to these, the steps can be taken before the lords are done planning.
static func early_orders(orders : Dictionary) -> Dictionary:
	var early : Dictionary = {}
	for lord_id : int in orders:
		var list : Array = orders[lord_id].filter(func(order : Dictionary) -> bool: return not order.type in Orders.LATE)
		if not list.is_empty():
			early[lord_id] = list
	return early


##The part of a season that takes long, to be called in this order. None of them takes much longer than the others, so they can be spread over time.
static func steps(world : World, early : Dictionary) -> Array[Callable]:
	var all : Array[Callable] = [_start.bind(world, early), Work.choose.bind(world), _produce.bind(world)]
	for round in world.settings.market_rounds:
		all.append(_hold_markets.bind(round, world))
	all.append(_eat.bind(world))
	return all


static func _start(world : World, early : Dictionary) -> void:
	world.stats_before = Stats.collect(world)
	for lord in world.lords:
		lord.start_season()
		_apply(early.get(lord.id, []), lord)
		Armies.limit_wage(lord)
		Armies.dismiss(lord, world)
	for town in world.towns:
		town.start_season()
	world.trade_log.start_season()
	Merchants.obey_bans(world)
	Loans.lend(world)


static func _apply(orders : Array, lord : Lord) -> void:
	for order : Dictionary in orders:
		Orders.apply(order, lord)


static func _produce(world : World) -> void:
	Armies.pay(world)
	Work.produce(world)
	for agent in world.agents:
		agent.income = 0.0


static func _hold_markets(round : int, world : World) -> void:
	var routes : Routes = Routes.new(world)
	if round > 0:
		Merchants.plan(world, routes)
	world.markets_left = world.settings.market_rounds - round
	Merchants.travel(world)
	Equipment.sell(world)
	Trade.run(world, routes)
	_take_up_tools(world)
	Work.forge(world)


##What is left once all steps are taken. Only the late ones of the orders count here.
static func finish(world : World, orders : Dictionary) -> void:
	for lord in world.lords:
		_apply(orders.get(lord.id, []).filter(func(order : Dictionary) -> bool: return order.type in Orders.LATE), lord)
	Horses.protect(world)
	Builders.work(world)
	_collect_taxes(world)
	LandTax.collect(world)
	Loans.collect(world)
	Investments.pay(world)
	Merchants.plan(world)
	Loans.plan_visits(world)
	Equipment.plan_visits(world)
	_update_sentiment(world)
	Armies.march(world)
	for lord in world.lords:
		var wage : float = lord.top_wage()
		Armies.limit_wage(lord)
		lord.wage_lost = wage - lord.top_wage()
	var after : Dictionary = Stats.collect(world)
	world.reports = world.lords.map(func(lord : Lord) -> Array[String]: return Report.write(world, lord, world.stats_before, after))
	world.history.append(after)
	world.season += 1


static func _take_up_tools(world : World) -> void:
	for agent in world.agents:
		if agent.tool_life[agent.job] == 0 and Jobs.TOOL_GOOD[agent.job] != Jobs.NONE and agent.stock[Jobs.TOOL_GOOD[agent.job]] > Market.DUST:
			Work.take_up_tool(agent, world.markets_left == 1, world)


static func _eat(world : World) -> void:
	for market in world.markets:
		market.remember_season(world.settings.market_memory)
	Armies.equip(world)
	for agent in world.agents:
		Merchants.unpack_meal(agent, world.settings)
		var eaten : float = minf(agent.stock[Goods.GRAIN], world.settings.meal)
		agent.stock[Goods.GRAIN] -= eaten
		world.towns[agent.town].count_consumed(Goods.GRAIN, eaten)
		if agent.place != agent.town:
			world.towns[agent.town].eaten_away += eaten
		agent.hunger = 1.0 - eaten / world.settings.meal
	Horses.live(world)
	Armies.desert(world)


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
		var lord : Lord = world.lord_of(world.towns[agent.town])
		var tax_rate : float = lord.tax_rate + (lord.land_tax if agent.workplace != Agent.NOWHERE else 0.0)
		var mood : float = clampf(1.0 - tax_rate * settings.tax_grief - agent.hunger * settings.hunger_grief, 0.0, 1.0)
		agent.sentiment = lerpf(agent.sentiment, mood, settings.mood_speed)
