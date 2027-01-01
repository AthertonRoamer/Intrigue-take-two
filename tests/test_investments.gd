extends TestCase

##What a lord pays for so his people earn more: better land and lessons.


func _make_played_world(lord_names : Array[String] = ["Ada"]) -> World:
	var world : World = make_world(lord_names)
	play(world, 4, 0.05)
	world.lords[0].coffers = 5000.0
	return world


func test_improved_land_pays_those_who_work_it_and_gives_more() -> void:
	for job in Places.JOBS:
		var world : World = _make_played_world()
		var lord : Lord = world.lords[0]
		var point : int = Investments.improvable(lord, job, world)[0]
		var workers : Array[Agent] = world.agents.filter(func(agent : Agent) -> bool: return agent.workplace == point)
		var coins : Array = workers.map(func(agent : Agent) -> float: return agent.coins)
		var made : float = Work.output(workers[0], world)
		var all_coins : float = total_coins(world)
		lord.improvements[job] = 1
		Investments.pay(world)
		var cost : float = Investments.improvement_cost(job, world.settings)
		check_equal(world.points[point].kind, Jobs.LAND[job][0], "kind")
		for i in workers.size():
			check_near(workers[i].coins - coins[i], cost / workers.size(), "pay of each worker")
		check_near(Work.output(workers[0], world), made * world.settings.rich_boost, "output")
		check_near(lord.coffers, 5000.0 - cost, "coffers")
		check_equal([lord.improved[job], lord.invested], [1, cost], "counted")
		check_near(total_coins(world), all_coins, "all coins", 0.01)


func test_only_worked_land_of_his_own_is_improved_near_the_city_first() -> void:
	var world : World = _make_played_world(["Ada", "Bo"])
	var found : Array[int] = Investments.improvable(world.lords[0], Jobs.FARMER, world)
	check(found.size() > 50, "only %d fields" % found.size())
	for point in found:
		check(world.points[point].kind == Land.FIELD and world.points[point].workers > 0 and world.region_lord[point / World.POINTS_PER_REGION] == 0, "point %d" % point)
	check_equal(world.points[found[0]].workers, world.settings.field_workers, "workers on the first")
	var city : Vector2i = world.cell_of(world.towns[0].region)
	check(city.distance_to(world.cell_of(found[0] / World.POINTS_PER_REGION)) < city.distance_to(world.cell_of(found[-1] / World.POINTS_PER_REGION)), "the last is as near as the first")


func test_lessons_pay_the_teacher_and_bring_the_apprentice_closer() -> void:
	var world : World = _make_played_world()
	var lord : Lord = world.lords[0]
	var lessons : Array = Investments.lessons(lord, Jobs.FARMER, world)
	check(lessons.size() > 3, "only %d lessons" % lessons.size())
	var people : Dictionary = {} #as a set
	for lesson in lessons:
		check_equal(lesson.teacher.town, lesson.apprentice.town, "town")
		check(lesson.teacher.skill[Jobs.FARMER] - lesson.apprentice.skill[Jobs.FARMER] >= world.settings.smallest_lesson, "the teacher hardly knows more")
		people[lesson.teacher] = true
		people[lesson.apprentice] = true
	check_equal(people.size(), lessons.size() * 2, "everybody is in one lesson")
	var first : Variant = lessons[0]
	var skill : float = first.apprentice.skill[Jobs.FARMER]
	var of_teacher : float = first.teacher.skill[Jobs.FARMER]
	var coins : float = first.teacher.coins
	var all_coins : float = total_coins(world)
	lord.apprenticeships[Jobs.FARMER] = 2
	Investments.pay(world)
	check_near(first.apprentice.skill[Jobs.FARMER], lerpf(skill, of_teacher, world.settings.lesson_gain), "skill")
	check_near(first.teacher.coins - coins, world.settings.lesson_cost, "fee")
	check_equal(lord.taught[Jobs.FARMER], 2, "people taught")
	check_near(total_coins(world), all_coins, "all coins", 0.01)


func test_the_next_wages_are_kept_back() -> void:
	var world : World = _make_played_world()
	var lord : Lord = world.lords[0]
	var cost : float = Investments.improvement_cost(Jobs.FARMER, world.settings)
	lord.coffers = lord.wages_due() + cost * 2.5
	lord.improvements[Jobs.FARMER] = 10
	lord.apprenticeships[Jobs.FARMER] = 1000
	Investments.pay(world)
	check_equal(lord.improved[Jobs.FARMER], 2, "fields")
	check(lord.taught[Jobs.FARMER] > 0 and lord.coffers >= lord.wages_due() - 0.01, "%d were taught, and %.1f coins are left" % [lord.taught[Jobs.FARMER], lord.coffers])
	lord.coffers = 0.0
	Investments.pay(world)
	check_equal(lord.coffers, 0.0, "empty coffers")


func test_people_count_on_open_apprenticeships() -> void:
	var world : World = _make_played_world()
	var farmer : Agent = world.residents(world.towns[0]).filter(func(agent : Agent) -> bool: return agent.job == Jobs.FARMER)[0]
	farmer.skill[Jobs.MINER] = 0.0
	var routes : Routes = Routes.new(world, true)
	var mine : int = world.points.find_custom(func(land : Land) -> bool: return land.kind == Land.MINE)
	var without : float = Work.prospects(farmer, Jobs.MINER, mine, routes, world)
	world.lords[0].apprenticeships[Jobs.MINER] = 1
	Investments.count_places(world)
	check(Work.prospects(farmer, Jobs.MINER, mine, routes, world) > without, "mining looks no better")
	world.lords[0].open_apprenticeships[Jobs.MINER] = 0
	check_near(Work.prospects(farmer, Jobs.MINER, mine, routes, world), without, "prospects once the places are taken")


func test_investing_makes_people_richer() -> void:
	var wealth : Array[float] = [0.0, 0.0]
	var grain : Array[float] = [0.0, 0.0]
	for case in 2:
		var world : World = make_world(["Ada"])
		if case == 1:
			Simulation.advance(world, {0: [Orders.set_improvements(Jobs.FARMER, 10), Orders.set_improvements(Jobs.MINER, 2), Orders.set_apprenticeships(Jobs.FARMER, 10)]})
		play(world, 30, 0.1)
		wealth[case] = world.history[-1].lords[0].wealth
		grain[case] = world.towns.reduce(func(sum : float, town : Town) -> float: return sum + town.produced[Goods.GRAIN], 0.0)
	check(wealth[1] > wealth[0] * 1.2, "%d coins with investments, %d without" % [wealth[1], wealth[0]])
	check(grain[1] > grain[0] * 1.1, "%d grain with investments, %d without" % [grain[1], grain[0]])


func test_investments_are_set_in_their_tab_and_reported() -> void:
	var world : World = make_world()
	world.lords[0].coffers = 5000.0
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var view : Dictionary = WorldView.for_lord(world, 0)
	view.map_editor = World.NOBODY
	screen._show_view(view)
	var tab : InvestTab = screen.get_node("%Invest")
	check_equal(tab.planned_orders(), [], "nothing changed yet")
	tab._squares[Jobs.FARMER].value = 3
	tab._people[Jobs.MINER].value = 2
	check_equal(tab.planned_orders(), [Orders.set_improvements(Jobs.FARMER, 3), Orders.set_apprenticeships(Jobs.MINER, 2)], "orders")
	check(screen.get_node("%InvestmentsLabel").get_parsed_text().contains("200 coins"), "the cost isn't shown")
	for season in 3:
		Simulation.advance(world, {0: tab.planned_orders()})
	check("\n".join(world.reports[0]).contains("You invested 200 coins: you made 3 fields high quality and had 2 apprentices taught."), str(world.reports[0]))
	screen.current_match.free()
