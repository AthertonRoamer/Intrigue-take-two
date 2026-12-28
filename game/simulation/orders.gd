class_name Orders

##The messages a lord acts with. A new action needs a function that makes its message, a check and an effect.
##Messages come from other machines, so nothing about them is taken for granted.

const SET_TAX : String = "set_tax"


static func set_tax(rate : float) -> Dictionary:
	return {"type": SET_TAX, "rate": rate}


##Whether the order is well formed and within the rules.
static func is_legal(order : Variant) -> bool:
	if not order is Dictionary:
		return false
	var type : Variant = order.get("type")
	if not type is String:
		return false
	match type:
		SET_TAX:
			var rate : Variant = order.get("rate")
			return rate is float and rate >= 0.0 and rate <= 1.0 #(not a number fails both)
	return false


static func apply(order : Dictionary, lord : Lord) -> void:
	match order.type:
		SET_TAX:
			lord.tax_rate = order.rate
