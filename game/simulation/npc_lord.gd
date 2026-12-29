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


##Sends bands just large enough to take a region to his own towns without a guard, and then to other lords' land without one: towns first, then
##whatever is nearest. His towns keep enough guards to do the same.
static func _marches(view : Dictionary, settings : GameSettings) -> Array:
	var town_regions : Array = view.towns.map(func(town : Dictionary) -> int: return town.region)
	var targets : Array = range(view.regions.size()).filter(func(region : int) -> bool:
		return view.regions[region].soldiers == 0 and (view.regions[region].lord != view.you or town_regions.has(region)))
	var orders : Array = []
	for from in view.regions.size():
		if view.regions[from].lord != view.you:
			continue
		var spare : int = view.regions[from].soldiers - (settings.fewest_to_take if town_regions.has(from) else 0)
		while spare >= settings.fewest_to_take and not targets.is_empty():
			var urgency : Callable = func(region : int) -> Array: #the lowest goes first
				var kind : int = 0 if view.regions[region].lord == view.you else 1 if town_regions.has(region) else 2
				var way : Vector2i = Vector2i(region % view.size.x, region / view.size.x) - Vector2i(from % view.size.x, from / view.size.x)
				return [kind, way.length_squared(), region]
			var target : int = targets.reduce(func(best : int, region : int) -> int: return region if urgency.call(region) < urgency.call(best) else best)
			orders.append(Orders.march(from, target, settings.fewest_to_take, false))
			targets.erase(target)
			spare -= settings.fewest_to_take
	return orders
