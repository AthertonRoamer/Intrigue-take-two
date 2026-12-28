extends TestCase

const ADA : int = 11
const BO : int = 22


func _server() -> MatchServer:
	return MatchServer.new(7, {ADA: "Ada", BO: "Bo"})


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
	for order : Variant in [null, 5, "set_tax", {}, {"type": 3}, {"type": "win"}, {"type": "set_tax"}, {"type": "set_tax", "rate": "all"},
			Orders.set_tax(-0.1), Orders.set_tax(1.1), Orders.set_tax(NAN), Orders.set_tax(INF),
			Orders.set_tariff(9, 0.1), Orders.set_tariff(Goods.IRON, 2.0), {"type": "set_tariff", "good": "iron", "rate": 0.1},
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
