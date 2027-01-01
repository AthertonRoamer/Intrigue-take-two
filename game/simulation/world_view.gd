class_name WorldView

##What the server tells one lord about the world, as a dictionary that can be sent over the network. The interface knows nothing else, so anything
##a lord may not know has to be left out here. For now every lord sees everything.


const SEASONS_TO_COMPARE : int = 4 #how far back the towns' economies are compared


static func for_lord(world : World, lord_id : int) -> Dictionary:
	return for_everybody(world).merged(only_for(world, lord_id))


##What only one lord is told.
static func only_for(world : World, lord_id : int) -> Dictionary:
	return {
		"you": lord_id,
		"loan_requests": Loans.requests(world, world.lords[lord_id]), #for the next season
		"loans_wanted_elsewhere": Loans.count_elsewhere(world, world.lords[lord_id]),
		"improvable": Builders.JOBS.map(func(job : int) -> int: return Builders.improvable(world.lords[lord_id], job, world).size()),
		"lessons": Jobs.CIVIL.map(func(job : int) -> int: return Investments.lessons(world.lords[lord_id], job, world).size()),
		"road_plans": world.lords[lord_id].road_plans,
		"report": world.reports[lord_id],
	}


##What all lords are told. It is large, so it is put together only once a season.
static func for_everybody(world : World) -> Dictionary:
	var garrisons : Array = world.region_lord.map(func(_lord : int) -> Array[Agent]: return [] as Array[Agent]) #by region
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER:
			garrisons[agent.post].append(agent)
	return {
		"season": world.season,
		"road_work": world.road_work,
		"size": world.size,
		"lords": world.lords.map(func(lord : Lord) -> Dictionary: return {"name": lord.name, "tax_rate": lord.tax_rate, "city": lord.city,
				"builder_limit": lord.builder_limit, "improvements": lord.improvements, "apprenticeships": lord.apprenticeships, "land_tax": lord.land_tax, "land_value": LandTax.value(lord, world), "tariff": lord.tariff, "bans": lord.bans, "trade_amount": lord.trade_amount, "trade_limit": lord.trade_limit,
				"loan_fund": lord.loan_fund, "loans_asked": lord.loans_asked, "lent_in_all": lord.lent_in_all, "repaid_in_all": lord.repaid_in_all,
				"interest_in_all": lord.interest_in_all, "lost_in_all": lord.lost_in_all, "defaults_in_all": lord.defaults_in_all, "seized_in_all": lord.seized_in_all,
				"equipment": lord.equipment, "equipment_price": lord.equipment_price,
				"soldiers_wanted": lord.soldiers_wanted, "wage": lord.wage, "top_wage": lord.top_wage()}),
		"regions": range(world.region_lord.size()).map(func(region : int) -> Dictionary: return _region(world, region, garrisons[region])),
		"towns": world.towns.map(func(town : Town) -> Dictionary: return {"name": town.name, "region": town.region, "is_city": town.is_city,
				"lord": world.region_lord[town.region], "wage": world.lord_of(town).wage_in(town.id), "builder_fee": town.builder_fee, "price": town.price, "traded": town.traded,
				"produced": town.produced, "consumed": town.consumed, "produced_in_all": town.produced_in_all, "consumed_in_all": town.consumed_in_all,
				"eaten_away": town.eaten_away, "fed_to_horses": town.fed_to_horses}),
		"markets": world.markets.map(func(market : Town) -> Dictionary: return {"name": market.name, "region": market.region, "is_camp": market.is_camp,
				"price": market.price, "traded": market.traded, "wanted": market.wanted}),
		"agents": world.agents.map(_agent),
		"battles": world.battles,
		"fewest_to_take": world.settings.fewest_to_take,
		"loans_on": world.settings.loans_on,
		"loans": world.loans.map(_loan),
		"trade_last_season": world.trade_log.last_season,
		"trips": world.trade_log.trips,
		"trade_whole_game": world.trade_log.whole_game,
		"stats": Stats.collect(world),
		"towns_before": _towns_before(world),
		"history": world.history.map(func(season_stats : Dictionary) -> Array: return season_stats.lords),
	}


##The stats of the towns some seasons ago, or as long ago as there are any.
static func _towns_before(world : World) -> Dictionary:
	var seasons_ago : int = clampi(world.history.size() - 1, 0, SEASONS_TO_COMPARE)
	return {"seasons_ago": seasons_ago, "stats": world.history[-1 - seasons_ago].towns if seasons_ago > 0 else []}


static func _region(world : World, region : int, soldiers : Array[Agent]) -> Dictionary:
	var points : Array = world.points.slice(region * World.POINTS_PER_REGION, (region + 1) * World.POINTS_PER_REGION)
	return {"name": world.region_name(region), "lord": world.region_lord[region], "road": world.roads[region], "soldiers": soldiers.size(),
			"mounted": soldiers.filter(func(agent : Agent) -> bool: return agent.is_mounted).size(),
			"hungry_soldiers": soldiers.filter(func(agent : Agent) -> bool: return agent.hunger > Stats.HUNGRY_FROM).size(),
			"strength": Armies.total_strength(soldiers, world.settings), "points": points.map(func(land : Land) -> Dictionary:
		return {"kind": land.kind, "workers": land.workers, "improved": land.improved, "is_protected": land.is_protected, "herd": land.herd, "becoming": land.becoming, "cleared": land.cleared})}


static func _agent(agent : Agent) -> Dictionary:
	return {"id": agent.id, "town": agent.town, "post": agent.post, "place": agent.place, "destination": agent.destination, "rounds_left": agent.rounds_left, "cargo": agent.cargo.amount,
			"cargo_cost": agent.cargo.unit_cost, "cargo_origin": agent.cargo.origin, "missed_good": agent.missed_good,
			"job": agent.job, "workplace": agent.workplace, "coins": agent.coins, "stock": agent.stock, "skill": agent.skill,
			"tool_life": agent.tool_life, "sentiment": agent.sentiment, "hunger": agent.hunger, "income": agent.income, "is_hired": agent.is_hired, "is_mounted": agent.is_mounted, "second_field": agent.second_field}


static func _loan(loan : Loan) -> Dictionary:
	return {"lord": loan.lord, "borrower": loan.borrower, "job": loan.job, "season": loan.season, "state": loan.state, "rate": loan.rate,
			"amount": loan.amount, "unspent": loan.unspent, "owed": loan.owed(), "payment": loan.payment, "arrears": loan.arrears,
			"missed": loan.missed, "paid": loan.paid}
