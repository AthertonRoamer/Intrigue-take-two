extends TestCase

##The tab about how every town is doing.


func _report(world : World, towns : Array) -> EconomyReport:
	var view : Dictionary = WorldView.for_lord(world, 0)
	return EconomyReport.new(view, EconomyReport.group_people(view), towns)


func test_the_whole_is_the_sum_of_the_towns() -> void:
	var world : World = make_world()
	play(world, 6, 0.1)
	var whole : EconomyReport = _report(world, range(world.towns.size()))
	var reports : Array = range(world.towns.size()).map(func(town : int) -> EconomyReport: return _report(world, [town]))
	for property : String in ["people", "hungry", "coins", "earned", "equipped", "clearing", "digging"]:
		var sum : float = reports.reduce(func(total : float, report : EconomyReport) -> float: return total + report.get(property), 0.0)
		check_near(whole.get(property), sum, property, 0.1)
	check_equal(whole.people, world.agents.size(), "people")
	check_equal(whole.seasons_ago, 4, "seasons to compare with")
	check_equal([whole.brought, whole.taken], [Goods.none(), Goods.none()], "trade with places outside the world")
	check(reports.any(func(report : EconomyReport) -> bool: return report.brought.max() > 0.0), "no town ever got anything from elsewhere")


func test_health_names_what_stands_out() -> void:
	var world : World = make_world(["Ada"])
	for i in 2:
		world.season += 1
		world.history.append(Stats.collect(world))
	for agent in world.agents:
		agent.hunger = 0.0
		agent.tool_life[agent.job] = 5
	check_equal(_report(world, [0]).health(), "Steady", "nothing wrong")
	for agent in world.residents(world.towns[0]):
		agent.hunger = 0.5
		agent.tool_life[agent.job] = 0
		agent.coins *= 0.5
	check_equal(_report(world, [0]).health(), "Hungry, getting poorer, short of tools", "everything wrong")
	check_equal(_report(world, [1]).health(), "Steady", "the next town")
	for agent in world.residents(world.towns[1]):
		agent.coins *= 2.0
	check_equal(_report(world, [1]).health(), "Getting richer", "twice the coins")


func test_the_best_paid_job() -> void:
	var world : World = make_world(["Ada"])
	check_equal(_report(world, [0]).best_paid(), Jobs.SOLDIER, "before anybody else earned anything")
	for agent in world.agents:
		agent.income = 50.0 if agent.job == Jobs.SMITH else 5.0
	check_equal(_report(world, [0]).best_paid(), Jobs.SMITH, "where smiths earn the most")


func test_who_is_hungry() -> void:
	var world : World = make_world(["Ada"])
	for agent in world.agents:
		agent.hunger = 0.0
	check_equal(_report(world, [0]).who_is_hungry(), "nobody", "when all have eaten")
	var people : Array[Agent] = world.residents(world.towns[0])
	people.filter(func(agent : Agent) -> bool: return agent.job == Jobs.FARMER)[0].hunger = 1.0
	for miner : Agent in people.filter(func(agent : Agent) -> bool: return agent.job == Jobs.MINER).slice(0, 3):
		miner.hunger = 0.5
	check_equal(_report(world, [0]).who_is_hungry(), "3 miners, 1 farmer", "in the city")
	check(_report(world, [0]).describe("").contains("coins, 3 hungry ("), "the text leaves it out")
	check(_report(world, [0]).describe("").contains("hungry}: 3 miners, 1 farmer."), "the top of the text leaves it out")
	check_equal(_report(world, [1]).who_is_hungry(), "nobody", "in the next town")


func test_the_tab_shows_every_town_and_the_one_clicked() -> void:
	var world : World = make_world()
	var screen : Node = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var details : DebugDetails = screen.get_node("%Details")
	var table : StatsTable = screen.get_node("%Economies")
	details.current_tab = details.get_tab_idx_from_control(table.get_parent())
	for season in 3:
		var view : Dictionary = WorldView.for_lord(world, 1)
		view.map_editor = World.NOBODY
		screen._show_view(view)
		var info : String = screen.get_node("%EconomyInfo").get_parsed_text()
		check(info.begins_with("All together (Bo)" if season == 0 else "%s (Ada)" % world.towns[0].name), "the text is about %s" % info.get_slice("\n", 0))
		check_equal(table.get_root().get_child_count(), world.towns.size() + 3, "rows")
		table.get_root().get_child(world.lords.size() + 5).select(0)
		play(world, 1, 0.1)
	screen.current_match.free()
