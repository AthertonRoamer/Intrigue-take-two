class_name Teachers

##People who are good at a trade and live from teaching it, or from pushing it further for a lord. They are hired for a season when it ends. Those who do
##research get better than practice alone can make anybody, and lessons pass that on.

const TRADES : Array[int] = [Jobs.FARMER, Jobs.MINER, Jobs.MERCHANT, Jobs.SMITH, Jobs.SOLDIER] #what can be taught
const SUBJECTS : Array[String] = ["farming", "mining", "trading", "smithing", "soldiering"] #what the trades are called
const LEVELS : Array[float] = [0.9, 1.0, 1.2, 1.5, 2.0] #skills of teachers that demand is worked out for
const FEE_STEP : float = 1.1 #how much a fee changes in a season


##Somebody who could learn.
class Student:
	var agent : Agent
	var lord : Lord = null #who pays for it, or nobody: then they do
	var most : float #coins there are for it
	var worth : float = 0.0 #coins a season that one more point of skill brings them


##Those who would go to a teacher in one town, and what each of them pays.
class Lesson:
	var town : Town
	var students : Array[Student] = []
	var price : float = 0.0

	func coins() -> float:
		return price * students.size()


##The best teachers choose first, each what pays best: a class in a town they can get to, or research for a lord.
static func work(world : World) -> void:
	var research : Dictionary = {} #lord -> by trade: researchers he can still pay
	var students : Array = _students(research, world) #by town, then by trade
	var teachers : Array[Agent] = world.agents.filter(func(agent : Agent) -> bool: return agent.job == Jobs.TEACHER)
	teachers.sort_custom(func(a : Agent, b : Agent) -> bool:
		return a.skill[a.teaches] > b.skill[b.teaches] if a.skill[a.teaches] != b.skill[b.teaches] else a.id < b.id)
	for teacher in teachers:
		var lesson : Lesson = _best_lesson(teacher, students, world)
		var patron : Lord = _best_patron(teacher, research, world)
		teacher.taught_in = Agent.NOWHERE
		teacher.is_hired = patron != null or lesson != null
		if patron != null and (lesson == null or patron.hire_limit >= lesson.coins() - Market.DUST):
			research[patron][teacher.teaches] -= 1
			patron.researched[teacher.teaches] += 1
			_pay(teacher, patron.hire_limit, patron, null)
			teacher.skill[teacher.teaches] += progress(teacher.skill[teacher.teaches], world.settings)
		elif lesson != null:
			teacher.taught_in = lesson.town.id
			for student in lesson.students:
				_pay(teacher, lesson.price, student.lord, student.agent)
				student.agent.skill[teacher.teaches] = taught(student.agent.skill[teacher.teaches], teacher.skill[teacher.teaches], world.settings)
				students[lesson.town.id][teacher.teaches].erase(student)
				if student.lord != null:
					student.lord.taught[teacher.teaches] += 1
			lesson.town.lesson_fee[teacher.teaches] = lesson.price
	for town in world.towns:
		for trade in TRADES:
			_set_fee(town, trade, students[town.id][trade], world)
	for lord in world.lords:
		for trade in TRADES:
			lord.teachers_missing += research[lord][trade]
	_count_wanted(world)


##Everybody who works in a trade, by town and by trade. A lord pays for the ones who know least, as many as he wants and has the coins for.
static func _students(research : Dictionary, world : World) -> Array:
	var found : Array = world.towns.map(func(_town : Town) -> Array: return TRADES.map(func(_trade : int) -> Array: return []))
	var of_lord : Dictionary = {} #lord -> by trade: his people
	for lord in world.lords:
		of_lord[lord] = TRADES.map(func(_trade : int) -> Array: return [])
	for agent in world.agents:
		if agent.job in TRADES and Work.has_work(agent, world):
			var student : Student = Student.new()
			student.agent = agent
			student.worth = _worth_of_skill(agent, world)
			student.most = maxf(agent.coins - world.settings.reserve_meals * Trade.meal_money(agent, world.towns[agent.town], world.settings), 0.0)
			found[agent.town][agent.job].append(student)
			of_lord[world.lord_of(world.towns[agent.town])][agent.job].append(student)
	for lord in world.lords:
		research[lord] = _sponsor(lord, of_lord[lord], world)
	return found


##Notes which of his people a lord pays for. Returns how many researchers he can pay with the rest of his coins, by trade.
static func _sponsor(lord : Lord, people : Array, world : World) -> Array:
	var coins : float = maxf(lord.coffers - lord.wages_due(), 0.0)
	var offer : float = seat_price(lord.hire_limit, world.settings)
	for trade in TRADES:
		var best : float = best_skill(trade, lord, world)
		var wanted : Array = people[trade].filter(func(student : Student) -> bool: return best - student.agent.skill[trade] >= world.settings.smallest_lesson)
		wanted.sort_custom(func(a : Student, b : Student) -> bool:
			return a.agent.skill[trade] < b.agent.skill[trade] if a.agent.skill[trade] != b.agent.skill[trade] else a.agent.id < b.agent.id)
		for student : Student in wanted.slice(0, lord.apprenticeships[trade]):
			if offer <= 0.0 or coins < offer:
				break
			coins -= offer
			student.lord = lord
			student.most = offer
	return TRADES.map(func(trade : int) -> int:
		var count : int = mini(lord.research[trade], floori(coins / lord.hire_limit)) if lord.hire_limit > 0.0 else 0
		coins -= count * lord.hire_limit
		return count)


##What a lord offers for one of his people, so a full class earns a teacher as much as he pays at most.
static func seat_price(hire_limit : float, settings : GameSettings) -> float:
	return hire_limit / settings.class_size


##The skill of the best teacher of a trade who may come to a lord's land, or 0.
static func best_skill(trade : int, lord : Lord, world : World) -> float:
	var best : float = 0.0
	for agent in world.agents:
		if agent.job == Jobs.TEACHER and agent.teaches == trade and not world.is_trade_banned(world.lord_of(world.towns[agent.town]).id, lord.id):
			best = maxf(best, agent.skill[trade])
	return best


##Coins that a point of skill, from none to mastery, brings somebody in a season. Soldiers get the same wage without.
static func _worth_of_skill(agent : Agent, world : World) -> float:
	var earned : float = maxf(agent.income, 0.0)
	if agent.job in Builders.JOBS:
		earned = Work.output(agent, world) * world.towns[agent.town].usual_price[Jobs.GOOD[agent.job]] * (2 if agent.second_field != Agent.NOWHERE else 1)
	elif agent.job == Jobs.SOLDIER:
		earned = 0.0
	return earned * (1.0 - world.settings.untrained_output) / lerpf(world.settings.untrained_output, 1.0, agent.skill[agent.job])


##Coins somebody would pay to learn from a teacher with this much skill: what it earns them in the seasons people look ahead, as far as they have it.
static func _offer(student : Student, of_teacher : float, settings : GameSettings) -> float:
	var skill : float = student.agent.skill[student.agent.job]
	if of_teacher - skill < settings.smallest_lesson:
		return 0.0
	if student.lord != null:
		return student.most
	return minf(student.worth * (_skill_ahead(taught(skill, of_teacher, settings), settings) - _skill_ahead(skill, settings)), student.most)


##The skill of the coming seasons added up. Practice would have brought part of what a lesson teaches anyway, but nothing beyond mastery.
static func _skill_ahead(skill : float, settings : GameSettings) -> float:
	var seasons : int = settings.planning_seasons
	if skill >= 1.0:
		return skill * seasons
	return seasons - (1.0 - skill) * (1.0 - pow(1.0 - settings.skill_gain, seasons)) / settings.skill_gain


static func taught(skill : float, of_teacher : float, settings : GameSettings) -> float:
	return skill + (of_teacher - skill) * settings.lesson_gain


##Skill that a season of research adds. It gets harder the further beyond mastery.
static func progress(skill : float, settings : GameSettings) -> float:
	return settings.research_gain / pow(maxf(skill, 1.0), settings.research_difficulty)


##The class that pays most. It has room for fewer the longer the way there takes. Those who offer most get in, and all pay the same: the usual fee, or
##what the first one without a seat offers.
static func _best_lesson(teacher : Agent, students : Array, world : World) -> Lesson:
	var best : Lesson = null
	var home : Town = world.towns[teacher.town]
	var least : float = home.price[Goods.GRAIN] * world.settings.meal #nobody works for less than a meal
	for town in world.towns:
		if world.is_trade_banned(world.lord_of(home).id, world.lord_of(town).id):
			continue
		var seats : int = floori(world.settings.class_size * Builders.share_left(home, town.region, world) + Market.DUST)
		var fee : float = town.lesson_fee[teacher.teaches]
		var offers : Dictionary = {}
		for student : Student in students[town.id][teacher.teaches]:
			var offer : float = _offer(student, teacher.skill[teacher.teaches], world.settings)
			if offer >= fee:
				offers[student] = offer
		var order : Array = offers.keys()
		order.sort_custom(func(a : Student, b : Student) -> bool: return offers[a] > offers[b] if offers[a] != offers[b] else a.agent.id < b.agent.id)
		if seats == 0 or order.is_empty():
			continue
		var lesson : Lesson = Lesson.new()
		lesson.town = town
		lesson.students.assign(order.slice(0, seats))
		lesson.price = offers[order[seats]] if order.size() > seats else fee
		if lesson.coins() >= least and (best == null or lesson.coins() > best.coins()):
			best = lesson
	return best


##The lord who pays most for research in what somebody teaches.
static func _best_patron(teacher : Agent, research : Dictionary, world : World) -> Lord:
	var best : Lord = null
	for lord in world.lords:
		if research[lord][teacher.teaches] > 0 and not world.is_trade_banned(world.lord_of(world.towns[teacher.town]).id, lord.id) and (best == null or lord.hire_limit > best.hire_limit):
			best = lord
	return best


static func _pay(teacher : Agent, coins : float, lord : Lord, student : Agent) -> void:
	if lord != null:
		lord.invest(coins)
	else:
		student.coins -= coins
	teacher.coins += coins
	teacher.income += coins


##It rises while somebody without a teacher would pay more, and falls while nobody would.
static func _set_fee(town : Town, trade : int, left : Array, world : World) -> void:
	var fee : float = town.lesson_fee[trade]
	var refused : float = 0.0
	for student : Student in left:
		refused = maxf(refused, _offer(student, 1.0, world.settings))
		if student.lord != null:
			student.lord.lessons_missing += 1
	var lowest : float = town.price[Goods.GRAIN] * world.settings.meal / world.settings.class_size
	town.lesson_fee[trade] = minf(fee * FEE_STEP, refused) if refused > fee else maxf(fee / FEE_STEP, lowest)


##Works out what each town would pay teachers of each trade next season, by how good they are, so people can decide whether to become one.
static func _count_wanted(world : World) -> void:
	world.research_offered = TRADES.map(func(_trade : int) -> Dictionary: return {})
	var research : Dictionary = {}
	var students : Array = _students(research, world)
	for town in world.towns:
		for trade in TRADES:
			var fee : float = town.lesson_fee[trade]
			town.lessons_wanted[trade] = LEVELS.map(func(level : float) -> float:
				return students[town.id][trade].reduce(func(sum : float, student : Student) -> float: return sum + fee if _offer(student, level, world.settings) >= fee else sum, 0.0))
	for lord in world.lords:
		for trade in TRADES:
			world.research_offered[trade][lord.id] = research[lord][trade] * lord.hire_limit


##Before everybody chooses their work: who teaches each trade, and how good the best are where a lord pays for lessons.
static func count(world : World) -> void:
	world.teachers = TRADES.map(func(_trade : int) -> Array: return [])
	for agent in world.agents:
		if agent.job == Jobs.TEACHER:
			world.teachers[agent.teaches].append(agent.skill[agent.teaches])
	for lord in world.lords:
		lord.open_apprenticeships = lord.apprenticeships.duplicate()
		for trade in TRADES:
			lord.best_teacher[trade] = best_skill(trade, lord, world) if lord.apprenticeships[trade] > 0 else 0.0


##The skill people go by when they consider a job. Newcomers count on a lesson while their lord has an apprenticeship open and somebody can teach them.
static func expected_skill(agent : Agent, job : int, world : World) -> float:
	var lord : Lord = world.lord_of(world.towns[agent.town])
	var skill : float = agent.skill[job]
	if agent.job == job or lord.best_teacher[job] - skill < world.settings.smallest_lesson or lord.open_apprenticeships[job] <= 0:
		return skill
	return taught(skill, lord.best_teacher[job], world.settings)


##Coins teaching should bring in over the coming seasons, in the trade that pays them best.
static func prospects(agent : Agent, world : World) -> float:
	return maxf(_season_pay(agent, best_trade(agent, world), world), 0.0) * world.settings.planning_seasons


##What somebody would teach, or Jobs.NONE if they aren't good enough at anything.
static func best_trade(agent : Agent, world : World) -> int:
	var best : int = Jobs.NONE
	var best_pay : float = -1.0
	for trade in TRADES:
		var pay : float = _season_pay(agent, trade, world)
		if pay > best_pay:
			best = trade
			best_pay = pay
	return best


##Those who are better choose first, so what is left after them counts, and nobody can do more than a full class.
static func _season_pay(agent : Agent, trade : int, world : World) -> float:
	if trade == Jobs.NONE or agent.skill[trade] < world.settings.teacher_skill:
		return -1.0
	var level : int = 0
	while level + 1 < LEVELS.size() and agent.skill[trade] >= LEVELS[level + 1]:
		level += 1
	var home : Town = world.towns[agent.town]
	var wanted : float = 0.0
	var most : float = 0.0
	for town in world.towns:
		if not world.is_trade_banned(world.lord_of(home).id, world.lord_of(town).id):
			var share : float = Builders.share_left(home, town.region, world)
			wanted += town.lessons_wanted[trade][level]
			most = maxf(most, minf(town.lesson_fee[trade] * world.settings.class_size, town.lessons_wanted[trade][level]) * share)
	for lord_id : int in world.research_offered[trade]:
		if world.research_offered[trade][lord_id] > 0.0 and not world.is_trade_banned(world.lord_of(home).id, lord_id):
			wanted += world.research_offered[trade][lord_id]
			most = maxf(most, world.lords[lord_id].hire_limit)
	var better : int = world.teachers[trade].reduce(func(count_so_far : int, skill : float) -> int: return count_so_far + int(skill >= agent.skill[trade]), 0)
	if agent.job == Jobs.TEACHER and agent.teaches == trade:
		better -= 1
	return clampf(wanted - better * most, 0.0, most)
