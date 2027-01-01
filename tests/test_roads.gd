extends TestCase

##Roads: who can build them, how far soldiers get on them, and what they save merchants.

const ADA : int = 0
const BO : int = 1


##Two lords, with nobody under arms.
func _make_world_without_soldiers() -> World:
	var world : World = make_world()
	for lord in world.lords:
		lord.soldiers_wanted = 0
		Armies.dismiss(lord, world)
	return world


func _station(world : World, lord : int, region : int, count : int) -> void:
	for agent in world.residents(world.towns[world.lords[lord].city]).filter(func(someone : Agent) -> bool: return someone.job != Jobs.SOLDIER).slice(0, count):
		Work.change_job(agent, Jobs.SOLDIER, Agent.NOWHERE, world)
		agent.post = region
		agent.tool_life[Jobs.SOLDIER] = 10


func _march(world : World, from : int, to : int, soldiers : int) -> void:
	Orders.apply(Orders.march(from, to, soldiers, false), world.lords[ADA])
	Armies.march(world)
	world.lords[ADA].start_season()


func _way(world : World, from : Vector2i, to : Vector2i, blocked : Dictionary = {}) -> Array:
	return Roads.march_way(world.region_at(from), world.region_at(to), world.size, world.roads, blocked, world.settings).map(world.cell_of)


func test_soldiers_go_straight_through_regions_with_a_road() -> void:
	var world : World = make_world()
	var start : Vector2i = Vector2i(1, 1)
	check_equal(_way(world, start, Vector2i(2, 1)), [Vector2i(2, 1)], "next to it, without roads")
	check_equal(_way(world, start, Vector2i(3, 1)), [], "further, without roads")
	world.roads[world.region_at(Vector2i(2, 1))] = Roads.UP_DOWN
	check_equal(_way(world, start, Vector2i(3, 1)), [], "across a road that goes the other way")
	world.roads[world.region_at(Vector2i(2, 1))] = Roads.LEFT_RIGHT
	check_equal(_way(world, start, Vector2i(3, 1)), [Vector2i(2, 1), Vector2i(3, 1)], "along a road")
	check_equal(_way(world, start, Vector2i(2, 2)), [], "around a corner")
	world.roads[world.region_at(Vector2i(2, 1))] = Roads.BOTH
	check_equal(_way(world, start, Vector2i(2, 2)), [Vector2i(2, 1), Vector2i(2, 2)], "around a corner at a crossroads")
	for x in range(3, 7):
		world.roads[world.region_at(Vector2i(x, 1))] = Roads.LEFT_RIGHT
	check_equal(_way(world, start, Vector2i(4, 1)).size(), 3, "regions in a season")
	check_equal(_way(world, start, Vector2i(5, 1)), [], "too far even on a road")
	check_equal(_way(world, start, Vector2i(4, 1), {world.region_at(Vector2i(3, 1)): true}), [], "past a blocked region")
	check_equal(_way(world, start, Vector2i(3, 1), {world.region_at(Vector2i(3, 1)): true}).size(), 2, "regions to a guarded one")


func test_an_army_takes_land_further_along_a_road() -> void:
	var world : World = _make_world_without_soldiers()
	var row : Array = range(3).map(func(i : int) -> int: return world.region_at(Vector2i(4 + i, 1))) #Ada's last region, and two of Bo's
	check_equal(row.map(func(region : int) -> int: return world.region_lord[region]), [ADA, BO, BO], "rulers before")
	_station(world, ADA, row[0], 10)
	_march(world, row[0], row[2], 10)
	check_equal(world.region_lord[row[2]], BO, "ruler without a road")
	world.roads[row[1]] = Roads.LEFT_RIGHT
	_march(world, row[0], row[2], 10)
	check_equal([world.region_lord[row[1]], world.region_lord[row[2]]], [BO, ADA], "rulers after using Bo's road")
	check_equal(Armies.garrison(row[2], world).size(), 10, "soldiers there")


func test_soldiers_on_the_road_have_to_be_fought() -> void:
	var world : World = _make_world_without_soldiers()
	var row : Array = range(3).map(func(i : int) -> int: return world.region_at(Vector2i(4 + i, 1)))
	world.roads[row[1]] = Roads.LEFT_RIGHT
	_station(world, ADA, row[0], 40)
	_station(world, BO, row[1], 5)
	_march(world, row[0], row[2], 40)
	check_equal(world.battles.map(func(battle : Dictionary) -> int: return battle.region), [row[1]], "where they fought")
	check_equal([world.region_lord[row[1]], world.region_lord[row[2]]], [ADA, BO], "rulers")


func test_a_lord_builds_on_his_own_land_as_long_as_he_can_pay() -> void:
	var world : World = make_world()
	var ada : Lord = world.lords[ADA]
	var cost : float = world.settings.road_cost
	var own : int = world.towns[1].region
	var coins : float = total_coins(world)
	var builders : float = world.residents(world.towns[1]).reduce(func(sum : float, agent : Agent) -> float: return sum + agent.coins, 0.0)
	ada.coffers += cost * 2.5 + ada.wages_due() - ada.coffers
	coins = total_coins(world)
	for order : Dictionary in [Orders.build_road(world.region_lord.find(BO), Roads.UP_DOWN), Orders.build_road(-1, Roads.UP_DOWN), Orders.build_road(9999, Roads.UP_DOWN),
			Orders.build_road(own, Roads.LEFT_RIGHT), Orders.build_road(own, Roads.LEFT_RIGHT), Orders.build_road(own, Roads.UP_DOWN), Orders.build_road(own + 1, Roads.UP_DOWN)]:
		Orders.apply(order, ada)
	Investments.pay(world)
	check_equal([world.roads[own], world.roads[own + 1], world.roads.count(Roads.NONE)], [Roads.BOTH, Roads.NONE, world.roads.size() - 1], "roads")
	check_equal([ada.roads_built, ada.roads_unpaid, ada.invested], [2, 1, cost * 2.0], "counted")
	check_near(world.residents(world.towns[1]).reduce(func(sum : float, agent : Agent) -> float: return sum + agent.coins, 0.0), builders + cost * 2.0, "coins of the village that built them", 0.01)
	check_near(total_coins(world), coins, "all coins", 0.01)


func test_carts_wear_less_on_a_road_but_are_no_faster() -> void:
	var world : World = make_world()
	var wear : Array = world.towns.map(func(town : Town) -> int: return world.cart_wear(world.towns[0], town))
	var rounds : Array = world.towns.map(func(town : Town) -> int: return world.rounds_between(world.towns[0], town))
	world.roads[0] = Roads.UP_DOWN #out of the way
	world.forget_wear()
	check_equal(world.towns.map(func(town : Town) -> int: return world.cart_wear(world.towns[0], town)), wear, "wear without roads on the way")
	world.roads.fill(Roads.BOTH)
	world.forget_wear()
	check(world.cart_wear(world.towns[0], world.towns[5]) < wear[5], "the trip to the other city wears as much")
	check_near(Roads.wear_from(0, world)[4], 4.0 * world.settings.road_wear, "wear of four regions straight on")
	check_equal(world.towns.map(func(town : Town) -> int: return world.rounds_between(world.towns[0], town)), rounds, "markets until they arrive")


func test_roads_are_planned_on_the_map_and_used_for_marches() -> void:
	var world : World = make_world()
	world.lords[ADA].coffers = 5000.0
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var show : Callable = func() -> void:
		var view : Dictionary = WorldView.for_lord(world, ADA)
		view.map_editor = World.NOBODY
		screen._show_view(view)
	show.call()
	var tab : InvestTab = screen.get_node("%Invest")
	var map : MapView = screen.get_node("%Map")
	var city : int = world.towns[0].region
	map._select(world.region_lord.find(BO))
	check(not screen.get_node("%RoadUpDown").visible, "a road on Bo's land")
	map._select(city + 1)
	screen.get_node("%RoadLeftRight").button_pressed = true
	screen.get_node("%RoadUpDown").button_pressed = true
	check_equal(tab.planned_orders(), [Orders.build_road(city + 1, Roads.LEFT_RIGHT), Orders.build_road(city + 1, Roads.UP_DOWN)], "orders for both")
	screen.get_node("%RoadUpDown").button_pressed = false
	check_equal(map._planned_roads, [Vector2i(city + 1, Roads.LEFT_RIGHT)] as Array[Vector2i], "shown on the map")
	map._select(city + 2)
	check(not screen.get_node("%RoadLeftRight").button_pressed, "the next region has none planned")
	var war : WarTab = screen.get_node("%War")
	check(not war._can_reach_target(city), "the city is too far without a road")
	Simulation.advance(world, {ADA: tab.planned_orders()})
	show.call()
	check_equal(tab.planned_orders(), [], "nothing planned any more")
	check(war._can_reach_target(city), "the city is still too far")
	map._select(city + 1)
	check(screen.get_node("%RoadLeftRight").button_pressed and screen.get_node("%RoadLeftRight").disabled, "the road isn't shown as built")
	check(screen.get_node("%RegionInfo").get_parsed_text().contains("Roads: left-right"), "nothing about the road: %s" % screen.get_node("%RegionInfo").get_parsed_text())
	check("\n".join(world.reports[ADA]).contains("you built 1 road."), str(world.reports[ADA]))
	screen.current_match.free()
