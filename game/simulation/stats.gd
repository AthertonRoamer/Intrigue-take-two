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
	return {"towns": towns, "lords": world.lords.map(func(lord : Lord) -> Dictionary: return _of_lord(lord, world))}


static func _of_lord(lord : Lord, world : World) -> Dictionary:
	var people : Array[Agent] = []
	for town in world.towns:
		if world.lord_of(town) == lord:
			people.append_array(world.residents(town))
	var stats : Dictionary = _of_people(people)
	stats.coffers = lord.coffers
	stats.tax_rate = lord.tax_rate
	stats.tax_income = lord.tax_income
	stats.land_tax = lord.land_tax
	stats.land_tax_income = lord.land_tax_income
	stats.land_lost = lord.land_lost
	stats.bans = lord.bans.duplicate()
	stats.invested = lord.invested
	stats.roads_built = lord.roads_built
	stats.improved_by_people = lord.improved_by_people.duplicate()
	stats.improved = lord.improved.duplicate()
	stats.taught = lord.taught.duplicate()
	stats.researched = lord.researched.duplicate()
	stats.best_skill = Teachers.TRADES.map(func(trade : int) -> float: return people.reduce(func(best : float, agent : Agent) -> float: return maxf(best, agent.skill[trade]), 0.0))
	stats.tariff_income = lord.tariff_income
	stats.trade_income = lord.trade_income
	stats.loan_income = lord.loan_income
	stats.loan_rate = lord.loan_rate
	stats.loans_given = lord.loans_given
	stats.loans_defaulted = lord.loans_defaulted
	stats.stockpile = lord.stockpile.duplicate()
	stats.equipment = lord.equipment.map(func(lives : Array) -> int: return lives.size())
	stats.imports = lord.imports.duplicate()
	stats.wages = lord.wages_paid
	stats.geared = 0
	stats.mounted = 0
	stats.strength = 0.0
	for agent in people:
		if agent.job == Jobs.SOLDIER:
			stats.mounted += int(agent.is_mounted)
			stats.geared += int(agent.tool_life[Jobs.SOLDIER] > 0)
			stats.strength += Armies.strength(agent, world.settings)
	var kinds : PackedInt32Array = PackedInt32Array() #how many points of each
	kinds.resize(Land.NAMES.size())
	for region in world.region_lord.size():
		if world.region_lord[region] == lord.id:
			for point in range(region * World.POINTS_PER_REGION, (region + 1) * World.POINTS_PER_REGION):
				kinds[world.points[point].kind] += 1
	stats.regions = world.region_lord.count(lord.id)
	stats.fields = kinds[Land.FIELD] + kinds[Land.MID_FIELD] + kinds[Land.RICH_FIELD]
	stats.mid_fields = kinds[Land.MID_FIELD]
	stats.rich_fields = kinds[Land.RICH_FIELD]
	stats.rich_mines = kinds[Land.RICH_MINE]
	stats.mines = kinds[Land.MINE] + kinds[Land.RICH_MINE]
	return stats


static func _of_people(people : Array[Agent]) -> Dictionary:
	var jobs : PackedInt32Array = PackedInt32Array() #how many have each
	jobs.resize(Jobs.ALL.size())
	var equipped : int = 0
	var hungry : int = 0
	var sentiment : float = 0.0
	var wealth : float = 0.0
	var grain : float = 0.0
	var iron : float = 0.0
	var horses : float = 0.0
	for agent in people:
		jobs[agent.job] += 1
		equipped += int(agent.tool_life[agent.job] > 0)
		hungry += int(agent.hunger > HUNGRY_FROM)
		sentiment += agent.sentiment
		wealth += agent.coins
		grain += agent.stock[Goods.GRAIN]
		iron += agent.stock[Goods.IRON]
		horses += agent.stock[Goods.HORSE] + float(agent.is_mounted)
	return {"people": people.size(), "farmers": jobs[Jobs.FARMER], "miners": jobs[Jobs.MINER], "merchants": jobs[Jobs.MERCHANT], "smiths": jobs[Jobs.SMITH], "builders": jobs[Jobs.BUILDER], "breeders": jobs[Jobs.BREEDER], "teachers": jobs[Jobs.TEACHER], "horses": horses,
			"soldiers": jobs[Jobs.SOLDIER], "equipped": equipped, "hungry": hungry, "sentiment": sentiment / maxi(people.size(), 1), "wealth": wealth,
			"grain": grain, "iron": iron}
