extends TestCase

const ADA : int = 11


func _server(npc_count : int = 1, game_seed : int = 7) -> MatchServer:
	var server : MatchServer = MatchServer.new(game_seed, {ADA: "Ada"}, npc_count)
	server.start_game(ADA, server.world.land_kinds())
	return server


func _play(server : MatchServer, seasons : int, orders : Array = []) -> void:
	for i in seasons:
		server.end_turn(ADA, server.world.season, orders)
		server.advance_if_ready()


func _plan(world : World) -> Array: #of the second lord
	return NpcLord.plan(WorldView.for_lord(world, 1), world.settings)


func _orders_of_type(orders : Array, type : String) -> Array:
	return orders.filter(func(order : Dictionary) -> bool: return order.type == type)


func test_nobody_waits_for_computer_lords() -> void:
	var server : MatchServer = _server(3)
	check_equal(server.world.lords.size(), 4, "lords")
	check_equal(server.players(), [ADA], "players")
	check_equal(server.waiting_for(), ["Ada"] as Array[String], "waiting for")
	_play(server, 1)
	check_equal(server.world.season, 2, "season")
	check_near(server.world.lords[1].tax_rate, server.world.settings.npc_tax, "his tax")
	check_equal(server.world.lords[0].tax_rate, server.world.settings.starting_tax, "Ada's tax")


func test_he_only_gives_orders_a_player_could() -> void:
	var server : MatchServer = _server()
	for i in 12:
		var orders : Array = _plan(server.world)
		check(orders.all(Orders.is_legal) and orders.size() <= MatchServer.MAX_ORDERS, "season %d: %s" % [i + 1, orders])
		for order : Dictionary in _orders_of_type(orders, Orders.MARCH):
			check_equal(server.world.region_lord[order.from], 1, "marches from his own land")
		_play(server, 1)


func test_he_takes_land_without_soldiers_and_leaves_the_rest_alone() -> void:
	var taken : int = 0
	for game_seed in 3: #(a soldier who quits on the way leaves too few to take anything)
		var server : MatchServer = _server(1, game_seed)
		var world : World = server.world
		for season in 8:
			_play(server, 1)
			check(world.battles.all(func(battle : Dictionary) -> bool: return battle.sides.size() == 1), "he attacked soldiers")
		taken += world.region_lord.count(1) - 25
		for town in world.towns:
			check(world.lord_of(town).id == (0 if town.id < 5 else 1), "%s was guarded" % town.name)
	check(taken > 0, "he took nothing")


func test_he_goes_for_a_town_that_is_left_empty_first() -> void:
	var world : World = make_world()
	world.lords[0].soldiers_wanted = 0
	Armies.dismiss(world.lords[0], world)
	var marches : Array = _orders_of_type(_plan(world), Orders.MARCH)
	check(not marches.is_empty(), "no marches")
	for order : Dictionary in marches:
		check(world.are_neighbours(order.from, order.to), "%d to %d is too far" % [order.from, order.to])
	var empty_town : int = world.towns[3].region
	var base : int = empty_town + 1 if world.cell_of(empty_town).x < world.size.x - 1 else empty_town - 1
	world.region_lord[base] = 1
	for agent in Armies.garrison(world.towns[5].region, world).slice(0, 5):
		Armies.station(agent, base, world)
	check(_orders_of_type(_plan(world), Orders.MARCH).has(Orders.march(base, empty_town, 5, false)), "he passes by the empty town")


func test_he_sends_guards_to_his_own_empty_town() -> void:
	var world : World = make_world()
	var village : int = world.towns[7].region
	for agent in Armies.garrison(village, world):
		Work.change_job(agent, Jobs.FARMER, Agent.NOWHERE, world)
	for season in 8:
		Simulation.advance(world, {1: _orders_of_type(_plan(world), Orders.MARCH)})
		if not Armies.garrison(village, world).is_empty():
			break
	check(not Armies.garrison(village, world).is_empty(), "nobody came to the village")


func test_he_arms_when_another_army_grows() -> void:
	var world : World = make_world()
	play(world, 2, 0.1)
	world.lords[1].coffers = 10000.0
	var before : Array = _plan(world)
	for agent in world.residents(world.towns[0]).slice(0, 60):
		if agent.job != Jobs.SOLDIER:
			Work.change_job(agent, Jobs.SOLDIER, Agent.NOWHERE, world)
	var after : Array = _plan(world)
	check(_orders_of_type(before, Orders.SET_ARMY).is_empty() or _orders_of_type(before, Orders.SET_ARMY)[0].soldiers <= 30, "an army in peace")
	check_equal(_orders_of_type(after, Orders.SET_ARMY)[0].soldiers, Armies.soldiers_of(world.lords[0], world).size(), "soldiers he wants now")
	check(_orders_of_type(after, Orders.SET_ARMY)[0].wage > world.lords[1].wage, "he pays more to get them")
	check(_orders_of_type(after, Orders.SET_TRADE)[0].amount > 0.0, "he buys war gear")


func test_a_poor_lord_keeps_a_small_army() -> void:
	var world : World = make_world()
	play(world, 2, 0.0)
	world.lords[1].coffers = 0.0
	check_equal(_orders_of_type(_plan(world), Orders.SET_ARMY)[0].soldiers, world.settings.city_soldiers, "soldiers")


func test_a_game_with_him_can_be_replayed() -> void:
	var server : MatchServer = _server()
	_play(server, 8, [Orders.set_tax(0.1)])
	var names : Array[String] = ["Ada", NpcLord.NAMES[0]]
	var replay : World = make_world(names)
	for turns in server.turn_log:
		Simulation.advance(replay, turns)
	check_equal(fingerprint(replay), fingerprint(server.world), "world")


func test_he_goes_on_without_towns() -> void:
	var server : MatchServer = _server()
	var world : World = server.world
	for region in world.region_lord.size():
		world.region_lord[region] = 0
	check_equal(_orders_of_type(_plan(world), Orders.MARCH), [], "marches")
	_play(server, 3)
	check_equal(world.season, 4, "season")
