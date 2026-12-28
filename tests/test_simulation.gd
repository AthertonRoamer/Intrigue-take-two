extends TestCase

const RECOVERY_GAMES : int = 6


func test_same_seed_and_orders_replay_the_same_game() -> void:
	var first : World = make_world()
	var second : World = make_world()
	play(first, 15, 0.35)
	play(second, 15, 0.35)
	check_equal(fingerprint(first), fingerprint(second), "world")


func test_coins_are_never_made_or_lost() -> void:
	var world : World = make_world()
	var before : float = total_coins(world)
	play(world, 40, 0.4)
	check_near(total_coins(world), before, "coins", 0.01)


##Nothing is made or used up without being counted.
func test_produced_and_consumed_explain_what_there_is() -> void:
	var world : World = make_world()
	var before : Array[float] = _total_goods(world)
	for i in 40:
		Simulation.advance(world, {0: [Orders.set_trade(Goods.IRON, 5.0, 15.0)], 1: [Orders.set_trade(Goods.GRAIN, 5.0, 15.0), Orders.set_trade(Goods.GEAR, 5.0, 40.0)]})
	var after : Array[float] = _total_goods(world)
	for good in Goods.ALL:
		var produced : float = 0.0
		var consumed : float = 0.0
		for town in world.towns:
			produced += town.produced_in_all[good]
			consumed += town.consumed_in_all[good]
		check(produced > 0.0 and consumed > 0.0, "%s is made and used" % Goods.NAMES[good])
		check_near(after[good] - before[good], produced - consumed, Goods.NAMES[good], 0.1)
	var eaten : float = 0.0
	for town in world.towns:
		eaten += town.consumed[Goods.GRAIN]
	var hunger : float = 0.0
	for agent in world.agents:
		hunger += agent.hunger
	check_near(eaten, world.agents.size() - hunger, "last season's meals", 0.01)


func _total_goods(world : World) -> Array[float]:
	var total : Array[float] = Goods.none()
	for agent in world.agents:
		total[agent.cargo.good] += agent.cargo.amount
		for good in Goods.ALL:
			total[good] += agent.stock[good]
	for lord in world.lords:
		for good in Goods.ALL:
			total[good] += lord.stockpile[good]
	return total


func test_nothing_goes_below_zero() -> void:
	var world : World = make_world()
	for tax : float in [0.0, 1.0, 0.3]:
		play(world, 10, tax)
		for agent in world.agents:
			var lowest : float = minf(agent.coins, minf(agent.stock.min(), agent.skill.min()))
			check(lowest >= 0.0 and agent.sentiment >= 0.0 and agent.sentiment <= 1.0 and agent.skill.max() <= 1.0, "agent %d" % agent.id)


func test_economy_feeds_itself_at_a_moderate_tax_without_an_army() -> void:
	_check_economy(0.2, 0)


func test_economy_feeds_the_starting_army_at_the_starting_tax() -> void:
	var settings : GameSettings = GameSettings.new()
	_check_economy(settings.starting_tax, settings.city_soldiers + 4 * settings.village_soldiers)


func _check_economy(tax : float, soldiers : int) -> void:
	for game_seed in 5:
		var world : World = make_world(["Ada"], game_seed)
		Simulation.advance(world, {0: [Orders.set_tax(tax), Orders.set_army(soldiers, world.settings.starting_wage)]})
		play(world, 39, tax)
		var stats : Dictionary = world.history[-1].lords[0]
		check(stats.hungry < stats.people * 0.1, "%d hungry with seed %d" % [stats.hungry, game_seed])
		check(stats.miners > 0 and stats.equipped > stats.people / 2, "seed %d has %d miners and %d equipped" % [game_seed, stats.miners, stats.equipped])


func test_nobody_uses_desert() -> void:
	var world : World = WorldGenerator.lay_out(7, ["Ada"] as Array[String], GameSettings.new())
	var land : PackedByteArray = world.land_kinds()
	for point in land.size():
		if land[point] != Land.BUILT:
			land[point] = Land.DESERT
	WorldGenerator.settle(world, land)
	play(world, 12, 0.2)
	check_equal(world.land_kinds(), land, "the desert stays")
	check(world.points.all(func(point : Land) -> bool: return point.workers == 0 and point.cleared == 0.0), "nobody works on it")


func test_rich_land_gives_more_and_is_taken_first() -> void:
	var world : World = WorldGenerator.lay_out(7, ["Ada"] as Array[String], GameSettings.new())
	var land : PackedByteArray = world.land_kinds()
	var city : Town = world.towns[world.lords[0].city]
	var painted : Dictionary = {} #kind -> point
	for point in range(city.region * World.POINTS_PER_REGION, (city.region + 1) * World.POINTS_PER_REGION):
		if land[point] != Land.BUILT and painted.size() < 2:
			land[point] = Land.RICH[painted.size()]
			painted[land[point]] = point
	WorldGenerator.settle(world, land)
	for kind : int in painted:
		check_equal(world.points[painted[kind]].workers, world.settings.workers_per_point, "workers on a %s" % Land.NAMES[kind])
		var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.workplace == painted[kind])[0]
		var rich : float = Work.output(agent, world)
		world.points[painted[kind]].kind = Jobs.LAND[agent.job][1]
		check_near(rich, Work.output(agent, world) * world.settings.rich_boost, "output on a %s" % Land.NAMES[kind])


func test_workers_move_to_rich_land_when_there_is_room() -> void:
	var world : World = make_world(["Ada"])
	var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER and someone.workplace != Agent.NOWHERE)[0]
	var reach : Array[int] = world.points_in_reach(world.towns[agent.town])
	var rich_point : int = world.free_point(reach, [Land.PASTURE])
	world.points[rich_point].kind = Land.RICH_FIELD
	check(Work._is_better_place(rich_point, agent.workplace, world), "a rich field is better")
	Work._take_best_job(agent, reach, Routes.new(world), world)
	check_equal(agent.workplace, rich_point, "workplace")


func test_tax_pays_and_costs_sentiment() -> void:
	var low : World = make_world(["Ada"])
	var high : World = make_world(["Ada"])
	play(low, 6, 0.1)
	play(high, 6, 0.6)
	check(high.lords[0].coffers > low.lords[0].coffers, "a higher tax brings in more at first")
	check(high.history[-1].lords[0].sentiment < low.history[-1].lords[0].sentiment, "a higher tax makes people less happy")


func test_unhappy_people_work_and_pay_less() -> void:
	var world : World = make_world(["Ada"])
	var agent : Agent = world.agents[0]
	agent.sentiment = 1.0
	var happy_output : float = Work.output(agent, world)
	agent.sentiment = 0.0
	check(Work.output(agent, world) < happy_output, "output")
	check(agent.willingness(world.settings.unhappy_pay) < 1.0, "tax")


func test_people_recover_when_a_crushing_tax_ends() -> void:
	var still_hungry : float = 0.0 #on average, because one game can be luckier than another
	for game_seed in RECOVERY_GAMES:
		var world : World = make_world(["Ada"], game_seed)
		play(world, 25, 1.0)
		var starving : int = world.history[-1].lords[0].hungry
		check(starving > 100, "only %d starved with seed %d" % [starving, game_seed])
		play(world, 25, 0.0)
		still_hungry += float(world.history[-1].lords[0].hungry) / RECOVERY_GAMES
	check(still_hungry < 20.0, "%.1f are still hungry" % still_hungry)


func test_dear_iron_draws_people_into_the_mines() -> void:
	check(_miners_after(40.0) > _miners_after(2.0), "miners")


func _miners_after(iron_price : float) -> int:
	var world : World = make_world(["Ada"])
	for town in world.towns:
		town.price[Goods.IRON] = iron_price
		town.price[Goods.GRAIN] = 10.0
	world.settings.reconsider_chance = 1.0
	Work.choose(world)
	return world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.MINER).size()


func test_people_without_a_field_make_one() -> void:
	var world : World = make_world(["Ada"])
	for land in world.points:
		if land.kind == Land.FIELD:
			land.kind = Land.PASTURE
	Work.choose(world)
	for i in 5:
		Work.produce(world)
	check(world.points.any(func(land : Land) -> bool: return land.kind == Land.FIELD), "no field was cleared")


func test_history_and_reports_cover_every_lord() -> void:
	var world : World = make_world()
	play(world, 3, 0.5)
	check_equal(world.season, 4, "season")
	check_equal(world.history.size(), 3, "seasons in the history")
	check_equal(world.history[0].lords.size(), 2, "lords in the history")
	check(world.reports.all(func(report : Array) -> bool: return not report.is_empty()), "a lord has no report")


func test_tools_and_carts_come_from_iron() -> void:
	var world : World = make_world(["Ada"])
	var miner : Agent = world.agents[0]
	miner.tool_life[Jobs.MINER] = 0
	miner.stock[Goods.IRON] = world.settings.tool_iron
	Simulation._make_tools(world)
	check_equal(miner.tool_life[Jobs.MINER], world.settings.tool_seasons, "pick life")
	check_near(miner.stock[Goods.IRON], 0.0, "iron left")


func test_merchant_without_a_trip_goes_back_to_the_land() -> void:
	var world : World = make_world(["Ada"])
	world.settings.reconsider_chance = 0.0
	for job in [Jobs.FARMER, Jobs.MINER]:
		for town in world.towns: #the same everywhere, so there is nothing to haul
			town.price[Jobs.GOOD[job]] = 20.0
			town.price[Jobs.GOOD[1 - job]] = 1.0
		var agent : Agent = world.agents[0]
		world.move_worker(agent, Agent.NOWHERE)
		agent.job = Jobs.MERCHANT
		Work.choose(world)
		check_equal(agent.job, job, "job")
		check(agent.workplace != Agent.NOWHERE, "has a place to work")


func test_merchant_with_a_cargo_finishes_the_trip() -> void:
	var world : World = make_world(["Ada"])
	world.settings.reconsider_chance = 1.0
	var agent : Agent = world.agents[0]
	world.move_worker(agent, Agent.NOWHERE)
	agent.job = Jobs.MERCHANT
	agent.cargo.amount = 5.0
	agent.cargo.origin = 0
	Work.choose(world)
	check_equal(agent.job, Jobs.MERCHANT, "job")
