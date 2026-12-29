class_name WorldGenerator

##Builds the world a game starts with: first the map, then the people, so the map can be edited in between. The same seed, lords, settings and
##land always give the same world.

const VILLAGE_CELLS : Array[Vector2] = [Vector2(0.25, 0.0), Vector2(1.0, 0.25), Vector2(0.75, 1.0), Vector2(0.0, 0.75)] #as a share of the home land
const TOWN_NAMES : Array[String] = ["Aldmoor", "Brackwell", "Caldry", "Dunmere", "Eastlow", "Fenwick", "Garrow", "Holt", "Ironby", "Jarrowby",
		"Kelham", "Longmead", "Marrick", "Netherby", "Oakhurst", "Penrow", "Quarley", "Ravensford", "Stanwick", "Thornley",
		"Ulverley", "Vexham", "Westmarch", "Yarrow", "Ashby", "Birchden", "Coldharbour", "Drayford", "Elmstead", "Foxholt",
		"Greywater", "Hawksworth", "Ivinghall", "Kingsbarrow", "Larkfield", "Millbrook", "Northwold", "Otterburn", "Pikestone", "Redcliffe"]


static func generate(game_seed : int, lord_names : Array[String], settings : GameSettings = GameSettings.new()) -> World:
	var world : World = lay_out(game_seed, lord_names, settings)
	settle(world, world.land_kinds())
	return world


##The map with its lords and towns, but nobody living there yet.
static func lay_out(game_seed : int, lord_names : Array[String], settings : GameSettings) -> World:
	var world : World = World.new()
	world.settings = settings
	world.random.seed = game_seed
	var homes_per_row : int = ceili(sqrt(lord_names.size()))
	world.size = Vector2i(homes_per_row, ceili(float(lord_names.size()) / homes_per_row)) * settings.home_size
	_lay_out_country(world)
	for lord_name in lord_names:
		_settle_lord(lord_name, world)
	world.reports = world.lords.map(func(_lord : Lord) -> Array[String]: return ["Your rule begins."] as Array[String])
	return world


##Gives every location point its final kind of land, and brings in the people.
static func settle(world : World, land : PackedByteArray) -> void:
	for point in world.points.size():
		world.points[point].kind = land[point]
	for town in world.towns:
		_populate(town, world)


##Whether an edited map fits a laid out world: every point has a kind of land, and the towns still stand where they did.
static func is_legal_map(world : World, land : PackedByteArray) -> bool:
	if land.size() != world.points.size():
		return false
	for point in land.size():
		if land[point] >= Land.NAMES.size() or (land[point] == Land.BUILT) != (world.points[point].kind == Land.BUILT):
			return false
	return true


static func _lay_out_country(world : World) -> void:
	for region in world.size.x * world.size.y:
		world.region_lord.append(World.NOBODY)
		for point in World.POINTS_PER_REGION:
			var roll : float = world.random.randf()
			var kind : int = Land.PASTURE
			if roll < world.settings.field_share:
				kind = Land.FIELD
			elif roll < world.settings.field_share + world.settings.forest_share:
				kind = Land.FOREST
			world.points.append(Land.new(kind))


static func _settle_lord(lord_name : String, world : World) -> void:
	var settings : GameSettings = world.settings
	var lord : Lord = Lord.new()
	lord.id = world.lords.size()
	lord.name = lord_name
	lord.tax_rate = settings.starting_tax
	lord.last_tax_rate = lord.tax_rate
	lord.soldiers_wanted = settings.city_soldiers + VILLAGE_CELLS.size() * settings.village_soldiers
	lord.wage = settings.starting_wage
	lord.coffers = settings.starting_pay_seasons * lord.wages_due()
	world.lords.append(lord)
	var homes_per_row : int = world.size.x / settings.home_size
	var corner : Vector2i = Vector2i(lord.id % homes_per_row, lord.id / homes_per_row) * settings.home_size
	for y in settings.home_size:
		for x in settings.home_size:
			world.region_lord[world.region_at(corner + Vector2i(x, y))] = lord.id
	lord.city = world.towns.size()
	_found_town(corner + Vector2i.ONE * (settings.home_size / 2), true, world)
	for cell in VILLAGE_CELLS:
		_found_town(corner + Vector2i((cell * (settings.home_size - 1)).round()), false, world)


static func _found_town(cell : Vector2i, is_city : bool, world : World) -> void:
	var settings : GameSettings = world.settings
	var town : Town = Town.new()
	town.id = world.towns.size()
	town.name = TOWN_NAMES[town.id % TOWN_NAMES.size()]
	if town.id >= TOWN_NAMES.size():
		town.name += " %d" % (town.id / TOWN_NAMES.size() + 1)
	town.region = world.region_at(cell)
	town.is_city = is_city
	town.price = [settings.starting_grain_price, settings.starting_iron_price, settings.starting_gear_price, settings.starting_tool_price, settings.starting_tool_price]
	world.towns.append(town)

	var free : Array = range(World.POINTS_PER_REGION)
	var mines : Vector2i = settings.city_mines if is_city else settings.village_mines
	_place(Land.BUILT, settings.city_points if is_city else settings.village_points, free, town, world)
	_place(Land.MINE, world.random.randi_range(mines.x, mines.y), free, town, world)
	_place(Land.FIELD, settings.town_fields, free, town, world)


static func _place(kind : int, count : int, free : Array, town : Town, world : World) -> void:
	for i in mini(count, free.size()):
		var spot : int = free.pop_at(world.random.randi_range(0, free.size() - 1))
		world.points[town.region * World.POINTS_PER_REGION + spot] = Land.new(kind)


static func _populate(town : Town, world : World) -> void:
	var settings : GameSettings = world.settings
	var reach : Array[int] = world.points_in_reach(town)
	var people : int = settings.city_people if town.is_city else settings.village_people
	var soldiers : int = settings.city_soldiers if town.is_city else settings.village_soldiers
	for i in people:
		var agent : Agent = Agent.new()
		agent.id = world.agents.size()
		agent.town = town.id
		agent.place = town.id
		agent.destination = town.id
		agent.coins = settings.starting_coins
		agent.stock[Goods.GRAIN] = settings.starting_meals * settings.meal
		if i >= people - soldiers:
			agent.job = Jobs.SOLDIER
			agent.post = town.region
		else:
			agent.job = Jobs.MINER if i < people * settings.starting_miners else Jobs.FARMER
			if i >= people - soldiers - roundi(people * settings.starting_smiths):
				agent.job = Jobs.SMITH
			var place : int = world.free_point(reach, Jobs.LAND[agent.job])
			if place == Agent.NOWHERE and agent.job != Jobs.SMITH:
				agent.job = Jobs.FARMER
				place = world.free_point(reach, Jobs.LAND[Jobs.FARMER])
			world.move_worker(agent, place) #(NOWHERE if the fields are full too: they look for work in the first season)
		agent.skill[agent.job] = world.random.randf_range(settings.starting_skill.x, settings.starting_skill.y)
		agent.tool_life[agent.job] = world.random.randi_range(1, Jobs.tool_life(agent.job, settings)) #so equipment doesn't all wear out at once
		agent.sentiment = 1.0 - settings.starting_tax * settings.tax_grief
		world.agents.append(agent)
	world.forget_residents()
	town.usual_price = town.price.duplicate()
	for job in Jobs.CIVIL:
		if Work.is_sold_ready(job): #as many as wear out in a season
			town.usual_traded[Jobs.TOOL_GOOD[job]] = float(world.residents(town).filter(func(agent : Agent) -> bool: return agent.job == job).size()) / settings.tool_seasons
