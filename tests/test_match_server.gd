extends TestCase

const ADA : int = 11
const BO : int = 22


func _server() -> MatchServer:
	var server : MatchServer = MatchServer.new(7, {ADA: "Ada", BO: "Bo"})
	server.start_game(ADA, server.world.land_kinds())
	return server


func test_first_player_edits_the_map_and_starts() -> void:
	var server : MatchServer = MatchServer.new(7, {ADA: "Ada", BO: "Bo"})
	var land : PackedByteArray = server.world.land_kinds()
	check_equal(server.world.agents.size(), 0, "people before the start")
	check_equal([server.view_only_for(ADA).map_editor, server.view_only_for(BO).map_editor], [0, 0], "Ada edits")
	check(not server.end_turn(ADA, 1, []), "no turns before the start")
	check(not server.start_game(BO, land), "Bo can't start")
	for point in land.size():
		if land[point] == Land.MINE:
			land[point] = Land.FOREST
	check(server.start_game(ADA, land), "Ada starts")
	check_equal(server.world.land_kinds(), land, "map")
	check_equal(server.world.agents.size(), 2 * people_of_a_lord(), "people")
	check(server.world.agents.all(func(agent : Agent) -> bool: return agent.job != Jobs.MINER), "nobody mines without mines")
	check_equal(server.view_only_for(ADA).map_editor, World.NOBODY, "editing is over")
	check(not server.start_game(ADA, land), "a second start")


func test_maps_that_break_the_rules() -> void:
	var server : MatchServer = MatchServer.new(7, {ADA: "Ada", BO: "Bo"})
	var land : PackedByteArray = server.world.land_kinds()
	var town_point : int = land.find(Land.BUILT)
	var open_point : int = land.find(Land.PASTURE)
	for change : Array in [[town_point, Land.FIELD], [open_point, Land.BUILT], [open_point, 200]]:
		var broken : PackedByteArray = land.duplicate()
		broken[change[0]] = change[1]
		check(not server.start_game(ADA, broken), "point %d as %d" % change)
	check(not server.start_game(ADA, land.slice(1)), "a point missing")
	check(not server.start_game(ADA, PackedByteArray()), "nothing")


func test_next_player_edits_when_the_first_leaves() -> void:
	var server : MatchServer = MatchServer.new(7, {ADA: "Ada", BO: "Bo"})
	server.remove_player(ADA)
	check_equal(server.view_only_for(BO).map_editor, 1, "Bo edits")
	check(server.start_game(BO, server.world.land_kinds()), "Bo starts")


func test_season_waits_for_everybody() -> void:
	var server : MatchServer = _server()
	check(server.end_turn(ADA, 1, []), "turn accepted")
	check(not server.advance_if_ready(), "advanced without Bo")
	check_equal(server.waiting_for(), ["Bo"] as Array[String], "waiting for")
	check(server.end_turn(BO, 1, []), "turn accepted")
	check(server.advance_if_ready(), "everybody is ready")
	check_equal(server.world.season, 2, "season")


func test_turns_that_do_not_count() -> void:
	var server : MatchServer = _server()
	check(not server.end_turn(33, 1, []), "a stranger's")
	check(not server.end_turn(ADA, 2, []), "one for another season")
	server.end_turn(ADA, 1, [Orders.set_tax(0.5)])
	check(not server.end_turn(ADA, 1, [Orders.set_tax(0.9)]), "a second one")
	server.end_turn(BO, 1, [])
	server.advance_if_ready()
	check_equal(server.world.lords[0].tax_rate, 0.5, "tax")


func test_illegal_orders_are_left_out() -> void:
	for order : Variant in [null, 5, "set_tax", {}, {"type": 3}, {"type": "win"}, {"type": "set_tax"}, {"type": "set_loans"}, {"type": "set_equipment_price", "job": Jobs.SOLDIER, "price": 5.0}, {"type": "set_equipment_price", "job": 0}, {"type": "set_loans", "coins": -1.0}, {"type": "set_loans", "coins": NAN}, {"type": "set_tax", "rate": "all"},
			Orders.set_tax(-0.1), Orders.set_tax(1.1), Orders.set_tax(NAN), Orders.set_tax(INF),
			Orders.set_tariff(9, 0.1), Orders.set_ban(-1, true), Orders.set_land_tax(1.5), {"type": "set_ban", "lord": 1, "is_banned": 1}, Orders.set_tariff(Goods.IRON, 2.0), {"type": "set_tariff", "good": "iron", "rate": 0.1},
			Orders.set_army(-1, 5.0), Orders.set_army(5, NAN), {"type": "set_army", "soldiers": 5.0, "wage": 5.0}, Orders.march(0, 1, 0, false), Orders.send_home(0, 0), Orders.set_wage(-1, 5.0), Orders.set_research(Jobs.BUILDER, 1), Orders.set_research(Jobs.FARMER, -1), Orders.build_road(0, Roads.BOTH), Orders.build_road(0, Roads.NONE), Orders.set_hire_limit(-1.0), {"type": "build_road", "region": 0, "way": 1}, Orders.set_improvements(Jobs.SMITH, 1), Orders.set_improvements(Jobs.FARMER, -1), Orders.set_apprenticeships(Jobs.SOLDIER, 1), {"type": "set_apprenticeships", "job": 0, "people": 2.0}, Orders.set_wage(0, INF), {"type": "send_home", "region": "city", "soldiers": 2}, {"type": "march", "from": 0, "to": 1, "soldiers": 5},
			Orders.set_trade(-1, 1.0, 1.0), Orders.set_trade(Goods.IRON, INF, 1.0), Orders.set_trade(Goods.IRON, 1.0, -1.0)]:
		check(not Orders.is_legal(order), "%s passed" % [order])
	var server : MatchServer = _server()
	server.end_turn(ADA, 1, [Orders.set_tax(7.0), Orders.set_tax(0.4), {}])
	server.end_turn(BO, 1, [])
	server.advance_if_ready()
	check_equal(server.world.lords[0].tax_rate, 0.4, "the legal order still counts")
	check_equal(server.world.lords[1].tax_rate, server.world.settings.starting_tax, "the other lord's tax")


func test_order_of_arrival_does_not_matter() -> void:
	var results : Array = []
	for order : Array in [[ADA, BO], [BO, ADA]]:
		var server : MatchServer = _server()
		for player : int in order:
			server.end_turn(player, 1, [Orders.set_tax(0.1 if player == ADA else 0.8)])
		server.advance_if_ready()
		results.append(fingerprint(server.world))
	check_equal(results[0], results[1], "world")


func test_nobody_waits_for_a_player_who_left() -> void:
	var server : MatchServer = _server()
	server.end_turn(ADA, 1, [])
	server.remove_player(BO)
	check(server.advance_if_ready(), "Ada is alone now")
	server.remove_player(ADA)
	check(not server.advance_if_ready(), "a game without players stands still")


func test_turn_log_replays_the_game() -> void:
	var server : MatchServer = _server()
	for i in 4:
		server.end_turn(BO, i + 1, [Orders.set_tax(0.1 * i)])
		server.end_turn(ADA, i + 1, [Orders.set_tax(0.2 * i)])
		server.advance_if_ready()
	var replay : World = make_world()
	for turns in server.turn_log:
		Simulation.advance(replay, turns)
	check_equal(fingerprint(replay), fingerprint(server.world), "world")


##Two games with the same orders, one of them working ahead between the turns.
func test_working_ahead_changes_nothing() -> void:
	var servers : Array = [_server(), _server()]
	var turns : Array = [[[], []], [[Orders.set_tax(0.3)], []], [[Orders.set_army(40, 9.0)], [Orders.set_trade(Goods.IRON, 10.0, 15.0)]], [[], [Orders.set_tax(0.2)]]]
	for turn : Array in turns:
		for server : MatchServer in servers:
			var old_world : World = server.world
			var ahead : bool = server == servers[1]
			if ahead:
				_work_ahead(server, 20)
				check_equal(server.world.season, servers[0].world.season - 1, "season while the lords are planning")
			server.end_turn(ADA, server.world.season, turn[0])
			if ahead:
				_work_ahead(server, 5)
			server.end_turn(BO, server.world.season, turn[1])
			server.advance_if_ready()
			var early : bool = turn[1].any(func(order : Dictionary) -> bool: return not order.type in Orders.LATE)
			check_equal(server.world != old_world, ahead and not early, "whether it used what was worked out ahead")
		check_equal(fingerprint(servers[1].world), fingerprint(servers[0].world), "world after season %d" % (servers[0].world.season - 1))


func _work_ahead(server : MatchServer, times : int) -> void:
	for i in times:
		server.work_ahead()


func test_a_copied_world_goes_its_own_way() -> void:
	var world : World = make_world_with_loans()
	play(world, 3, 0.1)
	var before : int = fingerprint(world)
	var copy : World = Copier.copy_world(world)
	check_equal(fingerprint(copy), before, "the copy")
	play(copy, 2, 0.1)
	check_equal(fingerprint(world), before, "the original")
	play(world, 2, 0.1)
	check_equal(fingerprint(copy), fingerprint(world), "both two seasons later")
