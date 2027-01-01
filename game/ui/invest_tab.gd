class_name InvestTab
extends VBoxContainer

##What the lord pays for every season so his people earn more later: better land and lessons.

const TRADES : Array[String] = ["Farming", "Mining", "Trading", "Smithing"] #by civil job

@onready var _rows : GridContainer = %Investments
@onready var _explanation : StatLabel = %InvestmentsLabel

var _settings : GameSettings = GameSettings.new()
var _lord : Dictionary = {} #as the server last sent it
var _left_after_wages : float = 0.0 #coins
var _squares : Dictionary = {} #by job: SpinBox
var _people : Dictionary = {} #by job: SpinBox
var _possible : Dictionary = {} #SpinBox -> Label


func _ready() -> void:
	for job in Places.JOBS:
		_squares[job] = _add_row("{Better land|%s}" % ("Improve fields" if job == Jobs.FARMER else "Improve mines"), Investments.improvement_cost(job, _settings))
	for job in Jobs.CIVIL:
		_people[job] = _add_row("{Apprenticeships|Teach %s}" % TRADES[job].to_lower(), _settings.lesson_cost)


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
	_lord = view.lords[view.you]
	_left_after_wages = maxf(view.stats.lords[view.you].coffers - _lord.soldiers_wanted * _lord.top_wage, 0.0)
	for job in Places.JOBS:
		_squares[job].value = _lord.improvements[job]
		_possible[_squares[job]].text = str(view.improvable[job])
	for job in Jobs.CIVIL:
		_people[job].value = _lord.apprenticeships[job]
		_possible[_people[job]].text = str(view.lessons[job])
	_show_cost()


func _show_cost() -> void:
	var most : float = 0.0
	for job in Places.JOBS:
		most += _squares[job].value * Investments.improvement_cost(job, _settings)
	for job in Jobs.CIVIL:
		most += _people[job].value * _settings.lesson_cost
	_explanation.markup = "{Investments} cost up to %d coins at the end of every season.\nYour {Coffers|coffers} hold %d more than the next wages take.\nEvery coin goes to your own people." % [most, _left_after_wages]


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
	return orders
