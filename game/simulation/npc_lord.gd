class_name NpcLord

##A lord run by the computer. He sees what a player in his place would see, and acts with the same orders. He keeps no notes: every season he looks at
##the world afresh and follows a few rules.

const NAMES : Array[String] = ["Osric (computer)", "Maud (computer)", "Hale (computer)"]


##His orders for the season.
static func plan(view : Dictionary, settings : GameSettings) -> Array:
	var lord : Dictionary = view.lords[view.you]
	var stats : Dictionary = view.stats.lords[view.you]
	var orders : Array = []
	if not is_equal_approx(lord.tax_rate, settings.npc_tax):
		orders.append(Orders.set_tax(settings.npc_tax))
	var soldiers : int = _soldiers_to_keep(view, settings)
	var wage : float = _wage(soldiers, lord, stats, settings)
	if soldiers != lord.soldiers_wanted or wage != lord.wage:
		orders.append(Orders.set_army(soldiers, wage))
	var missing_gear : float = clampf(ceilf(soldiers - stats.geared - stats.stockpile[Goods.GEAR]), 0.0, settings.npc_gear_order)
	if missing_gear != lord.trade_amount[Goods.GEAR] or settings.npc_gear_price != lord.trade_limit[Goods.GEAR]:
		orders.append(Orders.set_trade(Goods.GEAR, missing_gear, settings.npc_gear_price))
	return orders + _marches(view, settings)


##A coin more every season until enough people join, as far as he can keep paying it, and slowly back down once they have. Never more than his coffers hold.
static func _wage(soldiers : int, lord : Dictionary, stats : Dictionary, settings : GameSettings) -> float:
	var wage : float = lord.wage
	if stats.soldiers >= soldiers:
		wage -= 0.5
	elif soldiers * (wage + 1.0) <= _budget(stats, settings):
		wage += 1.0
	return minf(maxf(wage, settings.starting_wage), Armies.highest_wage(stats.coffers, soldiers))


##Coins for wages in a season.
static func _budget(stats : Dictionary, settings : GameSettings) -> float:
	return stats.tax_income + stats.coffers / settings.npc_foresight


##As many as the largest army of another lord, but no more than he can pay for some time.
static func _soldiers_to_keep(view : Dictionary, settings : GameSettings) -> int:
	var most : int = settings.city_soldiers
	for i in view.lords.size():
		if i != view.you:
			most = maxi(most, view.stats.lords[i].soldiers)
	var affordable : int = floori(_budget(view.stats.lords[view.you], settings) / maxf(view.lords[view.you].wage, settings.starting_wage))
	return most if view.history.is_empty() else mini(most, maxi(affordable, settings.city_soldiers)) #(nobody has paid any tax before the first season)


##Sends bands just large enough to take a region towards the nearest land that needs one: his own towns without a guard, or other lords' land without
##one, towns first if they are as near. They cross his own land, a region a season. His towns keep enough guards to do the same.
static func _marches(view : Dictionary, settings : GameSettings) -> Array:
	var town_regions : Array = view.towns.map(func(town : Dictionary) -> int: return town.region)
	var targets : Dictionary = {} #region -> whether it is a town, for those nobody goes to yet
	for region in view.regions.size():
		if view.regions[region].soldiers == 0 and (view.regions[region].lord != view.you or town_regions.has(region)):
			targets[region] = town_regions.has(region)
	var orders : Array = []
	for from in view.regions.size():
		if view.regions[from].lord != view.you:
			continue
		var spare : int = view.regions[from].soldiers - (settings.fewest_to_take if town_regions.has(from) else 0)
		while spare >= settings.fewest_to_take:
			var way : Array = _way_to_nearest(from, targets, view)
			if way.is_empty():
				break
			orders.append(Orders.march(from, way[0], settings.fewest_to_take, false))
			targets.erase(way[-1])
			spare -= settings.fewest_to_take
	return orders


##The regions to cross from one to the nearest target, that one included, or none if his land doesn't lead to any.
static func _way_to_nearest(from : int, targets : Dictionary, view : Dictionary) -> Array:
	var ways : Array = [[from]]
	var seen : Dictionary = {from: true}
	while not ways.is_empty():
		var longer : Array = []
		var found : Array = []
		for way : Array in ways:
			for next : int in _neighbours(way[-1], view.size):
				if seen.has(next):
					continue
				seen[next] = true
				if targets.has(next):
					found.append(way + [next])
				elif view.regions[next].lord == view.you:
					longer.append(way + [next])
		if not found.is_empty():
			var towns : Array = found.filter(func(way : Array) -> bool: return targets[way[-1]])
			return (found if towns.is_empty() else towns)[0].slice(1)
		ways = longer
	return []


static func _neighbours(region : int, size : Vector2i) -> Array:
	var cell : Vector2i = Vector2i(region % size.x, region / size.x)
	var cells : Array = [cell + Vector2i.UP, cell + Vector2i.LEFT, cell + Vector2i.RIGHT, cell + Vector2i.DOWN]
	return cells.filter(func(next : Vector2i) -> bool: return Rect2i(Vector2i.ZERO, size).has_point(next)).map(func(next : Vector2i) -> int: return next.y * size.x + next.x)
