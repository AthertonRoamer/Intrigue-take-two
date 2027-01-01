extends TestCase

const FAR_TOWN : int = 5 #Bo's city, in a world of two lords


##A merchant with a cart in Ada's city, who buys first in a world with the given iron prices at home and in Bo's city.
func _make_merchant(world : World, iron_here : float, iron_there : float) -> Agent:
	for town in world.towns:
		town.price = [5.0, iron_here, 20.0, 30.0, 30.0, 40.0]
		town.traded = [50.0, 50.0, 0.0, 0.0, 0.0, 0.0]
		town.offered = [50.0, 50.0, 0.0, 0.0, 0.0, 0.0]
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
	world.markets = [Town.new()]
	for case in [[3, 3.0, 2], [world.size.x * 2 + 2, 2.0 * sqrt(2.0), 2], [world.size.x + 3, 2.0 + sqrt(2.0), 2], [1, 1.0, 1]]:
		var town : Town = Town.new()
		town.id = world.markets.size()
		town.region = case[0]
		world.markets.append(town)
		check_near(world.distance_between(world.markets[0], town), case[1], "regions to %d" % case[0])
		check_equal(world.rounds_between(world.markets[0], town), case[2], "markets to %d" % case[0])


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
	check(agent.cargo.amount[Goods.IRON] > 1.0, "bought %s" % agent.cargo.amount[Goods.IRON])
	check_equal(agent.cargo.origin[Goods.IRON], 0, "bought in Ada's city")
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
	var bids : Market.Book = Market.Book.new(true)
	var asks : Market.Book = Market.Book.new(false)
	asks.add(10.0, 100.0)
	var routes : Routes = Routes.new(world)
	Merchants.bid(agent, world.towns[0], Goods.IRON, 0.0, bids, routes.best_deal(world.towns[0]), 1, routes, world)
	var price : float = Market.clear(bids, asks, 10.0).price
	check_near(agent.cargo.amount[Goods.IRON], 3.0, "as much as 35 coins pay for at 10 each")
	check_near(agent.coins, 35.0 - 3.0 * price, "coins left")


func test_merchants_eat_from_their_cargo() -> void:
	for carried : float in [5.0, 0.4, 0.0]:
		var world : World = make_world()
		var agent : Agent = _make_merchant(world, 10.0, 60.0)
		agent.coins = 0.0
		agent.stock[Goods.GRAIN] = 0.25
		agent.cargo.amount[Goods.GRAIN] = carried
		agent.cargo.origin[Goods.GRAIN] = 0
		Simulation._eat(world)
		var missing : float = world.settings.meal - 0.25
		check_near(agent.hunger, maxf(missing - carried, 0.0) / world.settings.meal, "hunger with %s in the cargo" % carried)
		check_near(agent.cargo.amount[Goods.GRAIN], maxf(carried - missing, 0.0), "grain left of %s" % carried)
		check_near(agent.stock[Goods.GRAIN], 0.0, "grain in store")


##Iron earns far more, but where grain is cheaper than at the other end, a meal of it goes on the cart first.
func test_merchants_take_a_meal_along_if_it_is_cheaper_here() -> void:
	for grain_there : float in [8.0, 5.0]:
		var world : World = make_world()
		var agent : Agent = _make_merchant(world, 10.0, 60.0)
		world.towns[FAR_TOWN].price[Goods.GRAIN] = grain_there
		var routes : Routes = Routes.new(world)
		var deal : Routes.Deal = routes.best_deal(world.towns[0])
		if Merchants.is_buying(agent, Goods.GRAIN, deal, world.settings):
			var bids : Market.Book = Market.Book.new(true)
			var asks : Market.Book = Market.Book.new(false)
			asks.add(5.0, 100.0)
			Merchants.bid(agent, world.towns[0], Goods.GRAIN, 0.0, bids, deal, 1, routes, world)
			Market.clear(bids, asks, 5.0)
		check_near(agent.cargo.amount[Goods.GRAIN], world.settings.meal if grain_there > 5.0 else 0.0, "grain loaded when it costs %d there" % grain_there)


##A town where two units of iron earn a lot and grain a little, both sold in the far town.
func _make_mixed_trade(world : World) -> Agent:
	var agent : Agent = _make_merchant(world, 10.0, 40.0)
	for town in world.towns:
		town.offered = Goods.none()
	world.towns[0].offered[Goods.GRAIN] = 100.0
	world.towns[0].offered[Goods.IRON] = 2.0
	world.towns[FAR_TOWN].price[Goods.GRAIN] = 12.0
	agent.skill[Jobs.MERCHANT] = 1.0
	return agent


func test_a_cart_is_filled_with_several_goods() -> void:
	var world : World = make_world()
	_make_mixed_trade(world)
	var routes : Routes = Routes.new(world)
	var deal : Routes.Deal = routes.best_deal(world.towns[0])
	check_equal(deal.to, FAR_TOWN, "destination")
	check_equal(routes.best_load(deal, 20.0, 500.0, 1), [18.0, 2.0, 0.0, 0.0, 0.0, 0.0] as Array[float], "a full cart")
	check_equal(routes.best_load(deal, 20.0, 500.0, 2), [12.5, 1.0, 0.0, 0.0, 0.0, 0.0] as Array[float], "half of the iron, and of the 25 grain the far town takes, when there are two merchants")
	check_equal(routes.best_load(deal, 20.0, 30.0, 1), [2.0, 2.0, 0.0, 0.0, 0.0, 0.0] as Array[float], "what 30 coins pay for")


func test_a_mixed_cart_is_bought_hauled_and_sold() -> void:
	var world : World = make_world()
	var agent : Agent = _make_mixed_trade(world)
	var coins : float = total_coins(world)
	var routes : Routes = Routes.new(world)
	var deal : Routes.Deal = routes.best_deal(world.towns[0])
	for good : int in [Goods.GRAIN, Goods.IRON]:
		var bids : Market.Book = Market.Book.new(true)
		Merchants.bid(agent, world.towns[0], good, 0.0, bids, deal, 1, routes, world)
		var asks : Market.Book = Market.Book.new(false)
		asks.add(world.towns[0].price[good], world.towns[0].offered[good])
		Market.clear(bids, asks, world.towns[0].price[good])
	check_near(agent.cargo.amount[Goods.GRAIN], 18.0, "grain, with room left for the iron")
	check_near(agent.cargo.amount[Goods.IRON], 2.0, "iron")
	check_near(Merchants.room(agent, world.settings), 0.0, "room left")
	Merchants.plan(world)
	check_equal(agent.destination, FAR_TOWN, "destination")
	var paid : float = total_coins(world) - coins
	agent.place = FAR_TOWN
	for good : int in [Goods.GRAIN, Goods.IRON]:
		Merchants._sell(agent.cargo.amount[good], world.towns[FAR_TOWN].price[good], agent, world.towns[FAR_TOWN], good, 1.0, world)
	check(agent.cargo.is_empty(), "something is left")
	check_near(agent.income, 18.0 * 12.0 + 2.0 * 40.0 + paid, "earned on both", 0.01)
	check(world.trade_log.last_season.has(Vector3i(0, FAR_TOWN, Goods.GRAIN)) and world.trade_log.last_season.has(Vector3i(0, FAR_TOWN, Goods.IRON)), "both in the trade log")


func test_mixed_carts_are_common_and_listed() -> void:
	var world : World = make_world(["Ada"])
	var mixed : int = 0
	for season in 20:
		play(world, 1, 0.1)
		for agent in world.agents:
			var kinds : int = Goods.ALL.filter(agent.cargo.holds).size()
			mixed += int(kinds > 1)
			check(agent.cargo.size() <= world.settings.cart_load + 0.01, "%.1f units on a cart" % agent.cargo.size())
	check(mixed > 10, "only %d mixed carts in 20 seasons" % mixed)
	var details : DebugDetails = load("res://game/ui/match_screen.tscn").instantiate().get_node("%Details")
	var cargo : Array[float] = [3.0, 0.0, 0.0, 1.5, 0.0, 0.0]
	check_equal(details._cargo({"cargo": cargo}), "3.0 grain, 1.5 plows", "cargo in the tables")
	details.owner.free()


func test_merchants_who_stay_say_why() -> void:
	var details : DebugDetails = load("res://game/ui/match_screen.tscn").instantiate().get_node("%Details")
	details._view = {"markets": [{"name": "Aldmoor", "price": [9.0, 9.0]}]}
	var agent : Dictionary = {"tool_life": [0, 0, 5], "place": 0, "destination": 0, "cargo": Goods.none(), "coins": 5.0, "missed_good": Goods.GRAIN}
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
	var bids : Market.Book = Market.Book.new(true)
	var asks : Market.Book = Market.Book.new(false)
	asks.add(1.0, 5.0)
	Trade._order_for_work(agent, town, Goods.IRON, bids, asks, Routes.new(world), world)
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
	Simulation._take_up_tools(world)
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


##A gap between prices that has just opened may close again before it pays.
func test_people_take_up_hauling_for_usual_prices_only() -> void:
	var world : World = make_world()
	var agent : Agent = _make_merchant(world, 5.0, 30.0)
	agent.job = Jobs.FARMER
	var latest : float = Merchants.prospects(agent, Routes.new(world), world)
	for town in world.towns:
		town.usual_price[Goods.IRON] = 10.0
	check(latest > 0.0, "the gap would pay")
	check_near(Merchants.prospects(agent, Routes.new(world, true), world), 0.0, "without a usual gap")
	for town in world.towns:
		town.usual_price = town.price.duplicate()
	check_near(Merchants.prospects(agent, Routes.new(world, true), world), latest, "once the gap is usual")


func test_merchants_make_their_own_cart() -> void:
	var world : World = make_world()
	var merchant : Agent = _make_merchant(world, 1.0, 5.0)
	merchant.tool_life[Jobs.MERCHANT] = 0
	merchant.stock[Goods.IRON] = world.settings.cart_iron
	Simulation._take_up_tools(world)
	check(Merchants.can_haul(merchant), "enough for a cart")
	check_near(merchant.stock[Goods.IRON], 0.0, "iron left")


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
	agent.cargo.amount[Goods.IRON] = 5.0
	agent.cargo.unit_cost[Goods.IRON] = 90.0
	agent.cargo.origin[Goods.IRON] = 0
	agent.tool_life[Jobs.MERCHANT] = 0 #can't take it anywhere else
	world.lords[1].trade_amount[Goods.IRON] = 50.0
	world.lords[1].trade_limit[Goods.IRON] = 8.0
	world.lords[1].coffers = 1000.0
	Trade.run(world)
	check_near(agent.cargo.size(), 0.0, "cargo left")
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
			imports += lord.imports.reduce(func(sum : float, units : float) -> float: return sum + units, 0.0)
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
		agent.cargo.amount[Goods.IRON] = 5.0
		agent.cargo.origin[Goods.IRON] = FAR_TOWN * origin #a town of that lord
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
		Simulation.advance(world, {0: Goods.FOR_LORDS.map(func(good : int) -> Dictionary: return Orders.set_tariff(good, 1.0))})
		for good in Goods.FOR_LORDS:
			check_equal(world.lords[0].imports[good], 0.0, "%s imports in season %d" % [Goods.NAMES[good], i + 1])


func test_a_ban_stops_trade_both_ways_until_it_is_lifted() -> void:
	var world : World = make_world()
	play(world, 15, 0.1)
	check(_traded_abroad(world, 5) > 0.0, "the two lands never trade anyway")
	Simulation.advance(world, {0: [Orders.set_ban(1, true), Orders.set_ban(0, true)]})
	check_equal(world.lords[0].bans, [1], "bans, where one on himself doesn't count")
	check(world.reports[0].has("You banned trade with Bo.") and world.reports[1].has("Ada banned trade with you."), "the reports don't say so")
	check_near(_traded_abroad(world, 0) + _traded_abroad(world, 8), 0.0, "units sold abroad during the ban")
	Simulation.advance(world, {0: [Orders.set_ban(1, false)]})
	check(world.reports[1].has("Ada allowed trade with you again."), "the report doesn't say it was lifted")
	check(_traded_abroad(world, 10) > 0.0, "trade never came back")


func test_a_ban_keeps_merchants_out_of_the_other_land() -> void:
	var world : World = make_world(["Ada", "Bo", "Cy"])
	play(world, 15, 0.1)
	check(_count_guests(world, 0, 1) > 0, "nobody goes there anyway")
	Simulation.advance(world, {0: [Orders.set_ban(1, true)]})
	var others : int = 0
	for season in 8:
		for step in Simulation.steps(world, {}):
			step.call()
			check_equal(_count_guests(world, 0, 1), 0, "merchants in or on the way to the banned land in season %d" % world.season)
		Simulation.finish(world, {})
		others += _count_guests(world, 0, 2) + _count_guests(world, 1, 2)
	check(others > 0, "nobody goes to the third land either")
	Simulation.advance(world, {0: [Orders.set_ban(1, false)]})
	var back : int = 0
	for season in 10:
		Simulation.advance(world, {})
		back += _count_guests(world, 0, 1)
	check(back > 0, "they never came back")


##Merchants of one of two lords who are in the land of the other, or on their way to it.
func _count_guests(world : World, a : int, b : int) -> int:
	return world.agents.filter(func(agent : Agent) -> bool:
		if agent.job != Jobs.MERCHANT:
			return false
		var home : int = world.lord_of(world.towns[agent.town]).id
		var target : int = world.lord_of(world.markets[agent.destination]).id
		return home == a and target == b or home == b and target == a).size()


##Units sold between the two lands in the coming seasons, or in the last one if seasons is 0.
func _traded_abroad(world : World, seasons : int) -> float:
	var units : float = 0.0
	for season in maxi(seasons, 1):
		if seasons > 0:
			Simulation.advance(world, {})
		for route : Vector3i in world.trade_log.last_season:
			if world.lord_of(world.markets[route.x]) != world.lord_of(world.markets[route.y]):
				units += world.trade_log.last_season[route].units
	return units


func test_bans_are_switched_in_the_laws_tab() -> void:
	var world : World = make_world()
	world.lords[1].bans = [0]
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var tab : LawsTab = screen.get_node("%Laws")
	for is_banned : bool in [true, false]:
		var view : Dictionary = WorldView.for_lord(world, 0)
		view.map_editor = World.NOBODY
		screen._show_view(view)
		check_equal(tab.planned_orders(), [], "nothing changed yet")
		check(screen.get_node("%BannedBy").visible and screen.get_node("%BannedBy").text.contains("Bo"), "Bo's ban isn't shown")
		screen.get_node("%Bans").get_child(0).button_pressed = is_banned
		check_equal(tab.planned_orders(), [Orders.set_ban(1, is_banned)], "orders")
		Orders.apply(Orders.set_ban(1, is_banned), world.lords[0])
	screen.current_match.free()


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
		var with_orders : float = _average_iron_price(game_seed, {0: [Orders.set_trade(Goods.IRON, 25.0, 15.0)]})
		var without : float = _average_iron_price(game_seed, {})
		check(with_orders > without, "iron costs %.1f with orders, %.1f without, with seed %d" % [with_orders, without, game_seed])


##Over the last 15 of 25 seasons, because it goes up and down a lot.
func _average_iron_price(game_seed : int, first_orders : Dictionary) -> float:
	var world : World = make_world(["Ada"], game_seed)
	Simulation.advance(world, first_orders)
	play(world, 9, 0.2)
	var sum : float = 0.0
	for season in 15:
		play(world, 1, 0.2)
		sum += world.towns[world.lords[0].city].price[Goods.IRON]
	return sum / 15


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


func test_every_trip_of_a_merchant_is_counted() -> void:
	var world : World = make_world()
	play(world, 15, 0.05)
	var merchants : Array[Agent] = world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.MERCHANT and not agent.is_travelling() and agent.destination != agent.place)
	check(not merchants.is_empty(), "nobody is about to leave")
	var farmer : Agent = world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.FARMER)[0]
	farmer.destination = 1 - farmer.place if farmer.place < 2 else 0
	world.trade_log.start_season()
	Merchants.travel(world)
	check_equal(world.trade_log.trips.values().reduce(func(sum : int, trips : int) -> int: return sum + trips, 0), merchants.size(), "trips")
	for way : Vector3i in world.trade_log.trips:
		var of_lord : int = merchants.filter(func(agent : Agent) -> bool: return world.lord_of(world.towns[agent.town]).id == way.z and agent.destination == way.y).size()
		check(of_lord >= world.trade_log.trips[way], "%d trips to %s of merchants of lord %d" % [world.trade_log.trips[way], world.markets[way.y].name, way.z])
