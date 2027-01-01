class_name Roads

##Roads across regions, from one side to the one opposite. Soldiers march straight through a region with one, and carts wear less on it. Whoever comes
##along can use them.

enum {NONE, LEFT_RIGHT, UP_DOWN, BOTH} #what a region has. Both make a crossroads, where people can turn

const WAYS : Array[int] = [LEFT_RIGHT, UP_DOWN]
const NAMES : Dictionary = {LEFT_RIGHT: "left-right", UP_DOWN: "up-down"}
const STEPS : Array[Vector2i] = [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]


##The roads a step goes along.
static func way_of(step : Vector2i) -> int:
	return LEFT_RIGHT if step.y == 0 else UP_DOWN


##The regions soldiers cross in one season to get from one to another, that one included, or none if it is too far. They get to the next one anyway, and
##through any region with roads the way they come in and the way they leave. Nobody passes a blocked one.
##On a horse they start again where they are after that, as often as legs says. roads: by region. blocked: regions, as a set.
static func march_way(from : int, to : int, size : Vector2i, roads : Array, blocked : Dictionary, settings : GameSettings, legs : int = 1) -> Array[int]:
	var ways : Array = [[from]]
	while legs > 0 and not ways.is_empty():
		var reached : Array = _ways_in_a_leg(ways, size, roads, blocked, settings)
		for way : Array in reached:
			if way[-1] == to:
				var found : Array[int] = []
				found.assign(way.slice(1))
				return found
		ways = reached.filter(func(way : Array) -> bool: return not blocked.has(way[-1]))
		legs -= 1
	return []


##All the ways that go on from these, the shortest first.
static func _ways_in_a_leg(starts : Array, size : Vector2i, roads : Array, blocked : Dictionary, settings : GameSettings) -> Array:
	var reached : Array = []
	var seen : Dictionary = {} #Vector2i(region, the road people came in by)
	var ways : Array = starts.map(func(way : Array) -> Array: return [way, NONE]) #with the road they came in by
	for length in settings.road_march:
		var longer : Array = []
		for entry : Array in ways:
			var way : Array = entry[0]
			var region : int = way[-1]
			for step in STEPS:
				var cell : Vector2i = _cell(region, size) + step
				if not Rect2i(Vector2i.ZERO, size).has_point(cell):
					continue
				var leaves_by : int = way_of(step)
				var needed : int = NONE if length == 0 else entry[1] | leaves_by
				var next : int = cell.y * size.x + cell.x
				if roads[region] & needed != needed or way.has(next) or seen.has(Vector2i(next, leaves_by)):
					continue
				seen[Vector2i(next, leaves_by)] = true
				reached.append(way + [next])
				if not blocked.has(next):
					longer.append([way + [next], leaves_by])
		ways = longer
	return reached


static func _cell(region : int, size : Vector2i) -> Vector2i:
	return Vector2i(region % size.x, region / size.x)


##What getting from a region to every other one wears a cart, in regions without a road. Carts go straight or diagonally, and take the way that wears them
##least.
static func wear_from(start : int, world : World) -> PackedFloat64Array:
	var wear : PackedFloat64Array = PackedFloat64Array()
	wear.resize(world.region_lord.size())
	wear.fill(INF)
	wear[start] = 0.0
	var waiting : Array[int] = [start]
	while not waiting.is_empty():
		var region : int = waiting.pop_front()
		var cell : Vector2i = world.cell_of(region)
		for y in range(maxi(cell.y - 1, 0), mini(cell.y + 2, world.size.y)):
			for x in range(maxi(cell.x - 1, 0), mini(cell.x + 2, world.size.x)):
				var next : int = world.region_at(Vector2i(x, y))
				var total : float = wear[region] + _step_wear(region, next, Vector2i(x, y) - cell, world)
				if total < wear[next] - Market.DUST:
					wear[next] = total
					waiting.append(next)
	return wear


##Half of a step is in the region it starts in, and half in the next.
static func _step_wear(from : int, to : int, step : Vector2i, world : World) -> float:
	if step.x != 0 and step.y != 0:
		return sqrt(2.0)
	var way : int = way_of(step)
	return ((world.settings.road_wear if world.roads[from] & way else 1.0) + (world.settings.road_wear if world.roads[to] & way else 1.0)) / 2.0


##plan: region, way.
static func can_build(plan : Vector2i, lord : Lord, world : World) -> bool:
	return plan.x >= 0 and plan.x < world.roads.size() and world.region_lord[plan.x] == lord.id and world.roads[plan.x] & plan.y == 0


static func add(plan : Vector2i, world : World) -> void:
	world.roads[plan.x] |= plan.y
	world.road_work.erase(plan)
	world.forget_wear()
