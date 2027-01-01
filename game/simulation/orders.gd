class_name Orders

##The messages a lord acts with. A new action needs a function that makes its message, a check and an effect.
##Messages come from other machines, so nothing about them is taken for granted.

const SET_TAX : String = "set_tax"
const SET_LAND_TAX : String = "set_land_tax"
const SET_TARIFF : String = "set_tariff"
const SET_BAN : String = "set_ban"
const SET_TRADE : String = "set_trade"
const MOST_POINTS : int = 10000 #in one order
const MOST_ROADS : int = 1000 #one lord can have planned
const BUILD_ROAD : String = "build_road"
const SET_HIRE_LIMIT : String = "set_hire_limit"
const PROTECT : String = "protect"
const SET_IMPROVEMENTS : String = "set_improvements"
const SET_RESEARCH : String = "set_research"
const SET_APPRENTICESHIPS : String = "set_apprenticeships"
const SET_LOANS : String = "set_loans"
const SET_EQUIPMENT_PRICE : String = "set_equipment_price"
const SET_ARMY : String = "set_army"
const SET_WAGE : String = "set_wage"
const SEND_HOME : String = "send_home"
const MARCH : String = "march"
const LATE : Array[String] = [SET_TAX, SET_LAND_TAX, BUILD_ROAD, PROTECT, SET_HIRE_LIMIT, SET_IMPROVEMENTS, SET_APPRENTICESHIPS, SET_RESEARCH, MARCH] #what makes no difference until the end of the season
const MOST_UNITS : float = 10000.0
const HIGHEST_LIMIT : float = 10000.0
const MOST_COINS : float = 1000000.0
const MOST_SOLDIERS : int = 10000 #the same for anything else that is counted


static func set_tax(rate : float) -> Dictionary:
	return {"type": SET_TAX, "rate": rate}


##Those who work a square pay this share of what it is worth every season.
static func set_land_tax(rate : float) -> Dictionary:
	return {"type": SET_LAND_TAX, "rate": rate}


##Goods from another lord's land pay this share of their sale.
static func set_tariff(good : int, rate : float) -> Dictionary:
	return {"type": SET_TARIFF, "good": good, "rate": rate}


##Forbids trade with another lord's land from now on, or allows it again.
static func set_ban(lord_id : int, is_banned : bool) -> Dictionary:
	return {"type": SET_BAN, "lord": lord_id, "is_banned": is_banned}


##Buys this many units in the lord's city every season from now on, for at most limit each. Below zero, sells from the stockpile for at least limit.
static func set_trade(good : int, amount : float, limit : float) -> Dictionary:
	return {"type": SET_TRADE, "good": good, "amount": amount, "limit": limit}


##Has builders make a road across one of the lord's regions, Roads.LEFT_RIGHT or UP_DOWN, until it is finished, or calls them off. For both ways it takes two
##orders.
static func build_road(region : int, way : int, is_wanted : bool = true) -> Dictionary:
	return {"type": BUILD_ROAD, "region": region, "way": way, "is_wanted": is_wanted}


##Protects some location points of the lord's land, so nobody makes or works a field or mine there, or opens them again.
static func protect(points : Array, is_protected : bool) -> Dictionary:
	return {"type": PROTECT, "points": points, "is_protected": is_protected}


##Pays builders and teachers up to this many coins for a season from now on. Those who offer more get them first.
static func set_hire_limit(coins : float) -> Dictionary:
	return {"type": SET_HIRE_LIMIT, "coins": coins}


##Pays to make this many fields or mines, whichever this job works in, better at the end of every season from now on.
static func set_improvements(job : int, squares : int) -> Dictionary:
	return {"type": SET_IMPROVEMENTS, "job": job, "squares": squares}


##Pays this many teachers of a trade for research at the end of every season from now on.
static func set_research(job : int, teachers : int) -> Dictionary:
	return {"type": SET_RESEARCH, "job": job, "teachers": teachers}


##Pays for lessons in this job for this many people at the end of every season from now on.
static func set_apprenticeships(job : int, people : int) -> Dictionary:
	return {"type": SET_APPRENTICESHIPS, "job": job, "people": people}


##Lends out up to this many coins every season from now on.
static func set_loans(coins : float) -> Dictionary:
	return {"type": SET_LOANS, "coins": coins}


##Sells the lord's plows, picks or carts, whichever this job uses, for this much if they are as good as new. At 0 he keeps them.
static func set_equipment_price(job : int, price : float) -> Dictionary:
	return {"type": SET_EQUIPMENT_PRICE, "job": job, "price": price}


##Keeps up to this many soldiers from now on, and pays each of them this much every season, wherever they come from, or as much as the coffers can pay to that many. Any more are
##sent home.
static func set_army(soldiers : int, wage : float) -> Dictionary:
	return {"type": SET_ARMY, "soldiers": soldiers, "wage": wage}


##Pays soldiers who come from this town something else from now on, until the next set_army.
static func set_wage(town : int, wage : float) -> Dictionary:
	return {"type": SET_WAGE, "town": town, "wage": wage}


##Stops paying this many of the soldiers in a region, who go home. Others can take their place, unless the lord also wants fewer.
static func send_home(region : int, soldiers : int) -> Dictionary:
	return {"type": SEND_HOME, "region": region, "soldiers": soldiers}


##Sends soldiers from one region to another this season: one next to it, or further along roads. If it isn't the lord's own, they take it, or raid it and come back.
static func march(from : int, to : int, soldiers : int, raids : bool) -> Dictionary:
	return {"type": MARCH, "from": from, "to": to, "soldiers": soldiers, "raids": raids}


##Whether the order is well formed and within the rules.
static func is_legal(order : Variant) -> bool:
	if not order is Dictionary:
		return false
	var type : Variant = order.get("type")
	if not type is String:
		return false
	match type:
		SET_TAX, SET_LAND_TAX:
			return _is_number(order.get("rate"), 0.0, 1.0)
		SET_TARIFF:
			return _is_good(order.get("good")) and _is_number(order.get("rate"), 0.0, 1.0)
		SET_BAN: #(one on a lord who doesn't exist has no effect)
			return _is_count(order.get("lord"), 0) and order.get("is_banned") is bool
		SET_TRADE:
			return _is_good(order.get("good")) and _is_number(order.get("amount"), -MOST_UNITS, MOST_UNITS) \
					and _is_number(order.get("limit"), 0.0, HIGHEST_LIMIT)
		BUILD_ROAD: #(whether it can be built is up to Roads)
			return order.get("region") is int and order.get("way") is int and order.way in Roads.WAYS and order.get("is_wanted") is bool
		PROTECT: #(those that aren't his have no effect)
			return order.get("points") is Array and order.points.size() <= MOST_POINTS and order.points.all(func(point : Variant) -> bool: return point is int and point >= 0) and order.get("is_protected") is bool
		SET_HIRE_LIMIT:
			return _is_number(order.get("coins"), 0.0, HIGHEST_LIMIT)
		SET_IMPROVEMENTS:
			return order.get("job") is int and order.job in Builders.JOBS and _is_count(order.get("squares"), 0)
		SET_APPRENTICESHIPS:
			return order.get("job") is int and order.job in Teachers.TRADES and _is_count(order.get("people"), 0)
		SET_RESEARCH:
			return order.get("job") is int and order.job in Teachers.TRADES and _is_count(order.get("teachers"), 0)
		SET_LOANS:
			return _is_number(order.get("coins"), 0.0, MOST_COINS)
		SET_EQUIPMENT_PRICE:
			return order.get("job") is int and order.job in Jobs.CIVIL and _is_number(order.get("price"), 0.0, HIGHEST_LIMIT)
		SET_ARMY:
			return _is_count(order.get("soldiers"), 0) and _is_number(order.get("wage"), 0.0, HIGHEST_LIMIT)
		SET_WAGE:
			return _is_count(order.get("town"), 0) and _is_number(order.get("wage"), 0.0, HIGHEST_LIMIT)
		SEND_HOME:
			return order.get("region") is int and _is_count(order.get("soldiers"), 1)
		MARCH: #(whether there are such regions and soldiers is up to Armies)
			return order.get("from") is int and order.get("to") is int and order.get("raids") is bool and _is_count(order.get("soldiers"), 1)
	return false


static func apply(order : Dictionary, lord : Lord) -> void:
	match order.type:
		SET_TAX:
			lord.tax_rate = order.rate
		SET_LAND_TAX:
			lord.land_tax = order.rate
		SET_TARIFF:
			lord.tariff[order.good] = order.rate
		SET_BAN:
			lord.bans.erase(order.lord)
			if order.is_banned and order.lord != lord.id:
				lord.bans.append(order.lord)
		SET_TRADE:
			lord.trade_amount[order.good] = order.amount
			lord.trade_limit[order.good] = order.limit
		BUILD_ROAD:
			lord.road_plans.erase(Vector2i(order.region, order.way))
			if order.is_wanted and order.region >= 0 and lord.road_plans.size() < MOST_ROADS:
				lord.road_plans.append(Vector2i(order.region, order.way))
		PROTECT:
			for point : int in order.points:
				lord.protection[point] = order.is_protected
		SET_HIRE_LIMIT:
			lord.hire_limit = order.coins
		SET_IMPROVEMENTS:
			lord.improvements[order.job] = order.squares
		SET_RESEARCH:
			lord.research[order.job] = order.teachers
		SET_APPRENTICESHIPS:
			lord.apprenticeships[order.job] = order.people
		SET_LOANS:
			lord.loan_fund = order.coins
		SET_EQUIPMENT_PRICE:
			lord.equipment_price[order.job] = order.price
		SET_ARMY:
			lord.soldiers_wanted = order.soldiers
			lord.wage = order.wage
			lord.town_wages = {}
		SET_WAGE:
			lord.town_wages[order.town] = order.wage
		SEND_HOME:
			lord.dismissals[order.region] = order.soldiers
		MARCH:
			var march_order : Lord.March = Lord.March.new()
			march_order.from = order.from
			march_order.to = order.to
			march_order.soldiers = order.soldiers
			march_order.raids = order.raids
			lord.marches.append(march_order)


static func _is_number(value : Variant, lowest : float, highest : float) -> bool:
	return value is float and value >= lowest and value <= highest #(not a number fails both)


static func _is_count(value : Variant, lowest : int) -> bool:
	return value is int and value >= lowest and value <= MOST_SOLDIERS


static func _is_good(value : Variant) -> bool:
	return value is int and value in Goods.FOR_LORDS
