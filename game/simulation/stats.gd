class_name Stats

##Sums the world up by town and by lord, for the screen, the season report and the history.


const HUNGRY_FROM : float = 0.01 #share of a meal missed


##{towns, lords}, each a list of stats by id.
static func collect(world : World) -> Dictionary:
	var towns : Array[Dictionary] = []
	for town in world.towns:
		var stats : Dictionary = _of_people(world.residents(town))
		stats.price = town.price.duplicate()
		towns.append(stats)
	var lords : Array[Dictionary] = []
	for lord in world.lords:
		lords.append(_of_lord(lord, world))
	return {"towns": towns, "lords": lords}


static func _of_lord(lord : Lord, world : World) -> Dictionary:
	var stats : Dictionary = _of_people(world.agents.filter(func(agent : Agent) -> bool: return world.lord_of(world.towns[agent.town]) == lord))
	stats.coffers = lord.coffers
	stats.tax_rate = lord.tax_rate
	stats.tax_income = lord.tax_income
	stats.tariff_income = lord.tariff_income
	stats.trade_income = lord.trade_income
	stats.loan_income = lord.loan_income
	stats.loan_rate = lord.loan_rate
	stats.loans_given = lord.loans_given
	stats.loans_defaulted = lord.loans_defaulted
	stats.stockpile = lord.stockpile.duplicate()
	stats.equipment = lord.equipment.map(func(lives : Array) -> int: return lives.size())
	stats.imports = lord.imports.duplicate()
	var soldiers : Array[Agent] = Armies.soldiers_of(lord, world)
	stats.geared = soldiers.filter(func(agent : Agent) -> bool: return agent.tool_life[Jobs.SOLDIER] > 0).size()
	stats.strength = Armies.total_strength(soldiers, world.settings)
	stats.wages = lord.wages_paid
	stats.regions = world.region_lord.count(lord.id)
	stats.fields = 0
	stats.mines = 0
	for point in world.points.size():
		if world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
			stats.fields += int(world.points[point].kind in Jobs.LAND[Jobs.FARMER])
			stats.mines += int(world.points[point].kind in Jobs.LAND[Jobs.MINER])
	return stats


static func _of_people(people : Array[Agent]) -> Dictionary:
	var stats : Dictionary = {"people": people.size(), "farmers": 0, "miners": 0, "merchants": 0, "smiths": 0, "soldiers": 0, "equipped": 0, "hungry": 0,
			"sentiment": 0.0, "wealth": 0.0, "grain": 0.0, "iron": 0.0}
	for agent in people:
		stats[Jobs.NAMES[agent.job] + "s"] += 1
		stats.equipped += int(agent.tool_life[agent.job] > 0)
		stats.hungry += int(agent.hunger > HUNGRY_FROM)
		stats.sentiment += agent.sentiment / people.size()
		stats.wealth += agent.coins
		stats.grain += agent.stock[Goods.GRAIN]
		stats.iron += agent.stock[Goods.IRON]
	return stats
