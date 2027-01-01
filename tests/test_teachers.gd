extends TestCase

##Teachers: who learns from them and what it costs, research, and who becomes one.

const ADA : int = 0
const BO : int = 1
const TRADE : int = Jobs.FARMER


##Farmers of the first town with fields, some of them teachers now, and nobody has a coin but Ada.
func _make_world_with_teachers(skills : Array[float]) -> World:
	var world : World = make_world()
	give_fields(world)
	for agent in world.agents:
		agent.coins = 0.0
		agent.skill[agent.job] = 0.5
	for town in world.towns:
		town.price[Goods.GRAIN] = 1.0
		town.usual_price[Goods.GRAIN] = 5.0
		town.lesson_fee.fill(2.0)
	for skill in skills:
		var teacher : Agent = _farmers(world)[0]
		Work.change_job(teacher, Jobs.TEACHER, Agent.NOWHERE, world)
		teacher.teaches = TRADE
		teacher.skill[TRADE] = skill
	world.lords[ADA].coffers = 1000.0
	world.lords[ADA].hire_limit = 20.0
	return world


func _farmers(world : World, town : int = 0) -> Array:
	return world.residents(world.towns[town]).filter(func(agent : Agent) -> bool: return agent.job == TRADE)


func _teachers(world : World) -> Array:
	return world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.TEACHER)


func test_a_lord_pays_for_those_who_know_least() -> void:
	var world : World = _make_world_with_teachers([1.0])
	var ada : Lord = world.lords[ADA]
	var newcomers : Array = _farmers(world).slice(2, 5)
	for agent : Agent in newcomers:
		agent.skill[TRADE] = 0.1
	var coins : float = total_coins(world)
	ada.apprenticeships[TRADE] = 3
	Teachers.work(world)
	for agent : Agent in newcomers:
		check_near(agent.skill[TRADE], lerpf(0.1, 1.0, world.settings.lesson_gain), "skill after the lesson")
	check_near(_farmers(world)[0].skill[TRADE], 0.5, "skill of one who wasn't taught")
	check_equal([ada.taught[TRADE], ada.lessons_missing], [3, 0], "counted")
	check_near(_teachers(world)[0].income, ada.invested, "what the teacher got")
	check_near(ada.invested, 2.0 * 3, "what Ada paid: the usual fee")
	check_near(total_coins(world), coins, "all coins", 0.01)


func test_a_class_holds_five() -> void:
	var world : World = _make_world_with_teachers([1.0])
	var ada : Lord = world.lords[ADA]
	ada.apprenticeships[TRADE] = 8
	Teachers.work(world)
	check_equal([ada.taught[TRADE], ada.lessons_missing], [world.settings.class_size, 8 - world.settings.class_size], "taught and left")
	check_near(ada.invested, 20.0, "a full class that more want to get into costs what she offers")


func test_people_pay_for_themselves_if_it_earns_them_more() -> void:
	var world : World = _make_world_with_teachers([1.0])
	var farmer : Agent = _farmers(world)[0]
	var master : Agent = _farmers(world)[1]
	master.skill[TRADE] = 0.95
	farmer.coins = 50.0
	master.coins = 50.0
	Teachers.work(world)
	check_near(farmer.skill[TRADE], 0.75, "skill")
	check_near(farmer.coins, 48.0, "coins")
	check_near(master.coins, 50.0, "one who has little to learn keeps his coins")
	check_equal([world.lords[ADA].invested, world.lords[ADA].taught[TRADE]], [0.0, 0], "nothing to do with the lord")


func test_research_goes_beyond_mastery_and_gets_harder() -> void:
	var world : World = _make_world_with_teachers([1.0])
	var ada : Lord = world.lords[ADA]
	var teacher : Agent = _teachers(world)[0]
	ada.research[TRADE] = 2
	Teachers.work(world)
	check_near(teacher.skill[TRADE], 1.0 + world.settings.research_gain, "skill")
	check_near(teacher.coins, 20.0, "pay")
	check_equal([ada.researched[TRADE], ada.teachers_missing, teacher.taught_in], [1, 1, Agent.NOWHERE], "counted")
	check(Teachers.progress(1.5, world.settings) < Teachers.progress(1.0, world.settings) / 3.0, "it stays as easy")
	Work.produce(world)
	check_near(teacher.skill[TRADE], 1.0 + world.settings.research_gain, "skill, which a teacher keeps")
	check_near(Work.practised(1.2, world.settings), 1.2, "practice beyond mastery")


func test_what_research_found_can_be_taught() -> void:
	var world : World = _make_world_with_teachers([1.4])
	var farmer : Agent = _farmers(world)[0]
	farmer.skill[TRADE] = 1.0
	var before : float = Work.output(farmer, world)
	farmer.coins = 50.0
	Teachers.work(world)
	check_near(farmer.skill[TRADE], 1.2, "skill")
	check(Work.output(farmer, world) > before * 1.05, "the farmer grows no more")


func test_teachers_take_what_pays_better() -> void:
	for limit : float in [5.0, 60.0]:
		var world : World = _make_world_with_teachers([1.0])
		world.lords[ADA].research[TRADE] = 1
		world.lords[ADA].hire_limit = limit
		for farmer : Agent in _farmers(world):
			farmer.coins = 50.0
		Teachers.work(world)
		check_equal(world.lords[ADA].researched[TRADE], int(limit == 60.0), "research at %d coins" % limit)
		check_equal(_teachers(world)[0].taught_in == Agent.NOWHERE, limit == 60.0, "no class at %d coins" % limit)


func test_they_teach_in_other_countries_unless_trade_is_banned() -> void:
	for is_banned : bool in [false, true]:
		var world : World = _make_world_with_teachers([1.0])
		var bo : Lord = world.lords[BO]
		bo.coffers = 1000.0
		bo.hire_limit = 60.0
		bo.research[TRADE] = 1
		if is_banned:
			world.lords[ADA].bans.append(BO)
		Teachers.work(world)
		check_equal(bo.researched[TRADE], int(not is_banned), "research for Bo, banned: %s" % is_banned)


func test_the_next_wages_are_kept_back() -> void:
	var world : World = _make_world_with_teachers([1.0, 1.0, 1.0])
	var ada : Lord = world.lords[ADA]
	ada.coffers = ada.wages_due() + 45.0
	ada.research[TRADE] = 3
	Teachers.work(world)
	check_equal(ada.researched[TRADE], 2, "researchers paid")
	check(ada.coffers >= ada.wages_due(), "%.1f coins are left" % ada.coffers)


func test_people_become_teachers_when_it_pays() -> void:
	var world : World = _make_world_with_teachers([])
	var farmer : Agent = _farmers(world)[0]
	farmer.skill[TRADE] = 1.0
	var beginner : Agent = _farmers(world)[1]
	Teachers.work(world)
	Teachers.count(world)
	check_near(Teachers.prospects(farmer, world), 0.0, "prospects while nobody wants one")
	world.lords[ADA].research[TRADE] = 1
	Teachers.work(world)
	Teachers.count(world)
	check_near(Teachers.prospects(farmer, world), 20.0 * world.settings.planning_seasons, "prospects once Ada pays")
	check_equal(Teachers.best_trade(beginner, world), Jobs.NONE, "what somebody with half the skill can teach")
	world.teachers[TRADE] = [1.1]
	check_near(Teachers.prospects(farmer, world), 0.0, "prospects when somebody better is there for it")


func test_people_count_on_open_apprenticeships() -> void:
	var world : World = _make_world_with_teachers([1.0])
	var miner : Agent = _farmers(world)[0]
	Work.change_job(miner, Jobs.MINER, Agent.NOWHERE, world)
	miner.skill[TRADE] = 0.0
	Teachers.count(world)
	check_near(Teachers.expected_skill(miner, TRADE, world), 0.0, "skill without")
	world.lords[ADA].apprenticeships[TRADE] = 1
	Teachers.count(world)
	check_near(Teachers.expected_skill(miner, TRADE, world), world.settings.lesson_gain, "skill with a lesson")
	world.lords[ADA].open_apprenticeships[TRADE] = 0
	check_near(Teachers.expected_skill(miner, TRADE, world), 0.0, "skill once the places are taken")


func test_teachers_live_from_it_in_a_whole_game() -> void:
	var world : World = make_world(["Ada"])
	var coins : float = total_coins(world)
	var hired : int = 0
	for season in 20:
		Simulation.advance(world, {ADA: [Orders.set_research(TRADE, 2), Orders.set_apprenticeships(TRADE, 10)]})
		hired += _teachers(world).filter(func(agent : Agent) -> bool: return agent.is_hired).size()
	check(hired > 40, "only %d seasons of work for teachers" % hired)
	check(world.agents.any(func(agent : Agent) -> bool: return agent.skill[TRADE] > 1.02), "nobody got beyond mastery")
	check_near(total_coins(world), coins, "all coins", 0.1)
