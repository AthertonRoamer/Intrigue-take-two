extends TestCase

const ADA : int = 0
const BO : int = 1


##Two lords whose only soldiers are the ones put somewhere afterwards.
func _make_peaceful_world(names : Array[String] = ["Ada", "Bo"]) -> World:
	var world : World = make_world(names)
	for lord in world.lords:
		lord.soldiers_wanted = 0
		Armies.dismiss(lord, world)
		lord.stockpile = Goods.none()
	return world


##Turns people of the lord's city into equally trained soldiers.
func _station(world : World, lord_id : int, region : int, count : int, geared : bool = true) -> void:
	var city : Town = world.towns[world.lords[lord_id].city]
	for agent in world.residents(city).filter(func(someone : Agent) -> bool: return someone.job != Jobs.SOLDIER).slice(0, count):
		Work.change_job(agent, Jobs.SOLDIER, Agent.NOWHERE, world)
		agent.post = region
		agent.skill[Jobs.SOLDIER] = 1.0
		agent.tool_life[Jobs.SOLDIER] = 10 if geared else 0


func _march(world : World, orders : Array) -> void: #[lord, from, to, soldiers, raids]
	for order : Array in orders:
		Orders.apply(Orders.march(order[1], order[2], order[3], order[4]), world.lords[order[0]])
	Armies.march(world)
	for lord in world.lords:
		lord.start_season()


func _home(world : World, lord_id : int) -> int:
	return world.towns[world.lords[lord_id].city].region


##A region of this lord without a town, and with two more like it next to it.
func _open_land(world : World, lord_id : int) -> int:
	var open : Array = range(world.region_lord.size()).filter(func(region : int) -> bool:
		return world.region_lord[region] == lord_id and world.towns.all(func(town : Town) -> bool: return town.region != region))
	for region : int in open:
		if open.filter(func(other : int) -> bool: return world.are_neighbours(region, other)).size() >= 2:
			return region
	return -1


##A region next to the target that belongs to this lord from now on, so he can march from there.
func _base(world : World, lord_id : int, target : int) -> int:
	for region in world.region_lord.size():
		if world.are_neighbours(region, target) and world.region_lord[region] == world.region_lord[target] and world.towns.all(func(town : Town) -> bool: return town.region != region):
			world.region_lord[region] = lord_id
			return region
	return -1


func test_lords_start_with_the_army_of_the_brief() -> void:
	var world : World = make_world()
	for town in world.towns:
		var soldiers : Array[Agent] = Armies.garrison(town.region, world)
		check_equal(soldiers.size(), 10 if town.is_city else 5, "soldiers in %s" % town.name)
		check(soldiers.all(func(agent : Agent) -> bool: return agent.tool_life[Jobs.SOLDIER] > 0 and agent.skill[Jobs.SOLDIER] > 0.0), "trained and equipped")


func test_wages_move_from_the_coffers_to_the_soldiers() -> void:
	var world : World = _make_peaceful_world()
	_station(world, ADA, _home(world, ADA), 10)
	var ada : Lord = world.lords[ADA]
	ada.wage = 5.0
	ada.coffers = 80.0
	var before : float = total_coins(world)
	Armies.pay(world)
	check_near(ada.coffers, 30.0, "coffers")
	check_near(ada.wages_paid, 50.0, "wages")
	check_near(total_coins(world), before, "coins", 0.01)


func test_a_wage_is_never_more_than_the_coffers_can_pay() -> void:
	check_equal(Armies.highest_wage(30.0, 30), 1.0, "30 coins for 30 soldiers")
	check_equal(Armies.highest_wage(44.0, 30), 1.0, "44 coins for 30 soldiers")
	check_equal(Armies.highest_wage(0.0, 30), 0.0, "no coins")
	var world : World = make_world(["Ada"])
	var ada : Lord = world.lords[ADA]
	check_near(ada.coffers, 3 * 30 * world.settings.starting_wage, "three seasons of wages to begin with")
	ada.coffers = 30.0
	Simulation.advance(world, {ADA: [Orders.set_army(30, 8.0), Orders.set_tax(0.0)]})
	check_equal(ada.wage, 0.0, "wage once the coffers are empty")
	check(ada.wages_paid > 0.0 and ada.wages_paid <= 30.0, "paid %.1f" % ada.wages_paid)
	check(world.reports[ADA].any(func(line : String) -> bool: return line.contains("It fell to")), "the report doesn't say so")


func test_each_town_can_have_its_own_wage() -> void:
	var world : World = _make_peaceful_world(["Ada"])
	var ada : Lord = world.lords[ADA]
	_station(world, ADA, _home(world, ADA), 4)
	var villager : Agent = world.residents(world.towns[1])[0]
	Work.change_job(villager, Jobs.SOLDIER, Agent.NOWHERE, world)
	Armies.station(villager, _home(world, ADA), world)
	ada.coffers = 1000.0
	for order : Dictionary in [Orders.set_army(20, 3.0), Orders.set_wage(1, 9.0)]:
		Orders.apply(order, ada)
	var coins : float = villager.coins
	Armies.pay(world)
	check_near(villager.coins - coins, 9.0, "wage of the villager, who stands in the city")
	check_near(ada.wages_paid, 4 * 3.0 + 9.0, "all wages")
	ada.coffers = 100.0
	Armies.limit_wage(ada)
	check_equal([ada.wage_in(0), ada.wage_in(1)], [3.0, 5.0], "wages that 100 coins can pay to 20 soldiers")
	Orders.apply(Orders.set_army(20, 4.0), ada)
	check_equal(ada.wage_in(1), 4.0, "the same everywhere again")


func test_soldiers_come_from_the_town_that_pays_best() -> void:
	var world : World = _make_peaceful_world(["Ada"])
	world.lords[ADA].coffers = 10000.0
	Simulation.advance(world, {ADA: [Orders.set_army(12, 30.0), Orders.set_wage(3, 40.0)]})
	var soldiers : Array[Agent] = Armies.soldiers_of(world.lords[ADA], world)
	check_equal(soldiers.size(), 12, "soldiers")
	check(soldiers.all(func(agent : Agent) -> bool: return agent.town == 3 and agent.post == world.towns[3].region), "some come from elsewhere")


func test_a_lord_chooses_where_he_stops_paying() -> void:
	var world : World = make_world(["Ada"])
	world.settings.reconsider_chance = 0.0 #so nobody leaves for another job
	var village : int = world.towns[2].region
	var strongest : Agent = Armies._strongest_first(Armies.garrison(village, world), world.settings)[0]
	Simulation.advance(world, {ADA: [Orders.set_army(26, 8.0), Orders.send_home(village, 4), Orders.send_home(999, 3)]})
	check_equal(strongest.post, village, "the strongest stays")
	check(Armies.garrison(village, world).size() <= 1, "%d are left in the village" % Armies.garrison(village, world).size())
	check(Armies.garrison(world.towns[0].region, world).size() >= 9, "the city was left alone")


func test_a_good_wage_draws_volunteers_and_a_bad_one_does_not() -> void:
	var sizes : Array = []
	for wage : float in [0.0, 30.0]:
		var world : World = _make_peaceful_world(["Ada"])
		for i in 6:
			world.lords[ADA].coffers = 10000.0
			Simulation.advance(world, {ADA: [Orders.set_army(20, wage)]})
		sizes.append(Armies.soldiers_of(world.lords[ADA], world).size())
	check_equal(sizes, [0, 20], "soldiers without and with a wage")


func test_soldiers_who_are_too_many_go_home_with_their_gear_left_behind() -> void:
	var world : World = _make_peaceful_world()
	_station(world, ADA, _home(world, ADA), 10)
	var gear : float = world.lords[ADA].stockpile[Goods.GEAR]
	world.lords[ADA].soldiers_wanted = 4
	Armies.dismiss(world.lords[ADA], world)
	check_equal(Armies.soldiers_of(world.lords[ADA], world).size(), 4, "soldiers")
	check_near(world.lords[ADA].stockpile[Goods.GEAR] - gear, 6 * 10.0 / world.settings.gear_seasons, "gear given back")


func test_the_store_equips_soldiers_until_it_is_empty() -> void:
	var world : World = _make_peaceful_world()
	_station(world, ADA, _home(world, ADA), 5, false)
	world.lords[ADA].stockpile[Goods.GEAR] = 3.5
	Armies.equip(world)
	var geared : Array = Armies.soldiers_of(world.lords[ADA], world).filter(func(agent : Agent) -> bool: return agent.tool_life[Jobs.SOLDIER] == world.settings.gear_seasons)
	check_equal(geared.size(), 3, "equipped")
	check_near(world.lords[ADA].stockpile[Goods.GEAR], 0.5, "left in store")
	check(Armies.strength(geared[0], world.settings) > 1.5, "gear makes strong")


func test_smiths_make_gear_while_a_lord_buys_it() -> void:
	var world : World = make_world(["Ada"])
	play(world, 6, 0.1)
	check_equal(world.history[-1].lords[ADA].people, people_of_a_lord(), "people")
	check_near(world.towns[0].produced_in_all[Goods.GEAR], 0.0, "war gear without a buyer")
	Simulation.advance(world, {ADA: [Orders.set_trade(Goods.GEAR, 5.0, 40.0)]})
	play(world, 12, 0.1)
	check(world.towns[0].produced_in_all[Goods.GEAR] > 5.0, "only %.1f sets were made" % world.towns[0].produced_in_all[Goods.GEAR])
	Simulation.advance(world, {ADA: [Orders.set_trade(Goods.GEAR, 0.0, 40.0)]})
	play(world, 8, 0.1)
	check_near(world.towns.reduce(func(sum : float, town : Town) -> float: return sum + town.produced[Goods.GEAR], 0.0), 0.0, "war gear made after he stopped")


func test_empty_land_is_taken_without_a_fight() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 12)
	_march(world, [[ADA, base, target, 5, false]])
	check_equal(world.region_lord[target], ADA, "ruler")
	check_equal(Armies.garrison(target, world).size(), 5, "soldiers there")
	check_equal(world.battles[0].outcome, Armies.TOOK, "outcome")
	check(world.agents.size() == 2 * people_of_a_lord(), "nobody fell")
	for agent in world.agents:
		if agent.workplace != Agent.NOWHERE and agent.workplace / World.POINTS_PER_REGION == target:
			check(world.lord_of(world.towns[agent.town]).id == ADA, "somebody still works for Bo there")


func test_too_few_soldiers_take_nothing() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 12)
	_march(world, [[ADA, base, target, 4, false]])
	check_equal(world.region_lord[target], BO, "ruler")
	check_equal(Armies.garrison(base, world).size(), 12, "back at home")


func test_the_stronger_army_wins_and_both_lose_men() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 30)
	_station(world, BO, target, 10)
	var coins : float = total_coins(world)
	_march(world, [[ADA, base, target, 30, false]])
	check_equal(world.region_lord[target], ADA, "ruler")
	check_equal(Armies.soldiers_of(world.lords[ADA], world).size(), 24, "Ada's soldiers: 10 × 2 × 1.2 strength × 0.25 fell")
	check_equal(Armies.soldiers_of(world.lords[BO], world).size(), 0, "Bo's soldiers")
	check_near(total_coins(world), coins, "what the dead had stays with their people", 0.01)


func test_defenders_win_a_tie_and_attackers_go_back() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 12)
	_station(world, BO, target, 10)
	_march(world, [[ADA, base, target, 12, false]]) #12 against 10 × 1.2
	check_equal(world.region_lord[target], BO, "ruler")
	check_equal(world.battles[0].winner, BO, "winner")
	check(Armies.garrison(target, world).size() > 0, "defenders are left")
	check_equal(Armies.garrison(base, world).size(), Armies.soldiers_of(world.lords[ADA], world).size(), "attackers at home")


func test_two_attackers_fight_each_other_before_the_defenders() -> void:
	var world : World = _make_peaceful_world(["Ada", "Bo", "Cy"])
	var target : int = _open_land(world, 2)
	var base_of_ada : int = _base(world, ADA, target)
	var base_of_bo : int = _base(world, BO, target)
	_station(world, ADA, base_of_ada, 40)
	_station(world, BO, base_of_bo, 10)
	_station(world, 2, target, 5)
	_march(world, [[BO, base_of_bo, target, 10, false], [ADA, base_of_ada, target, 40, false]])
	check_equal(world.battles.size(), 2, "battles")
	check_equal(world.battles[0].sides.map(func(side : Dictionary) -> int: return side.lord), [ADA, BO], "the attackers first")
	check_equal(world.region_lord[target], ADA, "ruler")
	check_equal(world.battles[1].sides.size(), 2, "then the defenders")


func test_equal_attackers_leave_an_empty_region_alone() -> void:
	var world : World = _make_peaceful_world(["Ada", "Bo", "Cy"])
	var target : int = _open_land(world, 2)
	var base_of_ada : int = _base(world, ADA, target)
	var base_of_bo : int = _base(world, BO, target)
	_station(world, ADA, base_of_ada, 10)
	_station(world, BO, base_of_bo, 10)
	_march(world, [[ADA, base_of_ada, target, 10, false], [BO, base_of_bo, target, 10, false]])
	check_equal(world.battles[0].winner, World.NOBODY, "winner")
	check_equal(world.region_lord[target], 2, "ruler")


func test_who_marches_out_does_not_defend_and_who_marches_in_does() -> void:
	var world : World = _make_peaceful_world()
	var city : int = _home(world, BO)
	var target : int = city - 1 #next to it
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 10)
	_station(world, BO, target, 20)
	_march(world, [[ADA, base, target, 10, false], [BO, target, city, 20, false]])
	check_equal(world.region_lord[target], ADA, "ruler of the land Bo left")
	_station(world, BO, city + 1, 20)
	for agent in Armies.garrison(city, world):
		Armies.station(agent, city + 1, world)
	_march(world, [[ADA, target, city, 10, false], [BO, city + 1, city, 40, false]])
	check_equal(world.region_lord[city], BO, "ruler of the city Bo marched into")


func test_raiders_destroy_and_go_home() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _home(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 20)
	var fields : int = _count_fields(world, target)
	var supplied : int = _count_supplied(world, world.lords[BO].city)
	_march(world, [[ADA, base, target, 20, true]])
	check_equal(world.region_lord[target], BO, "ruler")
	check_equal(world.battles[0].wrecked, 20, "destroyed")
	check_equal(fields - _count_fields(world, target) + supplied - _count_supplied(world, world.lords[BO].city), 20, "fields and stores gone")
	check_equal(Armies.garrison(base, world).size(), 20, "raiders at home")
	check(world.agents.all(func(agent : Agent) -> bool: return agent.workplace == Agent.NOWHERE or not world.points[agent.workplace].kind == Land.PASTURE), "somebody works on a destroyed field")


func _count_fields(world : World, region : int) -> int:
	return world.points.slice(region * World.POINTS_PER_REGION, (region + 1) * World.POINTS_PER_REGION).filter(func(land : Land) -> bool: return land.kind == Land.FIELD).size()


func _count_supplied(world : World, town : int) -> int:
	return world.residents(world.towns[town]).filter(func(agent : Agent) -> bool: return agent.stock.max() > 0.0).size()


func test_a_lord_who_loses_his_city_moves() -> void:
	var world : World = _make_peaceful_world()
	var old_city : int = world.lords[BO].city
	var base : int = _base(world, ADA, _home(world, BO))
	_station(world, ADA, base, 20)
	var elsewhere : int = _open_land(world, BO)
	_station(world, BO, elsewhere, 3)
	_march(world, [[ADA, base, _home(world, BO), 20, false]])
	check_equal(world.lord_of(world.towns[old_city]).id, ADA, "ruler of the old city")
	check(world.lords[BO].city != old_city and world.lord_of(world.towns[world.lords[BO].city]).id == BO, "Bo's new city")
	var soldiers : Array[Agent] = Armies.soldiers_of(world.lords[BO], world)
	check_equal(soldiers.size(), 3, "soldiers who stay with Bo")
	check(soldiers.all(func(agent : Agent) -> bool: return agent.town == world.lords[BO].city and agent.post == elsewhere), "their new home")
	play(world, 5, 0.2)


func test_a_lord_without_towns_does_not_stop_the_game() -> void:
	var world : World = _make_peaceful_world()
	_station(world, BO, _open_land(world, BO), 3)
	var marches : Array = []
	for town in world.towns:
		if world.lord_of(town).id == BO:
			var base : int = _base(world, ADA, town.region)
			_station(world, ADA, base, 10)
			marches.append([ADA, base, town.region, 10, false])
	_march(world, marches)
	check(world.towns.all(func(town : Town) -> bool: return world.lord_of(town).id == ADA), "Ada rules every town")
	check_equal(Armies.soldiers_of(world.lords[BO], world).size(), 0, "Bo's soldiers")
	play(world, 5, 0.2)
	check_equal(world.history[-1].lords[BO].people, 0, "Bo's people")
	check(not world.reports[BO].is_empty() and not WorldView.for_lord(world, BO).is_empty(), "Bo still sees the game")


func test_marches_that_make_no_sense_are_ignored() -> void:
	var world : World = _make_peaceful_world()
	var home : int = _home(world, ADA)
	_station(world, ADA, home, 10)
	var corner : int = home + world.size.x + 1
	var before : Array[int] = world.region_lord.duplicate()
	_march(world, [[ADA, -1, home, 5, false], [ADA, home, 9999, 5, false], [ADA, home, home, 5, false], [ADA, _home(world, BO), home, 5, false],
			[ADA, _open_land(world, ADA), _home(world, BO), 5, false],
			[ADA, home, home + 2, 5, false], [ADA, home, corner, 5, false]])
	check_equal(world.region_lord, before, "rulers")
	check_equal(Armies.garrison(home, world).size(), 10, "soldiers at home")
	_march(world, [[ADA, home, home + 1, 5, false]])
	check_equal(Armies.garrison(home + 1, world).size(), 5, "soldiers next door")


func test_nobody_marches_twice_in_a_season() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	var next : int = [base - world.size.x, base + world.size.x].filter(func(region : int) -> bool: return region != target and region >= 0 and region < world.region_lord.size())[0]
	world.region_lord[next] = ADA
	_station(world, ADA, base, 10)
	_march(world, [[ADA, base, next, 8, false], [ADA, base, target, 8, false]])
	check_equal(Armies.garrison(next, world).size(), 8, "soldiers of the first march")
	check_equal(world.region_lord[target], BO, "two are too few for the second")


func _wage_war(world : World, seasons : int, first : int) -> void:
	for season in seasons:
		var orders : Dictionary = {}
		for lord_id : int in [first, 1 - first]:
			var planned : Array = [Orders.set_army(40, 12.0), Orders.set_trade(Goods.GEAR, 6.0, 40.0)]
			for region in world.region_lord.size():
				if world.region_lord[region] == lord_id and Armies.garrison(region, world).size() >= 5:
					planned.append(Orders.march(region, posmod(region + [1, world.size.x, -1, -world.size.x][(region * 7 + season * 3 + lord_id) % 4], world.region_lord.size()), 8, season % 3 == 0))
			orders[lord_id] = planned
		Simulation.advance(world, orders)


func test_a_war_can_be_replayed_whoever_was_first() -> void:
	var worlds : Array = [make_world(), make_world()]
	for first in 2:
		_wage_war(worlds[first], 10, first)
	check_equal(fingerprint(worlds[0]), fingerprint(worlds[1]), "world")


func test_people_and_coins_add_up_through_a_war() -> void:
	var world : World = make_world()
	var coins : float = total_coins(world)
	_wage_war(world, 24, ADA)
	check_near(total_coins(world), coins, "coins", 0.01)
	check(world.agents.size() < 2 * people_of_a_lord(), "nobody ever fell")
	for i in world.agents.size():
		check(world.agent_with(world.agents[i].id) == world.agents[i], "person %d can't be found" % world.agents[i].id)
	var workers : Dictionary = {}
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER:
			check_equal(world.region_lord[agent.post], world.lord_of(world.towns[agent.town]).id, "a soldier stands on his lord's land")
		elif agent.workplace != Agent.NOWHERE:
			workers[agent.workplace] = workers.get(agent.workplace, 0) + 1
			if agent.second_field != Agent.NOWHERE:
				workers[agent.second_field] = workers.get(agent.second_field, 0) + 1
	for point in world.points.size():
		check(world.points[point].workers == workers.get(point, 0), "workers at point %d" % point)


func test_marches_are_planned_on_the_map_and_sent() -> void:
	var world : World = _make_peaceful_world()
	var target : int = _open_land(world, BO)
	var base : int = _base(world, ADA, target)
	_station(world, ADA, base, 12)
	world.lords[ADA].soldiers_wanted = 12
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var view : Dictionary = WorldView.for_lord(world, ADA)
	view.map_editor = World.NOBODY
	screen._show_view(view)
	var tab : WarTab = screen.get_node("%War")
	screen.get_node("%Map").region_selected.emit(target)
	check_equal(screen.get_node("%Count").value, 12.0, "suggested soldiers")
	screen.get_node("%Count").value = 7.0
	screen.get_node("%Raid").pressed.emit()
	check_equal(screen.get_node("%Count").value, 5.0, "soldiers left to send")
	check_equal(tab.planned_orders(), [Orders.march(base, target, 7, true)], "orders")
	check_equal(screen.get_node("%Map")._marches.size(), 1, "marches on the map")
	screen.get_node("%Planned").get_child(0).pressed.emit()
	check_equal(tab.planned_orders(), [], "after calling it off")
	screen.get_node("%Soldiers").value = 50.0
	check_equal(tab.planned_orders(), [Orders.set_army(50, world.lords[ADA].wage)], "a bigger army")
	screen.current_match.free()


func test_bought_gear_is_in_the_store_or_with_the_soldiers() -> void:
	var world : World = make_world(["Ada"], 3)
	var ada : Lord = world.lords[ADA]
	var bought_and_given : int = 0
	for season in 14:
		var before : float = ada.stockpile[Goods.GEAR]
		Simulation.advance(world, {ADA: [Orders.set_trade(Goods.GEAR, 5.0, 60.0)]})
		var given : float = world.towns.reduce(func(sum : float, town : Town) -> float: return sum + town.consumed[Goods.GEAR], 0.0)
		check_near(ada.stockpile[Goods.GEAR], before + ada.units_traded[Goods.GEAR] - given, "store in season %d" % (season + 1), 0.01)
		check_equal(WorldView.for_lord(world, ADA).stats.lords[ADA].stockpile[Goods.GEAR], ada.stockpile[Goods.GEAR], "what the menu shows")
		var report : String = "\n".join(world.reports[ADA])
		check(not report.contains("You sold"), "the report calls it a sale in season %d" % (season + 1))
		if ada.units_traded[Goods.GEAR] >= 0.1 and given >= 0.1:
			bought_and_given += 1
			check(report.contains("You bought %.1f war gear. Your soldiers got" % ada.units_traded[Goods.GEAR]), "season %d reports: %s" % [season + 1, report])
	check(bought_and_given > 0, "nothing was bought and given")


func test_the_war_tab_only_offers_what_can_be_paid() -> void:
	var world : World = make_world()
	world.lords[ADA].coffers = 90.0
	Armies.limit_wage(world.lords[ADA])
	var screen : MatchScreen = load("res://game/ui/match_screen.tscn").instantiate()
	screen.current_match = Match.new()
	add_child(screen)
	var view : Dictionary = WorldView.for_lord(world, ADA)
	view.map_editor = World.NOBODY
	screen._show_view(view)
	var tab : WarTab = screen.get_node("%War")
	var soldiers : SpinBox = screen.get_node("%Soldiers")
	var wage : SpinBox = screen.get_node("%Wage")
	check_equal(tab.planned_orders(), [], "nothing changed yet")
	wage.value = 8.0
	check_equal(wage.value, 3.0, "90 coins for 30 soldiers")
	soldiers.value = 45.0
	check_equal(wage.value, 2.0, "90 coins for 45 soldiers")
	check(not screen.get_node("%Keep").visible, "nobody goes home")
	soldiers.value = 28.0
	check(screen.get_node("%Keep").visible, "two go home")
	check_equal(tab._count_kept(), 28, "kept in all regions")
	soldiers.value = 30.0
	var village : int = world.towns[3].region
	tab._kept[village].value = 1.0
	check_equal(soldiers.value, 26.0, "soldiers wanted")
	check_equal(tab.planned_orders(), [Orders.set_army(26, 2.0), Orders.send_home(village, 4)], "orders")
	wage.value = 2.5
	wage.value = 2.0
	tab._wage_in[3].value = 3.0
	check_equal(tab.planned_orders(), [Orders.set_army(26, 2.0), Orders.set_wage(3, 3.0), Orders.send_home(village, 4)], "orders with a wage for one town")
	wage.value = 1.0
	check_equal(tab._wage_in[3].value, 1.0, "the wage everywhere sets them all")
	tab.show_region(_open_land(world, BO))
	check_equal(tab._free_in(village), 1, "soldiers left to march")
	screen.current_match.free()
