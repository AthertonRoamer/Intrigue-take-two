class_name Market

##Clears one good in one town: everybody names a limit, and everybody who trades pays the same price.

const DUST : float = 0.000001 #quantities below this are rounding errors


class Order:
	var limit : float #the most a buyer pays, or the least a seller takes, for one unit
	var quantity : float
	var settle : Callable #called with the units traded and their price, if there were any
	var filled : float = 0.0
	var number : int = 0 #decides between equal limits

	func _init(at_limit : float, of_quantity : float, on_trade : Callable = Callable()) -> void:
		limit = at_limit
		quantity = of_quantity
		settle = on_trade


##Fills and settles the orders, and returns {price, traded}. An order counts as that many single units, so a partly filled one is both the last
##matched and the first unmatched. Without a trade, the price is what buyers and sellers left alone would point to, and last_price if there were none.
static func clear(bids : Array[Order], asks : Array[Order], last_price : float) -> Dictionary:
	for orders : Array[Order] in [bids, asks]:
		for i in orders.size():
			orders[i].number = i
	bids.sort_custom(func(a : Order, b : Order) -> bool: return a.limit > b.limit if a.limit != b.limit else a.number < b.number)
	asks.sort_custom(func(a : Order, b : Order) -> bool: return a.limit < b.limit if a.limit != b.limit else a.number < b.number)

	var traded : float = 0.0
	var last_bid : float = INF
	var last_ask : float = -INF
	var b : int = 0
	var a : int = 0
	while b < bids.size() and a < asks.size() and bids[b].limit >= asks[a].limit:
		var amount : float = minf(bids[b].quantity - bids[b].filled, asks[a].quantity - asks[a].filled)
		bids[b].filled += amount
		asks[a].filled += amount
		traded += amount
		last_bid = bids[b].limit
		last_ask = asks[a].limit
		if bids[b].quantity - bids[b].filled <= DUST:
			b += 1
		if asks[a].quantity - asks[a].filled <= DUST:
			a += 1

	var next_bid : float = bids[b].limit if b < bids.size() else -INF
	var next_ask : float = asks[a].limit if a < asks.size() else INF
	var lowest : float = maxf(last_ask, next_bid)
	var highest : float = minf(last_bid, next_ask)
	var price : float = last_price
	if is_finite(lowest) and is_finite(highest):
		price = (lowest + highest) / 2.0
	elif is_finite(lowest):
		price = lowest
	elif is_finite(highest):
		price = highest

	for orders : Array[Order] in [bids, asks]:
		for order in orders:
			if order.filled > 0.0 and order.settle.is_valid():
				order.settle.call(order.filled, price)
	return {"price": price, "traded": traded}
