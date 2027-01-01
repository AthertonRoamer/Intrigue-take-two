class_name Builders

##People who build for whoever pays them: roads for lords, and better land for lords and for those who work it. Every builder is hired for a season at a
##time, for the fee that is usual in his town, and goes to wherever the work is. It goes up while there is more work than builders, and down while some are
##left without any.

const FEE_STEP : float = 1.1 #how much the fee changes in a season


##Something to build.
class Site:
	var region : int
	var point : int = Agent.NOWHERE #the land to make better, or
	var way : int = Roads.NONE #the road to build
	var left : float #seasons of one builder's work
	var lord : Lord = null #who pays, or if nobody:
	var payers : Array[Agent] = []
	var shares : Array[float] = [] #what each of them has for it


##Builders work on everything somebody wants and can pay for: first for the lords, then for those who have most to spend on their land.
static func work(world : World) -> void:
	var idle : Array = world.towns.map(func(town : Town) -> Array: return world.residents(town).filter(func(agent : Agent) -> bool: return agent.job == Jobs.BUILDER))
	for agent in world.agents:
		agent.is_hired = false
	var short : Dictionary = {} #lord or NOBODY of a region -> true where work was left
	for site in _sites(world):
		for town in _towns_for(site.region, world):
			while not idle[town.id].is_empty() and site.left > Market.DUST and _can_pay(site, town.builder_fee):
				_hire(idle[town.id].pop_front(), town, site, world)
		if site.left > Market.DUST:
			var missing : float = _work_wanted(site, world)
			if missing > Market.DUST:
				short[world.region_lord[site.region]] = true
				if site.lord != null:
					site.lord.builders_missing += ceili(missing)
			elif site.lord != null:
				site.lord.building_unpaid = true
		else:
			_finish(site, world)
	_change_fees(idle, short, world)
	_count_wanted(world)


##How many seasons of one builder's work it takes to make a field or mine better.
static func needed(job : int, settings : GameSettings) -> int:
	return settings.mine_builders if job == Jobs.MINER else settings.field_builders


##How much of a season a builder who lives in a town has left when he gets to a region. He has all of it where merchants arrive by the next market.
static func share_left(town : Town, region : int, world : World) -> float:
	var rounds : int = ceili(world.regions_apart(town.region, region) / world.settings.regions_per_round)
	return maxf(1.0 - maxf(rounds - 1, 0.0) / world.settings.market_rounds, 0.0)


##The towns whose builders may work in a region, those who get most done for a coin first. A ban on trade keeps them out.
static func _towns_for(region : int, world : World) -> Array[Town]:
	var towns : Array[Town] = world.towns.filter(func(town : Town) -> bool: return not world.is_trade_banned(world.region_lord[region], world.lord_of(town).id) and share_left(town, region, world) > 0.0)
	var cost : Dictionary = {}
	for town in towns:
		cost[town] = town.builder_fee / share_left(town, region, world)
	towns.sort_custom(func(a : Town, b : Town) -> bool: return cost[a] < cost[b] if cost[a] != cost[b] else a.id < b.id)
	return towns


static func _sites(world : World) -> Array[Site]:
	var sites : Array[Site] = []
	var taken : Dictionary = {} #points, as a set
	for lord in world.lords:
		lord.road_plans = lord.road_plans.filter(func(plan : Vector2i) -> bool: return Roads.can_build(plan, lord, world))
		for plan in lord.road_plans:
			var site : Site = Site.new()
			site.region = plan.x
			site.way = plan.y
			site.left = world.settings.road_builders - world.road_work.get(plan, 0.0)
			site.lord = lord
			sites.append(site)
		for job in Places.JOBS:
			if lord.improvements[job] > 0:
				for point in improvable(lord, job, world).slice(0, lord.improvements[job]):
					var site : Site = _site_at(point, job, world)
					site.lord = lord
					sites.append(site)
					taken[point] = true
	return sites + _sites_of_people(taken, world)


static func _site_at(point : int, job : int, world : World) -> Site:
	var site : Site = Site.new()
	site.region = point / World.POINTS_PER_REGION
	site.point = point
	site.left = needed(job, world.settings) - world.points[point].improved
	return site


##Land whose workers have the coins to make it better together, and will get them back in the seasons people look ahead.
static func _sites_of_people(taken : Dictionary, world : World) -> Array[Site]:
	var by_point : Dictionary = {} #point -> Site
	for agent in world.agents:
		if agent.workplace == Agent.NOWHERE or taken.has(agent.workplace) or world.points[agent.workplace].kind != Jobs.LAND[agent.job].back():
			continue
		if not by_point.has(agent.workplace):
			by_point[agent.workplace] = _site_at(agent.workplace, agent.job, world)
		var site : Site = by_point[agent.workplace]
		site.payers.append(agent)
		site.shares.append(_share_of(agent, world))
	var cheapest : float = world.towns.reduce(func(least : float, town : Town) -> float: return minf(least, town.builder_fee), INF)
	var sites : Array[Site] = []
	var worth : Dictionary = {}
	for site : Site in by_point.values():
		worth[site] = _purse(site)
		if worth[site] >= site.left * cheapest and worth[site] >= site.left * _cost_of_work(site.region, world):
			sites.append(site)
	sites.sort_custom(func(a : Site, b : Site) -> bool: return worth[a] > worth[b] if worth[a] != worth[b] else a.point < b.point)
	return sites


##What somebody would pay to have the land they work made better: what it will earn them, as far as they have the coins beyond some meals.
static func _share_of(agent : Agent, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var spare : float = agent.coins - settings.reserve_meals * settings.meal * town.price[Goods.GRAIN]
	if spare <= 0.0:
		return 0.0
	var earns : float = Work.output(agent, world) * town.usual_price[Jobs.GOOD[agent.job]] - LandTax.share(agent.workplace, agent.job, world.lord_of(town), world)
	return clampf(earns * (settings.rich_boost - 1.0) * settings.planning_seasons, 0.0, spare)


static func _purse(site : Site) -> float:
	return site.shares.reduce(func(sum : float, share : float) -> float: return sum + share, 0.0)


##The least that a season of one builder's work costs in a region.
static func _cost_of_work(region : int, world : World) -> float:
	var towns : Array[Town] = _towns_for(region, world)
	return INF if towns.is_empty() else towns[0].builder_fee / share_left(towns[0], region, world)


static func _can_pay(site : Site, fee : float) -> bool:
	return Investments.can_pay(site.lord, fee) if site.lord != null else _purse(site) >= fee - Market.DUST


static func _hire(builder : Agent, town : Town, site : Site, world : World) -> void:
	var fee : float = town.builder_fee
	if site.lord != null:
		Investments.spend(fee, site.lord)
	else:
		var left : float = maxf(1.0 - fee / _purse(site), 0.0)
		for i in site.payers.size():
			site.payers[i].coins -= site.shares[i] * (1.0 - left)
			site.shares[i] *= left
	builder.coins += fee
	builder.income += fee
	builder.is_hired = true
	var done : float = minf(share_left(town, site.region, world), site.left)
	site.left -= done
	if site.point != Agent.NOWHERE:
		world.points[site.point].improved += done
	else:
		var plan : Vector2i = Vector2i(site.region, site.way)
		world.road_work[plan] = world.road_work.get(plan, 0.0) + done


static func _finish(site : Site, world : World) -> void:
	if site.point == Agent.NOWHERE:
		Roads.add(Vector2i(site.region, site.way), world)
		site.lord.roads_built += 1
		return
	var land : Land = world.points[site.point]
	var job : int = Jobs.MINER if land.kind == Land.MINE else Jobs.FARMER
	land.kind = Jobs.LAND[job][0]
	land.improved = 0.0
	if site.lord != null:
		site.lord.improved[job] += 1
	else:
		world.lord_of(world.towns[site.payers[0].town]).improved_by_people[job] += 1


##What is left to do at a site, as far as whoever wants it can pay.
static func _work_wanted(site : Site, world : World) -> float:
	var cost : float = _cost_of_work(site.region, world)
	if site.lord == null:
		return minf(site.left, _purse(site) / cost)
	return minf(site.left, floorf(maxf(site.lord.coffers - site.lord.wages_due(), 0.0) / cost)) #(he pays nobody he can't pay in full)


##idle: by town, the builders nobody hired. short: lords in whose land work was left that somebody would have paid for, as a set.
static func _change_fees(idle : Array, short : Dictionary, world : World) -> void:
	for town in world.towns:
		if not idle[town.id].is_empty():
			town.builder_fee = maxf(town.builder_fee / FEE_STEP, town.price[Goods.GRAIN] * world.settings.meal)
		elif short.keys().any(func(lord : int) -> bool: return not world.is_trade_banned(lord, world.lord_of(town).id)):
			town.builder_fee *= FEE_STEP
		elif not world.residents(town).any(func(agent : Agent) -> bool: return agent.job == Jobs.BUILDER):
			town.builder_fee = lerpf(town.builder_fee, world.settings.builder_fee, FEE_STEP - 1.0) #(nobody to ask, so the old fee means less and less)


##Tells each town how much work there will be for builders, so people can decide whether to become one.
static func _count_wanted(world : World) -> void:
	for town in world.towns:
		town.builders_wanted = 0.0
	for site in _sites(world):
		var wanted : float = _work_wanted(site, world)
		for town in _towns_for(site.region, world):
			town.builders_wanted += wanted


##Coins the job should bring in over the coming seasons. All builders who can get there share the work.
static func prospects(agent : Agent, world : World) -> float:
	var town : Town = world.towns[agent.town]
	if town.builders_wanted <= 0.0:
		return 0.0
	var builders : int = int(agent.job != Jobs.BUILDER)
	for other in world.towns:
		if not world.is_trade_banned(world.lord_of(other).id, world.lord_of(town).id):
			builders += other.builders
	return town.builder_fee * minf(town.builders_wanted / maxi(builders, 1), 1.0) * world.settings.planning_seasons


static func has_work(agent : Agent, world : World) -> bool:
	return agent.is_hired and world.towns[agent.town].builders_wanted > 0.0


##The fields or mines in a lord's land that can become high quality: ordinary ones somebody works. Those that builders have started on come first, then
##the fullest, and then those nearest to his city.
static func improvable(lord : Lord, job : int, world : World) -> Array[int]:
	var found : Array[int] = []
	for point in world.points.size():
		var land : Land = world.points[point]
		if land.kind == Jobs.LAND[job].back() and land.workers > 0 and world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
			found.append(point)
	var city : Vector2i = world.cell_of(world.towns[lord.city].region)
	var distance : Dictionary = {} #point -> regions, squared
	for point in found:
		distance[point] = city.distance_squared_to(world.cell_of(point / World.POINTS_PER_REGION))
	found.sort_custom(func(a : int, b : int) -> bool:
		if world.points[a].improved != world.points[b].improved:
			return world.points[a].improved > world.points[b].improved
		if world.points[a].workers != world.points[b].workers:
			return world.points[a].workers > world.points[b].workers
		return distance[a] < distance[b] if distance[a] != distance[b] else a < b)
	return found
