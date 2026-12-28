class_name Equipment

##Plows, picks and carts the lord owns: he takes them from people who don't pay their loan, and sells them in his city to people without one. He sets a
##price for one as good as new. A worn one costs less, by as much of its life as is gone.


##What a lord asks for something with this much life left.
static func cost(job : int, life : int, lord : Lord, settings : GameSettings) -> float:
	return lord.equipment_price[job] * share_left(job, life, settings)


static func share_left(job : int, life : int, settings : GameSettings) -> float:
	return float(life) / Jobs.tool_life(job, settings)


static func is_for_sale(job : int, lord : Lord) -> bool:
	return lord.equipment_price[job] > 0.0 and not lord.equipment[job].is_empty()


static func add(job : int, life : int, lord : Lord) -> void:
	lord.equipment[job].append(life)
	lord.equipment[job].sort()
	lord.equipment[job].reverse() #the least worn first


##Those who gain most choose first, and take the least worn one they can pay for.
static func sell(world : World) -> void:
	for lord in world.lords:
		for job in Jobs.CIVIL:
			if is_for_sale(job, lord):
				for agent in _buyers(job, lord, world, func(someone : Agent) -> bool: return someone.place == lord.city and not someone.is_travelling()):
					_sell_to(agent, lord, world)


##Sends people to their lord's city if they could buy equipment there, but no more than he has.
static func plan_visits(world : World) -> void:
	for lord in world.lords:
		for job in Jobs.CIVIL:
			if is_for_sale(job, lord):
				var is_free_to_come : Callable = func(someone : Agent) -> bool:
					return not someone.is_travelling() and world.lord_of(world.towns[someone.town]) == lord and (someone.destination == lord.city or someone.cargo.amount <= Market.DUST)
				for agent in _buyers(job, lord, world, is_free_to_come).slice(0, lord.equipment[job].size()):
					agent.destination = lord.city


##Whoever needs this equipment, can pay for the most worn one, and wouldn't rather go without or make their own. Those who gain most come first.
static func _buyers(job : int, lord : Lord, world : World, can_come : Callable) -> Array[Agent]:
	var routes : Routes = Routes.new(world)
	var city : Town = world.towns[lord.city]
	var cheapest : float = cost(job, lord.equipment[job][-1], lord, world.settings)
	var gains : Dictionary = {}
	for agent in world.agents:
		if agent.job != job or not Work.needs_tool(agent, world) or not can_come.call(agent):
			continue
		var gain : float = Trade.equipment_gain(agent, routes, world)
		if agent.destination != city.id and agent.place != city.id:
			gain -= Work.trip_cost(agent, world)
		if minf(gain, Trade.cost_of_new(agent, city, world)) >= lord.equipment_price[job] and Trade.equipment_money(agent, city, world.settings) >= cheapest:
			gains[agent] = gain
	var buyers : Array[Agent] = []
	buyers.assign(gains.keys())
	buyers.sort_custom(func(a : Agent, b : Agent) -> bool: return gains[a] > gains[b] if gains[a] != gains[b] else a.id < b.id)
	return buyers


static func _sell_to(agent : Agent, lord : Lord, world : World) -> void:
	var money : float = Trade.equipment_money(agent, world.towns[lord.city], world.settings)
	for i in lord.equipment[agent.job].size():
		var life : int = lord.equipment[agent.job][i]
		var price : float = cost(agent.job, life, lord, world.settings)
		if price <= money:
			Trade.pay_with_loan(agent, price)
			lord.coffers += price
			lord.trade_income += price
			lord.equipment[agent.job].remove_at(i)
			agent.equip(life)
			return
