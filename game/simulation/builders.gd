class_name Builders

##People who build for whoever pays them most: roads for lords, and better land for lords and for those who work it. They are hired for a season when it ends,
##and go to wherever the work is. All who hire builders from the same town pay the same fee: when builders are short, the most that somebody offered who got
##none, and while some are left without any work, a bit less every season.

const JOBS : Array[int] = [Jobs.FARMER, Jobs.MINER] #those whose land they can make better
const FEE_STEP : float = 1.1 #how much the fee changes in a season when nobody's offer decides it


##Something to build.
class Site:
	var region : int
	var point : int = Agent.NOWHERE #the land to make better, or
	var way : int = Roads.NONE #the road to build
	var left : float #seasons of one builder's work
	var worth : float = 0.0 #the most to pay a builder for a season
	var lord : Lord = null #who pays, or if nobody:
	var payers : Array[Agent] = []
	var shares : Array[float] = [] #what each of them has for it


##What is offered for one builder to work at a site for a season.
class Bid:
	var site : Site
	var coins : float
	var place : int #in the list of whoever pays: the first goes first among equal bids


##A builder who got work.
class Hire:
	var builder : Agent
	var site : Site
	var done : float #seasons of work
	var time : float #share of the season that takes, with the way there


##What a town's builders are offered, for a whole season.
class Offers:
	var lowest_taken : float = INF
	var best_refused : float = 0.0 #because nobody was left


##Builders work on everything somebody wants and can pay for, the highest bid first.
static func work(world : World) -> void:
	for agent in world.agents:
		agent.is_hired = false
	var idle : Array = world.towns.map(func(town : Town) -> Array: return world.residents(town).filter(func(agent : Agent) -> bool: return agent.job == Jobs.BUILDER))
	var offers : Array = world.towns.map(func(_town : Town) -> Offers: return Offers.new())
	var hires : Array = world.towns.map(func(_town : Town) -> Array: return [])
	var sites : Array[Site] = _sites(world)
	var ways : Dictionary = {} #region -> its towns
	for bid in _bids(sites, 2.0): #(more than it takes at home, for those from far away)
		var site : Site = bid.site
		if site.left <= Market.DUST:
			continue
		if not ways.has(site.region):
			ways[site.region] = _towns_for(site.region, world)
		for town : Town in ways[site.region]:
			var share : float = share_left(town, site.region, world)
			var offer : float = bid.coins * share
			if offer < _lowest_fee(town, world):
				continue
			if idle[town.id].is_empty():
				offers[town.id].best_refused = maxf(offers[town.id].best_refused, offer)
				continue
			var hire : Hire = Hire.new()
			hire.builder = idle[town.id].pop_front()
			hire.site = site
			hire.done = minf(share, site.left)
			hire.time = hire.done / share
			site.left -= hire.done
			hires[town.id].append(hire)
			offers[town.id].lowest_taken = minf(offers[town.id].lowest_taken, offer)
			break
	for town in world.towns:
		_set_fee(town, offers[town.id], hires[town.id], not idle[town.id].is_empty(), world)
		for hire : Hire in hires[town.id]:
			_pay(hire, town.builder_fee * hire.time, world)
	for site in sites:
		if site.left <= Market.DUST:
			_finish(site, world)
		elif site.lord != null:
			if _budget(site) >= site.worth:
				site.lord.builders_missing += ceili(site.left)
			else:
				site.lord.building_unpaid = true
	_count_wanted(world)


##One bid for every builder that somebody could use, highest first. Each is as high as it is worth to them, but no more than they can pay that builder and
##all before. spare: how many times more builders than the work takes.
static func _bids(sites : Array[Site], spare : float = 1.0) -> Array[Bid]:
	var bids : Array[Bid] = []
	var made : Dictionary = {} #lord or Site -> bids so far
	for site in sites:
		var payer : Object = site.lord if site.lord != null else site
		var budget : float = _budget(site)
		for i in ceili(site.left * spare):
			var bid : Bid = Bid.new()
			bid.site = site
			bid.place = made.get(payer, 0)
			bid.coins = minf(site.worth, budget / (bid.place + 1))
			made[payer] = bid.place + 1
			bids.append(bid)
	var order : Dictionary = {}
	for bid in bids:
		order[bid] = order.size()
	bids.sort_custom(func(a : Bid, b : Bid) -> bool:
		if a.coins != b.coins:
			return a.coins > b.coins
		return a.place < b.place if a.place != b.place else order[a] < order[b])
	return bids


##Lords keep what they need for the next wages, and others some meals.
static func _budget(site : Site) -> float:
	return maxf(site.lord.coffers - site.lord.wages_due(), 0.0) if site.lord != null else _purse(site)


##Nobody works for less than a meal.
static func _lowest_fee(town : Town, world : World) -> float:
	return town.price[Goods.GRAIN] * world.settings.meal


##Nobody pays more than they offered.
static func _set_fee(town : Town, offers : Offers, hires : Array, has_idle : bool, world : World) -> void:
	var fee : float = town.builder_fee
	if has_idle:
		fee = maxf(fee / FEE_STEP, _lowest_fee(town, world))
	elif hires.is_empty(): #there are no builders, so this is what people can expect
		fee = clampf(offers.best_refused, fee, fee * FEE_STEP) if offers.best_refused > 0.0 else lerpf(fee, world.settings.builder_fee, FEE_STEP - 1.0)
	else:
		fee = maxf(fee, offers.best_refused)
	town.builder_fee = minf(fee, offers.lowest_taken)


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
		var own : Array[Site] = []
		for plan in lord.road_plans:
			var site : Site = Site.new()
			site.region = plan.x
			site.way = plan.y
			site.left = world.settings.road_builders - world.road_work.get(plan, 0.0)
			own.append(site)
		for job in Builders.JOBS:
			if lord.improvements[job] > 0:
				for point in improvable(lord, job, world).slice(0, lord.improvements[job]):
					own.append(_site_at(point, job, world))
					taken[point] = true
		for site in own:
			site.lord = lord
			site.worth = lord.builder_limit
		sites.append_array(own)
	return sites + _sites_of_people(taken, world)


static func _site_at(point : int, job : int, world : World) -> Site:
	var site : Site = Site.new()
	site.region = point / World.POINTS_PER_REGION
	site.point = point
	site.left = needed(job, world.settings) - world.points[point].improved
	return site


##Land whose workers should earn more by having it made better. They bid all it will earn them in the seasons people look ahead, so it pays at any lower fee,
##and hire as many builders at a time as they have coins for.
static func _sites_of_people(taken : Dictionary, world : World) -> Array[Site]:
	var by_point : Dictionary = {} #point -> Site
	for agent in world.agents:
		if agent.workplace == agent.second_field: #(better land pays twice there)
			_offer_for(agent.workplace, 2, agent, by_point, taken, world)
		else:
			for point : int in [agent.workplace, agent.second_field]:
				_offer_for(point, 1, agent, by_point, taken, world)
	var lowest : float = world.towns.reduce(func(least : float, town : Town) -> float: return minf(least, _lowest_fee(town, world)), INF)
	var sites : Array[Site] = []
	for site : Site in by_point.values():
		if minf(site.worth, _purse(site)) >= maxf(lowest, Market.DUST):
			sites.append(site)
	return sites


##Adds what somebody would pay to have a field or mine of theirs made better.
static func _offer_for(point : int, places : int, agent : Agent, by_point : Dictionary, taken : Dictionary, world : World) -> void:
	if point == Agent.NOWHERE or taken.has(point) or not agent.job in JOBS or not _can_improve(world.points[point], agent.job):
		return
	if not by_point.has(point):
		by_point[point] = _site_at(point, agent.job, world)
	var site : Site = by_point[point]
	var gain : float = _gain_of(agent, point, world) * places
	var share : float = minf(gain, _spare_coins(agent, world))
	if share > 0.0:
		site.payers.append(agent)
		site.shares.append(share)
		site.worth += gain / site.left


##Whether builders can make better land of it for a job. Fields can be made better twice, mines once.
static func _can_improve(land : Land, job : int) -> bool:
	return land.kind in Jobs.LAND[job] and Land.BETTER.has(land.kind)


##Coins somebody has beyond what some meals cost.
static func _spare_coins(agent : Agent, world : World) -> float:
	return maxf(agent.coins - world.settings.reserve_meals * world.settings.meal * world.towns[agent.town].price[Goods.GRAIN], 0.0)


##What somebody should earn by having land they work made better, for each place they have there.
static func _gain_of(agent : Agent, point : int, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var earns : float = Work.output(agent, world, point) * town.usual_price[Jobs.GOOD[agent.job]] - LandTax.share(point, agent.job, world.lord_of(town), world)
	var kind : int = world.points[point].kind
	return maxf(earns * (Land.quality(Land.BETTER[kind], settings) / Land.quality(kind, settings) - 1.0) * settings.planning_seasons, 0.0)


static func _purse(site : Site) -> float:
	return site.shares.reduce(func(sum : float, share : float) -> float: return sum + share, 0.0)


##Builders from two towns can cost a bit more together than there was for them. Then the last gets what is left.
static func _pay(hire : Hire, coins : float, world : World) -> void:
	var site : Site = hire.site
	coins = minf(coins, site.lord.coffers if site.lord != null else _purse(site))
	if site.lord != null:
		Investments.spend(coins, site.lord)
	else:
		var left : float = maxf(1.0 - coins / maxf(_purse(site), Market.DUST), 0.0)
		for i in site.payers.size():
			site.payers[i].coins -= site.shares[i] * (1.0 - left)
			site.shares[i] *= left
	hire.builder.coins += coins
	hire.builder.income += coins
	hire.builder.is_hired = true
	if site.point != Agent.NOWHERE:
		world.points[site.point].improved += hire.done
	else:
		var plan : Vector2i = Vector2i(site.region, site.way)
		world.road_work[plan] = world.road_work.get(plan, 0.0) + hire.done


static func _finish(site : Site, world : World) -> void:
	if site.point == Agent.NOWHERE:
		Roads.add(Vector2i(site.region, site.way), world)
		site.lord.roads_built += 1
		return
	var land : Land = world.points[site.point]
	var job : int = Jobs.MINER if land.kind == Land.MINE else Jobs.FARMER
	land.kind = Land.BETTER[land.kind]
	land.improved = 0.0
	if site.lord != null:
		site.lord.improved[job] += 1
	else:
		world.lord_of(world.towns[site.payers[0].town]).improved_by_people[job] += 1


##Tells each town how much work there will be for builders at the fee they get, so people can decide whether to become one.
static func _count_wanted(world : World) -> void:
	for town in world.towns:
		town.builders_wanted = 0.0
	var ways : Dictionary = {}
	for bid in _bids(_sites(world)):
		if not ways.has(bid.site.region):
			ways[bid.site.region] = _towns_for(bid.site.region, world)
		for town : Town in ways[bid.site.region]:
			if bid.coins * share_left(town, bid.site.region, world) >= town.builder_fee - Market.DUST:
				town.builders_wanted += minf(bid.site.left, 1.0)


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


##The fields or mines in a lord's land that can be made better, and that somebody works. Those that builders have started on come first, then
##the fullest, and then those nearest to his city.
static func improvable(lord : Lord, job : int, world : World) -> Array[int]:
	var found : Array[int] = []
	for point in world.points.size():
		var land : Land = world.points[point]
		if _can_improve(land, job) and land.workers > 0 and world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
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
