class_name LandTax

##The property tax. Every square somebody works costs the same share of what it is worth, whatever they use it for, so those who get little out of
##their land lose it to those who get more.


##Coins an ordinary square in a lord's land is worth each season: the grain that as many masters as fit there grow without plows, at the usual price in
##his city.
static func value(lord : Lord, world : World) -> float:
	return world.settings.field_workers * world.settings.grain_yield * world.towns[lord.city].usual_price[Goods.GRAIN]


##What one of those who work a square should have to pay each season, once it is full.
static func share(point : int, job : int, lord : Lord, world : World) -> float:
	return _fee(world.points[point], lord.last_land_tax, lord, world) / Jobs.most_workers(job, world.settings)


static func _fee(land : Land, rate : float, lord : Lord, world : World) -> float:
	return value(lord, world) * Land.quality(land.kind, world.settings) * rate if rate > 0.0 else 0.0


##Those who work the same square split what it costs. Whoever can't pay gives what they have, and loses the land.
static func collect(world : World) -> void:
	for lord in world.lords:
		lord.last_land_tax = lord.land_tax
	var due : Dictionary = {} #point -> coins for each of its workers, worked out before anybody leaves
	for agent in world.agents:
		if agent.workplace == Agent.NOWHERE:
			continue
		var lord : Lord = world.lord_of(world.towns[agent.town])
		if not due.has(agent.workplace):
			var land : Land = world.points[agent.workplace]
			due[agent.workplace] = _fee(land, lord.land_tax, lord, world) / land.workers
		var paid : float = minf(due[agent.workplace], agent.coins)
		agent.coins -= paid
		lord.coffers += paid
		lord.land_tax_income += paid
		if paid < due[agent.workplace] - Market.DUST:
			lord.land_lost += 1
			agent.has_lost_land = true
			world.move_worker(agent, Agent.NOWHERE)
