extends TestCase

##Long games that show whether the economy keeps going. They take a while.

const RECOVERY_GAMES : int = 6


func test_economy_feeds_itself_at_a_moderate_tax_without_an_army() -> void:
	_check_economy(0.2, 0)


func test_economy_feeds_the_starting_army_at_the_starting_tax() -> void:
	var settings : GameSettings = GameSettings.new()
	_check_economy(settings.starting_tax, settings.city_soldiers + 4 * settings.village_soldiers)


func _check_economy(tax : float, soldiers : int) -> void:
	for game_seed in 5:
		var world : World = make_world(["Ada"], game_seed)
		Simulation.advance(world, {0: [Orders.set_tax(tax), Orders.set_army(soldiers, world.settings.starting_wage)]})
		play(world, 39, tax)
		var stats : Dictionary = world.history[-1].lords[0]
		check(stats.hungry < stats.people * 0.1, "%d hungry with seed %d" % [stats.hungry, game_seed])
		check(stats.miners > 0 and stats.equipped > stats.people * 0.4, "seed %d has %d miners and %d equipped" % [game_seed, stats.miners, stats.equipped])


func test_people_recover_when_a_crushing_tax_ends() -> void:
	var still_hungry : float = 0.0 #on average, because one game can be luckier than another
	for game_seed in RECOVERY_GAMES:
		var world : World = make_world(["Ada"], game_seed)
		play(world, 25, 1.0)
		var starving : int = world.history[-1].lords[0].hungry
		check(starving > 100, "only %d starved with seed %d" % [starving, game_seed])
		play(world, 25, 0.0)
		still_hungry += float(world.history[-1].lords[0].hungry) / RECOVERY_GAMES
	check(still_hungry < 40.0, "%.1f of 400 are still hungry" % still_hungry)
