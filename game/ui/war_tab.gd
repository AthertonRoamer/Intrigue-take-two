class_name WarTab
extends VBoxContainer

##What the lord can do about war: how many soldiers to keep and what to pay them in each town, which ones to send home, and where to send the others: one region at a time, or further along roads. The map picks the region they go to, and
##shows the marches planned here.

const MOST_PLANNED_HEIGHT : float = 48.0 #pixels, so a long list of marches leaves room for the season report

signal marches_changed(marches : Array[Dictionary]) #the orders planned so far

@onready var _soldiers : SpinBox = %Soldiers
@onready var _wage : SpinBox = %Wage
@onready var _wages : GridContainer = %TownWages
@onready var _cost : StatLabel = %Cost
@onready var _town_scroll : ScrollContainer = %TownScroll
@onready var _keep : GridContainer = %Keep
@onready var _army : StatLabel = %Army
@onready var _target : StatLabel = %Target
@onready var _from : OptionButton = %From
@onready var _count : SpinBox = %Count
@onready var _take : Button = %Take
@onready var _raid : Button = %Raid
@onready var _planned_scroll : ScrollContainer = %PlannedScroll
@onready var _planned : VBoxContainer = %Planned

var _view : Dictionary = {}
var _lord : Dictionary = {} #as the server last sent it
var _region : int = -1 #where the next march goes
var _marches : Array[Dictionary] = []
var _kept : Dictionary = {} #region -> SpinBox with the soldiers to go on paying there
var _wage_in : Dictionary = {} #town -> SpinBox with the wage for those who come from there
var _serving : Dictionary = {} #the same with how many serve already
var _balancing : bool = false #while the numbers are made to fit each other


func _ready() -> void:
	_soldiers.max_value = Orders.MOST_SOLDIERS
	_wage.step = Armies.WAGE_STEP
	_count.max_value = Orders.MOST_SOLDIERS
	for number : SpinBox in [_soldiers, _wage, _count]:
		number.select_all_on_focus = true
	_soldiers.value_changed.connect(func(_value : float) -> void: _spread())
	_wage.value_changed.connect(func(_value : float) -> void: _pay_all_the_same())
	_from.item_selected.connect(func(_item : int) -> void: _suggest_count())
	_take.pressed.connect(func() -> void: _plan(false))
	_raid.pressed.connect(func() -> void: _plan(true))


func show_view(view : Dictionary) -> void:
	_view = view
	_lord = view.lords[view.you]
	_marches.clear()
	_list_regions()
	_list_towns()
	_balancing = true
	_soldiers.min_value = 0
	_soldiers.value = _lord.soldiers_wanted
	_wage.max_value = Orders.HIGHEST_LIMIT
	_wage.value = _lord.wage
	_balancing = false
	_spread()
	var stats : Dictionary = view.stats.lords[view.you]
	_army.markup = "{Soldiers|You have} %d, %d with {Geared|war gear}, %d {Mounted|on horses}, {Strength|strength} %.0f\n{War Gear stored|War gear in store}: %.1f, {Horses stored|horses}: %.1f. Buy them in the Economy tab" % [
			stats.soldiers, stats.geared, stats.mounted, stats.strength, stats.stockpile[Goods.GEAR], stats.stockpile[Goods.HORSE]]
	_show_marches()


func show_region(region : int) -> void:
	_region = region
	_show_target()


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for number : SpinBox in _kept.values() + [_soldiers, _wage] + _wage_in.values():
		if number.get_line_edit().has_focus(): #(the others may still hold old text)
			number.apply() #what was typed counts, also without Enter
	if int(_soldiers.value) != _lord.soldiers_wanted or _wage.value != _lord.wage \
			or _wage_in.keys().any(func(town : int) -> bool: return _wage_in[town].value != _view.towns[town].wage):
		var wages : Array = _wage_in.values().map(func(number : SpinBox) -> float: return number.value)
		var usual : float = _wage.value if wages.is_empty() else minf(_wage.value, wages.max()) #so no coins are kept back for a wage nobody gets
		orders.append(Orders.set_army(int(_soldiers.value), usual))
		for town : int in _wage_in:
			if _wage_in[town].value != usual:
				orders.append(Orders.set_wage(town, _wage_in[town].value))
	for region : int in _kept:
		if _sent_home(region) > 0:
			orders.append(Orders.send_home(region, _sent_home(region)))
	return orders + _marches


##The wage of each of the lord's towns.
func _list_towns() -> void:
	for old in _wages.get_children():
		_wages.remove_child(old)
		old.queue_free()
	_wage_in.clear()
	_serving.clear()
	for agent : Dictionary in _view.agents:
		if agent.job == Jobs.SOLDIER:
			_serving[agent.town] = _serving.get(agent.town, 0) + 1
	for town : int in _view.towns.size():
		if _view.towns[town].lord != _view.you:
			continue
		var title : Label = Label.new()
		title.text = _view.towns[town].name
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.clip_text = true
		title.add_theme_font_size_override("font_size", 13)
		_wages.add_child(title)
		var number : SpinBox = SpinBox.new()
		number.step = Armies.WAGE_STEP
		number.max_value = Orders.HIGHEST_LIMIT
		number.value = _view.towns[town].wage
		number.select_all_on_focus = true
		for control : Control in [title, number, number.get_line_edit()]:
			control.mouse_filter = MOUSE_FILTER_STOP
			control.tooltip_text = "Wage for soldiers who come from %s. %d of them serve you now" % [_view.towns[town].name, _serving.get(town, 0)]
		number.value_changed.connect(func(_value : float) -> void: _change_wage())
		_wages.add_child(number)
		_wage_in[town] = number


func _change_wage() -> void:
	if not _balancing:
		_show_cost()


func _pay_all_the_same() -> void:
	if _balancing:
		return
	_balancing = true
	for number : SpinBox in _wage_in.values():
		number.value = _wage.value
	_balancing = false
	_show_cost()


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
	var is_choosing : bool = _kept.keys().any(func(region : int) -> bool: return _sent_home(region) > 0)
	if is_choosing and not _keep.visible:
		_town_scroll.scroll_vertical = 0 #that's where it appears
	_keep.visible = is_choosing
	_show_cost()
	_show_target()


##No wage can go beyond what the coffers hold for all the soldiers wanted.
func _show_cost() -> void:
	var coffers : float = _view.stats.lords[_view.you].coffers
	var highest : float = Armies.highest_wage(coffers, int(_soldiers.value))
	var was_balancing : bool = _balancing
	_balancing = true
	for number : SpinBox in [_wage] + _wage_in.values():
		number.max_value = highest
	_balancing = was_balancing
	var top : float = 0.0
	var due : float = 0.0
	var serving : int = 0
	for town : int in _wage_in:
		top = maxf(top, _wage_in[town].value)
		due += _wage_in[town].value * _serving.get(town, 0)
		serving += _serving.get(town, 0)
	_cost.markup = "{Wages} next season: %d coins for the %d you have, and\nat most %d for %d. Your {Coffers|coffers} hold %d%s" % [roundi(due), serving, roundi(top * _soldiers.value), int(_soldiers.value), roundi(coffers),
			"\nChoose who you go on paying:" if _keep.visible else ""]


func _show_target() -> void:
	var sources : Array = []
	if _region >= 0:
		sources = range(_view.regions.size()).filter(func(region : int) -> bool: return _free_for_target(region) > 0)
	_from.clear()
	for region : int in sources:
		_from.add_item("%d%s in %s" % [_free_for_target(region), "" if _can_reach(region, _region) else " on horses", _view.regions[region].name], region)
	for control : Control in [_from, _count, _take, _raid]:
		control.visible = not sources.is_empty()
	if _region < 0:
		_target.markup = "Click a region on the map to send soldiers there"
		return
	var target : Dictionary = _view.regions[_region]
	var is_own : bool = target.lord == _view.you
	_target.markup = "%s, {Ruled by|ruled by} %s\n{Guards}: %d, %d {Hungry soldiers|hungry}, %d {Mounted|on horses}, {Strength|strength} %.0f%s" % [target.name, "you" if is_own else _view.lords[target.lord].name,
			target.soldiers, target.hungry_soldiers, target.mounted, target.strength, "\nYou have no soldiers to send who can get there in a season" if sources.is_empty() else ""]
	_take.text = "Move" if is_own else "Take"
	_take.tooltip_text = "Station them there" if is_own else "It becomes yours, if you win and at least %d soldiers are left" % _view.fewest_to_take
	_raid.visible = _raid.visible and not is_own
	_suggest_count()


##Roads let soldiers get further than the next region, unless another lord's soldiers stand in the way, and horses take them further still.
func _can_reach(from : int, to : int, legs : int = 1) -> bool:
	var blocked : Dictionary = {}
	for other : int in _view.regions.size():
		if _view.regions[other].soldiers > 0 and _view.regions[other].lord != _view.you:
			blocked[other] = true
	var roads : Array = _view.regions.map(func(each : Dictionary) -> int: return each.road)
	return not Roads.march_way(from, to, _view.size, roads, blocked, GameSettings.new(), legs).is_empty()


##Soldiers in a region who could still be sent to the one picked on the map. Only those on horses get there if it is far.
func _free_for_target(region : int) -> int:
	if _free_in(region) <= 0 or _can_reach(region, _region):
		return _free_in(region)
	if not _can_reach(region, _region, GameSettings.new().horse_march):
		return 0
	var riding : int = _marches.reduce(func(sum : int, order : Dictionary) -> int:
		return sum + order.soldiers if order.from == region and not _can_reach(region, order.to) else sum, 0)
	return mini(_free_in(region), _view.regions[region].mounted - riding)


##Soldiers of the lord in a region who have no march planned.
func _free_in(region : int) -> int:
	if _view.regions[region].lord != _view.you:
		return 0
	return _view.regions[region].soldiers - _sent_home(region) - _marching_from(region)


func _marching_from(region : int) -> int:
	return _marches.reduce(func(sum : int, order : Dictionary) -> int: return sum + order.soldiers if order.from == region else sum, 0)


func _suggest_count() -> void:
	if _from.item_count > 0:
		_count.max_value = _free_for_target(_from.get_selected_id())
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
	_planned_scroll.custom_minimum_size.y = minf(_planned.get_combined_minimum_size().y, MOST_PLANNED_HEIGHT)
	marches_changed.emit(_marches)
	_show_target()
