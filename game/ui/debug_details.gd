class_name DebugDetails
extends TabContainer

##The debug tables under the map, with everything the view holds. Only the table on show is filled in, because the one of all people is long.

@onready var _region_info : Label = %RegionInfo
@onready var _tables : Dictionary = {%Lords: _fill_lords, %Towns: _fill_towns, %People: _fill_people, %History: _fill_history}

var _view : Dictionary
var _region : int = -1


func _ready() -> void:
	tab_changed.connect(func(_tab : int) -> void: _refresh())


func show_view(view : Dictionary) -> void:
	_view = view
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
	else:
		_region_info.text = _describe_region()


func _describe_region() -> String:
	if _region < 0:
		return "Click a region on the map."
	var region : Dictionary = _view.regions[_region]
	var lines : Array[String] = ["Ruled by %s" % ("nobody" if region.lord == World.NOBODY else _view.lords[region.lord].name)]
	for town : Dictionary in _view.towns:
		if town.region == _region:
			lines[0] = "%s, %s. %s" % [town.name, "a city" if town.is_city else "a village", lines[0]]
	for kind in Land.NAMES.size():
		var points : Array = region.points.filter(func(point : Dictionary) -> bool: return point.kind == kind)
		if points.is_empty():
			continue
		var workers : int = 0
		var cleared : float = 0.0
		for point : Dictionary in points:
			workers += point.workers
			cleared += point.cleared
		var line : String = "%s: %d of %d points, %d workers" % [Land.NAMES[kind].capitalize(), points.size(), region.points.size(), workers]
		if cleared > 0.0:
			line += ", %.1f seasons of clearing done" % cleared
		lines.append(line)
	return "\n".join(lines)


func _fill_lords(table : StatsTable) -> void:
	var rows : Array = []
	for lord in _view.lords.size():
		rows.append([_view.lords[lord].name] + _lord_cells(_view.stats.lords[lord]) + _policy_cells(_view.lords[lord]))
	table.fill(["Lord"] + _lord_columns() + _per_good("%s tariff") + _per_good("%s order"), rows)


func _policy_cells(lord : Dictionary) -> Array:
	var orders : Array = Goods.ALL.map(func(good : int) -> String:
		var amount : float = lord.trade_amount[good]
		return "none" if amount == 0.0 else "%s %d at %d" % ["buy" if amount > 0.0 else "sell", absf(amount), lord.trade_limit[good]])
	return lord.tariff.map(_percent) + orders


func _per_good(title : String) -> Array:
	return Goods.NAMES.map(func(good_name : String) -> String: return title % good_name.capitalize())


func _fill_history(table : StatsTable) -> void:
	var rows : Array = []
	for season in range(_view.history.size() - 1, -1, -1): #latest first
		for lord in _view.lords.size():
			rows.append([season + 1, _view.lords[lord].name] + _lord_cells(_view.history[season][lord]))
	table.fill(["Season", "Lord"] + _lord_columns(), rows)


func _lord_columns() -> Array:
	return ["Coffers", "Tax", "Tax income", "Tariffs", "Trade"] + _per_good("%s stored") + _per_good("%s imports") + ["Regions", "Fields"] + _people_columns()


func _lord_cells(stats : Dictionary) -> Array:
	return [stats.coffers, _percent(stats.tax_rate), stats.tax_income, stats.tariff_income, stats.trade_income] + stats.stockpile + stats.imports \
			+ [stats.regions, stats.fields] + _people_cells(stats)


func _fill_towns(table : StatsTable) -> void:
	var rows : Array = []
	for i in _view.towns.size():
		var town : Dictionary = _view.towns[i]
		var row : Array = [town.name, _view.lords[town.lord].name]
		for good in Goods.ALL:
			row.append_array(["%.2f" % town.price[good], town.traded[good]])
		rows.append(row + _people_cells(_view.stats.towns[i]))
	table.fill(["Town", "Lord", "Grain price", "Grain sold", "Iron price", "Iron sold"] + _people_columns(), rows)


func _people_columns() -> Array:
	return ["People", "Farmers", "Miners", "Merchants", "Equipped", "Hungry", "Sentiment", "Wealth", "Grain", "Iron"]


func _people_cells(stats : Dictionary) -> Array:
	return [stats.people, stats.farmers, stats.miners, stats.merchants, stats.equipped, stats.hungry, _percent(stats.sentiment), stats.wealth,
			stats.grain, stats.iron]


func _fill_people(table : StatsTable) -> void:
	var rows : Array = []
	for i in _view.agents.size():
		var agent : Dictionary = _view.agents[i]
		var cargo : String = "%.1f %s" % [agent.cargo, Goods.NAMES[agent.cargo_good]] if agent.cargo > 0.0 else ""
		rows.append([i, _view.towns[agent.town].name, Jobs.NAMES[agent.job], _workplace(agent), cargo, agent.coins, agent.income,
				agent.stock[Goods.GRAIN], agent.stock[Goods.IRON]] + agent.skill.map(_percent) + agent.tool_life
				+ [_percent(agent.sentiment), _percent(agent.hunger)])
	table.fill(["Person", "Home", "Job", "Works at", "Cargo", "Coins", "Earned", "Grain", "Iron", "Farming", "Mining", "Trading",
			"Plow life", "Pick life", "Cart life", "Sentiment", "Hunger"], rows)


func _workplace(agent : Dictionary) -> String:
	if agent.job == Jobs.MERCHANT:
		var here : String = _view.towns[agent.place].name
		return here if agent.destination == agent.place else "%s to %s" % [here, _view.towns[agent.destination].name]
	if agent.workplace == Agent.NOWHERE:
		return "nothing"
	return Land.NAMES[_view.regions[agent.workplace / World.POINTS_PER_REGION].points[agent.workplace % World.POINTS_PER_REGION].kind]


func _percent(share : float) -> String:
	return "%d%%" % roundi(share * 100.0)
