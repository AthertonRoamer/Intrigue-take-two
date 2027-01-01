extends TestCase

const REQUESTS : Array = [{"amount": 10.0, "top_rate": 0.3}, {"amount": 20.0, "top_rate": 0.2}, {"amount": 10.0, "top_rate": 0.1}]


func test_less_to_lend_means_more_interest() -> void:
	for case : Array in [[0.0, 0.3, 0], [15.0, 0.2, 1], [30.0, 0.1, 2], [39.0, 0.1, 2], [40.0, 0.1, 3], [80.0, 0.05, 3], [400.0, 0.01, 3]]:
		var terms : Dictionary = Loans.terms_for(REQUESTS, case[0])
		check_near(terms.rate, case[1], "interest with %d coins to lend" % case[0])
		check_equal(terms.count, case[2], "loans with %d coins to lend" % case[0])
	check_equal(Loans.terms_for([], 50.0), {"rate": 0.0, "count": 0, "coins": 0.0}, "when nobody asks")


func test_payments_pay_a_loan_off() -> void:
	var settings : GameSettings = GameSettings.new()
	for rate : float in [0.0, 0.05, 0.5]:
		var payment : float = Loans._payment(100.0, rate, settings)
		var owed : float = 100.0
		for season in settings.loan_seasons:
			owed += owed * rate - payment
		check_near(owed, 0.0, "left at %s" % rate, 0.01)
	var top_rate : float = Loans._top_rate(30.0, 45.0, settings)
	check_near(Loans._payment(30.0, top_rate, settings) * settings.loan_seasons, 45.0, "payments at the highest rate are all the gain", 0.01)
	check(Loans._top_rate(30.0, 20.0, settings) < 0.0, "nobody borrows more than they gain")


##A farmer without a coin or a plow, in a city where iron is for sale.
func _make_poor_farmer(world : World) -> Agent:
	var agent : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.job == Jobs.FARMER and someone.workplace != Agent.NOWHERE)[0]
	agent.tool_life[Jobs.FARMER] = 0
	agent.coins = 0.0
	world.towns[agent.town].offered[Goods.PLOW] = 50.0
	world.towns[agent.town].price[Goods.PLOW] = 15.0
	world.lords[0].coffers = 100.0
	world.lords[0].soldiers_wanted = 0 #(wages come first)
	world.lords[0].loan_fund = 100.0
	return agent


func test_a_loan_buys_equipment_and_is_paid_back() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_farmer(world)
	var before : float = total_coins(world)
	Loans.lend(world)
	var loan : Loan = agent.loan
	check(loan != null, "no loan")
	check_near(loan.unspent, 15.0 * world.settings.loan_margin, "coins lent")
	check_equal(agent.coins, 0.0, "coins to spend on anything else")
	Trade._buy_equipment(1.0, 15.0, agent, Goods.PLOW)
	check_equal(agent.coins, 0.0, "the plow was paid with the loan")
	Simulation._take_up_tools(world)
	Loans.collect(world)
	check_near(loan.principal, 15.0, "what wasn't needed went back")
	check_near(total_coins(world), before - 15.0, "coins, without those the seller got", 0.01)
	agent.coins = 100.0
	for season in world.settings.loan_seasons:
		check_equal(loan.state, Loan.PAYING, "state")
		world.season += 1
		Loans.collect(world)
	check_equal(loan.state, Loan.PAID, "state after the last payment")
	check(agent.loan == null, "free to borrow again")
	check_near(world.lords[0].coffers, 100.0 + world.lords[0].interest_in_all, "coffers", 0.01)


func test_who_never_pays_defaults() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_farmer(world)
	Loans.lend(world)
	var loan : Loan = agent.loan
	Trade._buy_equipment(1.0, 15.0, agent, Goods.PLOW)
	Simulation._take_up_tools(world)
	Loans.collect(world)
	for season in world.settings.loan_patience:
		check_equal(loan.missed, season, "missed payments")
		world.season += 1
		Loans.collect(world)
	check_equal(loan.state, Loan.DEFAULTED, "state")
	check_near(world.lords[0].lost_in_all, 15.0, "lost")
	check_equal(agent.tool_life[Jobs.FARMER], 0, "the plow is gone")
	check_equal(world.lords[0].equipment[Jobs.FARMER], [world.settings.tool_seasons], "the lord's plows")
	check(not Loans.requests(world, world.lords[0]).any(func(request : Dictionary) -> bool: return request.person == agent.id), "no new loan yet")


func test_equipment_they_paid_for_themselves_is_safe() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_farmer(world)
	Loans.lend(world)
	Trade._buy_equipment(1.0, 15.0, agent, Goods.PLOW)
	Simulation._take_up_tools(world)
	Loans.collect(world)
	agent.tool_life[Jobs.FARMER] = 0
	agent.stock[Goods.PLOW] = 1.0
	Simulation._take_up_tools(world)
	for season in world.settings.loan_patience:
		world.season += 1
		Loans.collect(world)
	check(agent.loan == null, "defaulted")
	check(agent.tool_life[Jobs.FARMER] > 0, "keeps the new plow")
	check_equal(world.lords[0].equipment[Jobs.FARMER], [], "the lord's plows")


func test_villagers_walk_to_the_city_for_a_loan() -> void:
	var world : World = make_world_with_loans()
	for someone in world.agents:
		someone.no_loan_before = 1000 #only one of them borrows
	_make_poor_farmer(world)
	var villager : Agent = world.agents.filter(func(someone : Agent) -> bool: return someone.town != 0 and someone.job == Jobs.FARMER and Work.has_work(someone, world))[0]
	villager.no_loan_before = 0
	villager.tool_life[Jobs.FARMER] = 0
	villager.coins = 0.0
	world.towns[villager.town].price[Goods.GRAIN] = 20.0
	check_equal(Loans.requests(world, world.lords[0]).size(), 0, "requests in the city")
	check_equal(Loans.count_elsewhere(world, world.lords[0]), 1, "requests elsewhere")
	Loans.lend(world)
	check(villager.loan == null, "no loan at home")
	Loans.plan_visits(world)
	check_equal(villager.destination, 0, "destination")
	Loans.lend(world)
	check(villager.loan != null, "a loan in the city")
	Merchants.travel(world)
	var grain : float = villager.stock[Goods.GRAIN]
	Work.produce(world)
	check_equal(villager.stock[Goods.GRAIN], grain, "grain, because nobody works while away")
	Merchants.plan(world)
	Loans.plan_visits(world)
	check_equal(villager.destination, villager.town, "goes home again")


func test_nobody_comes_when_nothing_is_lent() -> void:
	var world : World = make_world_with_loans()
	for season in 25:
		Simulation.advance(world, {})
		check(world.agents.all(func(agent : Agent) -> bool: return agent.job == Jobs.MERCHANT or agent.destination == agent.town), "somebody left for nothing")


func test_merchants_bring_goods_to_the_lord() -> void:
	var world : World = make_world_with_loans()
	world.lords[0].coffers = 5000.0
	for season in 25:
		Simulation.advance(world, {0: [Orders.set_trade(Goods.IRON, 30.0, 25.0)]})
	var hauled : float = 0.0
	for key : Variant in world.trade_log.whole_game:
		hauled += world.trade_log.whole_game[key].units
	check(world.lords[0].stockpile[Goods.IRON] > 0.0, "the lord bought nothing")
	check(hauled > 0.0, "nothing was hauled")


##A merchant in the lord's city without a coin or a cart, with iron to haul from there. Lords lend for carts there, which they usually don't.
func _make_poor_merchant(world : World) -> Agent:
	world.settings.loan_jobs = [Jobs.MERCHANT]
	for town in world.towns:
		town.price = [2.0, 5.0, 20.0, 30.0, 30.0, 40.0]
		town.traded = [50.0, 50.0, 0.0, 0.0, 0.0, 0.0]
		town.offered = [50.0, 50.0, 0.0, 0.0, 0.0, 0.0]
	world.towns[1].price[Goods.IRON] = 15.0
	var agent : Agent = world.agents[0]
	world.move_worker(agent, Agent.NOWHERE)
	agent.job = Jobs.MERCHANT
	agent.tool_life[Jobs.MERCHANT] = 0
	agent.coins = 0.0
	agent.stock = [5.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	world.lords[0].coffers = 1000.0
	world.lords[0].loan_fund = 1000.0
	return agent


func test_a_merchant_borrows_for_a_cart_and_a_first_cargo() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_merchant(world)
	Loans.lend(world)
	var loan : Loan = agent.loan
	check(loan != null, "no loan")
	var cart : float = 5.0 * world.settings.cart_iron
	check(loan.unspent > cart * world.settings.loan_margin + 5.0, "%.1f coins are only enough for a cart" % loan.unspent)
	Trade._buy_equipment(world.settings.cart_iron, 5.0, agent, Goods.IRON)
	Simulation._take_up_tools(world)
	Loans.collect(world)
	check_equal(loan.state, Loan.LOOKING, "state with a cart, but no cargo")
	Merchants._buy(3.0, 5.0, agent, Goods.IRON, 0)
	check_equal(agent.coins, 0.0, "the loan paid for the cargo")
	Loans.collect(world)
	check_equal(loan.state, Loan.PAYING, "state with a cargo")
	check_near(loan.principal, cart + 15.0, "owed, without what went back")


func test_nobody_borrows_at_a_loss() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_merchant(world)
	var is_asking : Callable = func() -> bool: return Loans.requests(world, world.lords[0]).any(func(request : Dictionary) -> bool: return request.person == agent.id)
	check(is_asking.call(), "asks when hauling pays")
	for town in world.towns:
		town.price[Goods.GRAIN] = 600.0
	check(not is_asking.call(), "asks although food takes the profit")
	for town in world.towns:
		town.price[Goods.GRAIN] = 2.0
	world.towns[1].price[Goods.IRON] = 5.0
	check(not is_asking.call(), "asks although nothing is worth hauling")


func test_lords_lend_for_plows_only() -> void:
	var world : World = make_world_with_loans()
	var given : int = 0
	for season in 30:
		Simulation.advance(world, {0: [Orders.set_loans(500.0)]})
		given += world.lords[0].loans_given
		check(world.loans.all(func(loan : Loan) -> bool: return loan.job == Jobs.FARMER), "a loan for something else")
	check(given > 0, "nobody ever got a loan")


func test_unspent_loans_go_back() -> void:
	var world : World = make_world_with_loans()
	var agent : Agent = _make_poor_farmer(world)
	Loans.lend(world)
	var loan : Loan = agent.loan
	for season in world.settings.loan_patience:
		check_equal(loan.state, Loan.LOOKING, "state")
		world.season += 1
		Loans.collect(world)
	check_equal(loan.state, Loan.UNUSED, "state in the end")
	check_near(world.lords[0].coffers, 100.0, "coffers")


func test_the_slider_shows_what_will_happen() -> void:
	var tried : int = 0
	for game_seed in 4:
		var world : World = make_world(["Ada"], game_seed)
		play(world, 11, 0.3)
		for season in 12:
			var fund : float = 25.0 * (season % 4)
			var expected : Dictionary = Loans.terms_for(WorldView.for_lord(world, 0).loan_requests, clampf(world.lords[0].coffers - world.lords[0].wages_due(), 0.0, fund))
			Simulation.advance(world, {0: [Orders.set_loans(fund), Orders.set_tax(0.1 * (season % 5))]})
			check_equal([world.lords[0].loan_rate, world.lords[0].loans_given], [expected.rate, expected.count], "seed %d, season %d" % [game_seed, season])
			tried += expected.count
	check(tried > 0, "nobody ever got a loan")


func test_books_and_coins_add_up() -> void:
	var world : World = make_world_with_loans(["Ada", "Bo"])
	var before : float = total_coins(world)
	for season in 40:
		Simulation.advance(world, {0: [Orders.set_loans(60.0)], 1: [Orders.set_loans(5000.0)]})
	check_near(total_coins(world), before, "coins", 0.01)
	for lord in world.lords:
		var still_out : float = 0.0
		for loan in world.loans:
			if loan.lord == lord.id and loan.is_running():
				still_out += loan.principal
		check(lord.lent_in_all > 0.0, "%s lent nothing" % lord.name)
		check_near(lord.lent_in_all, lord.repaid_in_all + lord.lost_in_all + still_out, "%s's books" % lord.name, 0.01)


func test_economy_tab_orders_loans_only_when_moved() -> void:
	var world : World = make_world_with_loans()
	play(world, 11, 0.3)
	world.lords[0].loan_fund = 1000000.0 #more than there is
	var screen : Node = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var tab : EconomyTab = screen.get_node("%Economy")
	tab.show_view(WorldView.for_lord(world, 0))
	check_equal(tab.planned_orders(), [], "orders without touching anything")
	tab.get_node("%Loans").value = 30.0
	check_equal(tab.planned_orders(), [Orders.set_loans(30.0)], "orders after moving the slider")
	check(tab.get_node("%LoansLabel").get_parsed_text().begins_with("Coins for loans: 30"), "label")
	screen.current_match.free()


func test_nothing_of_loans_is_left_when_they_are_off() -> void:
	var world : World = make_world(["Ada"])
	world.settings.loans_on = false
	for season in 25:
		Simulation.advance(world, {0: [Orders.set_loans(100.0)]})
	check_equal([world.loans.size(), world.lords[0].lent_in_all], [0, 0.0], "loans")
	var screen : Node = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	for is_on : bool in [true, false]:
		world.settings.loans_on = is_on
		var view : Dictionary = WorldView.for_lord(world, 0)
		view.map_editor = World.NOBODY
		screen._show_view(view)
		var details : DebugDetails = screen.get_node("%Details")
		check_equal(screen.get_node("%Tabs").is_tab_hidden(screen.get_node("%Tabs").get_tab_idx_from_control(screen.get_node("%EquipmentTab"))), not is_on, "equipment tab hidden")
		check_equal(details.is_tab_hidden(details.get_tab_idx_from_control(screen.get_node("%LoanList").get_parent())), not is_on, "debug tab hidden")
		check_equal(screen.get_node("%Loans").visible, is_on, "slider visible")
	screen.current_match.free()
	check(not StatHelp.explain("Coffers", world.settings).contains("loan"), "the explanations still mention loans")
