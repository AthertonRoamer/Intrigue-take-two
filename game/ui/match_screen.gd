class_name MatchScreen
extends Control

##The main screen: the lord's menu on the left, the map and the debug tables on the right. It shows the last view the server sent, gathers the
##orders the player plans, and sends them when they end the season.

const SEASONS : Array[String] = ["Spring", "Summer", "Autumn", "Winter"]

@export var current_match : Match

@onready var _season : StatLabel = %Season
@onready var _summary : StatLabel = %Summary
@onready var _economy : EconomyTab = %Economy
@onready var _report : Label = %Report
@onready var _status : Label = %Status
@onready var _end_season : Button = %EndSeason
@onready var _map : MapView = %Map
@onready var _details : DebugDetails = %Details

var _view : Dictionary


func _ready() -> void:
	current_match.view_received.connect(_show_view)
	current_match.waiting_changed.connect(_show_waiting)
	_map.region_selected.connect(_details.show_region)
	_end_season.disabled = true #until the first view


func _show_view(view : Dictionary) -> void:
	_view = view
	var lord : Dictionary = view.lords[view.you]
	var stats : Dictionary = view.stats.lords[view.you]
	_season.markup = "%s, year %d ({Season|season} %d)" % [SEASONS[(view.season - 1) % 4], (view.season - 1) / 4 + 1, view.season]
	_summary.markup = "%s\n{Coffers}: %d coins\n{People}: %d, {Sentiment|sentiment} %d%%" % [lord.name, roundi(stats.coffers), stats.people, roundi(stats.sentiment * 100.0)]
	_economy.show_view(view)
	_report.text = "\n".join(view.report)
	_map.show_view(view)
	_details.show_view(view)
	_status.text = ""
	_end_season.disabled = false


func _show_waiting(names : Array) -> void:
	_status.text = "Waiting for %s" % ", ".join(names)


func _on_end_season_pressed() -> void:
	_end_season.disabled = true
	current_match.end_season(_view.season, _economy.planned_orders())


func _on_quit_pressed() -> void:
	current_match.leave()
