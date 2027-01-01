class_name EconomyOverview
extends HBoxContainer

##How every town is doing, every lord's land, and the whole world: a row for each, and more about the one that is clicked.

@onready var _table : StatsTable = %Economies
@onready var _info : StatLabel = %EconomyInfo

var _titles : Array[String] = []
var _reports : Array[EconomyReport] = []
var _selected : int = 0 #row. The rows stay the same as long as no town changes hands


func _ready() -> void:
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_table.item_selected.connect(func() -> void: _select(_table.get_selected().get_index()))


##Your own land comes first, then the others', and the whole world last.
func show_view(view : Dictionary) -> void:
	_titles.clear()
	_reports.clear()
	var people_of : Dictionary = EconomyReport.group_people(view)
	var rows : Array = []
	var lords : Array = range(view.lords.size())
	lords.sort_custom(func(a : int, b : int) -> bool: return a == view.you if view.you in [a, b] else a < b)
	for lord : int in lords:
		var towns : Array = range(view.towns.size()).filter(func(town : int) -> bool: return view.towns[town].lord == lord)
		if towns.is_empty():
			continue
		rows.append(_add_row("All together", view.lords[lord].name, EconomyReport.new(view, people_of, towns)))
		for town : int in towns:
			rows.append(_add_row(view.towns[town].name, view.lords[lord].name, EconomyReport.new(view, people_of, [town])))
	rows.append(_add_row("Whole world", "", EconomyReport.new(view, people_of, range(view.towns.size()))))
	_table.fill(["Town", "Lord", "Health", "Hungry", "Who is hungry", "Coins each", "Coins change", "Earned each", "Best paid", "With tools", "Grain left over", "Iron left over",
			"Grain price", "Iron price"], rows)
	_table.get_root().get_child(mini(_selected, rows.size() - 1)).select(0)


func _add_row(title : String, lord : String, report : EconomyReport) -> Array:
	_titles.append(title if lord == "" else "%s (%s)" % [title, lord])
	_reports.append(report)
	var best : int = report.best_paid()
	return [title, lord, report.health(), "%d of %d" % [report.hungry, report.people], report.who_is_hungry(), report.coins_each(), _change(report.coins_each(), report.coins_before), report.earned_each(),
			"nobody" if best == Jobs.NONE else Jobs.NAMES[best], "%d%%" % roundi(report.equipped_share() * 100.0),
			report.produced[Goods.GRAIN] - report.consumed[Goods.GRAIN], report.produced[Goods.IRON] - report.consumed[Goods.IRON],
			_price(report, Goods.GRAIN), _price(report, Goods.IRON)]


func _select(row : int) -> void:
	_selected = row
	_info.markup = _reports[row].describe(_titles[row])


func _price(report : EconomyReport, good : int) -> String:
	return "%.1f (%s)" % [report.price[good], _change(report.price[good], report.price_before[good])] if report.seasons_ago > 0 else "%.1f" % report.price[good]


func _change(now : float, before : float) -> String:
	return "%+d%%" % roundi(EconomyReport.change(now, before) * 100.0) if before > 0.0 else "-"
