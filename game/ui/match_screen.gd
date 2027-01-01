class_name MatchScreen
extends Control

##The main screen: the lord's menu on the left, the map and the debug tables on the right. It shows the last view the server sent, gathers the
##orders the player plans, and sends them when they end the season.

const SEASONS : Array[String] = ["Spring", "Summer", "Autumn", "Winter"]

@export var current_match : Match

@onready var _season : StatLabel = %Season
@onready var _summary : StatLabel = %Summary
@onready var _tabs : TabContainer = %Tabs
@onready var _map_editor : MapEditor = %MapEditor
@onready var _economy : EconomyTab = %Economy
@onready var _war : WarTab = %War
@onready var _laws : LawsTab = %Laws
@onready var _invest : InvestTab = %Invest
@onready var _equipment : EquipmentTab = %EquipmentTab
@onready var _report : Label = %Report
@onready var _status : Label = %Status
@onready var _end_season : Button = %EndSeason
@onready var _map : MapView = %Map
@onready var _trips : HBoxContainer = %Trips
@onready var _trips_info : Label = %TripsInfo
@onready var _details : DebugDetails = %Details

var _view : Dictionary


func _ready() -> void:
	current_match.view_received.connect(_show_view)
	current_match.waiting_changed.connect(_show_waiting)
	_map.region_selected.connect(_details.show_region)
	_map.region_selected.connect(_war.show_region)
	_map.region_selected.connect(_invest.show_region)
	_invest.roads_changed.connect(_map.show_planned_roads)
	_war.marches_changed.connect(_map.show_marches)
	_map.points_selected.connect(_on_points_selected)
	_laws.marking_changed.connect(func(on : bool) -> void: _map.selecting = on)
	%ShowTrips.toggled.connect(_show_trips)
	_end_season.disabled = true #until the first view


func _show_view(view : Dictionary) -> void:
	_view = view
	var lord : Dictionary = view.lords[view.you]
	var stats : Dictionary = view.stats.lords[view.you]
	_season.markup = "%s, year %d ({Season|season} %d)" % [SEASONS[(view.season - 1) % 4], (view.season - 1) / 4 + 1, view.season]
	_summary.markup = "%s\n{Coffers}: %d coins\n{People}: %d, {Sentiment|sentiment} %d%%" % [lord.name, roundi(stats.coffers), stats.people, roundi(stats.sentiment * 100.0)]
	_economy.show_view(view)
	_war.show_view(view)
	_laws.show_view(view)
	_invest.show_view(view)
	_equipment.show_view(view)
	_tabs.set_tab_hidden(_tabs.get_tab_idx_from_control(_equipment), not view.loans_on)
	_report.text = "\n".join(view.report)
	_map.show_view(view)
	_trips_info.text = _map.describe_trips()
	_details.show_view(view)
	_status.text = ""
	_end_season.disabled = false
	_show_setup(view.map_editor)


##Before the game starts, the map editor takes the place of the lord's menu.
func _show_setup(editor : int) -> void:
	var editing : bool = editor == _view.you
	_trips.visible = editor == World.NOBODY
	_tabs.visible = editor == World.NOBODY
	_map_editor.visible = editing
	_map.selecting = editing or _laws.is_marking()
	_end_season.text = "End season" if editor == World.NOBODY else "Start game"
	if editor != World.NOBODY:
		_summary.markup = _view.lords[_view.you].name
		_report.text = ""
		if not editing:
			_end_season.disabled = true
			_status.text = "%s can edit the map, and starts the game" % _view.lords[editor].name


func _show_trips(on : bool) -> void:
	_map.showing_trips = on
	_trips_info.visible = on


func _show_waiting(names : Array) -> void:
	_status.text = "Waiting for %s" % ", ".join(names)


func _on_points_selected(points : Array[int]) -> void:
	if _view.map_editor == World.NOBODY:
		_laws.mark(_view, points)
	else:
		_map_editor.paint(_view, points)
	_map.show_view(_view)
	_details.show_view(_view)


func _on_end_season_pressed() -> void:
	_end_season.disabled = true
	if _view.map_editor != World.NOBODY:
		current_match.start_game(_map_editor.land_of(_view))
		return
	current_match.end_season(_view.season, _economy.planned_orders() + _war.planned_orders() + _laws.planned_orders() + _invest.planned_orders() + _equipment.planned_orders())


func _on_quit_pressed() -> void:
	current_match.leave()
