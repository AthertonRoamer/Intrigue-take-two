extends TestCase

##Long games that show whether the economy keeps going. They take a while.

const RECOVERY_GAMES : int = 6
const LAND_GAMES : int = 3


##A lord's people fill all the land he starts with, and a little more of it means fewer of them go hungry. That is without
##builders: with them people can also get more out of the land they have, so more of it helps less.
func test_a_lord_needs_slightly_more_land_than_he_starts_with() -> void:
	var unused : float = 0.0 #share of the land he starts with, on average. Some always lies idle for a season before somebody else takes it
	var hungry : Array[float] = [0.0, 0.0] #share of his people on average, without and with more land
	for game_seed in LAND_GAMES:
		for case in 2:
			var world : World = make_world(["Ada", "Bo"], game_seed)
			world.settings.field_builders = 1000000
			world.settings.mine_builders = 1000000
			if case == 1:
				_hand_over(world, 2)
			for season in 30:
				Simulation.advance(world, {})
				if season >= 15:
					var stats : Dictionary = world.history[-1].lords[0]
					hungry[case] += float(stats.hungry) / stats.people / 15 / LAND_GAMES
			if case == 0:
				for point in world.points.size():
					unused += float(world.region_lord[point / World.POINTS_PER_REGION] == 0 and world.points[point].kind in Land.CLEARABLE and world.points[point].workers == 0) \
							/ (world.region_lord.count(0) * World.POINTS_PER_REGION) / LAND_GAMES
	check(unused < 0.07, "%.3f of the land is left over" % unused)
	check(hungry[0] < 0.15, "%.3f go hungry on the land they start with" % hungry[0])
	check(hungry[1] < hungry[0] * 0.8, "%.3f go hungry with two more regions, %.3f without" % [hungry[1], hungry[0]])


##Gives the first lord regions of open land across his border.
func _hand_over(world : World, regions : int) -> void:
	for region in world.region_lord.size():
		if regions > 0 and world.region_lord[region] == 1 and world.cell_of(region).x == world.settings.home_size \
				and world.towns.all(func(town : Town) -> bool: return town.region != region):
			world.region_lord[region] = 0
			regions -= 1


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
		check(stats.hungry < stats.people * 0.15, #(land is a little short)
				 "%d hungry with seed %d" % [stats.hungry, game_seed])
		check(stats.miners > 0 and stats.equipped > stats.people * 0.25, "seed %d has %d miners and %d equipped" % [game_seed, stats.miners, stats.equipped])


func test_people_recover_when_a_crushing_tax_ends() -> void:
	var still_hungry : float = 0.0 #on average, because one game can be luckier than another
	for game_seed in RECOVERY_GAMES:
		var world : World = make_world(["Ada"], game_seed)
		play(world, 25, 1.0)
		var starving : int = world.history[-1].lords[0].hungry
		check(starving > 100, "only %d starved with seed %d" % [starving, game_seed])
		play(world, 25, 0.0)
		still_hungry += float(world.history[-1].lords[0].hungry) / RECOVERY_GAMES
	check(still_hungry < people_of_a_lord() * 0.12, "%.1f of %d are still hungry" % [still_hungry, people_of_a_lord()])
