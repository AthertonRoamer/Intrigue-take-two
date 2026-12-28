class_name WarTab
extends VBoxContainer

##What the lord can do about war: how many soldiers to keep and what to pay them, and where to send them. The map picks the region they go to, and
##shows the marches planned here.

signal marches_changed(marches : Array[Dictionary]) #the orders planned so far

@onready var _soldiers : SpinBox = %Soldiers
@onready var _wage : SpinBox = %Wage
@onready var _army : StatLabel = %Army
@onready var _target : StatLabel = %Target
@onready var _from : OptionButton = %From
@onready var _count : SpinBox = %Count
@onready var _take : Button = %Take
@onready var _raid : Button = %Raid
@onready var _planned : VBoxContainer = %Planned

var _view : Dictionary = {}
var _lord : Dictionary = {} #as the server last sent it
var _region : int = -1 #where the next march goes
var _marches : Array[Dictionary] = []


func _ready() -> void:
	_soldiers.max_value = Orders.MOST_SOLDIERS
	_wage.max_value = Orders.HIGHEST_LIMIT
	_count.max_value = Orders.MOST_SOLDIERS
	for number : SpinBox in [_soldiers, _wage, _count]:
		number.select_all_on_focus = true
	_from.item_selected.connect(func(_item : int) -> void: _suggest_count())
	_take.pressed.connect(func() -> void: _plan(false))
	_raid.pressed.connect(func() -> void: _plan(true))


func show_view(view : Dictionary) -> void:
	_view = view
	_lord = view.lords[view.you]
	_soldiers.value = _lord.soldiers_wanted
	_wage.value = _lord.wage
	var stats : Dictionary = view.stats.lords[view.you]
	_army.markup = "{Soldiers|You have} %d, %d with {Geared|war gear}, {Strength|strength} %.0f\n{Wages} cost %d coins last season.\n{War Gear stored|War gear in store}: %.1f. Buy it in the Economy tab" % [
			stats.soldiers, stats.geared, stats.strength, roundi(stats.wages), stats.stockpile[Goods.GEAR]]
	_marches.clear()
	_show_marches()


func show_region(region : int) -> void:
	_region = region
	_show_target()


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for number : SpinBox in [_soldiers, _wage]:
		if number.get_line_edit().has_focus(): #(the others may still hold old text)
			number.apply() #what was typed counts, also without Enter
	if int(_soldiers.value) != _lord.soldiers_wanted or _wage.value != _lord.wage:
		orders.append(Orders.set_army(int(_soldiers.value), _wage.value))
	return orders + _marches


func _show_target() -> void:
	var sources : Array = []
	if _region >= 0:
		sources = range(_view.regions.size()).filter(func(region : int) -> bool: return region != _region and _free_in(region) > 0)
	_from.clear()
	for region : int in sources:
		_from.add_item("%d in %s" % [_free_in(region), _view.regions[region].name], region)
	for control : Control in [_from, _count, _take, _raid]:
		control.visible = not sources.is_empty()
	if _region < 0:
		_target.markup = "Click a region on the map to send soldiers there"
		return
	var target : Dictionary = _view.regions[_region]
	var is_own : bool = target.lord == _view.you
	_target.markup = "%s, {Ruled by|ruled by} %s\n{Guards}: %d, {Strength|strength} %.0f%s" % [target.name, "you" if is_own else _view.lords[target.lord].name,
			target.soldiers, target.strength, "\nYou have no soldiers to send" if sources.is_empty() else ""]
	_take.text = "Move" if is_own else "Take"
	_take.tooltip_text = "Station them there" if is_own else "It becomes yours, if you win and at least %d soldiers are left" % _view.fewest_to_take
	_raid.visible = _raid.visible and not is_own
	_suggest_count()


##Soldiers of the lord in a region who have no march planned.
func _free_in(region : int) -> int:
	if _view.regions[region].lord != _view.you:
		return 0
	return _marches.reduce(func(free : int, order : Dictionary) -> int: return free - order.soldiers if order.from == region else free, _view.regions[region].soldiers)


func _suggest_count() -> void:
	if _from.item_count > 0:
		_count.max_value = _free_in(_from.get_selected_id())
		_count.value = _count.max_value


func _plan(raids : bool) -> void:
	if _count.get_line_edit().has_focus():
		_count.apply()
	_marches.append(Orders.march(_from.get_selected_id(), _region, int(_count.value), raids))
	_show_marches()


func _show_marches() -> void:
	for old in _planned.get_children():
		_planned.remove_child(old)
		old.queue_free()
	for order in _marches:
		var button : Button = Button.new()
		var is_own : bool = _view.regions[order.to].lord == _view.you
		button.text = "✕  %d from %s %s %s" % [order.soldiers, _view.regions[order.from].name, "move to" if is_own else "raid" if order.raids else "take", _view.regions[order.to].name]
		button.tooltip_text = "Call this march off"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(func() -> void:
			_marches.erase(order)
			_show_marches())
		_planned.add_child(button)
	marches_changed.emit(_marches)
	_show_target()
