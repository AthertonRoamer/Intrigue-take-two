class_name EconomyTab
extends VBoxContainer

##What the lord can do about the economy: for now, set the tax.

@onready var _tax : HSlider = %Tax
@onready var _tax_label : Label = %TaxLabel
@onready var _overview : Label = %Overview

var _current_rate : float


func show_view(view : Dictionary) -> void:
	var stats : Dictionary = view.stats.lords[view.you]
	_current_rate = stats.tax_rate
	_tax.value = roundf(_current_rate * 100.0)
	_show_tax()
	_overview.text = "Tax last season: %d coins\nThe people's money: %d coins\nFarmers: %d, miners: %d\nWith equipment: %d\nHungry: %d" % [
			roundi(stats.tax_income), roundi(stats.wealth), stats.farmers, stats.miners, stats.equipped, stats.hungry]


##The orders for the plans made here.
func planned_orders() -> Array:
	var rate : float = _tax.value / 100.0
	return [] if is_equal_approx(rate, _current_rate) else [Orders.set_tax(rate)]


func _show_tax() -> void:
	_tax_label.text = "Tax on what people earn: %d%%" % _tax.value


func _on_tax_value_changed(_value : float) -> void:
	_show_tax()
