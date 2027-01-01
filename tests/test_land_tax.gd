extends TestCase

##The property tax: who pays what, who loses their land, and who gets it.


##A world where only these two work, on the same field, and a square is worth 10 coins.
func _make_world_with_a_field() -> World:
	var world : World = make_world(["Ada"])
	world.towns[0].usual_price[Goods.GRAIN] = 10.0 / (world.settings.field_workers * world.settings.grain_yield)
	for agent in world.agents:
		world.move_worker(agent, Agent.NOWHERE)
	var point : int = Places.new(world).point_to_make(0, Jobs.FARMER)
	world.points[point].kind = Land.FIELD
	for agent in _farmers(world):
		agent.job = Jobs.FARMER
		agent.coins = 20.0
		world.move_worker(agent, point)
	world.lords[0].land_tax = 0.4
	return world


func _farmers(world : World) -> Array[Agent]:
	return world.agents.slice(0, 2)


func test_those_who_share_a_square_split_what_it_costs() -> void:
	var world : World = _make_world_with_a_field()
	var coins : float = total_coins(world)
	LandTax.collect(world)
	for farmer in _farmers(world):
		check_near(farmer.coins, 18.0, "half of 40% of 10 coins is paid")
	check_near(world.lords[0].land_tax_income, 4.0, "income")
	world.points[_farmers(world)[0].workplace].kind = Land.RICH_FIELD
	LandTax.collect(world)
	check_near(world.lords[0].land_tax_income, 4.0 + 4.0 * world.settings.rich_boost, "income with a rich field")
	check_near(total_coins(world), coins, "coins", 0.01)


func test_whoever_cannot_pay_loses_the_land() -> void:
	var world : World = _make_world_with_a_field()
	var poor : Agent = _farmers(world)[0]
	var rich : Agent = _farmers(world)[1]
	poor.coins = 0.5
	LandTax.collect(world)
	check_equal([poor.coins, poor.workplace, poor.has_lost_land], [0.0, Agent.NOWHERE, true], "coins, land, and whether he lost it")
	check(rich.workplace != Agent.NOWHERE and is_equal_approx(rich.coins, 18.0), "the other one stays, and doesn't pay for him")
	check_equal(world.points[rich.workplace].workers, 1, "workers left")
	check_equal(world.lords[0].land_lost, 1, "counted")


func test_the_best_earner_without_work_chooses_first() -> void:
	var world : World = make_world(["Ada"])
	play(world, 3, 0.05)
	var agents : Array[Agent] = []
	for agent in world.agents:
		if agent.job == Jobs.FARMER and agents.size() < 3:
			agents.append(agent)
			world.move_worker(agent, Agent.NOWHERE)
			agent.skill = [0.1 * agents.size(), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] as Array[float]
			agent.tool_life[Jobs.FARMER] = 0
			agent.stock = Goods.none()
	world.towns[agents[0].town].usual_price[Goods.IRON] = 0.0 #(so only farming counts)
	check_equal(Work._in_order(world), world.agents, "order while nobody lost land")
	agents[2].has_lost_land = true #the best of them
	var order : Array[Agent] = Work._in_order(world)
	check(order.find(agents[1]) < order.find(agents[0]), "the better farmer comes first")
	check_equal(order[-1], agents[2], "last")
	check_equal(order.size(), world.agents.size(), "everybody chooses")
	check(not agents[2].has_lost_land, "only once")


func test_an_empty_field_can_become_a_mine() -> void:
	var world : World = _make_world_with_a_field()
	var point : int = _farmers(world)[0].workplace
	check(not world.points[point].can_become(Land.MINE), "somebody farms there")
	for farmer in _farmers(world):
		world.move_worker(farmer, Agent.NOWHERE)
	check(world.points[point].can_become(Land.MINE) and not world.points[point].can_become(Land.FIELD), "what it can become")
	var miner : Agent = world.agents[0]
	miner.job = Jobs.MINER
	world.move_worker(miner, point)
	check_equal([world.points[point].kind, world.points[point].becoming], [Land.PASTURE, Land.MINE], "kind, and what it is becoming")


##People count it in when they choose their work, and more of them share a mine than a field.
func test_the_tax_weighs_more_on_a_field_than_on_a_mine() -> void:
	var world : World = make_world(["Ada"])
	var routes : Routes = Routes.new(world)
	var agent : Agent = world.agents[0]
	var lost : Dictionary = {}
	for job in Builders.JOBS:
		var point : int = Places.new(world).point_to_make(agent.town, job)
		world.points[point].kind = Jobs.LAND[job].back()
		world.lords[0].last_land_tax = 0.0
		lost[job] = Work.prospects(agent, job, point, routes, world)
		world.lords[0].last_land_tax = 0.15
		lost[job] -= Work.prospects(agent, job, point, routes, world)
	check(lost[Jobs.MINER] > 0.0 and lost[Jobs.FARMER] > lost[Jobs.MINER] * 1.5, "what it costs by job: %s" % lost)


func test_the_tax_is_set_in_the_laws_tab() -> void:
	var world : World = make_world()
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var view : Dictionary = WorldView.for_lord(world, 0)
	view.map_editor = World.NOBODY
	screen._show_view(view)
	var tab : LawsTab = screen.get_node("%Laws")
	check_equal(tab.planned_orders(), [], "nothing changed yet")
	screen.get_node("%LandTax").value = 10.0
	check_equal(tab.planned_orders(), [Orders.set_land_tax(0.1)], "orders")
	check(screen.get_node("%LandTaxLabel").get_parsed_text().contains("10%"), "the label doesn't follow")
	screen.current_match.free()
