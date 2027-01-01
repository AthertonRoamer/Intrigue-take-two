class_name Investments

##Lessons a lord pays for so his people earn more later, and what goes for all he pays for, see also Builders. He pays at the end of each season, out of what his coffers hold beyond
##the next wages.


##Somebody who would teach, and somebody of the same town and trade who would learn from them.
class Lesson:
	var teacher : Agent
	var apprentice : Agent


##Pays for the lessons every lord wants, as far as his coins go.
static func pay(world : World) -> void:
	for lord in world.lords:
		for job in Jobs.CIVIL:
			_teach(lord, job, world)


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
