class_name WarTab
extends VBoxContainer

##What the lord can do about war: how many soldiers to keep and what to pay them, which ones to send home, and where to send the others. The map picks the region they go to, and
##shows the marches planned here.

signal marches_changed(marches : Array[Dictionary]) #the orders planned so far

@onready var _soldiers : SpinBox = %Soldiers
@onready var _wage : SpinBox = %Wage
@onready var _cost : StatLabel = %Cost
@onready var _keep_scroll : ScrollContainer = %KeepScroll
@onready var _keep : GridContainer = %Keep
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
var _kept : Dictionary = {} #region -> SpinBox with the soldiers to go on paying there
var _balancing : bool = false #while the numbers are made to fit each other


func _ready() -> void:
	_soldiers.max_value = Orders.MOST_SOLDIERS
	_wage.step = Armies.WAGE_STEP
	_count.max_value = Orders.MOST_SOLDIERS
	for number : SpinBox in [_soldiers, _wage, _count]:
		number.select_all_on_focus = true
	_soldiers.value_changed.connect(func(_value : float) -> void: _spread())
	_wage.value_changed.connect(func(_value : float) -> void: _show_cost())
	_from.item_selected.connect(func(_item : int) -> void: _suggest_count())
	_take.pressed.connect(func() -> void: _plan(false))
	_raid.pressed.connect(func() -> void: _plan(true))


func show_view(view : Dictionary) -> void:
	_view = view
	_lord = view.lords[view.you]
	_marches.clear()
	_list_regions()
	_balancing = true
	_soldiers.min_value = 0
	_soldiers.value = _lord.soldiers_wanted
	_balancing = false
	_wage.max_value = Orders.HIGHEST_LIMIT
	_wage.value = _lord.wage
	_spread()
	var stats : Dictionary = view.stats.lords[view.you]
	_army.markup = "{Soldiers|You have} %d, %d with {Geared|war gear}, {Strength|strength} %.0f\n{Wages} cost %d coins last season.\n{War Gear stored|War gear in store}: %.1f. Buy it in the Economy tab" % [
			stats.soldiers, stats.geared, stats.strength, roundi(stats.wages), stats.stockpile[Goods.GEAR]]
	_show_marches()


func show_region(region : int) -> void:
	_region = region
	_show_target()


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for number : SpinBox in _kept.values() + [_soldiers, _wage]:
		if number.get_line_edit().has_focus(): #(the others may still hold old text)
			number.apply() #what was typed counts, also without Enter
	if int(_soldiers.value) != _lord.soldiers_wanted or _wage.value != _lord.wage:
		orders.append(Orders.set_army(int(_soldiers.value), _wage.value))
	for region : int in _kept:
		if _sent_home(region) > 0:
			orders.append(Orders.send_home(region, _sent_home(region)))
	return orders + _marches


##A row for every region with soldiers, to say how many of them to go on paying.
func _list_regions() -> void:
	for old in _keep.get_children():
		_keep.remove_child(old)
		old.queue_free()
	_kept.clear()
	for region : int in _view.regions.size():
		var here : int = _view.regions[region].soldiers
		if _view.regions[region].lord != _view.you or here == 0:
			continue
		var title : Label = Label.new()
		title.text = "%s, of %d" % [_view.regions[region].name, here]
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 13)
		_keep.add_child(title)
		var number : SpinBox = SpinBox.new()
		number.max_value = here
		number.value = here
		number.select_all_on_focus = true
		number.value_changed.connect(func(_value : float) -> void: _add_up())
		_keep.add_child(number)
		_kept[region] = number


func _sent_home(region : int) -> int:
	return int(_kept[region].max_value - _kept[region].value) if _kept.has(region) else 0


func _count_kept() -> int:
	return _kept.values().reduce(func(sum : int, number : SpinBox) -> int: return sum + int(number.value), 0)


##Makes the regions fit the number of soldiers wanted. If that is fewer than there are, the largest groups shrink first.
func _spread() -> void:
	if _balancing:
		return
	_balancing = true
	while _count_kept() > int(_soldiers.value):
		var shrinking : Array = _kept.values().filter(func(number : SpinBox) -> bool: return number.value > number.min_value)
		shrinking.reduce(func(most : SpinBox, number : SpinBox) -> SpinBox: return number if number.value > most.value else most).value -= 1
	while _count_kept() < int(_soldiers.value):
		var growing : Array = _kept.values().filter(func(number : SpinBox) -> bool: return number.value < number.max_value)
		if growing.is_empty():
			break #the rest have to volunteer
		growing[0].value += 1
	_balancing = false
	_show_keeping()


##Makes the number of soldiers wanted fit the regions.
func _add_up() -> void:
	if _balancing:
		return
	_balancing = true
	_soldiers.value = _count_kept()
	_balancing = false
	_show_keeping()


func _show_keeping() -> void:
	_keep_scroll.visible = _kept.keys().any(func(region : int) -> bool: return _sent_home(region) > 0)
	_show_cost()
	_show_target()


##The wage can't go beyond what the coffers hold for all the soldiers wanted.
func _show_cost() -> void:
	var coffers : float = _view.stats.lords[_view.you].coffers
	_wage.max_value = Armies.highest_wage(coffers, int(_soldiers.value))
	_cost.markup = "%d × %s = %d of the %d coins in your {Coffers|coffers}%s" % [int(_soldiers.value), _wage.value, roundi(_soldiers.value * _wage.value), roundi(coffers),
			"\nChoose who you go on paying:" if _keep_scroll.visible else ""]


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
	_target.markup = "%s, {Ruled by|ruled by} %s\n{Guards}: %d, %d {Hungry soldiers|hungry}, {Strength|strength} %.0f%s" % [target.name, "you" if is_own else _view.lords[target.lord].name,
			target.soldiers, target.hungry_soldiers, target.strength, "\nYou have no soldiers to send" if sources.is_empty() else ""]
	_take.text = "Move" if is_own else "Take"
	_take.tooltip_text = "Station them there" if is_own else "It becomes yours, if you win and at least %d soldiers are left" % _view.fewest_to_take
	_raid.visible = _raid.visible and not is_own
	_suggest_count()


##Soldiers of the lord in a region who have no march planned.
func _free_in(region : int) -> int:
	if _view.regions[region].lord != _view.you:
		return 0
	return _view.regions[region].soldiers - _sent_home(region) - _marching_from(region)


func _marching_from(region : int) -> int:
	return _marches.reduce(func(sum : int, order : Dictionary) -> int: return sum + order.soldiers if order.from == region else sum, 0)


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
	for region : int in _kept: #whoever marches has to be paid
		_kept[region].min_value = _marching_from(region)
	_soldiers.min_value = _marches.reduce(func(sum : int, order : Dictionary) -> int: return sum + order.soldiers, 0)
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
