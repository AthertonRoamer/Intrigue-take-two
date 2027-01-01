extends TestCase


func _bids(limits : Array, quantity : float = 1.0) -> Market.Book:
	return _orders(Market.Book.new(true), limits, quantity)


func _asks(limits : Array, quantity : float = 1.0) -> Market.Book:
	return _orders(Market.Book.new(false), limits, quantity)


func _orders(orders : Market.Book, limits : Array, quantity : float) -> Market.Book:
	for limit : float in limits:
		orders.add(limit, quantity)
	return orders


func test_worked_example_from_the_brief() -> void:
	var bids : Market.Book = _bids([2.0, 10.0, 6.0])
	var asks : Market.Book = _asks([8.0, 4.0])
	var result : Dictionary = Market.clear(bids, asks, 99.0)
	check_equal(result.price, 7.0, "price")
	check_equal(result.traded, 1.0, "traded")
	check_equal(Array(bids.filled), [0.0, 1.0, 0.0], "only the highest bidder buys")
	check_equal(Array(asks.filled), [0.0, 1.0], "only the cheapest seller sells")


func test_partly_filled_order_sets_the_price() -> void:
	var result : Dictionary = Market.clear(_bids([10.0], 5.0), _asks([4.0], 2.0), 99.0)
	check_equal(result.traded, 2.0, "traded")
	check_equal(result.price, 10.0, "the unmet part of the bid is the floor")


func test_price_without_trades() -> void:
	check_equal(Market.clear(_bids([]), _asks([]), 5.0).price, 5.0, "nobody came")
	check_equal(Market.clear(_bids([]), _asks([4.0, 3.0]), 5.0).price, 3.0, "only sellers")
	check_equal(Market.clear(_bids([6.0, 8.0]), _asks([]), 5.0).price, 8.0, "only buyers")
	check_equal(Market.clear(_bids([2.0]), _asks([4.0]), 5.0).price, 3.0, "limits that don't meet")


func test_random_markets_suit_everybody() -> void:
	var random : RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	for round_number in 200:
		var bids : Market.Book = Market.Book.new(true)
		var asks : Market.Book = Market.Book.new(false)
		for i in random.randi_range(1, 12):
			bids.add(random.randf_range(0.0, 10.0), random.randf_range(0.1, 3.0))
			asks.add(random.randf_range(0.0, 10.0), random.randf_range(0.1, 3.0))
		var result : Dictionary = Market.clear(bids, asks, 5.0)
		var bought : float = 0.0
		var sold : float = 0.0
		var fair : bool = true
		for i in bids.size():
			bought += bids.filled[i]
			fair = fair and (bids.filled[i] == 0.0 or bids.limits[i] >= result.price) and (bids.quantities[i] - bids.filled[i] < 0.001 or bids.limits[i] <= result.price)
		for i in asks.size():
			sold += asks.filled[i]
			fair = fair and (asks.filled[i] == 0.0 or asks.limits[i] <= result.price) and (asks.quantities[i] - asks.filled[i] < 0.001 or asks.limits[i] >= result.price)
		if not fair or absf(bought - sold) > 0.001:
			check(false, "round %d left somebody worse off, or lost goods" % round_number)
			return
	check(true, "")


func test_the_earliest_of_equal_orders_trades_first() -> void:
	var buyers : Array[Agent] = [Agent.new(), Agent.new(), Agent.new()]
	var bids : Market.Book = Market.Book.new(true)
	for buyer in buyers:
		bids.add(5.0, 1.0, func(units : float, price : float, agent : Agent) -> void: agent.coins = units * price, buyer)
	Market.clear(bids, _asks([5.0], 1.5), 99.0)
	check_equal(buyers.map(func(buyer : Agent) -> float: return buyer.coins), [5.0, 2.5, 0.0], "what each of them paid")
	check_equal(bids.bought_by_first(1), 1.0, "units the first one bought")


func test_rounding_errors_dont_stop_a_trade() -> void:
	var price : float = 10.0 * pow(0.9, 4)
	check_equal(Market.clear(_bids([price - 1e-14]), _asks([price]), 99.0).traded, 1.0, "traded at the price asked")
