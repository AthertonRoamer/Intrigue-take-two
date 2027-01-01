class_name TestCase
extends Node

var checks : int = 0
var failures : Array[String] = []


func check(condition : bool, what : String) -> void:
	checks += 1
	if not condition:
		failures.append(what)


func check_equal(actual : Variant, expected : Variant, what : String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, expected, actual])


func check_near(actual : float, expected : float, what : String, tolerance : float = 0.001) -> void:
	check(absf(actual - expected) <= tolerance, "%s: expected %s, got %s" % [what, expected, actual])


##How many people start in all of a lord's towns.
func people_of_a_lord() -> int:
	var settings : GameSettings = GameSettings.new()
	return settings.city_people + WorldGenerator.VILLAGE_CELLS.size() * settings.village_people


func make_world(names : Array[String] = ["Ada", "Bo"], game_seed : int = 7) -> World:
	return WorldGenerator.generate(game_seed, names)


func make_world_with_loans(names : Array[String] = ["Ada"]) -> World:
	var world : World = make_world(names)
	world.settings.loans_on = true
	give_fields(world)
	return world


##Maps start without any, and some tests need farmers at work.
func give_fields(world : World) -> void:
	var places : Places = Places.new(world)
	for agent in world.agents:
		if agent.job == Jobs.FARMER and agent.workplace == Agent.NOWHERE:
			var point : int = places.free_point(agent.town, Jobs.FARMER)
			if point == Agent.NOWHERE:
				point = places.point_to_make(agent.town, Jobs.FARMER)
				world.points[point].kind = Land.FIELD
			world.move_worker(agent, point)
			places.update(point)


##Plays seasons with every lord at the same tax.
func play(world : World, seasons : int, tax_rate : float) -> void:
	for i in seasons:
		var orders : Dictionary = {}
		for lord in world.lords:
			orders[lord.id] = [Orders.set_tax(tax_rate)]
		Simulation.advance(world, orders)


func total_coins(world : World) -> float:
	var total : float = 0.0
	for agent in world.agents:
		total += agent.coins
	for lord in world.lords:
		total += lord.coffers
	for loan in world.loans:
		total += loan.unspent
	return total


##The whole state in one comparable value. (Views leave nothing out for now.)
func fingerprint(world : World) -> int:
	return hash(var_to_bytes([WorldView.for_lord(world, 0), world.random.state]))
