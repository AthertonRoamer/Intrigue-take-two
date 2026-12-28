class_name Orders

##The messages a lord acts with. A new action needs a function that makes its message, a check and an effect.
##Messages come from other machines, so nothing about them is taken for granted.

const SET_TAX : String = "set_tax"
const SET_TARIFF : String = "set_tariff"
const SET_TRADE : String = "set_trade"
const SET_LOANS : String = "set_loans"
const SET_EQUIPMENT_PRICE : String = "set_equipment_price"
const MOST_UNITS : float = 10000.0
const HIGHEST_LIMIT : float = 10000.0
const MOST_COINS : float = 1000000.0


static func set_tax(rate : float) -> Dictionary:
	return {"type": SET_TAX, "rate": rate}


##Goods from another lord's land pay this share of their sale.
static func set_tariff(good : int, rate : float) -> Dictionary:
	return {"type": SET_TARIFF, "good": good, "rate": rate}


##Buys this many units in the lord's city every season from now on, for at most limit each. Below zero, sells from the stockpile for at least limit.
static func set_trade(good : int, amount : float, limit : float) -> Dictionary:
	return {"type": SET_TRADE, "good": good, "amount": amount, "limit": limit}


##Lends out up to this many coins every season from now on.
static func set_loans(coins : float) -> Dictionary:
	return {"type": SET_LOANS, "coins": coins}


##Sells the lord's plows, picks or carts, whichever this job uses, for this much if they are as good as new. At 0 he keeps them.
static func set_equipment_price(job : int, price : float) -> Dictionary:
	return {"type": SET_EQUIPMENT_PRICE, "job": job, "price": price}


##Whether the order is well formed and within the rules.
static func is_legal(order : Variant) -> bool:
	if not order is Dictionary:
		return false
	var type : Variant = order.get("type")
	if not type is String:
		return false
	match type:
		SET_TAX:
			return _is_number(order.get("rate"), 0.0, 1.0)
		SET_TARIFF:
			return _is_good(order.get("good")) and _is_number(order.get("rate"), 0.0, 1.0)
		SET_TRADE:
			return _is_good(order.get("good")) and _is_number(order.get("amount"), -MOST_UNITS, MOST_UNITS) \
					and _is_number(order.get("limit"), 0.0, HIGHEST_LIMIT)
		SET_LOANS:
			return _is_number(order.get("coins"), 0.0, MOST_COINS)
		SET_EQUIPMENT_PRICE:
			return order.get("job") is int and order.job in Jobs.ALL and _is_number(order.get("price"), 0.0, HIGHEST_LIMIT)
	return false


static func apply(order : Dictionary, lord : Lord) -> void:
	match order.type:
		SET_TAX:
			lord.tax_rate = order.rate
		SET_TARIFF:
			lord.tariff[order.good] = order.rate
		SET_TRADE:
			lord.trade_amount[order.good] = order.amount
			lord.trade_limit[order.good] = order.limit
		SET_LOANS:
			lord.loan_fund = order.coins
		SET_EQUIPMENT_PRICE:
			lord.equipment_price[order.job] = order.price


static func _is_number(value : Variant, lowest : float, highest : float) -> bool:
	return value is float and value >= lowest and value <= highest #(not a number fails both)


static func _is_good(value : Variant) -> bool:
	return value is int and value in Goods.ALL
