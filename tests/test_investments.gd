extends TestCase

##What a lord pays for so his people earn more: which land is made better, see also Builders, and the tab for it. See also Teachers.


func _make_played_world(lord_names : Array[String] = ["Ada"]) -> World:
	var world : World = make_world(lord_names)
	play(world, 4, 0.05)
	world.lords[0].coffers = 5000.0
	return world


func test_only_worked_land_of_his_own_is_improved_near_the_city_first() -> void:
	var world : World = _make_played_world(["Ada", "Bo"])
	var found : Array[int] = Builders.improvable(world.lords[0], Jobs.FARMER, world)
	check(found.size() > 50, "only %d fields" % found.size())
	for point in found:
		check(world.points[point].kind in [Land.FIELD, Land.MID_FIELD] and world.points[point].workers > 0 and world.region_lord[point / World.POINTS_PER_REGION] == 0, "point %d" % point)
	check_equal(world.points[found[0]].workers, world.settings.field_workers, "workers on the first")
	var city : Vector2i = world.cell_of(world.towns[0].region)
	check(city.distance_to(world.cell_of(found[0] / World.POINTS_PER_REGION)) < city.distance_to(world.cell_of(found[-1] / World.POINTS_PER_REGION)), "the last is as near as the first")


func test_better_land_feeds_more_people() -> void:
	var grain : Array[float] = [0.0, 0.0]
	for case in 2:
		var world : World = make_world(["Ada"])
		if case == 0:
			world.settings.field_builders = 1000000 #nobody can pay for that many
		play(world, 30, 0.1)
		grain[case] = world.towns.reduce(func(sum : float, town : Town) -> float: return sum + town.produced_in_all[Goods.GRAIN], 0.0)
	check(grain[1] > grain[0] * 1.05, "%d grain with better fields, %d without" % [grain[1], grain[0]])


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
	tab._researchers[Jobs.MINER].value = 1
	tab._limit.value = 60.0
	check_equal(tab.planned_orders(), [Orders.set_hire_limit(60.0), Orders.set_improvements(Jobs.FARMER, 3), Orders.set_apprenticeships(Jobs.MINER, 2), Orders.set_research(Jobs.MINER, 1)], "orders")
	check(screen.get_node("%InvestmentsLabel").get_parsed_text().contains("This takes 12 builders and 2 teachers, and at most 804 coins."), screen.get_node("%InvestmentsLabel").get_parsed_text())
	var heard : String = ""
	for season in 5:
		Simulation.advance(world, {0: tab.planned_orders()})
		heard += "\n".join(world.reports[0])
	for words : String in ["coins: you made 3 fields better"]:
		check(heard.contains(words), "nothing like '%s' in: %s" % [words, heard])
	screen.current_match.free()
