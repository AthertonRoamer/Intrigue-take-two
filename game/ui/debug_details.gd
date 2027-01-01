class_name DebugDetails
extends TabContainer

##The debug tables under the map, with everything the view holds. Only the table on show is filled in, because the one of all people is long.

@onready var _region_info : StatLabel = %RegionInfo
@onready var _tables : Dictionary = {%Lords: _fill_lords, %Towns: _fill_towns, %Resources: _fill_resources, %People: _fill_people, %Merchants: _fill_merchants, 
		%Trade: _fill_trade, %Battles: _fill_battles, %History: _fill_history}
@onready var _lenders : StatsTable = %Lenders
@onready var _loan_list : StatsTable = %LoanList

var _view : Dictionary
var _region : int = -1


func _ready() -> void:
	tab_changed.connect(func(_tab : int) -> void: _refresh())


func show_view(view : Dictionary) -> void:
	_view = view
	set_tab_hidden(get_tab_idx_from_control(_loan_list.get_parent()), not view.loans_on)
	_refresh()


func show_region(region : int) -> void:
	_region = region
	current_tab = 0
	_refresh()


func _refresh() -> void:
	if _view.is_empty():
		return
	var shown : Control = get_current_tab_control()
	if _tables.has(shown):
		_tables[shown].call(shown)
	elif shown == _loan_list.get_parent():
		_fill_lenders()
		_fill_loans()
	elif shown is EconomyOverview:
		shown.show_view(_view)
	else:
		_region_info.markup = _describe_region()


func _describe_region() -> String:
	if _region < 0:
		return "Click a region on the map."
	var region : Dictionary = _view.regions[_region]
	var lines : Array[String] = ["{Ruled by} %s" % ("nobody" if region.lord == World.NOBODY else _view.lords[region.lord].name)]
	for town : Dictionary in _view.towns:
		if town.region == _region:
			lines[0] = "%s, %s. %s" % [town.name, "a city" if town.is_city else "a village", lines[0]]
	for kind in Land.NAMES.size():
		var points : Array = region.points.filter(func(point : Dictionary) -> bool: return point.kind == kind)
		if points.is_empty():
			continue
		var workers : int = 0
		var cleared : Dictionary = {Land.FIELD: 0.0, Land.MINE: 0.0, Land.PADDOCK: 0.0}
		for point : Dictionary in points:
			workers += point.workers
			cleared[point.becoming] += point.cleared
		var line : String = "{%s}: %d of %d points, %d {Workers|workers}" % [Land.NAMES[kind].capitalize(), points.size(), region.points.size(), workers]
		var improved : float = points.reduce(func(sum : float, point : Dictionary) -> float: return sum + point.improved, 0.0)
		if improved > 0.0:
			line += ", %.1f seasons of {Improving|building} done" % improved
		if cleared[Land.FIELD] > 0.0:
			line += ", %.1f seasons of {Clearing|clearing} done" % cleared[Land.FIELD]
		if cleared[Land.MINE] > 0.0:
			line += ", %.1f seasons of {Digging|digging} done" % cleared[Land.MINE]
		if cleared[Land.PADDOCK] > 0.0:
			line += ", %.1f seasons of {Fencing|fencing} done" % cleared[Land.PADDOCK]
		lines.append(line)
	var wild : int = region.points.reduce(func(sum : int, point : Dictionary) -> int: return sum + point.herd, 0)
	if wild > 0:
		lines.append("{Wild horses}: %d" % wild)
	if region.road != Roads.NONE:
		lines.append("{Roads}: %s" % " and ".join(Roads.WAYS.filter(func(way : int) -> bool: return region.road & way != 0).map(func(way : int) -> String: return Roads.NAMES[way])))
	lines.append("{Guards}: %d, %d {Hungry soldiers|hungry}, %d {Mounted|on horses}, {Strength|strength} %.1f" % [region.soldiers, region.hungry_soldiers, region.mounted, region.strength])
	for market : Dictionary in _view.markets:
		if market.is_camp and market.region == _region and region.soldiers > 0:
			lines.append("{Camp market}: grain at %.1f coins, %.1f sold, %.1f still wanted" % [market.price[Goods.GRAIN], market.traded[Goods.GRAIN], market.wanted[Goods.GRAIN]])
	return "\n".join(lines)


func _fill_lords(table : StatsTable) -> void:
	var rows : Array = []
	for lord in _view.lords.size():
		rows.append([_view.lords[lord].name] + _lord_cells(_view.stats.lords[lord]) + _policy_cells(_view.lords[lord]))
	table.fill(["Lord"] + _lord_columns() + _per_good("%s tariff") + ["Trade bans"] + _per_good("%s order") + ["Soldiers wanted", "Wage"], rows)


func _policy_cells(lord : Dictionary) -> Array:
	var orders : Array = Goods.FOR_LORDS.map(func(good : int) -> String:
		var amount : float = lord.trade_amount[good]
		return "none" if amount == 0.0 else "%s %d at %d" % ["buy" if amount > 0.0 else "sell", absf(amount), lord.trade_limit[good]])
	return _for_lords(lord.tariff).map(_percent) + [", ".join(lord.bans.map(func(id : int) -> String: return _view.lords[id].name))] + orders + [lord.soldiers_wanted, lord.wage]


func _per_good(title : String) -> Array:
	return Goods.FOR_LORDS.map(func(good : int) -> String: return title % Goods.NAMES[good].capitalize())


func _for_lords(by_good : Array) -> Array:
	return Goods.FOR_LORDS.map(func(good : int) -> Variant: return by_good[good])


func _fill_history(table : StatsTable) -> void:
	var rows : Array = []
	for season in range(_view.history.size() - 1, -1, -1): #latest first
		for lord in _view.lords.size():
			rows.append([season + 1, _view.lords[lord].name] + _lord_cells(_view.history[season][lord]))
	table.fill(["Season", "Lord"] + _lord_columns(), rows)


func _lord_columns() -> Array:
	return ["Coffers", "Tax", "Tax income", "Property tax", "Property tax income", "Lost their land", "Investments", "Apprentices", "Researchers", "Tariffs", "Trade"] + (["Loans"] + GameSettings.new().loan_jobs.map(func(job : int) -> String: return Jobs.TOOLS[job].capitalize() + "s") if _view.loans_on else []) + _per_good("%s stored") + _per_good("%s imports") + ["Regions", "Fields", "Mid quality fields", "High quality fields", "Mines", "High quality mines", "Geared", "Mounted", "Strength", "Wages"] + _people_columns()


func _lord_cells(stats : Dictionary) -> Array:
	return [stats.coffers, _percent(stats.tax_rate), stats.tax_income, _percent(stats.land_tax), stats.land_tax_income, stats.land_lost, stats.invested, stats.taught.reduce(func(sum : int, people : int) -> int: return sum + people, 0), stats.researched.reduce(func(sum : int, teachers : int) -> int: return sum + teachers, 0), stats.tariff_income, stats.trade_income] + ([stats.loan_income] + GameSettings.new().loan_jobs.map(func(job : int) -> int: return stats.equipment[job]) if _view.loans_on else []) + _for_lords(stats.stockpile) + _for_lords(stats.imports) \
			+ [stats.regions, stats.fields, stats.mid_fields, stats.rich_fields, stats.mines, stats.rich_mines, stats.geared, stats.mounted, stats.strength, stats.wages] + _people_cells(stats)


func _fill_towns(table : StatsTable) -> void:
	var rows : Array = []
	for i in _view.towns.size():
		var town : Dictionary = _view.towns[i]
		var row : Array = [town.name, _view.lords[town.lord].name, town.wage]
		for good in Goods.ALL:
			row.append_array(["%.2f" % town.price[good], town.traded[good]])
		rows.append(row + _people_cells(_view.stats.towns[i]))
	var headers : Array = ["Town", "Lord", "Wage"]
	for good_name in Goods.NAMES:
		headers.append_array([good_name.capitalize() + " price", good_name.capitalize() + " sold"])
	table.fill(headers + _people_columns(), rows)


##The towns of each lord under a row that adds them up.
func _fill_resources(table : StatsTable) -> void:
	var rows : Array = []
	for lord in _view.lords.size():
		var towns : Array = _view.towns.filter(func(town : Dictionary) -> bool: return town.lord == lord)
		rows.append(["All towns", _view.lords[lord].name] + _resource_cells(towns))
		for town : Dictionary in towns:
			rows.append([town.name, _view.lords[lord].name] + _resource_cells([town]))
	var headers : Array = ["Town", "Lord"]
	for period : String in ["", " in all"]:
		for good_name in Goods.NAMES:
			for title : String in ["%s produced", "%s consumed", "%s left over"]:
				headers.append(title % good_name.capitalize() + period)
		if period == "":
			headers.append_array(["Eaten at home", "Eaten away", "Eaten by horses"])
	table.fill(headers, rows)


func _resource_cells(towns : Array) -> Array:
	var cells : Array = []
	for period : String in ["", "_in_all"]:
		for good in Goods.ALL:
			var produced : float = 0.0
			var consumed : float = 0.0
			for town : Dictionary in towns:
				produced += town["produced" + period][good]
				consumed += town["consumed" + period][good]
			cells.append_array([produced, consumed, produced - consumed])
		if period == "":
			cells.append_array(_meal_cells(towns))
	return cells


func _meal_cells(towns : Array) -> Array:
	var eaten : float = 0.0
	var eaten_away : float = 0.0
	var by_horses : float = 0.0
	for town : Dictionary in towns:
		eaten += town.consumed[Goods.GRAIN]
		eaten_away += town.eaten_away
		by_horses += town.fed_to_horses
	return [eaten - eaten_away - by_horses, eaten_away, by_horses]


func _people_columns() -> Array:
	return ["People", "Farmers", "Miners", "Merchants", "Smiths", "Builders", "Breeders", "Teachers", "Soldiers", "Equipped", "Hungry", "Sentiment", "Wealth", "Grain", "Iron", "Horses"]


func _people_cells(stats : Dictionary) -> Array:
	return [stats.people, stats.farmers, stats.miners, stats.merchants, stats.smiths, stats.builders, stats.breeders, stats.teachers, stats.soldiers, stats.equipped, stats.hungry, _percent(stats.sentiment), stats.wealth,
			stats.grain, stats.iron, stats.horses]


##Farmers last, because the few with other jobs would be lost among them.
func _fill_people(table : StatsTable) -> void:
	var people : Array = range(_view.agents.size())
	people.sort_custom(func(a : int, b : int) -> bool:
		var job_a : int = _view.agents[a].job
		var job_b : int = _view.agents[b].job
		return job_a > job_b if job_a != job_b else a < b)
	var rows : Array = []
	for i : int in people:
		var agent : Dictionary = _view.agents[i]
		rows.append([agent.id, _view.towns[agent.town].name, Jobs.NAMES[agent.job], _workplace(agent), _cargo(agent), agent.coins, agent.income,
				agent.stock[Goods.GRAIN], agent.stock[Goods.IRON], agent.stock[Goods.GEAR], agent.stock[Goods.PLOW], agent.stock[Goods.PICK], agent.stock[Goods.HORSE] + float(agent.is_mounted)] + (agent.skill.slice(0, Jobs.BUILDER) + [agent.skill[Jobs.BREEDER]]).map(_percent) + agent.tool_life.slice(0, Jobs.BUILDER)
				+ [_percent(agent.sentiment), _percent(agent.hunger)])
	table.fill(["Person", "Home", "Job", "Works at", "Cargo", "Coins", "Earned", "Grain", "Iron", "War gear", "Spare plows", "Spare picks", "Horses", "Farming", "Mining", "Trading",
			"Smithing", "Soldiering", "Breeding", "Plow life", "Pick life", "Cart life", "Hammer life", "War gear life", "Sentiment", "Hunger"], rows)


func _fill_merchants(table : StatsTable) -> void:
	var rows : Array = []
	for i in _view.agents.size():
		var agent : Dictionary = _view.agents[i]
		if agent.job != Jobs.MERCHANT:
			continue
		var origins : Array = [] #each town once
		for good : int in _carried(agent):
			var town_name : String = _view.markets[agent.cargo_origin[good]].name
			if not origins.has(town_name):
				origins.append(town_name)
		var costs : Array = _carried(agent).map(func(good : int) -> String: return "%.2f" % agent.cargo_cost[good])
		rows.append([agent.id, _view.towns[agent.town].name, _whereabouts(agent), _merchant_plan(agent), _cargo(agent), ", ".join(origins), ", ".join(costs),
				agent.income, agent.coins, agent.tool_life[Jobs.MERCHANT], _percent(agent.skill[Jobs.MERCHANT])])
	table.fill(["Person", "Home", "Now in", "Next", "Cargo", "Bought in", "Paid each", "Earned", "Coins", "Cart life", "Trading"], rows)


##The goods on a merchant's cart.
func _carried(agent : Dictionary) -> Array:
	return Goods.ALL.filter(func(good : int) -> bool: return agent.cargo[good] > Market.DUST)


func _cargo(agent : Dictionary) -> String:
	return ", ".join(_carried(agent).map(func(good : int) -> String: return "%.1f %s" % [agent.cargo[good], Goods.NAMES[good]]))


func _whereabouts(agent : Dictionary) -> String:
	return ("on the road from %s" if agent.rounds_left > 0 else "%s") % _view.markets[agent.place].name


func _merchant_plan(agent : Dictionary) -> String:
	if agent.tool_life[Jobs.MERCHANT] == 0:
		return "stays, has no cart" if agent.destination == agent.place else "walks to %s for a cart" % _view.markets[agent.destination].name
	if agent.destination == agent.place:
		if not _carried(agent).is_empty() or agent.missed_good == Agent.NOWHERE:
			return "stays, no trip pays"
		var is_poor : bool = agent.coins < _view.markets[agent.place].price[agent.missed_good]
		return ("stays, can't afford %s" if is_poor else "stays, nobody sells %s") % Goods.NAMES[agent.missed_good]
	return "%s to %s" % ["goes empty" if _carried(agent).is_empty() else "hauls", _view.markets[agent.destination].name]


##One row for every army in last season's battles.
func _fill_battles(table : StatsTable) -> void:
	var rows : Array = []
	for battle : Dictionary in _view.battles:
		for side : Dictionary in battle.sides:
			var outcome : String = "lost"
			if battle.winner == side.lord:
				outcome = ["won", "took it", "raided it", "won, too few to take it"][battle.outcome]
			elif battle.winner == World.NOBODY:
				outcome = "nobody won"
			rows.append([_view.regions[battle.region].name, _view.lords[side.lord].name, "defends" if side.lord == battle.owner else "attacks", side.soldiers, side.strength,
					side.lost, outcome, battle.wrecked])
	table.fill(["Region", "Lord", "Side", "Soldiers sent", "Battle strength", "Fell", "Outcome", "Destroyed"], rows)


##One row for every route ever used, the busiest of last season first.
func _fill_trade(table : StatsTable) -> void:
	var on_the_way : Dictionary = {}
	for agent : Dictionary in _view.agents:
		if agent.destination == agent.place:
			continue
		for good : int in _carried(agent):
			var route : Vector3i = Vector3i(agent.cargo_origin[good], agent.destination, good)
			on_the_way[route] = on_the_way.get(route, 0.0) + agent.cargo[good]
	var nothing : Dictionary = {"units": 0.0, "coins": 0.0, "profit": 0.0}
	var routes : Array = _view.trade_whole_game.keys()
	for route : Vector3i in on_the_way:
		if not routes.has(route):
			routes.append(route)
	var units_of : Callable = func(sales : Dictionary, route : Vector3i) -> float: return sales.get(route, nothing).units
	routes.sort_custom(func(a : Vector3i, b : Vector3i) -> bool:
		for sales : Dictionary in [_view.trade_last_season, _view.trade_whole_game]:
			if units_of.call(sales, a) != units_of.call(sales, b):
				return units_of.call(sales, a) > units_of.call(sales, b)
		return a < b)
	var rows : Array = []
	for route : Vector3i in routes:
		var last : Dictionary = _view.trade_last_season.get(route, nothing)
		var total : Dictionary = _view.trade_whole_game.get(route, nothing)
		rows.append([_view.markets[route.x].name, _view.markets[route.y].name, Goods.NAMES[route.z], last.units, last.coins, last.profit,
				on_the_way.get(route, 0.0), total.units, total.coins, total.profit])
	table.fill(["From", "To", "Good", "Sold", "For coins", "Profit", "On the way", "Sold in all", "Coins in all", "Profit in all"], rows)


func _fill_lenders() -> void:
	var rows : Array = []
	for i in _view.lords.size():
		var lord : Dictionary = _view.lords[i]
		var stats : Dictionary = _view.stats.lords[i]
		var running : Array = _view.loans.filter(func(loan : Dictionary) -> bool: return loan.lord == i and loan.state in [Loan.LOOKING, Loan.PAYING])
		var behind : int = running.filter(func(loan : Dictionary) -> bool: return loan.missed > 0).size()
		var owed : float = running.reduce(func(sum : float, loan : Dictionary) -> float: return sum + loan.owed, 0.0)
		rows.append([lord.name, lord.loan_fund, lord.loans_asked, stats.loans_given, _rate(stats.loan_rate) if stats.loans_given > 0 else "",
				running.size(), behind, owed, lord.lent_in_all, lord.repaid_in_all, lord.interest_in_all, lord.lost_in_all, lord.defaults_in_all, lord.seized_in_all])
	_lenders.fill(["Lord", "For loans", "Asked", "Given", "Loan rate", "Running", "Behind", "Owed", "Lent in all", "Repaid in all", "Interest in all",
			"Lost in all", "Defaults in all", "Taken in all"], rows)


##The running loans, those in trouble first, then the ones that have ended, the latest first.
func _fill_loans() -> void:
	var loans : Array = _view.loans.duplicate()
	var urgency : Callable = func(loan : Dictionary) -> int: return loan.missed + 1 if loan.state in [Loan.LOOKING, Loan.PAYING] else 0
	loans.sort_custom(func(a : Dictionary, b : Dictionary) -> bool:
		if urgency.call(a) != urgency.call(b):
			return urgency.call(a) > urgency.call(b)
		return a.season > b.season if a.season != b.season else a.borrower < b.borrower)
	var rows : Array = []
	for loan : Dictionary in loans:
		var agent : Dictionary = _borrower(loan)
		rows.append([loan.borrower, _view.towns[agent.town].name, _view.lords[loan.lord].name, Jobs.TOOLS[loan.job], _loan_status(loan), loan.season,
				loan.amount, _rate(loan.rate), loan.payment, loan.owed, loan.arrears, loan.missed, loan.paid, loan.unspent, agent.coins])
	_loan_list.fill(["Person", "Home", "Lord", "Loan for", "Status", "Since", "Borrowed", "Loan rate", "Payment", "Owed", "Arrears", "Missed", "Paid so far",
			"Unspent", "Coins"], rows)


func _borrower(loan : Dictionary) -> Dictionary:
	return _view.agents.filter(func(agent : Dictionary) -> bool: return agent.id == loan.borrower)[0]


func _loan_status(loan : Dictionary) -> String:
	match loan.state:
		Loan.LOOKING:
			return "looking for cargo" if _borrower(loan).tool_life[loan.job] > 0 else "looking for a tool"
		Loan.PAYING:
			return "paying" if loan.missed == 0 else "behind"
		Loan.PAID:
			return "paid off"
		Loan.DEFAULTED:
			return "defaulted"
	return "gave it back"


func _rate(rate : float) -> String:
	return "%.1f%%" % (rate * 100.0)


func _workplace(agent : Dictionary) -> String:
	if agent.job == Jobs.SOLDIER:
		return "guards %s" % _view.regions[agent.post].name
	if agent.job == Jobs.SMITH and agent.place == agent.town:
		return "smithy"
	if agent.job == Jobs.BUILDER:
		return "building" if agent.is_hired else "nothing"
	if agent.job == Jobs.TEACHER:
		if not agent.is_hired:
			return "nobody wants %s" % Teachers.SUBJECTS[agent.teaches]
		return "research in %s" % Teachers.SUBJECTS[agent.teaches] if agent.taught_in == Agent.NOWHERE else "%s lessons in %s" % [Teachers.SUBJECTS[agent.teaches], _view.towns[agent.taught_in].name]
	if agent.job == Jobs.MERCHANT:
		var here : String = _view.markets[agent.place].name
		return here if agent.destination == agent.place else "%s to %s" % [here, _view.markets[agent.destination].name]
	if agent.place != agent.town:
		return "away, in %s" % _view.markets[agent.place].name
	if agent.workplace == Agent.NOWHERE:
		return "nothing"
	return Land.NAMES[_view.regions[agent.workplace / World.POINTS_PER_REGION].points[agent.workplace % World.POINTS_PER_REGION].kind]


func _percent(share : float) -> String:
	return "%d%%" % roundi(share * 100.0)
