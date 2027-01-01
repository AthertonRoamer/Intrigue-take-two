extends TestCase

const ADA : int = 0
const BO : int = 1


##One person of a town with this job and nothing else around: no herds, and nobody else works land.
func _only(world : World, job : int, horses : float, kind : int) -> Agent:
	for agent in world.agents:
		world.move_worker(agent, Agent.NOWHERE)
	for land in world.points:
		land.herd = 0
		land.is_protected = false
	var agent : Agent = world.agents[0]
	Work.change_job(agent, job, Agent.NOWHERE, world)
	agent.sentiment = 1.0
	agent.skill[job] = 1.0
	agent.stock[Goods.HORSE] = horses
	if kind >= 0:
		var point : int = _points_near(world, 1)[0]
		world.points[point].kind = kind
		world.move_worker(agent, point)
	return agent


func _points_near(world : World, count : int) -> Array:
	return world.points_in_reach(world.towns[0]).filter(func(point : int) -> bool: return world.points[point].kind == Land.PASTURE).slice(0, count)


func test_every_lord_starts_with_as_many_wild_horses() -> void:
	for names : Array in [["Ada"], ["Ada", "Bo"], ["Ada", "Bo", "Cy"]]:
		var world : World = make_world(Array(names, TYPE_STRING, "", null))
		for lord in world.lords:
			var wild : int = 0
			for point in world.points.size():
				if world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
					wild += world.points[point].herd
					check(world.points[point].herd == 0 or world.points[point].is_protected, "a herd without protection")
			check_equal(wild, world.settings.herds * world.settings.herd_size, "wild horses of %s" % lord.name)


func test_breeders_catch_two_and_then_breed() -> void:
	var world : World = make_world()
	var agent : Agent = _only(world, Jobs.BREEDER, 0.0, Land.PADDOCK)
	var herd : Land = world.points[_points_near(world, 5)[4]]
	herd.herd = 5
	Horses.breed(agent, world)
	Horses.breed(agent, world)
	check_equal([agent.stock[Goods.HORSE], herd.herd], [2.0, 3], "his horses, and the wild ones left")
	Horses.breed(agent, world)
	check_near(agent.stock[Goods.HORSE], 2.0 + 2.0 * world.settings.foals, "with the first foals")
	check_equal(herd.herd, 3, "wild ones left")
	agent.stock[Goods.HORSE] = 10.0
	Horses.breed(agent, world)
	check_near(agent.stock[Goods.HORSE], 10.0 + world.settings.paddock_horses * world.settings.foals, "only as many breed as have room")
	agent.stock[Goods.HORSE] = 0.0
	herd.herd = 2
	Horses.breed(agent, world)
	check_equal([agent.stock[Goods.HORSE], herd.herd], [0.0, 2], "the last pair stays wild")


func test_breeders_sell_what_has_no_room() -> void:
	var world : World = make_world()
	var agent : Agent = _only(world, Jobs.BREEDER, world.settings.paddock_horses + 1.5, Land.PADDOCK)
	for coins : float in [1000.0, 1.0]:
		agent.coins = coins
		var bids : Market.Book = Market.Book.new(true)
		var asks : Market.Book = Market.Book.new(false)
		Horses.order(agent, world.towns[0], bids, asks, Routes.new(world), world)
		check_equal(bids.size(), 0, "bids")
		check_near(asks.units, 1.5 if coins > 1.0 else world.settings.paddock_horses - 0.5, "for sale with %d coins" % coins)


func test_a_farmer_with_a_horse_works_two_fields() -> void:
	var made : Array[float] = []
	for horses : float in [0.0, 0.9, 1.0, 2.0]:
		var world : World = make_world()
		var agent : Agent = _only(world, Jobs.FARMER, horses, Land.FIELD)
		agent.stock[Goods.GRAIN] = 0.0
		Horses.take_second_fields(Places.new(world), world)
		Work._do_job(agent, world)
		made.append(agent.stock[Goods.GRAIN])
		if horses == 1.0:
			var second : int = agent.second_field
			check_equal(world.points[second].workers, 2, "workers, both places on his own field taken")
			agent.stock[Goods.HORSE] = 0.0
			Horses.take_second_fields(Places.new(world), world)
			check_equal([agent.second_field, world.points[second].workers], [Agent.NOWHERE, 1], "without the horse")
	check_near(made[1], made[0], "grain with a foal")
	check_near(made[2], made[0] * 2.0, "grain with a horse")
	check_near(made[3], made[2], "grain with two horses")


func test_each_horse_pulls_a_cart_for_a_merchant() -> void:
	var world : World = make_world()
	var agent : Agent = _only(world, Jobs.MERCHANT, 0.0, -1)
	agent.tool_life[Jobs.MERCHANT] = 10
	var one_cart : float = Merchants.room(agent, world.settings)
	for horses : int in 4:
		agent.stock[Goods.HORSE] = horses
		check_near(Merchants.room(agent, world.settings), one_cart * (1 + mini(horses, world.settings.merchant_horses)), "room with %d horses" % horses)


func test_horses_eat_and_some_die_without_food() -> void:
	var world : World = make_world()
	world.settings.horse_seasons = 1e9
	world.settings.horse_hunger = 1.0
	var agent : Agent = _only(world, Jobs.BREEDER, 4.0, -1)
	for other in world.agents:
		if other != agent:
			other.stock[Goods.HORSE] = 0.0
	agent.stock[Goods.GRAIN] = 10.0
	Horses.live(world)
	check_near(agent.stock[Goods.GRAIN], 10.0 - 4.0 * world.settings.horse_meal, "grain left")
	check_near(agent.stock[Goods.HORSE], 4.0, "horses that were fed")
	agent.stock[Goods.GRAIN] = 0.0
	Horses.live(world)
	check_near(agent.stock[Goods.HORSE], 0.0, "horses that weren't")
	var lord : Lord = world.lords[ADA]
	lord.stockpile[Goods.HORSE] = 2.0
	lord.stockpile[Goods.GRAIN] = 5.0
	Horses.live(world)
	check_near(lord.stockpile[Goods.GRAIN], 5.0 - 2.0 * world.settings.horse_meal, "the lord's grain")
	check_near(lord.stockpile[Goods.HORSE], 2.0, "the lord's horses")


func test_protected_land_is_for_horses_only() -> void:
	var world : World = make_world()
	var farmer : Agent = _only(world, Jobs.FARMER, 0.0, Land.FIELD)
	var point : int = farmer.workplace
	var of_bo : int = world.region_lord.find(BO) * World.POINTS_PER_REGION
	check(Orders.is_legal(Orders.protect([point], true)) and not Orders.is_legal(Orders.protect([-1], true)) and not Orders.is_legal(Orders.protect(["a"], true)), "which orders are legal")
	Orders.apply(Orders.protect([point, of_bo, 10000000], true), world.lords[ADA])
	Horses.protect(world)
	check(world.points[point].is_protected and not world.points[of_bo].is_protected, "only his own land")
	check_equal(farmer.workplace, Agent.NOWHERE, "the farmer's field")
	check(not world.points[point].can_become(Land.MINE) and world.points[point].can_become(Land.PADDOCK), "what can be made there")
	world.points[point].kind = Land.PASTURE
	world.points[point].herd = 2
	check(not world.points[point].can_become(Land.PADDOCK), "a horse pasture where a herd lives")
	Orders.apply(Orders.protect([point], false), world.lords[ADA])
	Horses.protect(world)
	check(world.points[point].can_become(Land.FIELD), "a field once it is open again")


func _mounted_army(world : World, count : int, mounted : int) -> int:
	for lord in world.lords:
		lord.soldiers_wanted = 0
		Armies.dismiss(lord, world)
		lord.stockpile = Goods.none()
	var post : int = world.towns[0].region
	for agent in world.residents(world.towns[0]).slice(0, count):
		Work.change_job(agent, Jobs.SOLDIER, Agent.NOWHERE, world)
		agent.post = post
		agent.skill[Jobs.SOLDIER] = 1.0
	world.lords[ADA].soldiers_wanted = count
	world.lords[ADA].stockpile[Goods.HORSE] = mounted
	Armies.equip(world)
	return post


func test_soldiers_get_horses_from_the_store_and_give_them_back() -> void:
	var world : World = make_world()
	var post : int = _mounted_army(world, 5, 3)
	var riders : Array = Armies.garrison(post, world).filter(func(agent : Agent) -> bool: return agent.is_mounted)
	check_equal([riders.size(), world.lords[ADA].stockpile[Goods.HORSE]], [3, 0.0], "riders, and horses in store")
	check_near(Armies.total_strength(Armies.garrison(post, world), world.settings), 2.0 + 3.0 * world.settings.horse_boost, "strength")
	Work.change_job(riders[0], Jobs.FARMER, Agent.NOWHERE, world)
	check_equal([riders[0].is_mounted, world.lords[ADA].stockpile[Goods.HORSE]], [false, 1.0], "after one left")


func test_horses_take_soldiers_twice_as_far() -> void:
	var size : Vector2i = Vector2i(9, 1)
	for paved : bool in [false, true]:
		var roads : Array = range(9).map(func(_region : int) -> int: return Roads.LEFT_RIGHT if paved else Roads.NONE)
		for legs : int in [1, 2]:
			var reached : Array = range(1, 9).filter(func(to : int) -> bool: return not Roads.march_way(0, to, size, roads, {}, GameSettings.new(), legs).is_empty())
			check_equal(reached.size(), legs * (3 if paved else 1), "regions in a season")
	check(Roads.march_way(0, 2, size, range(9).map(func(_region : int) -> int: return Roads.NONE), {1: true}, GameSettings.new(), 2).is_empty(), "past an enemy")


##The far march comes second, but still gets the riders.
func test_only_riders_go_where_it_is_far() -> void:
	var world : World = make_world()
	var post : int = _mounted_army(world, 5, 2)
	Orders.apply(Orders.march(post, post + 1, 3, false), world.lords[ADA])
	Orders.apply(Orders.march(post, post + 2, 5, false), world.lords[ADA])
	Armies.march(world)
	check_equal([post, post + 1, post + 2].map(func(region : int) -> int: return Armies.garrison(region, world).size()), [0, 3, 2], "soldiers in each region")
	check(Armies.garrison(post + 2, world).all(func(agent : Agent) -> bool: return agent.is_mounted), "somebody walked")


func test_horses_fall_in_battle() -> void:
	var world : World = make_world()
	world.settings.deadliness = 0.5
	var post : int = _mounted_army(world, 40, 40)
	var army : Array[Agent] = Armies.garrison(post, world)
	var enemy : Array[Agent] = []
	for agent in world.residents(world.towns[world.lords[BO].city]).slice(0, 40):
		Work.change_job(agent, Jobs.SOLDIER, Agent.NOWHERE, world)
		agent.skill[Jobs.SOLDIER] = 1.0
		enemy.append(agent)
	Armies._fight(post, {ADA: army, BO: enemy}, World.NOBODY, world)
	var riders : int = army.filter(func(agent : Agent) -> bool: return agent.is_mounted).size()
	check(army.size() < 40 and riders < army.size() and riders > 0, "%d soldiers and %d horses are left" % [army.size(), riders])


func test_people_breed_sell_and_use_horses() -> void:
	var world : World = make_world()
	var seen : Dictionary = {}
	for season in 40:
		Simulation.advance(world, {ADA: [Orders.set_trade(Goods.HORSE, 2.0, 100.0)]})
		for agent in world.agents:
			if agent.job == Jobs.BREEDER:
				seen.breeder = true
			if agent.second_field != Agent.NOWHERE:
				seen.second = true
				check(agent.job == Jobs.FARMER and world.points[agent.second_field].workers > 0, "who works a second field")
			if agent.is_mounted:
				seen.rider = true
				check(agent.job == Jobs.SOLDIER, "who rides")
		for town in world.towns:
			if town.traded[Goods.HORSE] > 0.0:
				seen.sold = true
	check_equal(seen.size(), 4, "breeders, second fields, riders and sales in 40 seasons: %s" % seen)


func test_land_is_protected_on_the_map() -> void:
	var world : World = make_world()
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var view : Dictionary = WorldView.for_lord(world, ADA)
	view.map_editor = World.NOBODY
	screen._show_view(view)
	var laws : LawsTab = screen.get_node("%Laws")
	var map : MapView = screen.get_node("%Map")
	screen.get_node("%Tabs").current_tab = screen.get_node("%Tabs").get_tab_idx_from_control(laws)
	check(not map.selecting, "marking before it is switched on")
	screen.get_node("%MarkProtected").button_pressed = true
	check(map.selecting, "not marking")
	var points : Array[int] = []
	points.assign(_points_near(world, 9).filter(func(point : int) -> bool: return not world.points[point].is_protected).slice(0, 2))
	map.points_selected.emit(points + ([world.region_lord.find(BO) * World.POINTS_PER_REGION] as Array[int]))
	check_equal(laws.planned_orders(), [Orders.protect(points, true)], "orders")
	map.points_selected.emit(points)
	check_equal(laws.planned_orders(), [], "orders after undoing it")
	screen.get_node("%Tabs").current_tab = 0
	check(not map.selecting, "still marking on another tab")
	screen.current_match.free()
