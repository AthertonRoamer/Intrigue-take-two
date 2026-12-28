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
	var settings : GameSettings = world.settings
	for agent in world.agents:
		if _is_at_work(agent):
			var land : Land = world.points[agent.workplace]
			if land.kind in Land.CLEARABLE:
				land.cleared += agent.willingness(settings.unhappy_work)
			else:
				var made : float = output(agent, world)
				agent.stock[Jobs.GOOD[agent.job]] += made
				world.towns[agent.town].count_produced(Jobs.GOOD[agent.job], made)
				agent.tool_life[agent.job] = maxi(agent.tool_life[agent.job] - 1, 0)
		_practise(agent, settings)
	for land in world.points:
		if land.kind in Land.CLEARABLE and land.cleared >= Land.clearing_effort(land.kind, settings):
			land.kind = Land.FIELD
			land.cleared = 0.0


static func output(agent : Agent, world : World) -> float:
	var made : float = _output_without_tool(agent, world)
	return made * world.settings.tool_boost if agent.tool_life[agent.job] > 0 else made


##What equipment adds to its owner's output over its whole life, in units of what they produce.
static func tool_gain(agent : Agent, world : World) -> float:
	return _output_without_tool(agent, world) * (world.settings.tool_boost - 1.0) * world.settings.tool_seasons


static func _output_without_tool(agent : Agent, world : World) -> float:
	var settings : GameSettings = world.settings
	var quality : float = 1.0 if agent.workplace == Agent.NOWHERE else Land.quality(world.points[agent.workplace].kind, settings)
	return _bare_output(agent.job, agent.skill[agent.job], settings) * quality * agent.willingness(settings.unhappy_work)


##Coins a job should bring in over the coming seasons, training and equipment included.
static func prospects(agent : Agent, job : int, point : int, routes : Routes, world : World) -> float:
	if job == Jobs.MERCHANT:
		return Merchants.prospects(agent, routes, world)
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var made_bare : float = 0.0
	var made_equipped : float = 0.0
	var skill : float = agent.skill[job]
	var quality : float = Land.quality(world.points[point].kind, settings)
	for season in range(_seasons_until_cleared(world.points[point], settings), settings.planning_seasons):
		made_bare += _bare_output(job, skill, settings) * quality
		made_equipped += _bare_output(job, skill, settings) * quality * settings.tool_boost
		skill += (1.0 - skill) * settings.skill_gain
	var missing_tool : float = 1.0 - minf(float(agent.tool_life[job]) / settings.planning_seasons, 1.0)
	var tool_cost : float = missing_tool * Jobs.iron_cost(job, settings) * town.price[Goods.IRON]
	var price : float = town.price[Jobs.GOOD[job]]
	return maxf(made_bare * price, made_equipped * price - tool_cost)


static func _take_best_job(agent : Agent, reach : Array[int], routes : Routes, world : World) -> void:
	var best_job : int = agent.job
	var best_point : int = Agent.NOWHERE
	var best_prospects : float = -INF
	for job in Jobs.ALL:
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
	if agent.job == Jobs.MERCHANT and best_job != Jobs.MERCHANT:
		Merchants.retire(agent)
	routes.count_merchant(world.towns[agent.town], int(best_job == Jobs.MERCHANT) - int(agent.job == Jobs.MERCHANT))
	agent.job = best_job
	world.move_worker(agent, best_point)


##Rich land first. If there is no field left, farmers make one.
static func _find_place(job : int, reach : Array[int], world : World) -> int:
	var point : int = world.free_point(reach, Jobs.LAND[job])
	return world.free_point(reach, Land.CLEARABLE) if point == Agent.NOWHERE and job == Jobs.FARMER else point


static func _is_better_place(point : int, current : int, world : World) -> bool:
	return point != Agent.NOWHERE and current != Agent.NOWHERE \
			and Land.quality(world.points[point].kind, world.settings) > Land.quality(world.points[current].kind, world.settings)


##Whether somebody has work to do, but no equipment for it, nor the iron to make it.
static func needs_tool(agent : Agent, world : World) -> bool:
	return agent.tool_life[agent.job] == 0 and agent.stock[Goods.IRON] < Jobs.iron_cost(agent.job, world.settings) - Market.DUST \
			and (agent.job == Jobs.MERCHANT or has_work(agent, world))


##Coins somebody misses out on by not working for a season. A merchant without a cart has nothing to miss.
static func trip_cost(agent : Agent, world : World) -> float:
	return 0.0 if agent.job == Jobs.MERCHANT else output(agent, world) * world.towns[agent.town].price[Jobs.GOOD[agent.job]]


static func has_work(agent : Agent, world : World) -> bool:
	if agent.job == Jobs.MERCHANT:
		return agent.cargo.amount > Market.DUST or agent.destination != agent.place
	return agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind in Jobs.LAND[agent.job]


static func _is_at_work(agent : Agent) -> bool:
	return agent.workplace != Agent.NOWHERE and agent.place == agent.town and agent.destination == agent.town


static func _bare_output(job : int, skill : float, settings : GameSettings) -> float:
	return Jobs.base_yield(job, settings) * lerpf(settings.untrained_output, 1.0, skill)


static func _seasons_until_cleared(land : Land, settings : GameSettings) -> int:
	if not land.kind in Land.CLEARABLE:
		return 0
	return ceili((Land.clearing_effort(land.kind, settings) - land.cleared) / (land.workers + 1))


static func _practise(agent : Agent, settings : GameSettings) -> void:
	for job in Jobs.ALL:
		if job == agent.job and (_is_at_work(agent) or Merchants.can_haul(agent)):
			agent.skill[job] += (1.0 - agent.skill[job]) * settings.skill_gain
		else:
			agent.skill[job] = maxf(agent.skill[job] - settings.skill_loss, 0.0)
