class_name Work

##Choosing a job and doing it.


##Everybody without work (merchants without a trip to make too), and a few others by chance, takes the job that should pay best.
static func choose(world : World) -> void:
	var routes : Routes = Routes.new(world)
	var reach : Array = world.towns.map(func(town : Town) -> Array[int]: return world.points_in_reach(town))
	for agent in world.agents:
		if agent.loan != null and agent.loan.state == Loan.LOOKING:
			continue #(first the equipment they borrowed for)
		var reconsiders : bool = world.random.randf() < world.settings.reconsider_chance
		if reconsiders and agent.cargo.amount <= Market.DUST or not has_work(agent, world): #(nobody abandons a cargo on the road)
			_take_best_job(agent, reach[agent.town], routes, world)


static func produce(world : World) -> void:
	for agent in world.agents:
		if agent.job != Jobs.SMITH: #(they work between the markets)
			_practise(agent, _do_job(agent, world), world.settings)
	for land in world.points:
		if land.kind in Land.CLEARABLE and land.cleared >= Land.clearing_effort(land.kind, world.settings):
			land.kind = Land.FIELD
			land.cleared = 0.0


##Returns whether there was anything to do.
static func _do_job(agent : Agent, world : World) -> bool:
	match agent.job:
		Jobs.SOLDIER:
			return true
		Jobs.MERCHANT:
			return Merchants.can_haul(agent)
	if agent.workplace == Agent.NOWHERE or not _is_at_home(agent):
		return false
	var land : Land = world.points[agent.workplace]
	if land.kind in Land.CLEARABLE:
		land.cleared += agent.willingness(world.settings.unhappy_work)
	else:
		var made : float = output(agent, world)
		agent.stock[Jobs.GOOD[agent.job]] += made
		world.towns[agent.town].count_produced(Jobs.GOOD[agent.job], made)
		agent.tool_life[agent.job] = maxi(agent.tool_life[agent.job] - 1, 0)
	return true


static func output(agent : Agent, world : World) -> float:
	var made : float = output_without_tool(agent, world)
	return made * world.settings.tool_boost if agent.tool_life[agent.job] > 0 else made


##What equipment adds to its owner's output over its whole life, in units of what they produce.
static func tool_gain(agent : Agent, world : World) -> float:
	return output_without_tool(agent, world) * (world.settings.tool_boost - 1.0) * world.settings.tool_seasons


static func output_without_tool(agent : Agent, world : World) -> float:
	var settings : GameSettings = world.settings
	var quality : float = 1.0 if agent.workplace == Agent.NOWHERE else Land.quality(world.points[agent.workplace].kind, settings)
	return bare_output(agent.job, agent.skill[agent.job], settings) * quality * agent.willingness(settings.unhappy_work)


##Coins a job should bring in over the coming seasons, training and equipment included.
static func prospects(agent : Agent, job : int, point : int, routes : Routes, world : World) -> float:
	match job:
		Jobs.MERCHANT:
			return Merchants.prospects(agent, routes, world)
		Jobs.SMITH:
			return Smiths.prospects(agent, world)
		Jobs.SOLDIER:
			return Armies.prospects(agent, world)
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var made_bare : float = 0.0
	var made_equipped : float = 0.0
	var skill : float = agent.skill[job]
	var quality : float = Land.quality(world.points[point].kind, settings)
	for season in range(_seasons_until_cleared(world.points[point], settings), settings.planning_seasons):
		made_bare += bare_output(job, skill, settings) * quality
		made_equipped += bare_output(job, skill, settings) * quality * settings.tool_boost
		skill += (1.0 - skill) * settings.skill_gain
	var tool_cost : float = missing_life(agent, job, settings) * new_tool_cost(job, town, settings)
	var price : float = town.price[Jobs.GOOD[job]]
	return maxf(made_bare * price, made_equipped * price - tool_cost)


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


static func _take_best_job(agent : Agent, reach : Array[int], routes : Routes, world : World) -> void:
	var best_job : int = agent.job
	var best_point : int = Agent.NOWHERE
	var best_prospects : float = -INF
	for job in Jobs.ALL:
		if job == Jobs.SOLDIER and not Armies.has_place_for(agent, world):
			continue
		var point : int = _find_place(job, reach, world)
		if job == agent.job and has_work(agent, world) and not _is_better_place(point, agent.workplace, world):
			point = agent.workplace
		if point == Agent.NOWHERE and not Jobs.LAND[job].is_empty():
			continue
		var job_prospects : float = prospects(agent, job, point, routes, world)
		if job_prospects > best_prospects:
			best_job = job
			best_point = point
			best_prospects = job_prospects
	routes.count_merchant(world.towns[agent.town], int(best_job == Jobs.MERCHANT) - int(agent.job == Jobs.MERCHANT))
	change_job(agent, best_job, best_point, world)


static func change_job(agent : Agent, job : int, point : int, world : World) -> void:
	var is_new : bool = job != agent.job
	if is_new:
		put_tool_away(agent, world)
		if agent.job == Jobs.MERCHANT:
			Merchants.retire(agent)
		elif agent.job == Jobs.SOLDIER:
			Armies.discharge(agent, world)
		if job == Jobs.SOLDIER:
			agent.post = world.towns[agent.town].region
	agent.job = job
	world.move_worker(agent, point)
	if is_new:
		take_up_tool(agent, true, world)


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


##Rich land first. If there is no field left, farmers make one.
static func _find_place(job : int, reach : Array[int], world : World) -> int:
	var point : int = world.free_point(reach, Jobs.LAND[job])
	return world.free_point(reach, Land.CLEARABLE) if point == Agent.NOWHERE and job == Jobs.FARMER else point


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
	return output(agent, world) * world.towns[agent.town].price[Jobs.GOOD[agent.job]]


static func has_work(agent : Agent, world : World) -> bool:
	match agent.job:
		Jobs.MERCHANT:
			return agent.cargo.amount > Market.DUST or agent.destination != agent.place
		Jobs.SMITH:
			return Smiths.has_work(agent, world)
		Jobs.SOLDIER:
			return true
	return agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind in Jobs.LAND[agent.job]


static func _is_at_home(agent : Agent) -> bool:
	return agent.place == agent.town and agent.destination == agent.town


static func bare_output(job : int, skill : float, settings : GameSettings) -> float:
	return Jobs.base_yield(job, settings) * lerpf(settings.untrained_output, 1.0, skill)


static func _seasons_until_cleared(land : Land, settings : GameSettings) -> int:
	if not land.kind in Land.CLEARABLE:
		return 0
	return ceili((Land.clearing_effort(land.kind, settings) - land.cleared) / (land.workers + 1))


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


static func _practise(agent : Agent, worked : bool, settings : GameSettings) -> void:
	for job in Jobs.ALL:
		if job == agent.job and worked:
			agent.skill[job] += (1.0 - agent.skill[job]) * settings.skill_gain
		else:
			agent.skill[job] = maxf(agent.skill[job] - settings.skill_loss, 0.0)
