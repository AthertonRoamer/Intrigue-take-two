class_name Investments

##What a lord pays for so his people earn more later: roads, better land, and lessons. He pays at the end of each season, out of what his coffers hold beyond
##the next wages, and every coin goes to his own people.


##Somebody who would teach, and somebody of the same town and trade who would learn from them.
class Lesson:
	var teacher : Agent
	var apprentice : Agent


##Makes the investments of every lord, roads first, as far as his coins go.
static func pay(world : World) -> void:
	for lord in world.lords:
		Roads.build(lord, world)
		for job in Places.JOBS:
			_improve_land(lord, job, world)
		for job in Jobs.CIVIL:
			_teach(lord, job, world)


##Coins it costs to improve a field or mine: so many for everybody who fits there.
static func improvement_cost(job : int, settings : GameSettings) -> float:
	return settings.improvement_cost * Jobs.most_workers(job, settings)


##The fields or mines in a lord's land that can become high quality: ordinary ones somebody works. The fullest come first, and then those nearest to his
##city.
static func improvable(lord : Lord, job : int, world : World) -> Array[int]:
	var found : Array[int] = []
	for point in world.points.size():
		var land : Land = world.points[point]
		if land.kind == Jobs.LAND[job].back() and land.workers > 0 and world.region_lord[point / World.POINTS_PER_REGION] == lord.id:
			found.append(point)
	var city : Vector2i = world.cell_of(world.towns[lord.city].region)
	var distance : Dictionary = {} #point -> regions, squared
	for point in found:
		distance[point] = city.distance_squared_to(world.cell_of(point / World.POINTS_PER_REGION))
	found.sort_custom(func(a : int, b : int) -> bool:
		if world.points[a].workers != world.points[b].workers:
			return world.points[a].workers > world.points[b].workers
		return distance[a] < distance[b] if distance[a] != distance[b] else a < b)
	return found


##Those who work the land do it, and share the pay.
static func _improve_land(lord : Lord, job : int, world : World) -> void:
	if lord.improvements[job] == 0:
		return
	var cost : float = improvement_cost(job, world.settings)
	var pay : Dictionary = {} #point -> coins for each of its workers
	for point in improvable(lord, job, world).slice(0, mini(lord.improvements[job], _affordable(lord, cost))):
		pay[point] = cost / world.points[point].workers
		world.points[point].kind = Jobs.LAND[job][0]
		lord.improved[job] += 1
		spend(cost, lord)
	for agent in world.agents:
		agent.coins += pay.get(agent.workplace, 0.0)


##The lessons there is use for in a trade, those who know least first. In each town the best teaches whoever knows least, the second best the next, and
##so on, until the difference gets too small.
static func lessons(lord : Lord, job : int, world : World) -> Array[Lesson]:
	var found : Array[Lesson] = []
	for town in world.towns:
		if world.lord_of(town) != lord:
			continue
		var by_skill : Array[Agent] = world.residents(town).filter(func(agent : Agent) -> bool: return agent.job == job)
		by_skill.sort_custom(func(a : Agent, b : Agent) -> bool: return a.skill[job] > b.skill[job] if a.skill[job] != b.skill[job] else a.id < b.id)
		var best : int = 0
		for i in range(by_skill.size() - 1, -1, -1):
			if i <= best or by_skill[best].skill[job] - by_skill[i].skill[job] < world.settings.smallest_lesson:
				break
			if not Work.has_work(by_skill[i], world):
				continue
			var lesson : Lesson = Lesson.new()
			lesson.teacher = by_skill[best]
			lesson.apprentice = by_skill[i]
			found.append(lesson)
			best += 1
	found.sort_custom(func(a : Lesson, b : Lesson) -> bool:
		var of_a : float = a.apprentice.skill[job]
		var of_b : float = b.apprentice.skill[job]
		return of_a < of_b if of_a != of_b else a.apprentice.id < b.apprentice.id)
	return found


static func _teach(lord : Lord, job : int, world : World) -> void:
	if lord.apprenticeships[job] == 0:
		return
	var fee : float = world.settings.lesson_cost
	for lesson in lessons(lord, job, world).slice(0, mini(lord.apprenticeships[job], _affordable(lord, fee))):
		lesson.apprentice.skill[job] = _taught(lesson.apprentice.skill[job], lesson.teacher.skill[job], world.settings)
		lesson.teacher.coins += fee
		lord.taught[job] += 1
		spend(fee, lord)


static func _taught(skill : float, of_teacher : float, settings : GameSettings) -> float:
	return skill + (of_teacher - skill) * settings.lesson_gain


##How many of something the lord can pay for and still have the next wages.
static func _affordable(lord : Lord, cost : float) -> int:
	return maxi(floori((lord.coffers - lord.wages_due()) / cost + Market.DUST), 0)


static func can_pay(lord : Lord, coins : float) -> bool:
	return _affordable(lord, coins) >= 1


static func spend(coins : float, lord : Lord) -> void:
	lord.coffers -= coins
	lord.invested += coins


##Notes which apprenticeships are open, and how good the best in each trade are, before everybody chooses their work.
static func count_places(world : World) -> void:
	for lord in world.lords:
		lord.open_apprenticeships = lord.apprenticeships.duplicate()
	for town in world.towns:
		var lord : Lord = world.lord_of(town)
		for job in Jobs.CIVIL:
			town.best_skill[job] = 0.0
			if lord.apprenticeships[job] > 0:
				for agent in world.residents(town):
					if agent.job == job:
						town.best_skill[job] = maxf(town.best_skill[job], agent.skill[job])


##The skill people go by when they consider a job. Newcomers count on a lesson while an apprenticeship is open and somebody in town can teach them.
static func expected_skill(agent : Agent, job : int, world : World) -> float:
	var town : Town = world.towns[agent.town]
	var skill : float = agent.skill[job]
	if agent.job == job or town.best_skill[job] - skill < world.settings.smallest_lesson or world.lord_of(town).open_apprenticeships[job] <= 0:
		return skill
	return _taught(skill, town.best_skill[job], world.settings)
