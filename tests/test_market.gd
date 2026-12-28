extends TestCase


func _orders(limits : Array, quantity : float = 1.0) -> Array[Market.Order]:
	var orders : Array[Market.Order] = []
	for limit : float in limits:
		orders.append(Market.Order.new(orders.size(), limit, quantity))
	return orders


func test_worked_example_from_the_brief() -> void:
	var bids : Array[Market.Order] = _orders([2.0, 10.0, 6.0])
	var asks : Array[Market.Order] = _orders([8.0, 4.0])
	var result : Dictionary = Market.clear(bids, asks, 99.0)
	check_equal(result.price, 7.0, "price")
	check_equal(result.traded, 1.0, "traded")
	check_equal(bids[0].limit, 10.0, "the highest bid comes first")
	check_equal(bids[0].filled, 1.0, "the highest bidder buys")
	check_equal(bids[1].filled, 0.0, "the second bidder doesn't")


func test_partly_filled_order_sets_the_price() -> void:
	var result : Dictionary = Market.clear(_orders([10.0], 5.0), _orders([4.0], 2.0), 99.0)
	check_equal(result.traded, 2.0, "traded")
	check_equal(result.price, 10.0, "the unmet part of the bid is the floor")


func test_price_without_trades() -> void:
	check_equal(Market.clear(_orders([]), _orders([]), 5.0).price, 5.0, "nobody came")
	check_equal(Market.clear(_orders([]), _orders([4.0, 3.0]), 5.0).price, 3.0, "only sellers")
	check_equal(Market.clear(_orders([6.0, 8.0]), _orders([]), 5.0).price, 8.0, "only buyers")
	check_equal(Market.clear(_orders([2.0]), _orders([4.0]), 5.0).price, 3.0, "limits that don't meet")


func test_random_markets_suit_everybody() -> void:
	var random : RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	for round_number in 200:
		var bids : Array[Market.Order] = []
		var asks : Array[Market.Order] = []
		for i in random.randi_range(1, 12):
			bids.append(Market.Order.new(i, random.randf_range(0.0, 10.0), random.randf_range(0.1, 3.0)))
			asks.append(Market.Order.new(i, random.randf_range(0.0, 10.0), random.randf_range(0.1, 3.0)))
		var result : Dictionary = Market.clear(bids, asks, 5.0)
		var bought : float = 0.0
		var sold : float = 0.0
		var fair : bool = true
		for bid in bids:
			bought += bid.filled
			fair = fair and (bid.filled == 0.0 or bid.limit >= result.price) and (bid.quantity - bid.filled < 0.001 or bid.limit <= result.price)
		for ask in asks:
			sold += ask.filled
			fair = fair and (ask.filled == 0.0 or ask.limit <= result.price) and (ask.quantity - ask.filled < 0.001 or ask.limit >= result.price)
		if not fair or absf(bought - sold) > 0.001:
			check(false, "round %d left somebody worse off, or lost goods" % round_number)
			return
	check(true, "")
