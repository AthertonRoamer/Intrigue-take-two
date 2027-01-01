class_name Horses

##Wild herds, those who breed horses, and everybody who keeps some. A horse lets a farmer work a second place, pulls another cart for a merchant, and takes
##a soldier further and makes him stronger. Each eats grain every season. Parts of one in somebody's stock are foals growing up.


#the land

##Gives every lord the same number of herds, on protected pasture his people can reach. It has its own chance, so the rest of the world stays the same.
static func settle_herds(world : World) -> void:
	var random : RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = hash([world.random.seed, "herds"])
	for lord in world.lords:
		var free : Array = range(world.points.size()).filter(func(point : int) -> bool:
			return world.region_lord[point / World.POINTS_PER_REGION] == lord.id and world.points[point].kind == Land.PASTURE)
		for i in mini(world.settings.herds, free.size()):
			var land : Land = world.points[free.pop_at(random.randi_range(0, free.size() - 1))]
			land.herd = world.settings.herd_size
			land.is_protected = true


##Carries out what the lords decided about protected land. Whoever works a protected field or mine has to leave.
static func protect(world : World) -> void:
	for lord in world.lords:
		for point : int in lord.protection:
			if point < world.points.size() and world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
				world.points[point].is_protected = lord.protection[point]
		lord.protection = {}
	for agent in world.agents:
		if agent.job != Jobs.BREEDER and agent.workplace != Agent.NOWHERE and world.points[agent.workplace].is_protected:
			world.move_worker(agent, Agent.NOWHERE)
		if agent.second_field != Agent.NOWHERE and world.points[agent.second_field].is_protected:
			world.move_to_second_field(agent, Agent.NOWHERE)


static func _grow_herds(world : World) -> void:
	for land in world.points:
		if land.herd >= 2 and land.herd < world.settings.herd_size and world.random.randf() < world.settings.herd_growth:
			land.herd += 1


#breeding

##Somebody with fewer than two horses catches a wild one, from a herd in reach with more than a pair. With more, they breed: each horse that has room there brings a part
##of a foal.
static func breed(agent : Agent, world : World) -> void:
	var settings : GameSettings = world.settings
	var made : float = 0.0
	if agent.stock[Goods.HORSE] >= 2.0 - Market.DUST:
		made = _foals(agent.stock[Goods.HORSE], agent.skill[Jobs.BREEDER], settings) * agent.willingness(settings.unhappy_work)
	else:
		for point in world.points_in_reach(world.towns[agent.town]):
			if world.points[point].herd > 2:
				world.points[point].herd -= 1
				made = 1.0
				break
	agent.stock[Goods.HORSE] += made
	world.towns[agent.town].count_produced(Goods.HORSE, made)


static func _foals(horses : float, skill : float, settings : GameSettings) -> float:
	return minf(horses, settings.paddock_horses) * settings.foals * lerpf(settings.untrained_output, 1.0, skill)


##How many wild horses there are to catch, without those that breeders who still need some are after, before everybody chooses their work.
static func count_wild(world : World) -> void:
	for lord in world.lords:
		lord.wild_horses = 0
	for point in world.points.size():
		if world.points[point].herd > 2:
			world.lords[world.region_lord[point / World.POINTS_PER_REGION]].wild_horses += world.points[point].herd - 2
	for town in world.towns:
		town.wild_horses = 0
		for point in world.points_in_reach(town):
			town.wild_horses += maxi(world.points[point].herd - 2, 0)
	for agent in world.agents:
		if agent.job == Jobs.BREEDER:
			claim(agent, world)


##So nobody else counts on the wild horses a breeder needs.
static func claim(agent : Agent, world : World) -> void:
	world.lord_of(world.towns[agent.town]).wild_horses -= _missing(agent)


##Horses somebody needs to start breeding.
static func _missing(agent : Agent) -> int:
	return ceili(maxf(2.0 - agent.stock[Goods.HORSE] - Market.DUST, 0.0))


##Coins breeding should bring in over the coming seasons. Who has no pair yet catches one, or buys it if there are none.
static func prospects(agent : Agent, seasons_until_ready : int, land_tax : float, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var price : float = town.usual_price[Goods.HORSE]
	var horses : float = agent.stock[Goods.HORSE]
	var skill : float = agent.skill[Jobs.BREEDER]
	var earned : float = -horses * price
	var wait : int = seasons_until_ready
	var missing : int = _missing(agent)
	if missing > 0:
		var free : int = world.lord_of(town).wild_horses + (missing if agent.job == Jobs.BREEDER else 0)
		if mini(free, town.wild_horses) >= missing:
			wait += missing
		elif town.offered[Goods.HORSE] < missing or agent.coins < missing * town.price[Goods.HORSE]:
			return 0.0
		else:
			earned -= missing * town.price[Goods.HORSE]
		horses += missing
	for season in settings.planning_seasons:
		earned -= horses * settings.horse_meal * town.usual_price[Goods.GRAIN] + land_tax
		if season >= wait:
			var foals : float = _foals(horses, skill, settings)
			var room : float = maxf(settings.paddock_horses - horses, 0.0)
			horses += minf(foals, room)
			earned += maxf(foals - room, 0.0) * price
			skill += (1.0 - skill) * settings.skill_gain
	return earned + horses * price


#keeping them

##Horses somebody has that are grown up, as many as a job has use for.
static func in_use(agent : Agent, job : int, settings : GameSettings) -> int:
	return mini(floori(agent.stock[Goods.HORSE] + Market.DUST), _useful(job, settings))


##Places on fields somebody could work as a farmer.
static func places_to_farm(agent : Agent, world : World) -> int:
	return 1 + int(in_use(agent, Jobs.FARMER, world.settings) > 0 and (agent.second_field != Agent.NOWHERE or world.towns[agent.town].has_free_land))


static func _useful(job : int, settings : GameSettings) -> int:
	match job:
		Jobs.FARMER:
			return 1
		Jobs.MERCHANT:
			return settings.merchant_horses
		Jobs.BREEDER:
			return settings.paddock_horses
	return 0


##Grain somebody's horses eat in a season.
static func feed(agent : Agent, settings : GameSettings) -> float:
	return (agent.stock[Goods.HORSE] + float(agent.is_mounted)) * settings.horse_meal


##Farmers with a horse also take a free place on the same field or another, or make a field where that is quick. They keep it until somebody takes it from them or they
##move. Without a horse they give it up.
static func take_second_fields(places : Places, world : World) -> void:
	for town in world.towns:
		town.has_free_land = false
	for agent in world.agents:
		var has_horse : bool = agent.job == Jobs.FARMER and agent.workplace != Agent.NOWHERE and in_use(agent, Jobs.FARMER, world.settings) > 0
		if agent.second_field != Agent.NOWHERE and not has_horse:
			var left : int = agent.second_field
			world.move_to_second_field(agent, Agent.NOWHERE)
			places.update(left)
		elif agent.second_field == Agent.NOWHERE and has_horse:
			var point : int = places.free_place_to_farm(agent.town)
			world.move_to_second_field(agent, point)
			places.update(point)
	for town in world.towns:
		town.has_free_land = places.free_place_to_farm(town.id) != Agent.NOWHERE


##How many more horses somebody would buy.
static func wanted(agent : Agent, world : World) -> float:
	var most : int = 0
	match agent.job:
		Jobs.FARMER:
			most = int(agent.second_field != Agent.NOWHERE or agent.workplace != Agent.NOWHERE and world.towns[agent.town].has_free_land)
		Jobs.MERCHANT:
			most = world.settings.merchant_horses if Merchants.can_haul(agent) else 0
		Jobs.BREEDER:
			most = 2 if agent.workplace != Agent.NOWHERE else 0
	return maxf(most - agent.stock[Goods.HORSE], 0.0)


##People bid for one horse at a time, what it should earn them beyond its food. What they have no use for they sell, each further one for less,
##and poor breeders all but a pair. Returns the units bid for.
static func order(agent : Agent, town : Town, bids : Market.Book, asks : Market.Book, routes : Routes, world : World) -> float:
	var settings : GameSettings = world.settings
	var lack : float = minf(wanted(agent, world), 1.0)
	if lack > Market.DUST:
		var limit : float = minf(_worth(agent, routes, world), maxf(agent.coins - Trade.meal_money(agent, town, settings), 0.0) / lack)
		if limit > 0.0:
			bids.add(limit, lack, Trade._buy.bind(Goods.HORSE), agent)
			return lack
		return 0.0
	var kept : int = _useful(agent.job, settings)
	if agent.job == Jobs.BREEDER and agent.coins < settings.reserve_meals * Trade.meal_money(agent, town, settings):
		kept = 2
	Trade._offer(agent, Goods.HORSE, agent.stock[Goods.HORSE] - kept, 1.0, town.price[Goods.HORSE] * settings.patience, 0.0, asks, settings)
	return 0.0


##Coins one more horse should earn somebody in the coming seasons.
static func _worth(agent : Agent, routes : Routes, world : World) -> float:
	var settings : GameSettings = world.settings
	var town : Town = world.towns[agent.town]
	var earned : float = 0.0 #in a season
	match agent.job:
		Jobs.FARMER:
			earned = Work.output(agent, world) * town.usual_price[Goods.GRAIN]
		Jobs.MERCHANT:
			earned = Merchants.horse_gain(agent, routes, world)
		Jobs.BREEDER: #(he needs the pair to do anything at all)
			earned = _foals(2.0, agent.skill[Jobs.BREEDER], settings) * town.usual_price[Goods.HORSE]
	return maxf(earned - settings.horse_meal * town.usual_price[Goods.GRAIN], 0.0) * settings.planning_seasons


##Horses eat what their owners leave, and lords feed those in their store from their grain. Some of those who get too little die, and some of old age.
static func live(world : World) -> void:
	_grow_herds(world)
	for agent in world.agents:
		var horses : float = agent.stock[Goods.HORSE] + float(agent.is_mounted)
		if horses <= Market.DUST:
			continue
		var home : Town = world.towns[agent.town]
		var eaten : float = minf(agent.stock[Goods.GRAIN], feed(agent, world.settings))
		agent.stock[Goods.GRAIN] -= eaten
		home.count_consumed(Goods.GRAIN, eaten)
		home.fed_to_horses += eaten
		var risk : float = _risk(eaten, horses, world)
		if agent.is_mounted and world.random.randf() < risk:
			agent.is_mounted = false #(he was counted as used up when the soldier got him)
		var lost : float = _die(agent.stock[Goods.HORSE], risk, world)
		agent.stock[Goods.HORSE] -= lost
		home.count_consumed(Goods.HORSE, lost)
	for lord in world.lords:
		var horses : float = lord.stockpile[Goods.HORSE]
		if horses > Market.DUST:
			var city : Town = world.towns[lord.city]
			var eaten : float = minf(lord.stockpile[Goods.GRAIN], horses * world.settings.horse_meal)
			lord.stockpile[Goods.GRAIN] -= eaten
			city.count_consumed(Goods.GRAIN, eaten)
			city.fed_to_horses += eaten
			lord.fed_to_horses = eaten
			var lost : float = _die(horses, _risk(eaten, horses, world), world)
			lord.stockpile[Goods.HORSE] -= lost
			city.count_consumed(Goods.HORSE, lost)
			lord.horses_died = lost


##Chance that a horse dies this season.
static func _risk(eaten : float, horses : float, world : World) -> float:
	var missing : float = 1.0 - eaten / (horses * world.settings.horse_meal)
	return 1.0 / world.settings.horse_seasons + missing * world.settings.horse_hunger


static func _die(horses : float, risk : float, world : World) -> float:
	var lost : float = 0.0
	for i in floori(horses + Market.DUST):
		lost += float(world.random.randf() < risk)
	return minf(lost, horses)
