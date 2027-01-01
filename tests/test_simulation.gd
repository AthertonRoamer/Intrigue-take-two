extends TestCase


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
		eaten += town.consumed[Goods.GRAIN] - town.fed_to_horses
	var hunger : float = 0.0
	for agent in world.agents:
		hunger += agent.hunger
	check_near(eaten, world.agents.size() - hunger, "last season's meals", 0.01)


func _total_goods(world : World) -> Array[float]:
	var total : Array[float] = Goods.none()
	for agent in world.agents:
		for good in Goods.ALL:
			total[good] += agent.cargo.amount[good]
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
		check_equal(world.points[painted[kind]].workers, Jobs.most_workers(Jobs.FARMER if kind == Land.RICH_FIELD else Jobs.MINER, world.settings), "workers on a %s" % Land.NAMES[kind])
		var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.workplace == painted[kind])[0]
		var rich : float = Work.output(agent, world)
		world.points[painted[kind]].kind = Jobs.LAND[agent.job].back()
		check_near(rich, Work.output(agent, world) * world.settings.rich_boost, "output on a %s" % Land.NAMES[kind])


func test_workers_move_to_rich_land_when_there_is_room() -> void:
	var world : World = make_world(["Ada"])
	var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER)[0]
	world.move_worker(agent, Places.new(world).point_to_make(agent.town, Jobs.FARMER))
	world.points[agent.workplace].kind = Land.FIELD
	var rich_point : int = Places.new(world).point_to_make(agent.town, Jobs.FARMER)
	world.points[rich_point].kind = Land.RICH_FIELD
	check(Work._is_better_place(rich_point, agent.workplace, world), "a rich field is better")
	Work._take_best_job(agent, Places.new(world), Routes.new(world), world)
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
	check(world.points.all(func(land : Land) -> bool: return land.kind != Land.FIELD), "the map starts without fields")
	Work.choose(world)
	for i in 5:
		Work.produce(world)
	check(world.points.any(func(land : Land) -> bool: return land.kind == Land.FIELD), "no field was cleared")


func test_people_dig_mines_only_when_iron_is_worth_it() -> void:
	check_equal(_diggers_when_iron_costs(4.0), 0, "diggers when iron is cheap")
	check(_diggers_when_iron_costs(60.0) > 0, "nobody digs when iron is dear")


func _diggers_when_iron_costs(price : float) -> int:
	var world : World = make_world(["Ada"])
	world.settings.reconsider_chance = 1.0
	for land in world.points:
		if land.kind == Land.MINE:
			land.kind = Land.DESERT
	for town in world.towns:
		town.price[Goods.IRON] = price
		town.usual_price[Goods.IRON] = price
	Work.choose(world)
	return world.agents.filter(func(agent : Agent) -> bool: return Work._is_digging(agent, world)).size()


func test_the_more_people_dig_the_less_iron_should_bring() -> void:
	var world : World = make_world(["Ada"])
	world.lords[0].miners = 50
	var alone : float = Work._iron_price_ahead(world.agents[0], world)
	world.lords[0].diggers = 50
	check(Work._iron_price_ahead(world.agents[0], world) < alone * 0.6, "expected price")


func test_digging_a_mine_takes_more_work_than_a_field() -> void:
	var world : World = make_world(["Ada"])
	var farmer : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER and someone.town == 0)[0]
	var miner : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.MINER and someone.town == 0)[0]
	for agent in world.agents:
		agent.sentiment = 1.0
		world.move_worker(agent, Agent.NOWHERE)
	var pit : int = Places.new(world).point_to_make(0, Jobs.MINER)
	world.move_worker(miner, pit)
	var clearing : int = Places.new(world).point_to_make(0, Jobs.FARMER)
	check(clearing != pit, "a farmer can't clear a field where somebody digs")
	check_equal(Places.new(world).point_to_make(0, Jobs.MINER), pit, "others join the digging")
	world.move_worker(farmer, clearing)
	var seasons : Dictionary = {}
	for season in range(1, 20):
		Work.produce(world)
		for point : int in [pit, clearing]:
			if not world.points[point].kind in Land.CLEARABLE and not seasons.has(point):
				seasons[point] = season
	check_equal(world.points[pit].kind, Land.MINE, "what a miner makes")
	check_equal(world.points[clearing].kind, Land.FIELD, "what a farmer makes")
	check_equal(float(seasons[pit]), seasons[clearing] * world.settings.mine_effort, "seasons for the mine")


func test_land_nobody_works_turns_back_into_pasture() -> void:
	var world : World = make_world(["Ada"])
	var farmer : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER)[0]
	var points : Array[int] = [Places.new(world).point_to_make(farmer.town, Jobs.FARMER)]
	for i in range(1, 5):
		points.append(points[0] + i * World.POINTS_PER_REGION)
	for i in 5:
		world.points[points[i]] = Land.new([Land.FIELD, Land.FIELD, Land.RICH_FIELD, Land.MINE, Land.RICH_MINE][i])
	for agent in world.agents:
		world.move_worker(agent, Agent.NOWHERE)
	world.move_worker(farmer, points[0])
	Work.produce(world)
	check_equal(world.points[points[1]].kind, Land.FIELD, "after one season alone")
	check_equal(world.points[points[3]].kind, Land.MINE, "a mine after one season alone")
	Work.produce(world)
	check_equal(world.points[points[0]].kind, Land.FIELD, "a field with a farmer")
	check_equal(world.points[points[1]].kind, Land.PASTURE, "after two seasons alone")
	check_equal(world.points[points[2]].kind, Land.RICH_FIELD, "a high quality field")
	check_equal(world.points[points[3]].kind, Land.PASTURE, "a mine after two seasons alone")
	check_equal(world.points[points[4]].kind, Land.RICH_MINE, "a high quality mine")


func test_random_maps_are_mostly_pasture() -> void:
	var world : World = WorldGenerator.lay_out(7, ["Ada", "Bo", "Cy", "Di"] as Array[String], GameSettings.new())
	var land : PackedByteArray = world.land_kinds()
	check_equal(land.count(Land.FIELD), 0, "fields")
	check(land.count(Land.PASTURE) > land.size() * 0.75, "pasture")
	var city_mines : int = 0
	for lord in world.lords:
		var start : int = world.towns[lord.city].region * World.POINTS_PER_REGION
		city_mines += land.slice(start, start + World.POINTS_PER_REGION).count(Land.MINE)
	check(city_mines * 2 > land.count(Land.MINE), "most mines are in cities")


func test_history_and_reports_cover_every_lord() -> void:
	var world : World = make_world()
	play(world, 3, 0.5)
	check_equal(world.season, 4, "season")
	check_equal(world.history.size(), 3, "seasons in the history")
	check_equal(world.history[0].lords.size(), 2, "lords in the history")
	check(world.reports.all(func(report : Array) -> bool: return not report.is_empty()), "a lord has no report")


func test_merchant_without_a_trip_goes_back_to_the_land() -> void:
	for job in [Jobs.FARMER, Jobs.MINER]:
		var world : World = make_world(["Ada"]) #(a new one each time, because all land is taken soon)
		world.settings.reconsider_chance = 0.0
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
	agent.cargo.amount[Goods.GRAIN] = 5.0
	agent.cargo.origin[Goods.GRAIN] = 0
	Work.choose(world)
	check_equal(agent.job, Jobs.MERCHANT, "job")
