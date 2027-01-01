class_name World

##The whole state of a game, as plain data. Simulation turns one season into the next.

const POINTS_PER_SIDE : int = 4 #a region is a square of location points
const POINTS_PER_REGION : int = POINTS_PER_SIDE * POINTS_PER_SIDE
const NOBODY : int = -1

var settings : GameSettings
var random : RandomNumberGenerator = RandomNumberGenerator.new() #the only source of chance in the game
var season : int = 1
var markets_left : int = 1 #this season, the one being held included
var size : Vector2i #in regions
var region_lord : Array[int] = [] #by region: who rules it, or NOBODY
var roads : Array[int] = [] #by region, see Roads
var road_work : Dictionary = {} #Vector2i(region, way) -> seasons builders have worked on a road that isn't finished
var teachers : Array = [[], [], [], [], []] #by trade: the skills of those who teach it, while everybody chooses their work
var research_offered : Array = [{}, {}, {}, {}, {}] #by trade: lord id -> coins he would pay for it next season
var points : Array[Land] = [] #region by region, POINTS_PER_REGION each
var lords : Array[Lord] = []
var towns : Array[Town] = []
var markets : Array[Town] = [] #the towns, and after them the camps there are or have been
var agents : Array[Agent] = []
var _residents : Array[Array] = [] #the same by town, or empty until somebody asks for them
var _distances : PackedFloat64Array = PackedFloat64Array() #between any two markets, or empty until somebody asks for them
var _wear : PackedFloat64Array = PackedFloat64Array() #the same for what a trip wears a cart, where there are roads
var loans : Array[Loan] = [] #the running ones, and for a while those that have ended
var battles : Array[Dictionary] = [] #last season's, see Armies
var trade_log : TradeLog = TradeLog.new()
var stats_before : Dictionary = {} #the Stats the running season started with
var reports : Array = [] #by lord: lines on what changed last season
var history : Array = [] #by season: the Stats it ended with


func lord_of(town : Town) -> Lord:
	return lords[region_lord[town.region]]


##Whether goods from one lord's land may not be sold in the other's. It takes only one of them to forbid it.
func is_trade_banned(a : int, b : int) -> bool:
	return lords[a].bans.has(b) or lords[b].bans.has(a)


func agent_with(id : int) -> Agent:
	var i : int = mini(id, agents.size() - 1) #they stay in order when somebody dies, so nobody is further back than that
	while agents[i].id != id:
		i -= 1
	return agents[i]


##Where people in a region trade. It starts a camp if there is no town.
func market_in(region : int) -> Town:
	for market in markets:
		if market.region == region:
			return market
	var camp : Town = Town.new()
	camp.id = markets.size()
	camp.name = "Camp %d-%d" % [cell_of(region).x + 1, cell_of(region).y + 1]
	camp.region = region
	camp.is_camp = true
	markets.append(camp)
	return camp


##Its town's name, or where it is on the map.
func region_name(region : int) -> String:
	for town in towns:
		if town.region == region:
			return town.name
	return "land %d-%d" % [cell_of(region).x + 1, cell_of(region).y + 1]


func residents(town : Town) -> Array[Agent]:
	if _residents.is_empty():
		for i in towns.size():
			_residents.append([] as Array[Agent])
		for agent in agents:
			_residents[agent.town].append(agent)
	return _residents[town.id].duplicate()


func remove(agent : Agent) -> void:
	agents.erase(agent)
	if not _residents.is_empty():
		_residents[agent.town].erase(agent)


##Has to be called whenever people were added, or moved to another town.
func forget_residents() -> void:
	_residents.clear()


func region_at(cell : Vector2i) -> int:
	return cell.y * size.x + cell.x


##Whether two regions share a side. Touching at a corner isn't enough.
func are_neighbours(a : int, b : int) -> bool:
	var way : Vector2i = (cell_of(a) - cell_of(b)).abs()
	return way.x + way.y == 1


func cell_of(region : int) -> Vector2i:
	return Vector2i(region % size.x, region / size.x)


##The kind of every location point.
func land_kinds() -> PackedByteArray:
	return PackedByteArray(points.map(func(land : Land) -> int: return land.kind))


##The location points people of a town can work: those of its lord within reach, nearest first.
func points_in_reach(town : Town) -> Array[int]:
	var home : Vector2i = cell_of(town.region)
	var regions : Array[int] = []
	for region in region_lord.size():
		if region_lord[region] == region_lord[town.region] and _distance(home, cell_of(region)) <= settings.reach:
			regions.append(region)
	regions.sort_custom(func(a : int, b : int) -> bool:
		var to_a : int = _distance(home, cell_of(a))
		var to_b : int = _distance(home, cell_of(b))
		return to_a < to_b if to_a != to_b else a < b)
	var found : Array[int] = []
	for region in regions:
		found.append_array(range(region * POINTS_PER_REGION, (region + 1) * POINTS_PER_REGION))
	return found


##In regions, along the shortest way of straight and diagonal steps.
func distance_between(a : Town, b : Town) -> float:
	if _distances.size() != markets.size() * markets.size():
		_distances.clear()
		for from in markets:
			for to in markets:
				_distances.append(regions_apart(from.region, to.region))
	return _distances[a.id * markets.size() + b.id]


##The way from one region to another, where a diagonal step is longer.
func regions_apart(a : int, b : int) -> float:
	var way : Vector2i = (cell_of(a) - cell_of(b)).abs()
	var diagonal : int = mini(way.x, way.y)
	return maxi(way.x, way.y) - diagonal + diagonal * sqrt(2.0)


##Regions of wear a trip costs a cart. One with a road counts for less.
func cart_wear(a : Town, b : Town) -> int:
	if roads.max() == Roads.NONE:
		return roundi(distance_between(a, b))
	if _wear.size() != markets.size() * markets.size():
		_wear.clear()
		for from in markets:
			var wear : PackedFloat64Array = Roads.wear_from(from.region, self)
			for to in markets:
				_wear.append(wear[to.region])
	return roundi(_wear[a.id * markets.size() + b.id])


##Has to be called whenever there is a new road.
func forget_wear() -> void:
	_wear.clear()


##How many markets later somebody who leaves now arrives.
func rounds_between(a : Town, b : Town) -> int:
	return maxi(ceili(distance_between(a, b) / settings.regions_per_round), 1)


##Whoever gets another workplace also leaves their second field.
func move_worker(agent : Agent, to_point : int) -> void:
	if to_point != agent.workplace:
		move_to_second_field(agent, Agent.NOWHERE)
	if agent.workplace != Agent.NOWHERE:
		points[agent.workplace].workers -= 1
	agent.workplace = to_point
	if to_point != Agent.NOWHERE:
		_join(agent.job, points[to_point])


func move_to_second_field(agent : Agent, to_point : int) -> void:
	if agent.second_field != Agent.NOWHERE:
		points[agent.second_field].workers -= 1
	agent.second_field = to_point
	if to_point != Agent.NOWHERE:
		_join(Jobs.FARMER, points[to_point])


func _join(job : int, land : Land) -> void:
	var makes : int = Jobs.LAND[job].back()
	if land.can_become(makes) and (land.becoming != makes or not land.kind in Land.CLEARABLE):
		land.start_making(makes)
	land.workers += 1


static func _distance(a : Vector2i, b : Vector2i) -> int: #cutting corners is free
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
