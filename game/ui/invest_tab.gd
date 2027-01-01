class_name InvestTab
extends VBoxContainer

##What the lord pays for every season so his people earn more later: better land and lessons. And roads, each built once. The map picks the region for
##them, and shows the ones planned here.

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
var _roads : Array[Vector2i] = [] #planned: region, way
var _left_after_wages : float = 0.0 #coins
var _squares : Dictionary = {} #by job: SpinBox
var _people : Dictionary = {} #by job: SpinBox
var _possible : Dictionary = {} #SpinBox -> Label


func _ready() -> void:
	for job in Places.JOBS:
		_squares[job] = _add_row("{Better land|%s}" % ("Improve fields" if job == Jobs.FARMER else "Improve mines"), Investments.improvement_cost(job, _settings))
	for job in Jobs.CIVIL:
		_people[job] = _add_row("{Apprenticeships|Teach %s}" % TRADES[job].to_lower(), _settings.lesson_cost)


	for way : int in _road_choices:
		_road_choices[way].toggled.connect(_plan_road.bind(way))


func _add_row(markup : String, cost : float) -> SpinBox:
	var title : StatLabel = StatLabel.new()
	title.markup = markup
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number : SpinBox = SpinBox.new()
	number.max_value = Orders.MOST_SOLDIERS
	number.select_all_on_focus = true
	number.value_changed.connect(func(_value : float) -> void: _show_cost())
	var cost_label : Label = Label.new()
	cost_label.text = "%d" % cost
	var possible : Label = Label.new()
	for label : Label in [cost_label, possible]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_font_size_override("font_size", 13)
	title.add_theme_font_size_override("normal_font_size", 13)
	for control : Control in [title, number, cost_label, possible]:
		_rows.add_child(control)
	_possible[number] = possible
	return number


func show_view(view : Dictionary) -> void:
	_view = view
	_lord = view.lords[view.you]
	_left_after_wages = maxf(view.stats.lords[view.you].coffers - _lord.soldiers_wanted * _lord.top_wage, 0.0)
	for job in Places.JOBS:
		_squares[job].value = _lord.improvements[job]
		_possible[_squares[job]].text = str(view.improvable[job])
	for job in Jobs.CIVIL:
		_people[job].value = _lord.apprenticeships[job]
		_possible[_people[job]].text = str(view.lessons[job])
	_roads.clear()
	_show_roads()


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
	var most : float = 0.0
	for job in Places.JOBS:
		most += _squares[job].value * Investments.improvement_cost(job, _settings)
	for job in Jobs.CIVIL:
		most += _people[job].value * _settings.lesson_cost
	var for_roads : String = ", %s %d once" % ["1 road" if _roads.size() == 1 else "%d roads" % _roads.size(), roundi(_roads.size() * _settings.road_cost)] if not _roads.is_empty() else ""
	_explanation.markup = "{Investments}: up to %d coins every season%s.\nYour {Coffers|coffers} hold %d more than the next wages take." % [most, for_roads, _left_after_wages]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for number : SpinBox in _possible:
		if number.get_line_edit().has_focus(): #(the others may still hold old text)
			number.apply() #what was typed counts, also without Enter
	for job in Places.JOBS:
		if int(_squares[job].value) != _lord.improvements[job]:
			orders.append(Orders.set_improvements(job, int(_squares[job].value)))
	for job in Jobs.CIVIL:
		if int(_people[job].value) != _lord.apprenticeships[job]:
			orders.append(Orders.set_apprenticeships(job, int(_people[job].value)))
	for plan in _roads:
		orders.append(Orders.build_road(plan.x, plan.y))
	return orders
