extends TestCase

##Smiths, and people who buy and sell plows and picks.


func _person(world : World, job : int) -> Agent:
	give_fields(world)
	return world.agents.filter(func(agent : Agent) -> bool: return agent.job == job and agent.town == 0 and Work.has_work(agent, world))[0]


##Nobody but these two trades.
func _market(world : World, good : int, traders : Array) -> Dictionary:
	world.markets_left = 1
	return Trade._hold_market(world.towns[0], good, traders, Routes.new(world), world)


##A farmer without a plow, with this many coins to spare, and a miner with an old one worth 20 coins for its whole life.
func _make_deal(world : World, coins : float, seasons_left : int) -> Array:
	var farmer : Agent = _person(world, Jobs.FARMER)
	farmer.tool_life[Jobs.FARMER] = 0
	farmer.coins = Trade.meal_money(farmer, world.towns[0], world.settings) + coins
	var seller : Agent = _person(world, Jobs.SOLDIER)
	seller.stock[Goods.PLOW] = float(seasons_left) / world.settings.tool_seasons
	world.towns[0].price[Goods.PLOW] = 20.0
	return [farmer, seller]


func test_who_changes_jobs_sells_the_old_tool() -> void:
	var world : World = make_world(["Ada"])
	var farmer : Agent = _person(world, Jobs.FARMER)
	farmer.tool_life[Jobs.FARMER] = 6
	Work.change_job(farmer, Jobs.MERCHANT, Agent.NOWHERE, world)
	check_equal(farmer.tool_life[Jobs.FARMER], 0, "in use")
	check_near(farmer.stock[Goods.PLOW], 0.75, "for sale")
	var result : Dictionary = _market(world, Goods.PLOW, [farmer])
	check_near(result.offered, 0.75, "offered")
	Work.change_job(farmer, Jobs.FARMER, Agent.NOWHERE, world)
	check_equal(farmer.tool_life[Jobs.FARMER], 6, "back in use")
	check_near(farmer.stock[Goods.PLOW], 0.0, "left for sale")


func test_an_old_plow_finds_a_new_owner() -> void:
	var world : World = make_world(["Ada"])
	var traders : Array = _make_deal(world, 500.0, 4)
	var coins : float = total_coins(world)
	var result : Dictionary = _market(world, Goods.PLOW, traders)
	Simulation._take_up_tools(world)
	check_near(result.traded, 0.5, "half a plow")
	check_equal(traders[0].tool_life[Jobs.FARMER], 4, "seasons of plow for the farmer")
	check_near(traders[1].stock[Goods.PLOW], 0.0, "left with the seller")
	check_near(total_coins(world), coins, "coins", 0.01)


func test_the_poor_buy_a_worn_one() -> void:
	var world : World = make_world(["Ada"])
	var traders : Array = _make_deal(world, 10.0, 8)
	_market(world, Goods.PLOW, traders)
	Simulation._take_up_tools(world)
	var life : int = traders[0].tool_life[Jobs.FARMER]
	check(life > 0 and life < 8, "%d seasons for 10 coins" % life)
	check(traders[0].coins >= 0.0, "coins")


func test_smiths_turn_iron_into_what_people_lack() -> void:
	var world : World = make_world(["Ada"])
	var smith : Agent = _person(world, Jobs.SMITH)
	smith.tool_life[Jobs.SMITH] = 8
	smith.stock[Goods.IRON] = 10.0
	world.towns[0].wanted[Goods.PLOW] = 50.0
	Smiths.work(smith, world)
	var made : float = smith.stock[Goods.PLOW]
	check_near(made, Work.output(smith, world) / world.settings.market_rounds, "plows until the next market")
	check_near(smith.stock[Goods.IRON], 10.0 - made * world.settings.tool_iron, "iron left")
	world.towns[0].wanted[Goods.PLOW] = 0.0
	world.towns[0].traded[Goods.PLOW] = 0.0
	Smiths.work(smith, world)
	check_near(smith.stock[Goods.PLOW], made, "nothing more while nobody buys")


func test_smiths_want_their_iron_back() -> void:
	var world : World = make_world(["Ada"])
	var traders : Array = _make_deal(world, 500.0, 0)
	var smith : Agent = _person(world, Jobs.SMITH)
	smith.stock[Goods.PLOW] = 1.0
	world.towns[0].price[Goods.PLOW] = 1.0
	world.towns[0].price[Goods.IRON] = 9.0
	var asks : Market.Book = Market.Book.new(false)
	var bids : Market.Book = Market.Book.new(true)
	Trade._order_for_work(smith, world.towns[0], Goods.PLOW, bids, asks, Routes.new(world), world)
	check_near(asks.limits[0], 9.0 * world.settings.tool_iron, "asked for a plow")
	check(traders[1].stock[Goods.PLOW] == 0.0 and bids.size() == 0, "a smith buys no plows")


func test_nobody_becomes_a_smith_where_there_are_enough() -> void:
	var world : World = make_world(["Ada"])
	var farmer : Agent = _person(world, Jobs.FARMER)
	var town : Town = world.towns[0]
	town.usual_price[Goods.PLOW] = 200.0
	town.usual_traded[Goods.PLOW] = 1.0
	town.usual_traded[Goods.PICK] = 0.0
	check_near(Smiths.prospects(farmer, world), 0.0, "prospects when the smiths can make it all")
	town.usual_traded[Goods.PLOW] = 100.0
	check(Smiths.prospects(farmer, world) > 0.0, "no prospects when they can't")


func test_merchants_haul_plows() -> void:
	var world : World = make_world(["Ada"])
	for town in world.towns:
		town.offered = Goods.none()
	world.towns[0].offered[Goods.PLOW] = 10.0
	world.towns[0].price[Goods.PLOW] = 10.0
	world.towns[1].price[Goods.PLOW] = 40.0
	world.towns[1].wanted[Goods.PLOW] = 5.0
	var deal : Routes.Deal = Routes.new(world).best_deal(world.towns[0])
	check_equal([deal.main, deal.to], [Goods.PLOW, 1], "the best thing to haul")
	check(deal.margin[Goods.PLOW] > 0.0, "margin")


func test_lords_do_not_trade_in_plows() -> void:
	check(not Orders.is_legal(Orders.set_trade(Goods.PLOW, 5.0, 20.0)), "an order for plows")
	check(Orders.is_legal(Orders.set_trade(Goods.GEAR, 5.0, 20.0)), "an order for war gear")
