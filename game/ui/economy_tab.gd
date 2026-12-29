class_name EconomyTab
extends VBoxContainer

##What the lord can do about the economy: set the tax, lend coins to the people, and for each good a tariff and what to buy or sell every season.

@onready var _tax : HSlider = %Tax
@onready var _tax_label : StatLabel = %TaxLabel
@onready var _loans : HSlider = %Loans
@onready var _loans_label : StatLabel = %LoansLabel
@onready var _goods : GridContainer = %Goods
@onready var _overview : StatLabel = %Overview

var _lord : Dictionary = {} #as the server last sent it
var _loan_requests : Array = [] #of the coming season
var _wanted_elsewhere : int #loans
var _loans_shown : float #where the server's view put the slider
var _tariff : Array[SpinBox] = [] #by good, as the ones below
var _amount : Array[SpinBox] = []
var _limit : Array[SpinBox] = []
var _stored : Array[Label] = []


func _ready() -> void:
	for good in Goods.FOR_LORDS:
		var good_name : Label = Label.new()
		good_name.text = Goods.NAMES[good].capitalize()
		_goods.add_child(good_name)
		_tariff.append(_add_number(0.0, 100.0, "Share of the sale that merchants pay on %s from another lord's land" % Goods.NAMES[good]))
		_amount.append(_add_number(-Orders.MOST_UNITS, Orders.MOST_UNITS,
				"%s to buy in your city every season, until you change it. Below 0 sells from your store" % Goods.NAMES[good].capitalize()))
		_limit.append(_add_number(0.0, Orders.HIGHEST_LIMIT, "The most to pay for one, or the least to take when selling"))
		var stored : Label = Label.new()
		stored.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stored.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_goods.add_child(stored)
		_stored.append(stored)


func show_view(view : Dictionary) -> void:
	_lord = view.lords[view.you]
	var stats : Dictionary = view.stats.lords[view.you]
	var city : Dictionary = view.towns[_lord.city]
	_tax.value = roundf(_lord.tax_rate * 100.0)
	_show_tax()
	_loan_requests = view.loan_requests
	_wanted_elsewhere = view.loans_wanted_elsewhere
	_loans.tooltip_text = "People have to come to %s for a loan" % city.name
	var free_coins : float = maxf(floorf(stats.coffers - _lord.soldiers_wanted * _lord.wage), 0.0) #(wages come first)
	_loans.max_value = maxf(free_coins, 1.0) #(a slider needs some room)
	_loans.editable = free_coins >= 1.0
	_loans.value = minf(_lord.loan_fund, free_coins)
	_loans_shown = _loans.value
	_show_loans()
	_loans.visible = view.loans_on
	_loans_label.visible = view.loans_on
	for good in Goods.FOR_LORDS:
		_tariff[good].value = roundf(_lord.tariff[good] * 100.0)
		_amount[good].value = _lord.trade_amount[good]
		_limit[good].value = _lord.trade_limit[good]
		_stored[good].text = str(roundi(stats.stockpile[good]))
	_overview.markup = "In %s, {Grain price|grain costs} %.1f and {Iron price|iron} %.1f\n{Tax income|Tax} %d, {Tariffs|tariffs} %d, {Trade|trade} %d%s coins\n{Wealth|The people have} %d coins, %d are {Hungry|hungry}" % [
			city.name, city.price[Goods.GRAIN], city.price[Goods.IRON], roundi(stats.tax_income), roundi(stats.tariff_income),
			roundi(stats.trade_income), ", {Loans|loans} %d" % roundi(stats.loan_income) if view.loans_on else "", roundi(stats.wealth), stats.hungry]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	if not is_equal_approx(_tax.value / 100.0, _lord.tax_rate):
		orders.append(Orders.set_tax(_tax.value / 100.0))
	if _loans.value != _loans_shown: #(it may show less than was ordered, while there is less in the coffers)
		orders.append(Orders.set_loans(_loans.value))
	for good in Goods.FOR_LORDS:
		for number : SpinBox in [_tariff[good], _amount[good], _limit[good]]:
			if number.get_line_edit().has_focus(): #(the others may still hold old text)
				number.apply() #what was typed counts, also without Enter
		if not is_equal_approx(_tariff[good].value / 100.0, _lord.tariff[good]):
			orders.append(Orders.set_tariff(good, _tariff[good].value / 100.0))
		if _amount[good].value != _lord.trade_amount[good] or _limit[good].value != _lord.trade_limit[good]:
			orders.append(Orders.set_trade(good, _amount[good].value, _limit[good].value))
	return orders


func _add_number(lowest : float, highest : float, explanation : String) -> SpinBox:
	var number : SpinBox = SpinBox.new()
	number.min_value = lowest
	number.max_value = highest
	number.tooltip_text = explanation
	number.get_line_edit().tooltip_text = explanation
	number.select_all_on_focus = true
	_goods.add_child(number)
	return number


func _show_tax() -> void:
	_tax_label.markup = "{Tax} on what people earn: %d%%" % _tax.value


func _on_tax_value_changed(_value : float) -> void:
	_show_tax()


##What the coins on the slider would do in the coming season, worked out as the server will.
func _show_loans() -> void:
	var terms : Dictionary = Loans.terms_for(_loan_requests, _loans.value)
	var outcome : String = "Nobody there needs a loan now"
	if not _loans.editable:
		outcome = "Your coffers are empty, and %d want a loan" % _loan_requests.size()
	elif terms.count > 0:
		outcome = "{Loan rate|Interest} %.1f%% a season, %d of %d get their loan" % [terms.rate * 100.0, terms.count, _loan_requests.size()]
	elif not _loan_requests.is_empty():
		outcome = "Too little for a loan. The first of %d would pay %.1f%%" % [_loan_requests.size(), terms.rate * 100.0]
	_loans_label.markup = "{For loans|Coins for loans}: %d\n%s\n{Elsewhere}: %d more want one" % [_loans.value, outcome, _wanted_elsewhere]


func _on_loans_value_changed(_value : float) -> void:
	_show_loans()
