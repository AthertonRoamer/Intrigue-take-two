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
			check_equal(world.region_lord.count(lord.id), world.settings.home_size ** 2, "regions of %s of %d" % [lord.name, lord_count])


##Where there are more people than fields and mines, the rest clear land from the first season on.
func test_everybody_starts_with_work_within_the_limits() -> void:
	var world : World = make_world()
	for agent in world.agents:
		var has_free_field : bool = world.free_point(world.points_in_reach(world.towns[agent.town]), Jobs.LAND[Jobs.FARMER]) != Agent.NOWHERE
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
		counted[agent.workplace] = counted.get(agent.workplace, 0) + 1
	for point in world.points.size():
		var workers : int = world.points[point].workers
		if workers != counted.get(point, 0) or workers > world.settings.workers_per_point:
			check(false, "point %d says it has %d workers, and has %d" % [point, workers, counted.get(point, 0)])
	check(true, "")
