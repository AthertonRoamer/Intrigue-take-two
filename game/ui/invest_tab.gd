class_name InvestTab
extends VBoxContainer

##What the lord pays for every season so his people earn more later: better land and lessons. And roads, each built once. The map picks the region for
##them, and shows the planned ones. Builders make the land better and the roads.

signal roads_changed(plans : Array[Vector2i]) #region and way of each planned so far

const TRADES : Array[String] = ["Farming", "Mining", "Trading", "Smithing"] #by civil job

@onready var _rows : GridContainer = %Investments
@onready var _road_title : StatLabel = %RoadTitle
@onready var _road_choices : Dictionary = {Roads.LEFT_RIGHT: %RoadLeftRight, Roads.UP_DOWN: %RoadUpDown}
@onready var _explanation : StatLabel = %InvestmentsLabel

var _settings : GameSettings = GameSettings.new()
var _lord : Dictionary = {} #as the server last sent it
var _view : Dictionary = {}
var _region : int = -1 #where a road would go
var _roads : Array[Vector2i] = [] #planned, whether builders have started or not: region, way
var _fee : float = 0.0 #coins for a builder for a season
var _left_after_wages : float = 0.0 #coins
var _limit : SpinBox #the most to pay a builder
var _squares : Dictionary = {} #by job: SpinBox
var _people : Dictionary = {} #by job: SpinBox
var _possible : Dictionary = {} #SpinBox -> Label
var _costs : Dictionary = {} #the same


func _ready() -> void:
	_limit = _add_row("{Builder limit|Pay a builder up to}")
	_limit.step = 0.5
	for job in Builders.JOBS:
		_squares[job] = _add_row("{Better land|%s}" % ("Improve fields" if job == Jobs.FARMER else "Improve mines"))
	for job in Jobs.CIVIL:
		_people[job] = _add_row("{Apprenticeships|Teach %s}" % TRADES[job].to_lower())
	for way : int in _road_choices:
		_road_choices[way].toggled.connect(_plan_road.bind(way))


func _add_row(markup : String) -> SpinBox:
	var title : StatLabel = StatLabel.new()
	title.markup = markup
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number : SpinBox = SpinBox.new()
	number.max_value = Orders.MOST_SOLDIERS
	number.select_all_on_focus = true
	number.value_changed.connect(func(_value : float) -> void: _show_cost())
	var cost_label : Label = Label.new()
	var possible : Label = Label.new()
	for label : Label in [cost_label, possible]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_font_size_override("font_size", 13)
	title.add_theme_font_size_override("normal_font_size", 13)
	for control : Control in [title, number, cost_label, possible]:
		_rows.add_child(control)
	_possible[number] = possible
	_costs[number] = cost_label
	return number


func show_view(view : Dictionary) -> void:
	_view = view
	_lord = view.lords[view.you]
	_left_after_wages = maxf(view.stats.lords[view.you].coffers - _lord.soldiers_wanted * _lord.top_wage, 0.0)
	_fee = _usual_fee()
	_limit.value = _lord.builder_limit
	_costs[_limit].text = "%.1f" % _fee
	_possible[_limit].text = str(view.stats.lords[view.you].builders)
	for job in Builders.JOBS:
		_costs[_squares[job]].text = str(roundi(Builders.needed(job, _settings) * _fee))
		_squares[job].value = _lord.improvements[job]
		_possible[_squares[job]].text = str(view.improvable[job])
	for job in Jobs.CIVIL:
		_costs[_people[job]].text = str(roundi(_settings.lesson_cost))
		_people[job].value = _lord.apprenticeships[job]
		_possible[_people[job]].text = str(view.lessons[job])
	_roads.assign(view.road_plans)
	_show_roads()


##What builders in the lord's own towns ask on average.
func _usual_fee() -> float:
	var own : Array = _view.towns.filter(func(town : Dictionary) -> bool: return town.lord == _view.you)
	return own.reduce(func(sum : float, town : Dictionary) -> float: return sum + town.builder_fee, 0.0) / maxi(own.size(), 1)


func show_region(region : int) -> void:
	_region = region
	if not _view.is_empty():
		_show_roads()


func _plan_road(is_wanted : bool, way : int) -> void:
	_roads.erase(Vector2i(_region, way))
	if is_wanted:
		_roads.append(Vector2i(_region, way))
	_show_roads()


##What the chosen region has and will have. A road that is there can't be taken away.
func _show_roads() -> void:
	var is_own : bool = _region >= 0 and _view.regions[_region].lord == _view.you
	_road_title.markup = "{Roads|Road} across %s" % _view.regions[_region].name if is_own else "{Roads}: click a region of yours"
	for way : int in _road_choices:
		var is_there : bool = is_own and _view.regions[_region].road & way != 0
		_road_choices[way].visible = is_own
		_road_choices[way].disabled = is_there
		_road_choices[way].set_pressed_no_signal(is_there or _roads.has(Vector2i(_region, way)))
	roads_changed.emit(_roads)
	_show_cost()


func _show_cost() -> void:
	var builders : int = _roads.size() * _settings.road_builders
	var lessons : float = 0.0
	for job in Builders.JOBS:
		builders += int(_squares[job].value) * Builders.needed(job, _settings)
	for job in Jobs.CIVIL:
		lessons += _people[job].value * _settings.lesson_cost
	_explanation.markup = "This takes %d {Builders|builders}, and at most %d coins.\nYour {Coffers|coffers} have %d more than the next wages take." % [builders, roundi(builders * _limit.value + lessons), _left_after_wages]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for number : SpinBox in _possible:
		if number.get_line_edit().has_focus(): #(the others may still hold old text)
			number.apply() #what was typed counts, also without Enter
	if not is_equal_approx(_limit.value, _lord.builder_limit):
		orders.append(Orders.set_builder_limit(_limit.value))
	for job in Builders.JOBS:
		if int(_squares[job].value) != _lord.improvements[job]:
			orders.append(Orders.set_improvements(job, int(_squares[job].value)))
	for job in Jobs.CIVIL:
		if int(_people[job].value) != _lord.apprenticeships[job]:
			orders.append(Orders.set_apprenticeships(job, int(_people[job].value)))
	for plan in _roads:
		if not _view.road_plans.has(plan):
			orders.append(Orders.build_road(plan.x, plan.y))
	for plan : Vector2i in _view.road_plans:
		if not _roads.has(plan):
			orders.append(Orders.build_road(plan.x, plan.y, false))
	return orders
