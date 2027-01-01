extends TestCase


func test_every_lord_starts_as_the_brief_says() -> void:
	for lord_count in [1, 2, 3, 5]:
		var names : Array[String] = []
		for i in lord_count:
			names.append("Lord %d" % i)
		var world : World = make_world(names)
		for lord in world.lords:
			var towns : Array[Town] = world.towns.filter(func(town : Town) -> bool: return world.lord_of(town) == lord)
			var sizes : Array = towns.map(func(town : Town) -> int: return world.residents(town).size())
			var villages : Array = towns.slice(1).map(func(_town : Town) -> int: return world.settings.village_people)
			check_equal(sizes, [world.settings.city_people] + villages, "people in the towns of %s of %d" % [lord.name, lord_count])
			check_equal(villages.size(), 4, "villages")
			if lord_count != 3:
				check_equal(world.region_lord.count(lord.id), world.settings.home_size ** 2, "regions of %s of %d" % [lord.name, lord_count])


func test_three_lords_get_as_much_land_and_the_same_borders() -> void:
	for map in HomeLands.NAMES.size():
		var settings : GameSettings = GameSettings.new()
		settings.three_lord_map = map
		var world : World = WorldGenerator.lay_out(7, ["Ada", "Bo", "Cy"] as Array[String], settings)
		var borders : Dictionary = {} #[lord, lord] -> sides they share
		for a in world.region_lord.size():
			for b in a:
				if world.are_neighbours(a, b) and world.region_lord[a] != world.region_lord[b]:
					var pair : Array = [world.region_lord[a], world.region_lord[b]]
					pair.sort()
					borders[pair] = borders.get(pair, 0) + 1
		check_equal(borders, {[0, 1]: 6, [0, 2]: 6, [1, 2]: 6}, "borders with the map %s" % HomeLands.NAMES[map])
		var in_reach : Dictionary = {} #as a set
		for lord in world.lords:
			check(world.region_lord.count(lord.id) in [26, 27], "%s has %d regions" % [lord.name, world.region_lord.count(lord.id)])
			var towns : Array[Town] = world.towns.filter(func(town : Town) -> bool: return world.lord_of(town) == lord)
			check_equal(towns.map(func(town : Town) -> bool: return town.is_city), [true, false, false, false, false], "towns of %s" % lord.name)
			check_equal(lord.city, towns[0].id, "city of %s" % lord.name)
			for town in towns:
				for point in world.points_in_reach(town):
					in_reach[point] = true
		check_equal(in_reach.size(), world.points.size(), "points somebody can work")


##Where there are more people than fields and mines, the rest clear land from the first season on.
func test_everybody_starts_with_work_within_the_limits() -> void:
	var world : World = make_world()
	for agent in world.agents:
		var has_free_field : bool = Places.new(world).free_point(agent.town, Jobs.FARMER) != Agent.NOWHERE
		check(agent.job in [Jobs.SOLDIER, Jobs.SMITH] or agent.workplace != Agent.NOWHERE or not has_free_field, "agent %d has no work" % agent.id)
	_check_workers(world)
	play(world, 30, 0.3)
	_check_workers(world)


func test_seed_decides_the_world() -> void:
	check_equal(fingerprint(make_world()), fingerprint(make_world()), "same seed")
	check(fingerprint(make_world()) != fingerprint(make_world(["Ada", "Bo"], 8)), "other seed, same world")


func _check_workers(world : World) -> void:
	var counted : Dictionary = {}
	for agent in world.agents:
		for point : int in [agent.workplace, agent.second_field]:
			counted[point] = counted.get(point, 0) + 1
	for point in world.points.size():
		var workers : int = world.points[point].workers
		if workers != counted.get(point, 0) or workers > world.settings.mine_workers:
			check(false, "point %d says it has %d workers, and has %d" % [point, workers, counted.get(point, 0)])
	check(true, "")
