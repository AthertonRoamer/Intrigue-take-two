class_name Loans

##Lending the lord's coins to people who can't afford their equipment. The lord decides how much there is to lend, and the interest follows from how
##many want it: it rises until only as many are left as the coins are enough for, and falls when there are more coins than anybody wants. Every loan keeps the interest it was given at. Loans are given in the
##lord's city, so people from elsewhere walk there first.


##Gives out the loans of this season, before anything else happens, so the requests a lord saw when he planned still hold.
static func lend(world : World) -> void:
	for lord in world.lords:
		var asked : Array[Dictionary] = requests(world, lord)
		var terms : Dictionary = terms_for(asked, clampf(lord.coffers - lord.wages_due(), 0.0, lord.loan_fund))
		lord.loans_asked = asked.size()
		lord.loans_given = terms.count
		lord.loan_rate = terms.rate
		for i : int in terms.count:
			_give(world.agent_with(asked[i].person), asked[i].amount, terms.rate, lord, world)


##Those of a lord's people who want a loan and will be in his city this season: {person, amount, top_rate}, who would pay the highest interest first.
static func requests(world : World, lord : Lord) -> Array[Dictionary]:
	return _everybody_wanting(world, lord).filter(func(request : Dictionary) -> bool: return world.agent_with(request.person).destination == lord.city)


##How many want a loan, but won't be in the lord's city this season.
static func count_elsewhere(world : World, lord : Lord) -> int:
	return _everybody_wanting(world, lord).filter(func(request : Dictionary) -> bool: return world.agent_with(request.person).destination != lord.city).size()


##Sends people to their lord's city if they would get a loan there, going by what he lends now.
static func plan_visits(world : World) -> void:
	for lord in world.lords:
		if lord.loan_fund <= 0.0:
			continue
		var wanting : Array[Dictionary] = _everybody_wanting(world, lord)
		for i : int in terms_for(wanting, clampf(lord.coffers - lord.wages_due(), 0.0, lord.loan_fund)).count:
			var agent : Agent = world.agent_with(wanting[i].person)
			if not agent.is_travelling():
				agent.destination = lord.city


static func _everybody_wanting(world : World, lord : Lord) -> Array[Dictionary]:
	var found : Array[Dictionary] = []
	if not world.settings.loans_on:
		return found
	var routes : Routes = Routes.new(world) if Jobs.MERCHANT in world.settings.loan_jobs else null #(only they need it)
	for agent in world.agents:
		if agent.tool_life[agent.job] == 0 and agent.loan == null and agent.job in world.settings.loan_jobs and world.lord_of(world.towns[agent.town]) == lord and world.season >= agent.no_loan_before:
			var request : Dictionary = _request(agent, lord, routes, world)
			if not request.is_empty():
				found.append(request)
	found.sort_custom(func(a : Dictionary, b : Dictionary) -> bool: return a.top_rate > b.top_rate if a.top_rate != b.top_rate else a.person < b.person)
	return found


##What becomes of these requests if this many coins are there to lend: {rate, count, coins}. The first count of them get their loan. The interest is
##what the first one turned away would have paid at most. If there is just enough for everybody, it is what the last one pays at most, and the more is
##left over, the less: half of that for twice the coins they want.
static func terms_for(asked : Array, fund : float) -> Dictionary:
	var coins : float = 0.0
	for i in asked.size():
		if coins + asked[i].amount > fund + Market.DUST:
			return {"rate": asked[i].top_rate, "count": i, "coins": coins}
		coins += asked[i].amount
	var rate : float = 0.0 if asked.is_empty() else asked[-1].top_rate * minf(coins / fund, 1.0)
	return {"rate": rate, "count": asked.size(), "coins": coins}


##Takes this season's payments, and gives up on people who keep missing them.
static func collect(world : World) -> void:
	for loan in world.loans:
		match loan.state:
			Loan.LOOKING:
				_check_purchase(loan, world)
			Loan.PAYING:
				_take_payment(loan, world)
	world.loans = world.loans.filter(func(loan : Loan) -> bool: return loan.is_running() or world.season - loan.ended < world.settings.loan_memory)


##What somebody needs to borrow, or nothing if there is no equipment to be had, they have the coins, or it wouldn't earn the loan back.
static func _request(agent : Agent, lord : Lord, routes : Routes, world : World) -> Dictionary:
	var settings : GameSettings = world.settings
	var city : Town = world.towns[lord.city]
	var is_coming : bool = agent.destination == city.id
	if not Work.needs_tool(agent, world) or not is_coming and not agent.cargo.is_empty():
		return {}
	var cost : float = Trade.cost_of_new(agent, city, world)
	var share : float = 1.0 #of the life of new equipment
	if Equipment.is_for_sale(agent.job, lord) and lord.equipment_price[agent.job] < cost: #the lord's own is the better deal
		cost = Equipment.cost(agent.job, lord.equipment[agent.job][0], lord, settings)
		share = Equipment.share_left(agent.job, lord.equipment[agent.job][0], settings)
	var cargo : float = 0.0
	var gain : float = 0.0
	if agent.job == Jobs.MERCHANT: #a cart is no use without cargo, so the loan pays for the first one too
		cargo = routes.cargo_cost(world.towns[agent.town], Merchants.load_size(agent.skill[Jobs.MERCHANT], settings))
		gain = share * Merchants.best_cart_gain(agent, routes, world) - Merchants.cart_gain(agent, routes, world) #only what they couldn't earn without it
	else:
		gain = share * Trade.equipment_gain(agent, routes, world)
	var own : float = Trade.equipment_money(agent, city, settings)
	if cost == INF or own >= cost + cargo:
		return {}
	if not is_coming:
		gain -= Work.trip_cost(agent, world)
	gain *= 1.0 - lord.last_tax_rate * agent.willingness(settings.unhappy_pay)
	if agent.job == Jobs.MERCHANT: #he has to buy all his food as well, before he can pay anything back
		gain -= settings.meal * city.price[Goods.GRAIN] * settings.loan_seasons
	var amount : float = maxf(cost * settings.loan_margin + cargo - own, settings.smallest_loan)
	var top_rate : float = _top_rate(amount, gain + minf(cargo, amount), settings) #(what they paid for cargo comes back when they sell it)
	return {} if top_rate < 0.0 else {"person": agent.id, "amount": amount, "top_rate": top_rate}


##The highest interest at which the payments are no more than what the loan brings in, or -1 if it can't even earn back the loan itself.
static func _top_rate(amount : float, gain : float, settings : GameSettings) -> float:
	if gain < amount:
		return -1.0
	var lowest : float = 0.0
	var highest : float = settings.top_loan_rate
	if _payment(amount, highest, settings) * settings.loan_seasons <= gain:
		return highest
	for step in 20: #closes in on it by halves
		var middle : float = (lowest + highest) / 2.0
		if _payment(amount, middle, settings) * settings.loan_seasons <= gain:
			lowest = middle
		else:
			highest = middle
	return lowest


##The same amount every season, so that nothing is left after the last one.
static func _payment(amount : float, rate : float, settings : GameSettings) -> float:
	return amount / settings.loan_seasons if rate <= 0.0 else amount * rate / (1.0 - pow(1.0 + rate, -settings.loan_seasons))


static func _give(agent : Agent, amount : float, rate : float, lord : Lord, world : World) -> void:
	var loan : Loan = Loan.new()
	loan.lord = lord.id
	loan.borrower = agent.id
	loan.job = agent.job
	loan.season = world.season
	loan.rate = rate
	loan.amount = amount
	loan.unspent = amount
	loan.principal = amount
	agent.loan = loan
	world.loans.append(loan)
	lord.coffers = maxf(lord.coffers - amount, 0.0)
	lord.loan_income -= amount
	lord.lent_in_all += amount


##Once somebody has what they borrowed for, or has looked for it too long, what is left of the loan goes back and the payments begin, a season later.
static func _check_purchase(loan : Loan, world : World) -> void:
	var agent : Agent = world.agent_with(loan.borrower)
	var has_all : bool = agent.tool_life[agent.job] > 0 and (agent.job != Jobs.MERCHANT or not agent.cargo.is_empty())
	if not has_all and world.season - loan.season < world.settings.loan_patience:
		return
	var lord : Lord = world.lords[loan.lord]
	lord.coffers += loan.unspent
	lord.loan_income += loan.unspent
	lord.lent_in_all -= loan.unspent
	loan.amount -= loan.unspent
	loan.principal -= loan.unspent
	loan.unspent = 0.0
	loan.payment = _payment(loan.principal, loan.rate, world.settings)
	loan.state = Loan.PAYING
	if loan.principal <= Market.DUST:
		_end(loan, Loan.UNUSED, world)


static func _take_payment(loan : Loan, world : World) -> void:
	var agent : Agent = world.agent_with(loan.borrower)
	var lord : Lord = world.lords[loan.lord]
	loan.interest += loan.owed() * loan.rate
	var due : float = minf(loan.payment + loan.arrears, loan.owed())
	var paid : float = minf(due, agent.coins)
	var paid_interest : float = minf(paid, loan.interest)
	agent.coins -= paid
	loan.paid += paid
	loan.interest -= paid_interest
	loan.principal = maxf(loan.principal - (paid - paid_interest), 0.0)
	loan.arrears = due - paid
	loan.missed = loan.missed + 1 if loan.arrears > Market.DUST else 0
	lord.coffers += paid
	lord.loan_income += paid
	lord.interest_in_all += paid_interest
	lord.repaid_in_all += paid - paid_interest
	if loan.owed() <= Market.DUST:
		_end(loan, Loan.PAID, world)
	elif loan.missed >= world.settings.loan_patience:
		_seize_tool(loan, agent, lord)
		lord.loans_defaulted += 1
		lord.defaults_in_all += 1
		lord.lost_in_all += loan.principal
		agent.no_loan_before = world.season + world.settings.loan_ban
		_end(loan, Loan.DEFAULTED, world)


##What the loan bought goes to the lord, if it isn't worn out.
static func _seize_tool(loan : Loan, agent : Agent, lord : Lord) -> void:
	if loan.has_tool and agent.tool_life[loan.job] > 0:
		Equipment.add(loan.job, agent.tool_life[loan.job], lord)
		agent.tool_life[loan.job] = 0
		lord.seized_in_all += 1


static func _end(loan : Loan, state : int, world : World) -> void:
	loan.state = state
	loan.ended = world.season
	world.agent_with(loan.borrower).loan = null
