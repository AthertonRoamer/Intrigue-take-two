extends TestCase

##A lord with a new and a half worn plow, asking 10 for one as good as new.
func _make_world() -> World:
	var world : World = make_world_with_loans()
	for life in [4, 8]:
		Equipment.add(Jobs.FARMER, life, world.lords[0])
	world.lords[0].equipment_price[Jobs.FARMER] = 10.0
	for agent in world.agents:
		agent.tool_life = [1, 1, 1, 1, 1] as Array[int]
	for town in world.towns:
		town.price[Goods.GRAIN] = 20.0
	return world


func _take_plow(town : int, coins : float, world : World) -> Agent:
	var agent : Agent = world.agents.filter(func(someone : Agent) -> bool:
		return someone.town == town and someone.job == Jobs.FARMER and Work.has_work(someone, world) and someone.tool_life[Jobs.FARMER] > 0)[0]
	agent.tool_life[Jobs.FARMER] = 0
	agent.coins = coins
	return agent


func test_people_buy_the_best_they_can_pay() -> void:
	var world : World = _make_world()
	var coffers : float = world.lords[0].coffers
	var before : float = total_coins(world)
	var agent : Agent = _take_plow(0, 40.0, world)
	var meal : float = 20.0 * world.settings.meal
	agent.coins = 6.0 + meal #they keep the price of a meal
	before += agent.coins - 40.0
	Equipment.sell(world)
	check_equal(agent.tool_life[Jobs.FARMER], 4, "the half worn plow")
	check_near(agent.coins, 1.0 + meal, "coins left")
	check_near(world.lords[0].coffers - coffers, 5.0, "coffers")
	check_equal(world.lords[0].equipment[Jobs.FARMER], [8], "plows left")
	check_near(total_coins(world), before, "coins in all", 0.01)


func test_nobody_buys_what_is_kept_or_too_dear() -> void:
	for price : float in [0.0, 5000.0]:
		var world : World = _make_world()
		_take_plow(0, 9999.0, world)
		world.lords[0].equipment_price[Jobs.FARMER] = price
		Equipment.sell(world)
		check_equal(world.lords[0].equipment[Jobs.FARMER].size(), 2, "plows left at %d" % price)
	var with_iron : World = _make_world()
	_take_plow(0, 9999.0, with_iron)
	with_iron.towns[0].offered[Goods.PLOW] = 50.0
	with_iron.towns[0].price[Goods.PLOW] = 1.0
	Equipment.sell(with_iron)
	check_equal(with_iron.lords[0].equipment[Jobs.FARMER].size(), 2, "plows left when new ones are cheaper")


func test_villagers_come_to_the_city_to_buy() -> void:
	var world : World = _make_world()
	var agent : Agent = _take_plow(1, 50.0, world)
	Equipment.sell(world)
	check_equal(agent.tool_life[Jobs.FARMER], 0, "nothing to buy at home")
	Equipment.plan_visits(world)
	check_equal(agent.destination, 0, "destination")
	Merchants.travel(world)
	Equipment.sell(world)
	check_equal(agent.tool_life[Jobs.FARMER], 8, "the new plow")


func test_a_loan_can_buy_from_the_lord() -> void:
	var world : World = _make_world()
	var agent : Agent = _take_plow(0, 0.0, world)
	world.lords[0].coffers = 100.0
	world.lords[0].soldiers_wanted = 0 #(wages come first)
	world.lords[0].loan_fund = 100.0
	Loans.lend(world)
	check(agent.loan != null, "no loan")
	Equipment.sell(world)
	check_equal(agent.tool_life[Jobs.FARMER], 8, "the new plow")
	Loans.collect(world)
	check_near(agent.loan.principal, 10.0, "owed")
	check(agent.loan.has_tool, "the loan paid for it")


func test_equipment_tab_shows_and_orders() -> void:
	var world : World = _make_world()
	var screen : Node = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var tab : EquipmentTab = screen.get_node("%EquipmentTab")
	tab.show_view(WorldView.for_lord(world, 0))
	check_equal([tab._owned[Jobs.FARMER].text, tab._life[Jobs.FARMER].text], ["2", "75%"], "plows")
	check_equal(tab.planned_orders(), [], "orders without touching anything")
	var economy : EconomyTab = screen.get_node("%Economy")
	screen.get_node("%Tabs").current_tab = 1
	world.lords[0].trade_amount[Goods.IRON] = 5.0
	economy.show_view(WorldView.for_lord(world, 0))
	check_equal(economy.planned_orders(), [], "orders of the hidden tab")
	tab._price[Jobs.MERCHANT].value = 12.0
	check_equal(tab.planned_orders(), [Orders.set_equipment_price(Jobs.MERCHANT, 12.0)], "orders")
	screen.current_match.free()
