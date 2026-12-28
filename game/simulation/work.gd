class_name Work

##Choosing a job and doing it.


##Everybody without work (merchants without a trip to make too), and a few others by chance, takes the job that should pay best.
static func choose(world : World) -> void:
	var routes : Routes = Routes.new(world)
	var reach : Array = world.towns.map(func(town : Town) -> Array[int]: return world.points_in_reach(town))
	for agent in world.agents:
		var reconsiders : bool = world.random.randf() < world.settings.reconsider_chance
		if reconsiders and agent.cargo.amount <= Market.DUST or not _has_work(agent, world): #(nobody abandons a cargo on the road)
			_take_best_job(agent, reach[agent.town], routes, world)


static func produce(world : World) -> void:
	var settings : GameSettings = world.settings
	for agent in world.agents:
		if agent.workplace != Agent.NOWHERE:
			var land : Land = world.points[agent.workplace]
			if land.kind in Land.CLEARABLE:
				land.cleared += agent.willingness(settings.unhappy_work)
			else:
				var made : float = output(agent, settings)
				agent.stock[Jobs.GOOD[agent.job]] += made
				world.towns[agent.town].count_produced(Jobs.GOOD[agent.job], made)
				agent.tool_life[agent.job] = maxi(agent.tool_life[agent.job] - 1, 0)
		_practise(agent, settings)
	for land in world.points:
		if land.kind in Land.CLEARABLE and land.cleared >= Land.clearing_effort(land.kind, settings):
			land.kind = Land.FIELD
			land.cleared = 0.0


static func output(agent : Agent, settings : GameSettings) -> float:
	var made : float = _bare_output(agent.job, agent.skill[agent.job], settings) * agent.willingness(settings.unhappy_work)
	return made * settings.tool_boost if agent.tool_life[agent.job] > 0 else made


##What equipment adds to its owner's output over its whole life, in units of what they produce.
static func tool_gain(agent : Agent, settings : GameSettings) -> float:
	return _bare_output(agent.job, agent.skill[agent.job], settings) * agent.willingness(settings.unhappy_work) \
			* (settings.tool_boost - 1.0) * settings.tool_seasons


##Coins a job should bring in over the coming seasons, training and equipment included.
static func prospects(agent : Agent, job : int, point : int, routes : Routes, world : World) -> float:
	if job == Jobs.MERCHANT:
		return Merchants.prospects(agent, routes, world)
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var made_bare : float = 0.0
	var made_equipped : float = 0.0
	var skill : float = agent.skill[job]
	for season in range(_seasons_until_cleared(world.points[point], settings), settings.planning_seasons):
		made_bare += _bare_output(job, skill, settings)
		made_equipped += _bare_output(job, skill, settings) * settings.tool_boost
		skill += (1.0 - skill) * settings.skill_gain
	var missing_tool : float = 1.0 - minf(float(agent.tool_life[job]) / settings.planning_seasons, 1.0)
	var tool_cost : float = missing_tool * settings.tool_iron * town.price[Goods.IRON]
	var price : float = town.price[Jobs.GOOD[job]]
	return maxf(made_bare * price, made_equipped * price - tool_cost)


static func _take_best_job(agent : Agent, reach : Array[int], routes : Routes, world : World) -> void:
	var best_job : int = agent.job
	var best_point : int = Agent.NOWHERE
	var best_prospects : float = -INF
	for job in Jobs.ALL:
		var point : int = agent.workplace if job == agent.job and _has_work(agent, world) else _find_place(job, reach, world)
		if point == Agent.NOWHERE and Jobs.LAND[job] != Jobs.NONE:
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


static func _find_place(job : int, reach : Array[int], world : World) -> int:
	if Jobs.LAND[job] == Jobs.NONE:
		return Agent.NOWHERE
	var point : int = world.free_point(reach, Jobs.LAND[job])
	if point == Agent.NOWHERE and Jobs.LAND[job] == Land.FIELD: #no field left, so make one
		for kind in Land.CLEARABLE:
			point = world.free_point(reach, kind)
			if point != Agent.NOWHERE:
				break
	return point


static func _has_work(agent : Agent, world : World) -> bool:
	if agent.job == Jobs.MERCHANT:
		return agent.cargo.amount > Market.DUST or agent.destination != agent.place
	return agent.workplace != Agent.NOWHERE and world.points[agent.workplace].kind == Jobs.LAND[agent.job]


static func _bare_output(job : int, skill : float, settings : GameSettings) -> float:
	return Jobs.base_yield(job, settings) * lerpf(settings.untrained_output, 1.0, skill)


static func _seasons_until_cleared(land : Land, settings : GameSettings) -> int:
	if not land.kind in Land.CLEARABLE:
		return 0
	return ceili((Land.clearing_effort(land.kind, settings) - land.cleared) / (land.workers + 1))


static func _practise(agent : Agent, settings : GameSettings) -> void:
	for job in Jobs.ALL:
		if job == agent.job and (agent.workplace != Agent.NOWHERE or Merchants.can_haul(agent)):
			agent.skill[job] += (1.0 - agent.skill[job]) * settings.skill_gain
		else:
			agent.skill[job] = maxf(agent.skill[job] - settings.skill_loss, 0.0)
