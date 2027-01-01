class_name Armies

##Soldiers: people their lord pays instead of the market. They volunteer when his wage beats what they would earn otherwise, he gives them war gear
##from his store, and he sends them to the next region, or further along roads. All marches take one season, and all of them arrive together at its end.

enum {HELD, TOOK, RAIDED, MOVED_OFF} #how a battle ended for the region: its lord kept it, or the winner took it, raided it, or was too weak to take it

const WAGE_STEP : float = 0.5 #coins


#keeping an army

static func soldiers_of(lord : Lord, world : World) -> Array[Agent]:
	var found : Array[Agent] = []
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER and world.lord_of(world.towns[agent.town]) == lord:
			found.append(agent)
	return found


static func garrison(region : int, world : World) -> Array[Agent]:
	var found : Array[Agent] = []
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER and agent.post == region:
			found.append(agent)
	return found


static func strength(agent : Agent, settings : GameSettings) -> float:
	var trained : float = lerpf(settings.untrained_output, 1.0, agent.skill[Jobs.SOLDIER])
	return trained * (settings.gear_boost if agent.tool_life[Jobs.SOLDIER] > 0 else 1.0) * (settings.horse_boost if agent.is_mounted else 1.0)


static func total_strength(soldiers : Array[Agent], settings : GameSettings) -> float:
	return soldiers.reduce(func(sum : float, agent : Agent) -> float: return sum + strength(agent, settings), 0.0)


##Whether somebody is a soldier already, or their lord wants one more, while everybody chooses their work. Whoever owes him a loan pays that back first.
static func has_place_for(agent : Agent, world : World) -> bool:
	var lord : Lord = world.lord_of(world.towns[agent.town])
	return agent.job == Jobs.SOLDIER or agent.loan == null and lord.soldiers < lord.soldiers_wanted and world.season >= agent.no_army_before


##By the town they come from, wherever they stand.
static func wage_of(agent : Agent, world : World) -> float:
	return world.lord_of(world.towns[agent.town]).wage_in(agent.town)


##Coins the wage should bring in over the coming seasons.
static func prospects(agent : Agent, world : World) -> float:
	return wage_of(agent, world) * world.settings.planning_seasons


##Sends home the soldiers the lord stops paying: as many in each region as he said, and then whoever is still too many. The weakest go first.
static func dismiss(lord : Lord, world : World) -> void:
	for region : int in lord.dismissals:
		var there : Array[Agent] = soldiers_of(lord, world).filter(func(agent : Agent) -> bool: return agent.post == region)
		_send_home(_strongest_first(there, world.settings).slice(maxi(there.size() - lord.dismissals[region], 0)), world)
	_send_home(_strongest_first(soldiers_of(lord, world), world.settings).slice(lord.soldiers_wanted), world)


static func _send_home(soldiers : Array[Agent], world : World) -> void:
	for agent in soldiers:
		Work.change_job(agent, Jobs.FARMER, Agent.NOWHERE, world) #(they look for work right away)


##Puts a soldier in a region. He shops there from now on.
static func station(agent : Agent, region : int, world : World) -> void:
	agent.post = region
	_go_to(world.market_in(region), agent)


static func _go_to(market : Town, agent : Agent) -> void:
	agent.place = market.id
	agent.destination = market.id


##Some of the soldiers who went hungry go home. They keep their gear, to sell it.
static func desert(world : World) -> void:
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER and agent.hunger > 0.0 and world.random.randf() < agent.hunger * world.settings.desertion:
			var left : float = float(agent.tool_life[Jobs.SOLDIER]) / world.settings.gear_seasons
			agent.tool_life[Jobs.SOLDIER] = 0
			agent.stock[Goods.GEAR] += left
			if agent.is_mounted:
				_give_back_horse(agent, agent.stock, world)
			world.towns[agent.town].count_consumed(Goods.GEAR, -left)
			agent.no_army_before = world.season + world.settings.desertion_ban
			world.lord_of(world.towns[agent.town]).deserters += 1
			Work.change_job(agent, Jobs.FARMER, Agent.NOWHERE, world)


##A soldier who leaves gives his gear back, for as much as it is still worth.
static func discharge(agent : Agent, world : World) -> void:
	var left : float = float(agent.tool_life[Jobs.SOLDIER]) / world.settings.gear_seasons
	world.lord_of(world.towns[agent.town]).stockpile[Goods.GEAR] += left
	world.towns[agent.town].count_consumed(Goods.GEAR, -left)
	agent.tool_life[Jobs.SOLDIER] = 0
	if agent.is_mounted:
		_give_back_horse(agent, world.lord_of(world.towns[agent.town]).stockpile, world)
	agent.post = Agent.NOWHERE
	_go_to(world.towns[agent.town], agent)


static func _give_back_horse(agent : Agent, to : Array[float], world : World) -> void:
	agent.is_mounted = false
	to[Goods.HORSE] += 1.0
	world.towns[agent.town].count_consumed(Goods.HORSE, -1.0)


##Soldiers on foot get the horses in the store. Gear wears every season, and the lord's store replaces what is worn out, the best trained first.
static func equip(world : World) -> void:
	for lord in world.lords:
		for agent in _strongest_first(soldiers_of(lord, world), world.settings):
			agent.tool_life[Jobs.SOLDIER] = maxi(agent.tool_life[Jobs.SOLDIER] - 1, 0)
			if agent.tool_life[Jobs.SOLDIER] == 0 and lord.stockpile[Goods.GEAR] >= 1.0 - Market.DUST:
				lord.stockpile[Goods.GEAR] = maxf(lord.stockpile[Goods.GEAR] - 1.0, 0.0)
				world.towns[agent.town].count_consumed(Goods.GEAR, 1.0)
				agent.tool_life[Jobs.SOLDIER] = world.settings.gear_seasons
			if not agent.is_mounted and lord.stockpile[Goods.HORSE] >= 1.0 - Market.DUST:
				lord.stockpile[Goods.HORSE] = maxf(lord.stockpile[Goods.HORSE] - 1.0, 0.0)
				world.towns[agent.town].count_consumed(Goods.HORSE, 1.0)
				agent.is_mounted = true


##The highest wage that so many soldiers can get from so many coins. Orders and the screen use the same steps.
static func highest_wage(coffers : float, soldiers : int) -> float:
	return minf(floorf(coffers / soldiers / WAGE_STEP + Market.DUST) * WAGE_STEP, Orders.HIGHEST_LIMIT) if soldiers > 0 else Orders.HIGHEST_LIMIT


##Lowers wages the coffers couldn't pay to all the soldiers the lord wants.
static func limit_wage(lord : Lord) -> void:
	var highest : float = highest_wage(lord.coffers, lord.soldiers_wanted)
	lord.wage = minf(lord.wage, highest)
	for town : int in lord.town_wages:
		lord.town_wages[town] = minf(lord.town_wages[town], highest)


##Pays the wages. It happens before anything else is bought, so the coffers still hold enough.
static func pay(world : World) -> void:
	for lord in world.lords:
		for agent in soldiers_of(lord, world):
			agent.coins += lord.wage_in(agent.town)
			lord.wages_paid += lord.wage_in(agent.town)
		lord.coffers = maxf(lord.coffers - lord.wages_paid, 0.0)


static func _strongest_first(soldiers : Array[Agent], settings : GameSettings) -> Array[Agent]:
	soldiers.sort_custom(func(a : Agent, b : Agent) -> bool:
		var of_a : float = strength(a, settings)
		var of_b : float = strength(b, settings)
		return of_a > of_b if of_a != of_b else a.id < b.id)
	return soldiers


#fighting

##The soldiers of one lord who reach a region.
class Arrival:
	var soldiers : Array[Agent] = []
	var raids : bool = true #only if all of them came to raid


##Carries out every lord's marches at once. Whoever marches out of a region doesn't defend it, and whoever marches into one of his lord's own does.
static func march(world : World) -> void:
	world.battles = []
	var lord_of_soldier : Dictionary = {}
	var guards : Dictionary = {} #region -> lord, before anybody marches
	for lord in world.lords:
		for agent in soldiers_of(lord, world):
			lord_of_soldier[agent] = lord
			guards[agent.post] = lord
	var arrivals : Dictionary = {} #region -> lord id -> Arrival
	var marching : Dictionary = {} #as a set
	for lord in world.lords:
		for needs_horses : bool in [true, false]: #(so the others don't take the horses)
			for order in lord.marches:
				_set_out(order, needs_horses, lord, guards, arrivals, marching, world)
	var regions : Array = arrivals.keys()
	regions.sort()
	for region : int in regions:
		var defenders : Array[Agent] = garrison(region, world).filter(func(agent : Agent) -> bool: return not marching.has(agent))
		_decide(region, arrivals[region], defenders, world)
	if not regions.is_empty():
		_settle(lord_of_soldier, world)


static func _set_out(order : Lord.March, needs_horses : bool, lord : Lord, guards : Dictionary, arrivals : Dictionary, marching : Dictionary, world : World) -> void:
	var is_on_map : bool = mini(order.from, order.to) >= 0 and maxi(order.from, order.to) < world.region_lord.size()
	if not is_on_map or order.from == order.to or world.region_lord[order.from] != lord.id:
		return
	var there : Array[Agent] = garrison(order.from, world).filter(func(agent : Agent) -> bool: return not marching.has(agent))
	var to : int = _destination(order, lord, guards, 1, world)
	if needs_horses != (to == Agent.NOWHERE):
		return
	if needs_horses:
		to = _destination(order, lord, guards, world.settings.horse_march, world)
		there = there.filter(func(agent : Agent) -> bool: return agent.is_mounted)
	if to == Agent.NOWHERE:
		return
	var chosen : Array[Agent] = _strongest_first(there, world.settings).slice(0, order.soldiers)
	if chosen.is_empty():
		return
	var arrival : Arrival = arrivals.get_or_add(to, {}).get_or_add(lord.id, Arrival.new())
	arrival.soldiers.append_array(chosen)
	arrival.raids = arrival.raids and order.raids
	for agent in chosen:
		marching[agent] = true


##Where a march ends: where it was sent, or if it can't get around another lord's soldiers on the road, where the first of those stand. NOWHERE if it is too
##far.
static func _destination(order : Lord.March, lord : Lord, guards : Dictionary, legs : int, world : World) -> int:
	var blocked : Dictionary = {}
	for region : int in guards:
		if guards[region] != lord:
			blocked[region] = true
	if not Roads.march_way(order.from, order.to, world.size, world.roads, blocked, world.settings, legs).is_empty():
		return order.to
	for region in Roads.march_way(order.from, order.to, world.size, world.roads, {}, world.settings, legs):
		if blocked.has(region):
			return region
	return Agent.NOWHERE


##Several attackers fight each other first, and the winner's survivors then fight the defenders.
static func _decide(region : int, arrivals : Dictionary, defenders : Array[Agent], world : World) -> void:
	var owner : int = world.region_lord[region]
	if arrivals.has(owner):
		for agent in arrivals[owner].soldiers:
			station(agent, region, world)
		defenders.append_array(arrivals[owner].soldiers)
		arrivals.erase(owner)
	if arrivals.is_empty():
		return
	var armies : Dictionary = {} #lord id -> soldiers
	for lord_id : int in arrivals:
		armies[lord_id] = arrivals[lord_id].soldiers
	var winner : int = armies.keys()[0]
	if armies.size() > 1:
		winner = _fight(region, armies, World.NOBODY, world)
	if winner != World.NOBODY and not defenders.is_empty():
		winner = _fight(region, {winner: armies[winner], owner: defenders}, owner, world)
	elif winner != World.NOBODY and armies.size() == 1:
		world.battles.append({"region": region, "owner": owner, "sides": [_side(winner, armies[winner], world.settings)], "winner": winner, "outcome": HELD, "wrecked": 0})
	if winner == World.NOBODY or winner == owner:
		return
	var battle : Dictionary = world.battles[-1]
	var survivors : Array[Agent] = armies[winner]
	if arrivals[winner].raids:
		battle.outcome = RAIDED
		battle.wrecked = _wreck(region, survivors.size(), world)
	elif survivors.size() < world.settings.fewest_to_take:
		battle.outcome = MOVED_OFF
	else:
		battle.outcome = TOOK
		world.region_lord[region] = winner
		for agent in survivors:
			station(agent, region, world)


##The strongest army wins, and each loses men by the strength of all the others. Equals leave nobody the winner, unless one of them is the defender:
##then it is him. Writes down what happened, and returns the winner.
static func _fight(region : int, armies : Dictionary, defender : int, world : World) -> int:
	var strengths : Dictionary = {}
	var total : float = 0.0
	for lord_id : int in armies:
		strengths[lord_id] = total_strength(armies[lord_id], world.settings) * (world.settings.defender_boost if lord_id == defender else 1.0)
		total += strengths[lord_id]
	var most : float = strengths.values().max()
	var strongest : Array = armies.keys().filter(func(lord_id : int) -> bool: return is_equal_approx(strengths[lord_id], most))
	var winner : int = strongest[0] if strongest.size() == 1 else World.NOBODY
	if strongest.has(defender):
		winner = defender
	var sides : Array[Dictionary] = []
	var lord_ids : Array = armies.keys()
	lord_ids.sort() #(the order of chance must not depend on who sent his orders first)
	for lord_id : int in lord_ids:
		var side : Dictionary = _side(lord_id, armies[lord_id], world.settings)
		side.strength = strengths[lord_id]
		side.lost = mini(roundi((total - strengths[lord_id]) * world.settings.deadliness), side.soldiers)
		for i in side.lost:
			_kill(armies[lord_id].pop_at(world.random.randi_range(0, armies[lord_id].size() - 1)), world)
		for agent : Agent in armies[lord_id]: #horses fall like men
			if agent.is_mounted and world.random.randf() < float(side.lost) / side.soldiers:
				agent.is_mounted = false
		sides.append(side)
	if winner != World.NOBODY and armies[winner].is_empty():
		winner = World.NOBODY
	world.battles.append({"region": region, "owner": world.region_lord[region], "sides": sides, "winner": winner, "outcome": HELD, "wrecked": 0})
	return winner


static func _side(lord_id : int, soldiers : Array[Agent], settings : GameSettings) -> Dictionary:
	return {"lord": lord_id, "soldiers": soldiers.size(), "strength": total_strength(soldiers, settings), "lost": 0}


##What he had goes to the others in his town in equal parts, and to his lord if there is nobody left. His gear is lost.
static func _kill(agent : Agent, world : World) -> void:
	Work.put_tool_away(agent, world)
	world.remove(agent)
	var home : Town = world.towns[agent.town]
	var heirs : Array[Agent] = world.residents(home)
	for heir in heirs:
		heir.coins += agent.coins / heirs.size()
		for good in Goods.ALL:
			heir.stock[good] += agent.stock[good] / heirs.size()
	if heirs.is_empty():
		var lord : Lord = world.lord_of(home)
		lord.coffers += agent.coins
		for good in Goods.ALL:
			lord.stockpile[good] += agent.stock[good]


##Each raider destroys one field, or the equipment and stores of somebody who lives there. Returns how many there were to destroy.
static func _wreck(region : int, raiders : int, world : World) -> int:
	var targets : Array = range(region * World.POINTS_PER_REGION, (region + 1) * World.POINTS_PER_REGION).filter(func(point : int) -> bool:
		return world.points[point].kind in Jobs.LAND[Jobs.FARMER])
	for town in world.towns:
		if town.region == region:
			targets.append_array(world.residents(town))
	var wrecked : int = mini(raiders, targets.size())
	for i in wrecked:
		var target : Variant = targets.pop_at(world.random.randi_range(0, targets.size() - 1))
		if target is Agent:
			for good in Goods.ALL:
				world.towns[target.town].count_consumed(good, target.stock[good])
			target.stock = Goods.none()
			for job in Jobs.CIVIL:
				target.tool_life[job] = 0
		else:
			world.points[target].kind = Land.PASTURE
			world.points[target].improved = 0.0
			for agent in world.agents:
				if agent.workplace == target:
					world.move_worker(agent, Agent.NOWHERE)
				if agent.second_field == target:
					world.move_to_second_field(agent, Agent.NOWHERE)
	return wrecked


##Once every battle is over: lords who lost their city move to their largest other town, soldiers who lost their home move there too, and those who
##stand on land that isn't their lord's any more go back to his city. The soldiers of a lord without a town go home for good.
static func _settle(lord_of_soldier : Dictionary, world : World) -> void:
	for lord in world.lords:
		if world.lord_of(world.towns[lord.city]) != lord:
			var most_people : int = -1
			for town in world.towns:
				if world.lord_of(town) == lord and world.residents(town).size() > most_people:
					lord.city = town.id
					most_people = world.residents(town).size()
		for town : int in lord.town_wages.keys():
			if world.lord_of(world.towns[town]) != lord:
				lord.town_wages.erase(town)
	for agent in world.agents:
		if agent.job == Jobs.SOLDIER:
			var lord : Lord = lord_of_soldier[agent]
			var city : Town = world.towns[lord.city]
			if world.lord_of(city) != lord:
				Work.change_job(agent, Jobs.FARMER, Agent.NOWHERE, world)
				continue
			if world.lord_of(world.towns[agent.town]) != lord:
				agent.town = city.id
				world.forget_residents()
			if world.region_lord[agent.post] != lord.id:
				station(agent, city.region, world)
		if agent.workplace != Agent.NOWHERE and world.region_lord[agent.workplace / World.POINTS_PER_REGION] != world.region_lord[world.towns[agent.town].region]:
			world.move_worker(agent, Agent.NOWHERE)
		if agent.second_field != Agent.NOWHERE and world.region_lord[agent.second_field / World.POINTS_PER_REGION] != world.region_lord[world.towns[agent.town].region]:
			world.move_to_second_field(agent, Agent.NOWHERE)
