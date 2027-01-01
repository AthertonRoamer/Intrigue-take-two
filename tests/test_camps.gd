extends TestCase

##Soldiers shop and eat where they stand, in a camp if there is no town, and may desert when they go hungry.

const ADA : int = 0


func _open_land(world : World) -> int:
	for region in world.region_lord.size():
		if world.region_lord[region] == ADA and world.towns.all(func(town : Town) -> bool: return town.region != region):
			return region
	return -1


##Moves soldiers out of Ada's city.
func _camp(world : World, count : int, region : int) -> Array[Agent]:
	var soldiers : Array[Agent] = Armies.garrison(world.towns[world.lords[ADA].city].region, world).slice(0, count)
	for agent in soldiers:
		Armies.station(agent, region, world)
	return soldiers


func _grain_sold_in(market : int, world : World) -> float:
	var units : float = 0.0
	for route : Vector3i in world.trade_log.whole_game:
		if route.y == market:
			check_equal(route.z, Goods.GRAIN, "good sold in a camp")
			units += world.trade_log.whole_game[route].units
	return units


func test_soldiers_shop_in_the_town_they_guard() -> void:
	var world : World = make_world(["Ada"])
	var village : Town = world.towns[2]
	var soldier : Agent = _camp(world, 1, village.region)[0]
	check_equal(world.markets.size(), world.towns.size(), "a town needs no camp")
	soldier.coins = 1000.0
	soldier.stock[Goods.GRAIN] = 0.0
	var elsewhere : Array = world.agents.filter(func(agent : Agent) -> bool: return agent.place != village.id)
	for agent : Agent in elsewhere:
		agent.stock[Goods.GRAIN] = 0.0
	Trade.run(world)
	check(soldier.stock[Goods.GRAIN] > 0.0, "he bought nothing, though only his post has grain")
	check_equal(soldier.town, world.lords[ADA].city, "home")


func test_merchants_feed_a_camp() -> void:
	var games : int = 6 #how soon the first merchant comes is chance
	var sold : float = 0.0
	var eaten : float = 0.0
	for game_seed in games:
		var world : World = make_world(["Ada"], game_seed)
		world.settings.desertion = 0.0 #so the camp is still there when he does
		play(world, 4, 0.05)
		_camp(world, 8, _open_land(world))
		check_equal(world.markets.size(), world.towns.size() + 1, "markets")
		var camp : Town = world.markets[-1]
		for season in 12:
			Simulation.advance(world, {})
			eaten += Armies.garrison(camp.region, world).reduce(func(sum : float, agent : Agent) -> float: return sum + 1.0 - agent.hunger, 0.0) / games
		sold += _grain_sold_in(camp.id, world) / games
	check(sold > 20.0, "merchants only sold %.1f grain there" % sold)
	check(eaten > 40.0, "soldiers only had %.1f meals" % eaten)


func test_a_camp_closes_when_the_last_soldier_leaves_and_opens_again() -> void:
	var world : World = make_world(["Ada"])
	var region : int = _open_land(world)
	var soldiers : Array[Agent] = _camp(world, 6, region)
	for agent in soldiers:
		agent.stock[Goods.GRAIN] = 0.0
	Trade.run(world)
	var camp : Town = world.markets[-1]
	check(camp.wanted[Goods.GRAIN] > 0.0 and camp.price[Goods.GRAIN] > 0.0, "nobody asks for food")
	for agent in soldiers:
		Armies.station(agent, world.towns[0].region, world)
	Trade.run(world)
	check_equal([camp.wanted[Goods.GRAIN], camp.price[Goods.GRAIN]], [0.0, 0.0], "wanted, and the price, once it is empty")
	_camp(world, 1, region)
	check_equal(world.markets.size(), world.towns.size() + 1, "the same camp is used again")


func test_hungry_soldiers_desert() -> void:
	var world : World = make_world(["Ada"])
	world.settings.desertion = 1.0
	var region : int = _open_land(world)
	var soldiers : Array[Agent] = _camp(world, 6, region)
	for i in soldiers.size():
		soldiers[i].hunger = 1.0 if i < 4 else 0.0
	var store : float = world.lords[ADA].stockpile[Goods.GEAR]
	Armies.desert(world)
	check_equal(Armies.garrison(region, world), soldiers.slice(4), "those who ate stay")
	check_equal(world.lords[ADA].deserters, 4, "deserters")
	check_equal(world.lords[ADA].stockpile[Goods.GEAR], store, "the store gets no gear back")
	for deserter in soldiers.slice(0, 4):
		check_equal([deserter.job, deserter.place, deserter.post], [Jobs.FARMER, deserter.town, Agent.NOWHERE], "job, place and post")
		check(deserter.stock[Goods.GEAR] > 0.0, "he left his gear")
		world.lords[ADA].soldiers_wanted = 1000
		check(not Armies.has_place_for(deserter, world), "he is taken back at once")
	world.season += world.settings.desertion_ban
	check(Armies.has_place_for(soldiers[0], world), "he is never taken back")


func test_the_lord_hears_of_deserters() -> void:
	var world : World = make_world(["Ada"])
	world.settings.desertion = 1.0
	for agent in _camp(world, 6, _open_land(world)):
		agent.stock[Goods.GRAIN] = 0.0
		agent.coins = 0.0
	world.lords[ADA].coffers = 0.0
	Simulation.advance(world, {})
	check(world.lords[ADA].deserters > 0, "nobody deserted")
	check(world.reports[ADA].any(func(line : String) -> bool: return line.contains("deserted")), "the report doesn't say so")


func test_a_world_with_camps_can_be_copied_and_shown() -> void:
	var world : World = make_world(["Ada", "Bo"])
	play(world, 3, 0.05)
	_camp(world, 8, _open_land(world))
	play(world, 2, 0.05)
	var copy : World = Copier.copy_world(world)
	for each : World in [world, copy]:
		play(each, 3, 0.05)
	check_equal(fingerprint(copy), fingerprint(world), "a copy goes on like the original")
	var details : DebugDetails = load("res://game/ui/match_screen.tscn").instantiate().get_node("%Details")
	details._view = WorldView.for_lord(world, ADA)
	details._region = world.markets[-1].region
	check(details._describe_region().contains("{Camp market}"), "the region doesn't show the camp's market")
	details.owner.free()
