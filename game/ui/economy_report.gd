class_name EconomyReport

##How the economy of one town, or of several together, is doing. It is worked out from the view a lord gets.

const HUNGRY_SHARE : float = 0.05 #from here on hunger is a problem
const FEW_TOOLS : float = 0.5 #the same for having less equipment than this
const MONEY_CHANGE : float = 0.1 #people got richer or poorer if their coins changed by at least this share

var towns : Array #ids
var people : int = 0
var hungry : int = 0
var coins : float = 0.0
var coins_of_hungry : float = 0.0
var earned : float = 0.0
var workers : Array[int] = [0, 0, 0, 0, 0, 0, 0, 0] #by job
var hungry_by : Array[int] = [0, 0, 0, 0, 0, 0, 0, 0] #by job
var earned_by : Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] #by job. For soldiers their wages, which nobody else's earnings include
var equipped : int = 0 #farmers and miners with a plow or pick
var clearing : int = 0
var digging : int = 0
var without_land : int = 0
var produced : Array[float] = Goods.none() #by good
var consumed : Array[float] = Goods.none()
var brought : Array[float] = Goods.none() #by good: from other towns than these
var taken : Array[float] = Goods.none() #by good: to other towns than these
var price : Array[float] = Goods.none() #by good, the average of the towns
var price_before : Array[float] = Goods.none()
var coins_before : float = 0.0 #for each person
var seasons_ago : int = 0 #how long ago "before" is. 0 if there is nothing to compare with yet


##people_of: by town, the people who live there.
func _init(view : Dictionary, people_of : Dictionary, of_towns : Array) -> void:
	towns = of_towns
	for id : int in towns:
		_count_town(view, id)
		for agent : Dictionary in people_of.get(id, []):
			_count_person(view, agent)
	_count_trade(view)
	_compare(view)


static func group_people(view : Dictionary) -> Dictionary:
	var people_of : Dictionary = {}
	for agent : Dictionary in view.agents:
		people_of.get_or_add(agent.town, []).append(agent)
	return people_of


func _count_town(view : Dictionary, id : int) -> void:
	for good in Goods.ALL:
		produced[good] += view.towns[id].produced[good]
		consumed[good] += view.towns[id].consumed[good]
		price[good] += view.towns[id].price[good] / towns.size()


func _count_person(view : Dictionary, agent : Dictionary) -> void:
	people += 1
	coins += agent.coins
	if agent.hunger > Stats.HUNGRY_FROM:
		hungry += 1
		hungry_by[agent.job] += 1
		coins_of_hungry += agent.coins
	var income : float = view.towns[agent.town].wage if agent.job == Jobs.SOLDIER else agent.income
	earned += income
	workers[agent.job] += 1
	earned_by[agent.job] += income
	if not agent.job in [Jobs.FARMER, Jobs.MINER]:
		return
	equipped += int(agent.tool_life[agent.job] > 0)
	if agent.workplace == Agent.NOWHERE:
		without_land += 1
	elif view.regions[agent.workplace / World.POINTS_PER_REGION].points[agent.workplace % World.POINTS_PER_REGION].kind in Land.CLEARABLE:
		clearing += int(agent.job == Jobs.FARMER)
		digging += int(agent.job == Jobs.MINER)


func _count_trade(view : Dictionary) -> void:
	for route : Vector3i in view.trade_last_season:
		var units : float = view.trade_last_season[route].units
		if towns.has(route.y) and not towns.has(route.x):
			brought[route.z] += units
		elif towns.has(route.x) and not towns.has(route.y):
			taken[route.z] += units


func _compare(view : Dictionary) -> void:
	seasons_ago = view.towns_before.seasons_ago
	if seasons_ago == 0:
		return
	var people_before : int = 0
	for id : int in towns:
		var before : Dictionary = view.towns_before.stats[id]
		people_before += before.people
		coins_before += before.wealth
		for good in Goods.ALL:
			price_before[good] += before.price[good] / towns.size()
	coins_before /= maxi(people_before, 1)


func coins_each() -> float:
	return coins / maxi(people, 1)


func earned_each() -> float:
	return earned / maxi(people, 1)


##The share by which something changed, or 0 without anything to compare with.
static func change(now : float, before : float) -> float:
	return now / before - 1.0 if before > 0.0 else 0.0


func equipped_share() -> float:
	var need_tools : int = workers[Jobs.FARMER] + workers[Jobs.MINER]
	return float(equipped) / need_tools if need_tools > 0 else 1.0


##The job whose people earned the most last season, or Jobs.NONE.
func best_paid() -> int:
	var best : int = Jobs.NONE
	for job in Jobs.ALL:
		if workers[job] > 0 and earned_by[job] > 0.0 and (best == Jobs.NONE or average_pay(job) > average_pay(best)):
			best = job
	return best


func average_pay(job : int) -> float:
	return earned_by[job] / maxi(workers[job], 1)


##The jobs of those who went hungry, most people first.
func who_is_hungry() -> String:
	var jobs : Array = Jobs.ALL.filter(func(job : int) -> bool: return hungry_by[job] > 0)
	jobs.sort_custom(func(a : int, b : int) -> bool: return hungry_by[a] > hungry_by[b] if hungry_by[a] != hungry_by[b] else a < b)
	return "nobody" if jobs.is_empty() else ", ".join(jobs.map(func(job : int) -> String: return _count(hungry_by[job], job)))


static func _count(number : int, job : int) -> String:
	return "%d %s" % [number, Jobs.NAMES[job] + ("s" if number != 1 else "")]


##What stands out, in a few words.
func health() -> String:
	var signs : Array[String] = []
	if hungry >= people * HUNGRY_SHARE and hungry > 0:
		signs.append("hungry")
	var money : float = change(coins_each(), coins_before)
	if money <= -MONEY_CHANGE:
		signs.append("getting poorer")
	if equipped_share() < FEW_TOOLS:
		signs.append("short of tools")
	if money >= MONEY_CHANGE:
		signs.append("getting richer")
	if signs.is_empty():
		return "Steady"
	var text : String = ", ".join(signs)
	return text[0].to_upper() + text.substr(1)


##The same at length, for a StatLabel.
func describe(title : String) -> String:
	var lines : Array[String] = ["%s: %s" % [title, health().to_lower()], "", _describe_food(), _describe_money(), _describe_tools()]
	lines.append_array(["", "{Earned each|Earned} last season on average, and how many went {Hungry|hungry}:"])
	for job in Jobs.ALL:
		if workers[job] > 0:
			lines.append("    %s: %.1f coins, %d hungry (%d%%)" % [_count(workers[job], job), average_pay(job), hungry_by[job], roundi(100.0 * hungry_by[job] / workers[job])])
	if clearing + digging + without_land > 0:
		lines.append("%d are making fields, %d are digging mines, %d have no land to work" % [clearing, digging, without_land])
	lines.append_array(["", "Brought in from elsewhere: %s" % _list(brought), "Sold elsewhere: %s" % _list(taken)])
	return "\n".join(lines)


func _describe_food() -> String:
	var text : String = "{Grain produced|Grew} %d grain and {Grain consumed|ate} %d. " % [roundi(produced[Goods.GRAIN]), roundi(consumed[Goods.GRAIN])]
	if hungry == 0:
		return text + "Nobody went {Hungry|hungry}."
	return text + "%d of %d people went {Hungry|hungry}: %s. They have %.1f coins each, and {Grain price|grain costs} %.1f." % [hungry, people, who_is_hungry(), coins_of_hungry / hungry, price[Goods.GRAIN]]


func _describe_money() -> String:
	var text : String = "People have {Coins each|%.1f coins each}" % coins_each()
	if seasons_ago == 0:
		return text + "."
	return text + ". %s ago it was %.1f." % ["A season" if seasons_ago == 1 else "%d seasons" % seasons_ago, coins_before]


func _describe_tools() -> String:
	return "%d of %d farmers and miners {With tools|have a plow or pick}. New ones cost %.0f and %.0f." % [equipped, workers[Jobs.FARMER] + workers[Jobs.MINER],
			price[Goods.PLOW], price[Goods.PICK]]


static func _list(by_good : Array[float]) -> String:
	var parts : Array = Goods.ALL.filter(func(good : int) -> bool: return by_good[good] >= 0.5).map(func(good : int) -> String:
		return "%d %s" % [roundi(by_good[good]), Goods.NAMES[good]])
	return "nothing" if parts.is_empty() else ", ".join(parts)
