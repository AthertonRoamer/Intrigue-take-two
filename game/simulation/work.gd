class_name Work

##Choosing a job and doing it.


##Everybody without work (merchants without a trip to make too), and a few others by chance, takes the job that should pay best.
static func choose(world : World) -> void:
	var routes : Routes = Routes.new(world, true)
	var places : Places = Places.new(world)
	_count_workers(world)
	Horses.count_wild(world)
	Teachers.count(world)
	for agent in _in_order(world):
		if agent.loan != null and agent.loan.state == Loan.LOOKING:
			continue #(first the equipment they borrowed for)
		var reconsiders : bool = world.random.randf() < world.settings.reconsider_chance
		if reconsiders and agent.cargo.is_empty() or not has_work(agent, world): #(nobody abandons a cargo on the road)
			_take_best_job(agent, places, routes, world)
	Horses.take_second_fields(places, world)


##Everybody in the order they choose. Where a lord looks for soldiers and pays some towns more, the best paid come first, so they get the places.
static func _in_order(world : World) -> Array[Agent]:
	var order : Array[Agent] = _in_order_of_land(world)
	if not world.lords.any(func(lord : Lord) -> bool: return not lord.town_wages.is_empty() and lord.soldiers < lord.soldiers_wanted):
		return order
	var by_wage : Dictionary = {} #wage -> people
	for agent in order:
		by_wage.get_or_add(Armies.wage_of(agent, world), []).append(agent)
	var wages : Array = by_wage.keys()
	wages.sort()
	wages.reverse()
	var sorted : Array[Agent] = []
	for wage : float in wages:
		sorted.append_array(by_wage[wage])
	return sorted


##When people have lost land, those without work come first, led by whoever would get the most out of it, and those
##who lost it come last.
static func _in_order_of_land(world : World) -> Array[Agent]:
	if not world.agents.any(func(agent : Agent) -> bool: return agent.has_lost_land):
		return world.agents
	var seekers : Array[Agent] = []
	var others : Array[Agent] = []
	var losers : Array[Agent] = []
	var worth : Dictionary = {}
	for agent in world.agents:
		if agent.has_lost_land:
			agent.has_lost_land = false
			losers.append(agent)
		elif has_work(agent, world):
			others.append(agent)
		else:
			seekers.append(agent)
			worth[agent] = maxf(_land_earnings(agent, Jobs.FARMER, world), _land_earnings(agent, Jobs.MINER, world))
	seekers.sort_custom(func(a : Agent, b : Agent) -> bool: return worth[a] > worth[b] if worth[a] != worth[b] else a.id < b.id)
	return seekers + others + losers


##Coins somebody would usually make in a season on ordinary land.
static func _land_earnings(agent : Agent, job : int, world : World) -> float:
	var made : float = bare_output(job, agent.skill[job], world.settings)
	if missing_life(agent, job, world.settings) < 1.0:
		made *= world.settings.tool_boost
	return made * world.towns[agent.town].usual_price[Jobs.GOOD[job]]


static func produce(world : World) -> void:
	for agent in world.agents:
		if agent.job != Jobs.SMITH: #(they work between the markets)
			_practise(agent, _do_job(agent, world), world.settings)
	for land in world.points:
		land.change_with_use(world.settings)


##Returns whether there was anything to do.
static func _do_job(agent : Agent, world : World) -> bool:
	match agent.job:
		Jobs.SOLDIER:
			return true
		Jobs.BUILDER: #(they are hired when the season ends)
			return agent.is_hired
		Jobs.TEACHER:
			return agent.is_hired
		Jobs.MERCHANT:
			return Merchants.can_haul(agent)
	if agent.workplace == Agent.NOWHERE or not _is_at_home(agent):
		return false
	_work_on(agent.workplace, agent, world)
	if agent.second_field != Agent.NOWHERE:
		_work_on(agent.second_field, agent, world)
	agent.tool_life[agent.job] = maxi(agent.tool_life[agent.job] - int(has_work(agent, world)), 0)
	return true


static func _work_on(point : int, agent : Agent, world : World) -> void:
	var land : Land = world.points[point]
	if land.kind in Land.CLEARABLE:
		land.cleared += agent.willingness(world.settings.unhappy_work)
		return
	land.tended = true
	if agent.job == Jobs.BREEDER:
		Horses.breed(agent, world)
		return
	var made : float = output(agent, world, point)
	agent.stock[Jobs.GOOD[agent.job]] += made
	world.towns[agent.town].count_produced(Jobs.GOOD[agent.job], made)


##On the land they work, or for farmers on another field.
static func output(agent : Agent, world : World, point : int = agent.workplace) -> float:
	var made : float = output_without_tool(agent, world, point)
	return made * world.settings.tool_boost if agent.tool_life[agent.job] > 0 else made


##What equipment adds to its owner's output over its whole life, in units of what they produce.
static func tool_gain(agent : Agent, world : World) -> float:
	return output_without_tool(agent, world) * (world.settings.tool_boost - 1.0) * world.settings.tool_seasons


static func output_without_tool(agent : Agent, world : World, point : int = agent.workplace) -> float:
	var settings : GameSettings = world.settings
	var quality : float = 1.0 if point == Agent.NOWHERE else Land.quality(world.points[point].kind, settings)
	return bare_output(agent.job, agent.skill[agent.job], settings) * quality * agent.willingness(settings.unhappy_work)


##Coins a job should bring in over the coming seasons, training, equipment and property tax included.
static func prospects(agent : Agent, job : int, point : int, routes : Routes, world : World) -> float:
	match job:
		Jobs.MERCHANT:
			return Merchants.prospects(agent, routes, world)
		Jobs.SMITH:
			return Smiths.prospects(agent, world)
		Jobs.SOLDIER:
			return Armies.prospects(agent, world)
		Jobs.BUILDER:
			return Builders.prospects(agent, world)
		Jobs.TEACHER:
			return Teachers.prospects(agent, world)
		Jobs.BREEDER:
			return Horses.prospects(agent, _seasons_until_made(point, agent, job, world), LandTax.share(point, job, world.lord_of(world.towns[agent.town]), world), world)
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var made_bare : float = 0.0
	var made_equipped : float = 0.0
	var skill : float = Teachers.expected_skill(agent, job, world)
	var quality : float = Land.quality(world.points[point].kind, settings)
	var places : int = Horses.places_to_farm(agent, world) if job == Jobs.FARMER else 1
	var most : float = Jobs.base_yield(job, settings) * places
	for season in range(_seasons_until_made(point, agent, job, world), settings.planning_seasons):
		var made : float = most * lerpf(settings.untrained_output, 1.0, skill) * quality
		made_bare += made
		made_equipped += made * settings.tool_boost
		skill = practised(skill, settings)
	var tool_cost : float = missing_life(agent, job, settings) * new_tool_cost(job, town, settings)
	var digs : bool = job == Jobs.MINER and not world.points[point].kind in Jobs.LAND[job]
	var price : float = _iron_price_ahead(agent, world) if digs else town.price[Jobs.GOOD[job]]
	return maxf(made_bare * price, made_equipped * price - tool_cost) - LandTax.share(point, job, world.lord_of(town), world) * settings.planning_seasons * places


##The share of the coming seasons that somebody's equipment for a job won't last.
static func missing_life(agent : Agent, job : int, settings : GameSettings) -> float:
	var life : float = agent.tool_life[job]
	if is_sold_ready(job):
		life += agent.stock[Jobs.TOOL_GOOD[job]] * settings.tool_seasons
	return 1.0 - minf(life / settings.planning_seasons, 1.0)


static func new_tool_cost(job : int, town : Town, settings : GameSettings) -> float:
	return Jobs.tool_units(job, settings) * town.price[Jobs.TOOL_GOOD[job]]


##Whether people buy the equipment for a job from smiths, and sell it on when they don't need it. Others make their own.
static func is_sold_ready(job : int) -> bool:
	return Jobs.TOOL_GOOD[job] in [Goods.PLOW, Goods.PICK]


static func _take_best_job(agent : Agent, places : Places, routes : Routes, world : World) -> void:
	var best_job : int = agent.job
	var best_point : int = Agent.NOWHERE
	var best_prospects : float = -INF
	for job in Jobs.ALL:
		if job == Jobs.SOLDIER and not Armies.has_place_for(agent, world) or job == Jobs.TEACHER and Teachers.best_trade(agent, world) == Jobs.NONE:
			continue
		var point : int = _find_place(agent, job, places, world)
		if job == agent.job and has_work(agent, world) and not _is_better_place(point, agent.workplace, world):
			point = agent.workplace
		if point == Agent.NOWHERE and not Jobs.LAND[job].is_empty():
			continue
		if job == Jobs.MERCHANT and routes.most_season_profit(world.towns[agent.town]) * world.settings.planning_seasons <= best_prospects:
			continue #(no need to work it out)
		var job_prospects : float = prospects(agent, job, point, routes, world)
		if job_prospects > best_prospects:
			best_job = job
			best_point = point
			best_prospects = job_prospects
	routes.count_merchant(world.towns[agent.town], int(best_job == Jobs.MERCHANT) - int(agent.job == Jobs.MERCHANT))
	var lord : Lord = world.lord_of(world.towns[agent.town])
	lord.diggers -= int(_is_digging(agent, world))
	world.towns[agent.town].builders += int(best_job == Jobs.BUILDER) - int(agent.job == Jobs.BUILDER)
	if best_job != agent.job and best_job in Jobs.CIVIL:
		lord.open_apprenticeships[best_job] -= 1
	if best_job == Jobs.BREEDER and agent.job != Jobs.BREEDER:
		Horses.claim(agent, world)
	if agent.job == Jobs.TEACHER:
		world.teachers[agent.teaches].erase(agent.skill[agent.teaches])
	var trade : int = Teachers.best_trade(agent, world) if best_job == Jobs.TEACHER else Jobs.NONE
	if best_job == Jobs.TEACHER:
		world.teachers[trade].append(agent.skill[trade])
	lord.soldiers += int(best_job == Jobs.SOLDIER) - int(agent.job == Jobs.SOLDIER)
	var left : int = agent.workplace
	var left_second : int = agent.second_field
	change_job(agent, best_job, best_point, world)
	agent.teaches = trade
	places.update(left)
	places.update(left_second)
	places.update(best_point)
	lord.diggers += int(_is_digging(agent, world))


static func _count_workers(world : World) -> void:
	for town in world.towns:
		Smiths.count(town, world)
		town.builders = 0
	for lord in world.lords:
		lord.soldiers = Armies.soldiers_of(lord, world).size()
		lord.miners = 0
		lord.diggers = 0
	for agent in world.agents:
		world.towns[agent.town].builders += int(agent.job == Jobs.BUILDER)
		if agent.job == Jobs.MINER and agent.workplace != Agent.NOWHERE:
			var lord : Lord = world.lord_of(world.towns[agent.town])
			lord.diggers += int(_is_digging(agent, world))
			lord.miners += int(not _is_digging(agent, world))


static func _is_digging(agent : Agent, world : World) -> bool:
	return agent.job == Jobs.MINER and agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind in Land.CLEARABLE


##What iron should cost once the mines being dug are finished. It usually costs as much as it does because of how many mine it now, so the more people
##dig already, the less it will bring.
static func _iron_price_ahead(agent : Agent, world : World) -> float:
	var town : Town = world.towns[agent.town]
	var lord : Lord = world.lord_of(town)
	var miners : int = maxi(lord.miners, world.settings.mine_workers)
	return town.usual_price[Goods.IRON] * miners / (miners + lord.diggers + int(not _is_digging(agent, world)))


static func change_job(agent : Agent, job : int, point : int, world : World) -> void:
	var is_new : bool = job != agent.job
	var was_smith : bool = agent.job == Jobs.SMITH
	if is_new:
		put_tool_away(agent, world)
		if agent.job == Jobs.MERCHANT:
			Merchants.retire(agent)
		elif agent.job == Jobs.SOLDIER:
			Armies.discharge(agent, world)
		if job == Jobs.SOLDIER:
			Armies.station(agent, world.towns[agent.town].region, world)
	agent.job = job
	world.move_worker(agent, point)
	if is_new:
		take_up_tool(agent, true, world)
		if was_smith or job == Jobs.SMITH:
			Smiths.count(world.towns[agent.town], world)


##What somebody doesn't work with is for sale, unless it belongs to a loan.
static func put_tool_away(agent : Agent, world : World) -> void:
	if not is_sold_ready(agent.job) or agent.loan != null and agent.loan.job == agent.job:
		return
	var units : float = float(agent.tool_life[agent.job]) / world.settings.tool_seasons
	agent.tool_life[agent.job] = 0
	agent.stock[Jobs.TOOL_GOOD[agent.job]] += units
	world.towns[agent.town].count_consumed(Jobs.TOOL_GOOD[agent.job], -units)


##Whoever has no equipment left makes it, or starts to use what they bought. Worn plows and picks will do too, but only if there is no more to buy.
static func take_up_tool(agent : Agent, takes_worn : bool, world : World) -> void:
	var units : float = tool_units(agent, world)
	if units <= 0.0:
		return
	var good : int = Jobs.TOOL_GOOD[agent.job]
	var life : int = Jobs.tool_life(agent.job, world.settings)
	if agent.stock[good] < units - Market.DUST:
		if not takes_worn or not is_sold_ready(agent.job):
			return
		life = floori(agent.stock[good] * life + Market.DUST * life) #(whole seasons only)
		units = float(life) / world.settings.tool_seasons
		if life == 0:
			return
	agent.stock[good] = maxf(agent.stock[good] - units, 0.0)
	world.towns[agent.town].count_consumed(good, units)
	agent.equip(life)


##Rich land first. If there is no field left, farmers make one, and miners a mine. Whoever is making one already goes on with it.
static func _find_place(agent : Agent, job : int, places : Places, world : World) -> int:
	if Jobs.LAND[job].is_empty():
		return Agent.NOWHERE
	var point : int = places.free_point(agent.town, job)
	if point != Agent.NOWHERE:
		return point
	if job == agent.job and agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind in Land.CLEARABLE:
		return agent.workplace
	point = places.point_to_make(agent.town, job)
	if job == Jobs.BREEDER and (point == Agent.NOWHERE or world.points[point].kind == Land.FOREST) and _has_field_alone(agent, world):
		return agent.workplace #turned into horse pasture
	return point


static func _has_field_alone(agent : Agent, world : World) -> bool:
	return agent.job == Jobs.FARMER and agent.workplace != Agent.NOWHERE and world.points[agent.workplace].workers == 1 and world.points[agent.workplace].kind == Land.FIELD


static func _is_better_place(point : int, current : int, world : World) -> bool:
	return point != Agent.NOWHERE and current != Agent.NOWHERE \
			and Land.quality(world.points[point].kind, world.settings) > Land.quality(world.points[current].kind, world.settings)


##Units of Jobs.TOOL_GOOD that somebody's next equipment takes: nothing while the old one lasts, and smiths with too little to do work without.
static func tool_units(agent : Agent, world : World) -> float:
	if not agent.job in Jobs.CIVIL or agent.tool_life[agent.job] > 0:
		return 0.0
	if agent.job == Jobs.SMITH and Smiths.tool_gain(agent, world) < new_tool_cost(Jobs.SMITH, world.towns[agent.town], world.settings):
		return 0.0
	return Jobs.tool_units(agent.job, world.settings)


##Whether somebody has work to do, but no equipment for it, nor what it takes to make it.
static func needs_tool(agent : Agent, world : World) -> bool:
	return agent.stock[Jobs.TOOL_GOOD[agent.job]] < tool_units(agent, world) - Market.DUST \
			and (agent.job == Jobs.MERCHANT or has_work(agent, world))


##Coins somebody misses out on by not working for a season. A merchant without a cart has nothing to miss.
static func trip_cost(agent : Agent, world : World) -> float:
	match agent.job:
		Jobs.MERCHANT:
			return 0.0
		Jobs.SMITH:
			return Smiths.season_earnings(agent, world)
		Jobs.BUILDER:
			return world.towns[agent.town].builder_fee if agent.is_hired else 0.0
	return output(agent, world) * world.towns[agent.town].price[Jobs.GOOD[agent.job]]


static func has_work(agent : Agent, world : World) -> bool:
	match agent.job:
		Jobs.MERCHANT:
			return not agent.cargo.is_empty() or agent.destination != agent.place
		Jobs.SMITH:
			return Smiths.has_work(agent, world)
		Jobs.SOLDIER:
			return true
		Jobs.BUILDER:
			return Builders.has_work(agent, world)
		Jobs.TEACHER:
			return agent.is_hired
	return agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind in Jobs.LAND[agent.job]


static func _is_at_home(agent : Agent) -> bool:
	return agent.place == agent.town and agent.destination == agent.town


static func bare_output(job : int, skill : float, settings : GameSettings) -> float:
	return Jobs.base_yield(job, settings) * lerpf(settings.untrained_output, 1.0, skill)


##How long it takes before somebody can do their job at a point. People who start on new land count on others to join them until it is full. Once work is
##under way they go by who is there.
static func _seasons_until_made(point : int, agent : Agent, job : int, world : World) -> int:
	var land : Land = world.points[point]
	if land.kind in Jobs.LAND[job]:
		return 0
	var into : int = Jobs.LAND[job].back()
	var is_under_way : bool = land.becoming == into and land.cleared > 0.0
	var crew : int = land.workers + int(agent.workplace != point) if is_under_way else Jobs.most_workers(job, world.settings)
	return ceili((Land.effort(land.kind, into, world.settings) - (land.cleared if is_under_way else 0.0)) / crew)


##The smiths' part of the season, after each of its markets.
static func forge(world : World) -> void:
	for agent in world.agents:
		if agent.job != Jobs.SMITH:
			continue
		if _is_at_home(agent):
			Smiths.work(agent, world)
		if world.markets_left == 1:
			_practise(agent, agent.has_forged, world.settings)
			agent.tool_life[Jobs.SMITH] = maxi(agent.tool_life[Jobs.SMITH] - int(agent.has_forged), 0)
			agent.has_forged = false


##Skill after a season of work. Practice takes nobody beyond mastery, see Teachers for what does.
static func practised(skill : float, settings : GameSettings) -> float:
	return skill + maxf(1.0 - skill, 0.0) * settings.skill_gain


static func _practise(agent : Agent, worked : bool, settings : GameSettings) -> void:
	var skill : Array[float] = agent.skill
	for job : int in Jobs.ALL:
		if job == agent.job and worked:
			skill[job] = practised(skill[job], settings)
		elif agent.job == Jobs.TEACHER and job == agent.teaches:
			continue #(they stay good at it)
		elif skill[job] > 0.0:
			skill[job] = maxf(skill[job] - settings.skill_loss, 0.0)
