extends TestCase

const FAR_TOWN : int = 5 #Bo's city, in a world of two lords


##A merchant with a cart in Ada's city, who buys first in a world with the given iron prices at home and in Bo's city.
func _make_merchant(world : World, iron_here : float, iron_there : float) -> Agent:
	for town in world.towns:
		town.price = [5.0, iron_here, 20.0]
		town.traded = [50.0, 50.0, 0.0]
		town.offered = [50.0, 50.0, 0.0]
	world.towns[FAR_TOWN].price[Goods.IRON] = iron_there
	var agent : Agent = world.agents[0]
	world.move_worker(agent, Agent.NOWHERE)
	agent.job = Jobs.MERCHANT
	agent.coins = 500.0
	agent.tool_life[Jobs.MERCHANT] = 20
	return agent


func test_meals_in_other_towns_are_told_apart() -> void:
	var world : World = make_world(["Ada"])
	var traveller : Agent = world.agents[0]
	var home : Town = world.towns[traveller.town]
	traveller.place = (home.id + 1) % world.towns.size()
	Simulation._eat(world)
	check_near(home.eaten_away, 1.0, "eaten away")
	check_near(home.consumed[Goods.GRAIN], world.residents(home).size(), "eaten in all")
	home.start_season()
	check_equal(home.eaten_away, 0.0, "a new season")


func _arrive(world : World, agent : Agent) -> int: #returns how many markets later
	for i in 20:
		Merchants.travel(world)
		if not agent.is_travelling():
			return i + 1
	return 0


func test_distance_counts_diagonal_steps_as_longer() -> void:
	var world : World = make_world()
	var a : Town = Town.new()
	var b : Town = Town.new()
	a.region = 0
	for case in [[3, 3.0, 2], [world.size.x * 2 + 2, 2.0 * sqrt(2.0), 2], [world.size.x + 3, 2.0 + sqrt(2.0), 2], [1, 1.0, 1]]:
		b.region = case[0]
		check_near(world.distance_between(a, b), case[1], "regions to %d" % case[0])
		check_equal(world.rounds_between(a, b), case[2], "markets to %d" % case[0])


func test_short_trips_can_be_made_several_times_a_season() -> void:
	var world : World = make_world()
	play(world, 30, 0.2)
	var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.MERCHANT)[0]
	var arrivals : int = 0
	for i in world.settings.market_rounds:
		if not agent.is_travelling():
			agent.destination = (agent.place + 1) % world.towns.size()
		var before : int = agent.place
		Merchants.travel(world)
		arrivals += int(agent.place != before)
	check(arrivals > 1, "%d arrivals" % arrivals)


func test_lord_spreads_his_order_over_the_season() -> void:
	var world : World = make_world(["Ada"])
	var ada : Lord = world.lords[0]
	play(world, 5, 0.3)
	ada.start_season()
	ada.trade_amount[Goods.GRAIN] = 12.0
	ada.trade_limit[Goods.GRAIN] = 30.0
	world.markets_left = 4
	Trade.run(world)
	check_near(ada.stockpile[Goods.GRAIN], 3.0, "after the first of four markets", 0.01)
	world.markets_left = 1
	Trade.run(world)
	check_near(ada.stockpile[Goods.GRAIN], 12.0, "after the last one", 0.01)


func test_merchant_buys_cheap_and_sells_dear_some_markets_later() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 4.0, 60.0)
	for miner in world.residents(world.towns[0]):
		miner.stock[Goods.IRON] = 5.0
	agent.stock[Goods.IRON] = 0.0
	Trade.run(world)
	check(agent.cargo.amount > 1.0 and agent.cargo.good == Goods.IRON, "bought %s" % agent.cargo.amount)
	check_equal(agent.cargo.origin, 0, "bought in Ada's city")
	world.towns[FAR_TOWN].price[Goods.IRON] = 60.0
	Merchants.plan(world)
	check_equal(agent.destination, FAR_TOWN, "destination")
	check_equal(agent.place, 0, "still in the first town")
	check_equal(_arrive(world, agent), world.rounds_between(world.towns[0], world.towns[FAR_TOWN]), "markets until he arrives")
	check_equal(agent.place, FAR_TOWN, "arrives")
	check_equal(agent.tool_life[Jobs.MERCHANT], 20 - world.cart_wear(world.towns[0], world.towns[FAR_TOWN]), "the cart wears by the regions crossed")


func test_poor_merchants_buy_part_of_a_load() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 10.0, 60.0)
	agent.coins = 35.0
	var bids : Array[Market.Order] = []
	var asks : Array[Market.Order] = [Market.Order.new(10.0, 100.0)]
	Merchants.bid(agent, world.towns[0], 0.0, bids, {"good": Goods.IRON, "value": 50.0}, world)
	var price : float = Market.clear(bids, asks, 10.0).price
	check_near(agent.cargo.amount, 3.0, "as much as 35 coins pay for at 10 each")
	check_near(agent.coins, 35.0 - 3.0 * price, "coins left")


func test_merchants_who_stay_say_why() -> void:
	var details : DebugDetails = load("res://game/ui/match_screen.tscn").instantiate().get_node("%Details")
	details._view = {"towns": [{"name": "Aldmoor", "price": [9.0, 9.0]}]}
	var agent : Dictionary = {"tool_life": [0, 0, 5], "place": 0, "destination": 0, "cargo": 0.0, "coins": 5.0, "missed_good": Goods.GRAIN}
	check_equal(details._merchant_plan(agent), "stays, can't afford grain", "poor")
	agent.coins = 50.0
	check_equal(details._merchant_plan(agent), "stays, nobody sells grain", "rich")
	agent.missed_good = Agent.NOWHERE
	check_equal(details._merchant_plan(agent), "stays, no trip pays", "nothing worth buying")
	details.owner.free()


func test_starving_merchants_still_buy_a_cart() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 1.0, 60.0)
	agent.tool_life[Jobs.MERCHANT] = 0
	agent.stock = Goods.none()
	agent.coins = 28.0
	var town : Town = world.towns[0]
	town.price[Goods.GRAIN] = 40.0
	for case : Array in [[0.0, 28.0, "nobody sells meals"], [10.0, 28.0, "meals are too dear"], [10.0, 45.0, "a meal can be had"]]:
		town.traded[Goods.GRAIN] = case[0]
		agent.coins = case[1]
		check_near(Trade.meal_money(agent, town, world.settings), 40.0 if case[1] > 40.0 else 0.0, case[2])
	town.traded[Goods.GRAIN] = 0.0
	agent.job = Jobs.FARMER
	check_near(Trade.meal_money(agent, town, world.settings), 40.0, "others save for food")
	agent.job = Jobs.MERCHANT
	agent.coins = 28.0
	var bids : Array[Market.Order] = []
	var asks : Array[Market.Order] = [Market.Order.new(1.0, 5.0)]
	Trade._order_iron(agent, town, bids, asks, Routes.new(world), world)
	Market.clear(bids, asks, 1.0)
	check_near(agent.stock[Goods.IRON], world.settings.cart_iron, "iron for a cart")


func test_merchants_without_a_cart_walk_to_where_iron_is_sold() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 1.0, 5.0)
	agent.tool_life[Jobs.MERCHANT] = 0
	agent.stock[Goods.IRON] = 0.0
	agent.coins = 40.0
	for town in world.towns:
		town.offered[Goods.IRON] = 0.0
	world.towns[FAR_TOWN].price[Goods.GRAIN] = 12.0 #so there is something else to haul
	Merchants.plan(world)
	check_equal(agent.destination, 0, "nobody sells iron anywhere")
	world.towns[FAR_TOWN].offered[Goods.IRON] = 10.0
	Merchants.plan(world)
	check_equal(agent.destination, FAR_TOWN, "to the only town that sells iron")
	_arrive(world, agent)
	check_equal(agent.place, FAR_TOWN, "arrives without a cart")
	world.residents(world.towns[FAR_TOWN])[0].stock[Goods.IRON] = 30.0
	Trade.run(world)
	Simulation._make_tools(world)
	check(Merchants.can_haul(agent), "makes a cart there")


func test_people_judge_hauling_by_what_they_can_buy() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 1.0, 5.0)
	var rich : float = Merchants.prospects(agent, Routes.new(world), world)
	agent.coins = 8.0
	var poor : float = Merchants.prospects(agent, Routes.new(world), world)
	check(poor > 0.0 and poor < rich, "poor %.1f, rich %.1f" % [poor, rich])
	agent.coins = 500.0
	for town in world.towns:
		town.offered = Goods.none()
	check_near(Merchants.prospects(agent, Routes.new(world), world), 0.0, "with nothing for sale")


func test_a_cart_takes_less_iron_than_a_plow() -> void:
	var world : World = make_world()
	var merchant : Agent = _make_merchant(world, 1.0, 5.0)
	var farmer : Agent = world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.FARMER)[0]
	for agent : Agent in [merchant, farmer]:
		agent.tool_life[agent.job] = 0
		agent.stock[Goods.IRON] = world.settings.cart_iron
	Simulation._make_tools(world)
	check(Merchants.can_haul(merchant), "enough for a cart")
	check_near(merchant.stock[Goods.IRON], 0.0, "iron left")
	check_equal(farmer.tool_life[Jobs.FARMER], 0, "not enough for a plow")


func test_merchants_without_a_cart_stay_if_iron_is_too_dear() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 1.0, 60.0)
	agent.tool_life[Jobs.MERCHANT] = 0
	agent.stock[Goods.IRON] = 0.0
	agent.coins = 10.0
	world.towns[FAR_TOWN].offered[Goods.IRON] = 10.0
	Merchants.plan(world)
	check_equal(agent.destination, 0, "destination")


func test_prices_can_ruin_a_trip() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 4.0, 4.0)
	agent.place = FAR_TOWN
	agent.cargo.good = Goods.IRON
	agent.cargo.amount = 5.0
	agent.cargo.unit_cost = 90.0
	agent.cargo.origin = 0
	agent.tool_life[Jobs.MERCHANT] = 0 #can't take it anywhere else
	world.lords[1].trade_amount[Goods.IRON] = 50.0
	world.lords[1].trade_limit[Goods.IRON] = 8.0
	world.lords[1].coffers = 1000.0
	Trade.run(world)
	check_near(agent.cargo.amount, 0.0, "cargo left")
	check(agent.income < 0.0, "income is %s" % agent.income)
	var logged : Dictionary = world.trade_log.last_season[Vector3i(0, FAR_TOWN, Goods.IRON)]
	check_near(logged.units, 5.0, "units in the trade log")
	check_near(logged.profit, agent.income, "profit in the trade log")


func test_trade_log_adds_up() -> void:
	var world : World = make_world()
	var seasons : float = 0.0
	var foreign : float = 0.0
	var imports : float = 0.0
	for i in 30:
		play(world, 1, 0.2)
		for route : Vector3i in world.trade_log.last_season:
			var units : float = world.trade_log.last_season[route].units
			seasons += units
			if world.lord_of(world.towns[route.x]) != world.lord_of(world.towns[route.y]):
				foreign += units
		for lord in world.lords:
			imports += lord.imports[Goods.GRAIN] + lord.imports[Goods.IRON]
	var total : float = 0.0
	for route : Vector3i in world.trade_log.whole_game:
		total += world.trade_log.whole_game[route].units
	check(total > 0.0, "nothing was traded")
	check_near(seasons, total, "all seasons together", 0.01)
	check_near(foreign, imports, "sales between lords, against their imports", 0.01)


func test_debug_tables_show_every_merchant_and_route() -> void:
	var world : World = make_world()
	play(world, 25, 0.2)
	var screen : Node = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var details : DebugDetails = screen.get_node("%Details")
	details.show_view(WorldView.for_lord(world, 0))
	details.current_tab = details.get_tab_idx_from_control(screen.get_node("%Merchants"))
	var merchants : int = world.history[-1].lords[0].merchants + world.history[-1].lords[1].merchants
	check(merchants > 0, "nobody trades")
	check_equal(screen.get_node("%Merchants").get_root().get_child_count(), merchants, "merchants listed")
	details.current_tab = details.get_tab_idx_from_control(screen.get_node("%People"))
	var people : Array[TreeItem] = screen.get_node("%People").get_root().get_children()
	check_equal(people.size(), world.agents.size(), "people listed")
	var farmers : int = world.history[-1].lords[0].farmers + world.history[-1].lords[1].farmers
	for i in people.size():
		check_equal(people[i].get_text(2) == "farmer", i >= people.size() - farmers, "farmers come last, row %d" % i)
	details.current_tab = details.get_tab_idx_from_control(screen.get_node("%Trade"))
	check(screen.get_node("%Trade").get_root().get_child_count() >= world.trade_log.whole_game.size(), "routes listed")
	screen.current_match.free()


func test_tariff_goes_to_the_lord_on_foreign_goods_only() -> void:
	for origin in [0, 1]:
		var world : World = make_world()
		var agent : Agent = _make_merchant(world, 4.0, 4.0)
		agent.tool_life[Jobs.MERCHANT] = 0
		agent.place = FAR_TOWN
		agent.cargo.good = Goods.IRON
		agent.cargo.amount = 5.0
		agent.cargo.origin = FAR_TOWN * origin #a town of that lord
		var bo : Lord = world.lords[1]
		bo.tariff[Goods.IRON] = 0.5
		bo.trade_amount[Goods.IRON] = 50.0
		bo.trade_limit[Goods.IRON] = 8.0
		bo.coffers = 1000.0
		Trade.run(world)
		var price : float = world.towns[FAR_TOWN].price[Goods.IRON]
		if origin == 0:
			check_near(bo.tariff_income, 2.5 * price, "tariff on foreign iron", 0.01)
			check_near(bo.imports[Goods.IRON], 5.0, "imports")
		else:
			check_near(bo.tariff_income, 0.0, "tariff on his own iron")
			check_near(bo.imports[Goods.IRON], 0.0, "imports of his own iron")


func test_full_tariff_shuts_foreign_goods_out() -> void:
	var world : World = make_world()
	for i in 30:
		Simulation.advance(world, {0: [Orders.set_tariff(Goods.GRAIN, 1.0), Orders.set_tariff(Goods.IRON, 1.0)]})
		check_equal(world.lords[0].imports, Goods.none(), "imports in season %d" % (i + 1))


func test_lands_with_different_strengths_trade_and_tariffs_cut_it() -> void:
	var free : float = 0.0
	var taxed : float = 0.0
	for game_seed in 4:
		free += _iron_imports(game_seed, 0.0)
		taxed += _iron_imports(game_seed, 0.5)
	check(free > 100.0, "only %d iron came in" % free)
	check(taxed < free * 0.8, "%d with a tariff, %d without" % [taxed, free])


func _iron_imports(game_seed : int, tariff : float) -> float:
	var world : World = make_world(["Ada", "Bo"], game_seed)
	var imports : float = 0.0
	for i in 40:
		Simulation.advance(world, {0: [Orders.set_tariff(Goods.IRON, tariff)], 1: [Orders.set_tariff(Goods.IRON, tariff)]})
		imports += world.lords[0].imports[Goods.IRON] + world.lords[1].imports[Goods.IRON]
	return imports


func test_lord_buys_every_season_then_sells_until_the_store_is_empty() -> void:
	var world : World = make_world(["Ada"])
	var ada : Lord = world.lords[0]
	play(world, 5, 0.3)
	Simulation.advance(world, {0: [Orders.set_trade(Goods.GRAIN, 15.0, 30.0)]})
	var first : float = ada.stockpile[Goods.GRAIN]
	check_near(first, 15.0, "bought", 0.01)
	check(ada.trade_income < 0.0, "buying costs coins")
	Simulation.advance(world, {})
	check_near(ada.stockpile[Goods.GRAIN], 30.0, "the order stands", 0.01)
	for i in 3:
		Simulation.advance(world, {0: [Orders.set_trade(Goods.GRAIN, -20.0, 0.0)]})
		check(i == 2 or ada.trade_income > 0.0, "selling brings coins")
	check_near(ada.stockpile[Goods.GRAIN], 0.0, "store")


func test_lord_never_spends_more_than_the_coffers() -> void:
	var world : World = make_world(["Ada"])
	var before : float = total_coins(world)
	for i in 30:
		Simulation.advance(world, {0: [Orders.set_trade(Goods.GRAIN, 10000.0, 50.0), Orders.set_trade(Goods.IRON, 10000.0, 50.0)]})
		check(world.lords[0].coffers >= 0.0, "coffers")
	check_near(total_coins(world), before, "coins", 0.01)


func test_steady_buying_drives_up_the_price() -> void:
	for game_seed in 3:
		var with_orders : World = make_world(["Ada"], game_seed)
		var without : World = make_world(["Ada"], game_seed)
		Simulation.advance(with_orders, {0: [Orders.set_trade(Goods.IRON, 25.0, 15.0)]})
		play(with_orders, 24, 0.2)
		play(without, 25, 0.2)
		var prices : Array = [with_orders, without].map(func(world : World) -> float: return world.towns[world.lords[0].city].price[Goods.IRON])
		check(prices[0] > prices[1], "iron costs %.1f with orders, %.1f without" % prices)


func test_merchants_stay_a_minority() -> void:
	for game_seed in 4:
		var world : World = make_world(["Ada", "Bo"], game_seed)
		play(world, 40, 0.2)
		for season in world.history:
			for stats : Dictionary in season.lords:
				if stats.merchants > stats.people * 0.25:
					check(false, "%d merchants with seed %d" % [stats.merchants, game_seed])
					return
	check(true, "")
