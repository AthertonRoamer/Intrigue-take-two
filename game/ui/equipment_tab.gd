class_name EquipmentTab
extends VBoxContainer

##The equipment the lord took from people who didn't pay their loan, and what he asks for it.

@onready var _rows : GridContainer = %Equipment
@onready var _explanation : StatLabel = %EquipmentLabel

var _jobs : Array[int] = GameSettings.new().loan_jobs
var _lord : Dictionary = {} #as the server last sent it
var _owned : Dictionary = {} #by job, as the ones below
var _life : Dictionary = {}
var _price : Dictionary = {}


func _ready() -> void:
	for job in _jobs:
		_add_label(HORIZONTAL_ALIGNMENT_LEFT).text = Jobs.TOOLS[job].capitalize() + "s"
		_owned[job] = _add_label(HORIZONTAL_ALIGNMENT_RIGHT)
		_life[job] = _add_label(HORIZONTAL_ALIGNMENT_RIGHT)
		var price : SpinBox = SpinBox.new()
		price.max_value = Orders.HIGHEST_LIMIT
		price.tooltip_text = "Coins for a %s as good as new. A worn one costs less. At 0, you keep them" % Jobs.TOOLS[job]
		price.get_line_edit().tooltip_text = price.tooltip_text
		price.select_all_on_focus = true
		_rows.add_child(price)
		_price[job] = price


func show_view(view : Dictionary) -> void:
	_lord = view.lords[view.you]
	for job in _jobs:
		var lives : Array = _lord.equipment[job]
		var total : int = lives.reduce(func(sum : int, life : int) -> int: return sum + life, 0)
		_owned[job].text = str(lives.size())
		_life[job].text = "" if lives.is_empty() else "%d%%" % roundi(100.0 * total / (lives.size() * Jobs.tool_life(job, GameSettings.new())))
		_price[job].value = _lord.equipment_price[job]
	var city : Dictionary = view.towns[_lord.city]
	var costs : Array = _jobs.map(func(job : int) -> String:
		return "%.1f coins for a %s" % [city.price[Jobs.TOOL_GOOD[job]] * Jobs.tool_units(job, GameSettings.new()), Jobs.TOOLS[job]])
	_explanation.markup = "People buy them in %s.\n{New ones} cost %s there" % [city.name, ", ".join(costs)]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for job in _jobs:
		if _price[job].get_line_edit().has_focus(): #(the others may still hold old text)
			_price[job].apply() #what was typed counts, also without Enter
		if _price[job].value != _lord.equipment_price[job]:
			orders.append(Orders.set_equipment_price(job, _price[job].value))
	return orders


func _add_label(alignment : HorizontalAlignment) -> Label:
	var label : Label = Label.new()
	label.horizontal_alignment = alignment
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_child(label)
	return label
