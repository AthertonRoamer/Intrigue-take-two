class_name Places

##Where people can find land to work around each town. It remembers what every location point is good for, so finding one takes no search through all
##of them. update has to be called whenever the workers of a point change.

enum {USELESS, RICH, MID, PLAIN, PASTURE_STARTED, PASTURE, CONVERTIBLE, FOREST_STARTED, FOREST} #what somebody with such a job can do with a point, best first

const JOBS : Array[int] = [Jobs.FARMER, Jobs.MINER, Jobs.BREEDER] #those that need land

var _world : World
var _reach : Array[Array] = [] #by town: the points its people can work, nearest first
var _uses : Dictionary = {} #by job, then by town: what each of those points is good for
var _near : Array[Array] = [] #by region: [town, where its points start in the lists above] for each town that reaches it


func _init(world : World) -> void:
	_world = world
	for job in JOBS:
		_uses[job] = []
	for region in world.region_lord.size():
		_near.append([])
	for town in world.towns:
		var reach : Array[int] = world.points_in_reach(town)
		_reach.append(reach)
		for start in range(0, reach.size(), World.POINTS_PER_REGION):
			_near[reach[start] / World.POINTS_PER_REGION].append([town.id, start])
		for job in JOBS:
			var uses : PackedByteArray = PackedByteArray()
			uses.resize(reach.size())
			_uses[job].append(uses)
	for point in world.points.size():
		update(point)


func update(point : int) -> void:
	if point == Agent.NOWHERE:
		return
	for job in JOBS:
		var use : int = _use_of(_world.points[point], job)
		for near : Array in _near[point / World.POINTS_PER_REGION]:
			_uses[job][near[0]][near[1] + point % World.POINTS_PER_REGION] = use


func _use_of(land : Land, job : int) -> int:
	if land.is_protected and job != Jobs.BREEDER or land.workers >= Jobs.most_workers(job, _world.settings):
		return USELESS
	var best_kind : int = Jobs.LAND[job].find(land.kind)
	if best_kind >= 0:
		return PLAIN if land.kind == Jobs.LAND[job].back() else RICH + best_kind
	var into : int = Jobs.LAND[job].back()
	if not land.can_become(into):
		return USELESS
	if not land.kind in Land.CLEARABLE:
		return CONVERTIBLE
	return (PASTURE if land.kind == Land.PASTURE else FOREST) - int(land.is_started(into))


##The best field or mine with room for another worker, the nearest if there are several, or Agent.NOWHERE.
func free_point(town : int, job : int) -> int:
	return _first(town, job, RICH, PLAIN)


##Land to turn into a field or mine: pasture, then mines or fields nobody works, then forest, and first what somebody has started on.
func point_to_make(town : int, job : int) -> int:
	return _first(town, job, PASTURE_STARTED, FOREST)


##Somewhere a farmer with a horse can work besides their own field: a free place on one, or land that is quickly made into one.
func free_place_to_farm(town : int) -> int:
	return _first(town, Jobs.FARMER, RICH, CONVERTIBLE)


func _first(town : int, job : int, best_use : int, worst_use : int) -> int:
	for use in range(best_use, worst_use + 1):
		var found : int = _uses[job][town].find(use)
		if found >= 0:
			return _reach[town][found]
	return Agent.NOWHERE
