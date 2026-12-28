class_name EquipmentTab
extends VBoxContainer

##The plows, picks and carts the lord owns, and what he asks for them.

@onready var _rows : GridContainer = %Equipment
@onready var _explanation : StatLabel = %EquipmentLabel

var _lord : Dictionary = {} #as the server last sent it
var _owned : Array[Label] = [] #by job, as the ones below
var _life : Array[Label] = []
var _price : Array[SpinBox] = []


func _ready() -> void:
	for job in Jobs.CIVIL:
		_add_label(HORIZONTAL_ALIGNMENT_LEFT).text = Jobs.TOOLS[job].capitalize() + "s"
		_owned.append(_add_label(HORIZONTAL_ALIGNMENT_RIGHT))
		_life.append(_add_label(HORIZONTAL_ALIGNMENT_RIGHT))
		var price : SpinBox = SpinBox.new()
		price.max_value = Orders.HIGHEST_LIMIT
		price.tooltip_text = "Coins for a %s as good as new. A worn one costs less. At 0, you keep them" % Jobs.TOOLS[job]
		price.get_line_edit().tooltip_text = price.tooltip_text
		price.select_all_on_focus = true
		_rows.add_child(price)
		_price.append(price)


func show_view(view : Dictionary) -> void:
	_lord = view.lords[view.you]
	for job in Jobs.CIVIL:
		var lives : Array = _lord.equipment[job]
		var total : int = lives.reduce(func(sum : int, life : int) -> int: return sum + life, 0)
		_owned[job].text = str(lives.size())
		_life[job].text = "" if lives.is_empty() else "%d%%" % roundi(100.0 * total / (lives.size() * Jobs.tool_life(job, GameSettings.new())))
		_price[job].value = _lord.equipment_price[job]
	var city : Dictionary = view.towns[_lord.city]
	_explanation.markup = "People buy them in %s.\n{Iron for one} costs %.1f coins there, or %.1f for a cart" % [city.name,
			city.price[Goods.IRON] * Jobs.iron_cost(Jobs.FARMER, GameSettings.new()), city.price[Goods.IRON] * Jobs.iron_cost(Jobs.MERCHANT, GameSettings.new())]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for job in Jobs.CIVIL:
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
