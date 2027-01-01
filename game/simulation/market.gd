class_name Market

##Clears one good in one town: everybody names a limit, and everybody who trades pays the same price.

const DUST : float = 0.000001 #quantities below this are rounding errors


##All bids, or all asks, for one good. There are so many that they are lists of numbers instead of an object each.
class Book:
	const NUMBER_BITS : int = 16 #so there is room for 65,536 orders
	const PRECISION : float = 16777216.0 #(2^24) steps in a coin that decide which of two limits is better

	var limits : PackedFloat64Array = PackedFloat64Array() #the most a buyer pays, or the least a seller takes, for one unit
	var quantities : PackedFloat64Array = PackedFloat64Array()
	var filled : PackedFloat64Array = PackedFloat64Array()
	var units : float = 0.0 #in all orders together
	var _traders : Array = []
	var _settles : Array[Callable] = []
	var _ranks : PackedInt64Array = PackedInt64Array() #limit and number of each order in one, so sorting them puts the best first, and the earliest of equal ones
	var _direction : float
	var _traded : int = 0 #the best so many orders are all that can have traded

	func _init(holds_bids : bool) -> void:
		_direction = -PRECISION if holds_bids else PRECISION

	##on_trade is called with the units traded, their price and the trader, if there are any.
	func add(limit : float, quantity : float, on_trade : Callable = Callable(), trader : Object = null) -> void:
		_ranks.append((int(limit * _direction) << NUMBER_BITS) + limits.size())
		limits.append(limit)
		quantities.append(quantity)
		_settles.append(on_trade)
		_traders.append(trader)
		units += quantity

	func size() -> int:
		return limits.size()

	##The numbers of all orders, best first, once they are ranked.
	func number_at(rank : int) -> int:
		return _ranks[rank] & ((1 << NUMBER_BITS) - 1)

	func rank() -> void:
		_ranks.sort()
		filled.resize(limits.size())
		filled.fill(0.0)

	##The units traded in the orders that were added first.
	func bought_by_first(orders : int) -> float:
		var bought : float = 0.0
		for i in _traded:
			if number_at(i) < orders:
				bought += filled[number_at(i)]
		return bought

	func settle(traded_orders : int, price : float) -> void:
		_traded = traded_orders
		for i in _traded:
			var number : int = number_at(i)
			if filled[number] > 0.0 and _settles[number].is_valid():
				_settles[number].call(filled[number], price, _traders[number])


##Fills and settles the orders, and returns {price, traded}. An order counts as that many single units, so a partly filled one is both the last
##matched and the first unmatched. Without a trade, the price is what buyers and sellers left alone would point to, and last_price if there were none.
static func clear(bids : Book, asks : Book, last_price : float) -> Dictionary:
	bids.rank()
	asks.rank()
	var traded : float = 0.0
	var last_bid : float = INF
	var last_ask : float = -INF
	var b : int = 0
	var a : int = 0
	while b < bids.size() and a < asks.size():
		var bid : int = bids.number_at(b)
		var ask : int = asks.number_at(a)
		if bids.limits[bid] < asks.limits[ask] - DUST: #(people often bid exactly what is asked, give or take a rounding error)
			break
		var amount : float = minf(bids.quantities[bid] - bids.filled[bid], asks.quantities[ask] - asks.filled[ask])
		bids.filled[bid] += amount
		asks.filled[ask] += amount
		traded += amount
		last_bid = bids.limits[bid]
		last_ask = asks.limits[ask]
		if bids.quantities[bid] - bids.filled[bid] <= DUST:
			b += 1
		if asks.quantities[ask] - asks.filled[ask] <= DUST:
			a += 1

	var next_bid : float = bids.limits[bids.number_at(b)] if b < bids.size() else -INF
	var next_ask : float = asks.limits[asks.number_at(a)] if a < asks.size() else INF
	var lowest : float = maxf(last_ask, next_bid)
	var highest : float = minf(last_bid, next_ask)
	var price : float = last_price
	if is_finite(lowest) and is_finite(highest):
		price = (lowest + highest) / 2.0
	elif is_finite(lowest):
		price = lowest
	elif is_finite(highest):
		price = highest

	bids.settle(mini(b + 1, bids.size()), price)
	asks.settle(mini(a + 1, asks.size()), price)
	return {"price": price, "traded": traded}
