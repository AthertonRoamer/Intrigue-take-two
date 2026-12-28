class_name Orders

##The messages a lord acts with. A new action needs a function that makes its message, a check and an effect.
##Messages come from other machines, so nothing about them is taken for granted.

const SET_TAX : String = "set_tax"
const SET_TARIFF : String = "set_tariff"
const SET_TRADE : String = "set_trade"
const MOST_UNITS : float = 10000.0
const HIGHEST_LIMIT : float = 10000.0


static func set_tax(rate : float) -> Dictionary:
	return {"type": SET_TAX, "rate": rate}


##Goods from another lord's land pay this share of their sale.
static func set_tariff(good : int, rate : float) -> Dictionary:
	return {"type": SET_TARIFF, "good": good, "rate": rate}


##Buys this many units in the lord's city every season from now on, for at most limit each. Below zero, sells from the stockpile for at least limit.
static func set_trade(good : int, amount : float, limit : float) -> Dictionary:
	return {"type": SET_TRADE, "good": good, "amount": amount, "limit": limit}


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


static func _is_number(value : Variant, lowest : float, highest : float) -> bool:
	return value is float and value >= lowest and value <= highest #(not a number fails both)


static func _is_good(value : Variant) -> bool:
	return value is int and value in Goods.ALL
