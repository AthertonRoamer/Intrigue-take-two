class_name WorldView

##What the server tells one lord about the world, as a dictionary that can be sent over the network. The interface knows nothing else, so anything
##a lord may not know has to be left out here. For now every lord sees everything.


const SEASONS_TO_COMPARE : int = 4 #how far back the towns' economies are compared


static func for_lord(world : World, lord_id : int) -> Dictionary:
	return {
		"season": world.season,
		"you": lord_id,
		"size": world.size,
		"lords": world.lords.map(func(lord : Lord) -> Dictionary: return {"name": lord.name, "tax_rate": lord.tax_rate, "city": lord.city,
				"tariff": lord.tariff, "trade_amount": lord.trade_amount, "trade_limit": lord.trade_limit,
				"loan_fund": lord.loan_fund, "loans_asked": lord.loans_asked, "lent_in_all": lord.lent_in_all, "repaid_in_all": lord.repaid_in_all,
				"interest_in_all": lord.interest_in_all, "lost_in_all": lord.lost_in_all, "defaults_in_all": lord.defaults_in_all, "seized_in_all": lord.seized_in_all,
				"equipment": lord.equipment, "equipment_price": lord.equipment_price,
				"soldiers_wanted": lord.soldiers_wanted, "wage": lord.wage}),
		"regions": range(world.region_lord.size()).map(func(region : int) -> Dictionary: return _region(world, region)),
		"towns": world.towns.map(func(town : Town) -> Dictionary: return {"name": town.name, "region": town.region, "is_city": town.is_city,
				"lord": world.region_lord[town.region], "price": town.price, "traded": town.traded,
				"produced": town.produced, "consumed": town.consumed, "produced_in_all": town.produced_in_all, "consumed_in_all": town.consumed_in_all,
				"eaten_away": town.eaten_away}),
		"agents": world.agents.map(_agent),
		"battles": world.battles,
		"fewest_to_take": world.settings.fewest_to_take,
		"loans_on": world.settings.loans_on,
		"loans": world.loans.map(_loan),
		"loan_requests": Loans.requests(world, world.lords[lord_id]), #for the next season
		"loans_wanted_elsewhere": Loans.count_elsewhere(world, world.lords[lord_id]),
		"trade_last_season": world.trade_log.last_season,
		"trade_whole_game": world.trade_log.whole_game,
		"stats": Stats.collect(world),
		"report": world.reports[lord_id],
		"towns_before": _towns_before(world),
		"history": world.history.map(func(season_stats : Dictionary) -> Array: return season_stats.lords),
	}


##The stats of the towns some seasons ago, or as long ago as there are any.
static func _towns_before(world : World) -> Dictionary:
	var seasons_ago : int = clampi(world.history.size() - 1, 0, SEASONS_TO_COMPARE)
	return {"seasons_ago": seasons_ago, "stats": world.history[-1 - seasons_ago].towns if seasons_ago > 0 else []}


static func _region(world : World, region : int) -> Dictionary:
	var points : Array = world.points.slice(region * World.POINTS_PER_REGION, (region + 1) * World.POINTS_PER_REGION)
	var soldiers : Array[Agent] = Armies.garrison(region, world)
	return {"name": world.region_name(region), "lord": world.region_lord[region], "soldiers": soldiers.size(),
			"strength": Armies.total_strength(soldiers, world.settings), "points": points.map(func(land : Land) -> Dictionary:
		return {"kind": land.kind, "workers": land.workers, "becoming": land.becoming, "cleared": land.cleared})}


static func _agent(agent : Agent) -> Dictionary:
	return {"id": agent.id, "town": agent.town, "post": agent.post, "place": agent.place, "destination": agent.destination, "rounds_left": agent.rounds_left, "cargo": agent.cargo.amount,
			"cargo_cost": agent.cargo.unit_cost, "cargo_origin": agent.cargo.origin, "missed_good": agent.missed_good,
			"job": agent.job, "workplace": agent.workplace, "coins": agent.coins, "stock": agent.stock, "skill": agent.skill,
			"tool_life": agent.tool_life, "sentiment": agent.sentiment, "hunger": agent.hunger, "income": agent.income}


static func _loan(loan : Loan) -> Dictionary:
	return {"lord": loan.lord, "borrower": loan.borrower, "job": loan.job, "season": loan.season, "state": loan.state, "rate": loan.rate,
			"amount": loan.amount, "unspent": loan.unspent, "owed": loan.owed(), "payment": loan.payment, "arrears": loan.arrears,
			"missed": loan.missed, "paid": loan.paid}
