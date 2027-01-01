extends TestCase

##Builders: what they make for whom, what they cost, and who becomes one.

const ADA : int = 0
const BO : int = 1


##Ada can pay for anything, and nobody else has a coin, so only her orders count.
func _make_world_with_builders(count : int, town : int = 0) -> World:
	var world : World = make_world()
	play(world, 3, 0.05)
	for agent in world.agents:
		agent.coins = 0.0
		agent.income = 0.0
		if agent.job == Jobs.BUILDER:
			Work.change_job(agent, Jobs.FARMER, Agent.NOWHERE, world)
	world.lords[ADA].coffers = 5000.0
	world.lords[ADA].builder_limit = 30.0
	for each in world.towns:
		each.builder_fee = 15.0
		each.price[Goods.GRAIN] = 5.0
	for land in world.points:
		land.improved = 0.0
	_hire_out(world, town, count)
	return world


func _hire_out(world : World, town : int, count : int) -> void:
	for agent in world.residents(world.towns[town]).filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER).slice(0, count):
		Work.change_job(agent, Jobs.BUILDER, Agent.NOWHERE, world)


func _builders(world : World) -> Array:
	return world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.BUILDER)


func test_ten_builders_make_a_road_in_a_season() -> void:
	var world : World = _make_world_with_builders(12)
	var ada : Lord = world.lords[ADA]
	var region : int = world.towns[0].region
	var coins : float = total_coins(world)
	Orders.apply(Orders.build_road(region, Roads.UP_DOWN), ada)
	Builders.work(world)
	var fee : float = world.towns[0].builder_fee
	check_equal(world.roads[region], Roads.UP_DOWN, "road")
	check_equal(_builders(world).filter(func(agent : Agent) -> bool: return agent.is_hired).size(), 10, "hired")
	check_near(_builders(world)[0].coins, fee, "fee")
	check_near(_builders(world)[0].income, fee, "income, which is taxed")
	check_near(ada.invested, fee * 10.0, "what Ada paid")
	check_near(total_coins(world), coins, "all coins", 0.01)
	check_equal([ada.roads_built, ada.road_plans.size(), ada.builders_missing], [1, 0, 0], "counted")
	check_near(fee, 15.0 / Builders.FEE_STEP, "the fee, while two have no work")


func test_work_goes_on_until_it_is_finished_unless_called_off() -> void:
	var world : World = _make_world_with_builders(6)
	var ada : Lord = world.lords[ADA]
	var region : int = world.towns[0].region
	var plan : Vector2i = Vector2i(region, Roads.LEFT_RIGHT)
	Orders.apply(Orders.build_road(region, Roads.LEFT_RIGHT), ada)
	Builders.work(world)
	check_equal([world.roads[region], world.road_work[plan], ada.builders_missing], [Roads.NONE, 6.0, 4], "after a season")
	check_near(world.towns[0].builder_fee, 30.0, "the fee while builders are missing: what Ada would have paid another")
	check_near(world.towns[0].builders_wanted, 4.0, "work left for next season")
	Orders.apply(Orders.build_road(region, Roads.LEFT_RIGHT, false), ada)
	Builders.work(world)
	check_equal(world.road_work[plan], 6.0, "nothing done once it is called off")
	Orders.apply(Orders.build_road(region, Roads.LEFT_RIGHT), ada)
	Builders.work(world)
	check_equal([world.roads[region], world.road_work], [Roads.LEFT_RIGHT, {}], "taken up again")


func test_better_land_takes_more_builders_for_a_mine() -> void:
	for job in Builders.JOBS:
		var world : World = _make_world_with_builders(20)
		var ada : Lord = world.lords[ADA]
		ada.improvements[job] = 1
		var point : int = Builders.improvable(ada, job, world)[0]
		var made : float = Work.output(world.agents[world.agents.find_custom(func(agent : Agent) -> bool: return agent.workplace == point)], world)
		Builders.work(world)
		check_equal(world.points[point].kind, [Land.MID_FIELD, Land.RICH_MINE][job], "kind")
		check_equal(_builders(world).filter(func(agent : Agent) -> bool: return agent.is_hired).size(), [4, 10][job], "builders")
		check_near(Work.output(world.agents[world.agents.find_custom(func(agent : Agent) -> bool: return agent.workplace == point)], world), made * [world.settings.mid_boost, world.settings.rich_boost][job], "output")
		check_equal(ada.improved[job], 1, "counted")


func test_a_field_is_made_better_twice() -> void:
	var world : World = _make_world_with_builders(4)
	var ada : Lord = world.lords[ADA]
	var point : int = Builders.improvable(ada, Jobs.FARMER, world)[0]
	for kind : int in [Land.MID_FIELD, Land.RICH_FIELD]:
		check(Builders.improvable(ada, Jobs.FARMER, world).has(point), "can't become a %s" % Land.NAMES[kind])
		var site : Builders.Site = Builders._site_at(point, Jobs.FARMER, world)
		site.lord = ada
		Builders._finish(site, world)
		check_equal(world.points[point].kind, kind, "kind")
	check(not Builders.improvable(ada, Jobs.FARMER, world).has(point), "it can be made better a third time")
	check_equal(ada.improved[Jobs.FARMER], 2, "counted")


func test_lords_keep_the_next_wages() -> void:
	var world : World = _make_world_with_builders(10)
	var ada : Lord = world.lords[ADA]
	ada.coffers = ada.wages_due() + 12.0 #enough for two who want at least 5 coins
	Orders.apply(Orders.build_road(world.towns[0].region, Roads.UP_DOWN), ada)
	Builders.work(world)
	check_equal(world.road_work.values(), [2.0], "seasons of work she could pay for")
	check_near(world.towns[0].builder_fee, 6.0, "fee")
	check(ada.coffers >= ada.wages_due() and ada.building_unpaid, "%.1f coins are left" % ada.coffers)


func test_impossible_roads_are_dropped() -> void:
	var world : World = _make_world_with_builders(20)
	var ada : Lord = world.lords[ADA]
	for region : int in [-1, 9999, world.region_lord.find(BO)]:
		Orders.apply(Orders.build_road(region, Roads.UP_DOWN), ada)
	Builders.work(world)
	check_equal([ada.road_plans, ada.invested, world.roads.max()], [[] as Array[Vector2i], 0.0, Roads.NONE], "plans, coins, roads")


func test_builders_work_abroad_unless_trade_is_banned_and_lose_time_on_the_way() -> void:
	var world : World = _make_world_with_builders(10, make_world().lords[BO].city)
	var ada : Lord = world.lords[ADA]
	var region : int = world.towns[0].region
	var bos_city : Town = world.towns[world.lords[BO].city]
	Orders.apply(Orders.build_road(region, Roads.UP_DOWN), ada)
	world.lords[BO].bans.append(ADA)
	Builders.work(world)
	check_equal(world.road_work, {}, "work during a ban")
	check_equal(bos_city.builders_wanted, 0.0, "work for Bo's people during it")
	world.lords[BO].bans.clear()
	Builders.work(world)
	var share : float = Builders.share_left(bos_city, region, world)
	check(share < 1.0 and share > 0.5, "a builder from Bo's city does %.2f of a season's work" % share)
	check_near(world.road_work.values()[0], share * 10.0, "work done")
	check_equal(Builders.share_left(bos_city, bos_city.region, world), 1.0, "at home")


func test_people_have_their_own_land_made_better() -> void:
	var world : World = _make_world_with_builders(4)
	world.lords[ADA].coffers = 0.0
	var point : int = Builders.improvable(world.lords[ADA], Jobs.FARMER, world)[0]
	var farmers : Array = world.agents.filter(func(agent : Agent) -> bool: return agent.workplace == point)
	for farmer : Agent in farmers:
		farmer.skill[Jobs.FARMER] = 1.0
		farmer.coins = 200.0
	world.towns[farmers[0].town].usual_price[Goods.GRAIN] = 20.0
	var coins : float = total_coins(world)
	Builders.work(world)
	check_equal(world.points[point].kind, Land.MID_FIELD, "kind")
	check_equal(world.lord_of(world.towns[farmers[0].town]).improved_by_people, [1, 0], "counted")
	check(farmers.all(func(farmer : Agent) -> bool: return farmer.coins < 200.0), "somebody didn't pay")
	check_near(total_coins(world), coins, "all coins", 0.01)


func test_farmers_hire_as_many_as_they_can_pay_if_it_is_worth_it() -> void:
	for is_worth_it : bool in [true, false]:
		var world : World = _make_world_with_builders(4)
		world.lords[ADA].coffers = 0.0
		var point : int = Builders.improvable(world.lords[ADA], Jobs.FARMER, world)[0]
		for town in world.towns:
			town.usual_price[Goods.GRAIN] = 20.0 if is_worth_it else 0.5
		for agent in world.agents:
			if agent.workplace == point:
				agent.skill[Jobs.FARMER] = 1.0
				agent.coins = 15.0 + 6.0 #some meals, and together enough for two who want at least 5 coins
		Builders.work(world)
		check_near(world.points[point].improved, 2.0 if is_worth_it else 0.0, "seasons of work on the field")


func test_the_highest_bid_gets_the_builders_and_all_pay_the_same() -> void:
	for ada_pays_more : bool in [true, false]:
		var world : World = _make_world_with_builders(10)
		var bo : Lord = world.lords[BO]
		bo.coffers = 5000.0
		bo.builder_limit = 20.0 if ada_pays_more else 50.0
		Orders.apply(Orders.build_road(world.towns[0].region, Roads.UP_DOWN), world.lords[ADA])
		Orders.apply(Orders.build_road(world.region_lord.find(BO), Roads.UP_DOWN), bo)
		Builders.work(world)
		var winner : Lord = world.lords[ADA if ada_pays_more else BO]
		var loser : Lord = world.lords[BO if ada_pays_more else ADA]
		check(winner.invested > 0.0 and loser.invested == 0.0, "the winner paid %.1f, the other %.1f" % [winner.invested, loser.invested])
		check(loser.builders_missing > 0, "the other misses nobody")
		var fee : float = world.towns[0].builder_fee
		check(fee <= winner.builder_limit and fee >= 15.0, "the fee is %.1f" % fee)
		if not ada_pays_more:
			check(fee >= 30.0, "Ada offered 30 coins nearby, and the fee is %.1f" % fee)
		check_near(winner.invested, fee * 10.0, "all pay the same")


func test_people_become_builders_while_there_is_work() -> void:
	var world : World = _make_world_with_builders(0)
	var ada : Lord = world.lords[ADA]
	ada.improvements[Jobs.FARMER] = 5
	Builders.work(world)
	check_near(world.towns[0].builders_wanted, 20.0, "seasons of work")
	Work.choose(world)
	check(_builders(world).size() >= 5, "only %d builders" % _builders(world).size())
	for town in world.towns:
		town.builders_wanted = 0.0
	Work.choose(world)
	check(_builders(world).is_empty(), "%d are still builders" % _builders(world).size())
