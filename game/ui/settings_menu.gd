class_name SettingsMenu
extends Control

##The settings page of the start menu, which puts its Back button over it. Changes are saved at once.

var options_path : String = MatchOptions.PATH

@onready var _map_editing : CheckButton = %MapEditing
@onready var _computer_lords : SpinBox = %ComputerLords
@onready var _three_lord_map : OptionButton = %ThreeLordMap


func _ready() -> void:
	var options : MatchOptions = MatchOptions.load_from(options_path)
	_map_editing.button_pressed = options.map_editing
	_computer_lords.max_value = NpcLord.NAMES.size()
	_computer_lords.value = options.computer_lords
	for map_name in HomeLands.NAMES:
		_three_lord_map.add_item(map_name)
	_three_lord_map.select(options.three_lord_map)
	_map_editing.toggled.connect(func(_on : bool) -> void: _save())
	_computer_lords.value_changed.connect(func(_count : float) -> void: _save())
	_three_lord_map.item_selected.connect(func(_map : int) -> void: _save())


func _save() -> void:
	var options : MatchOptions = MatchOptions.new()
	options.map_editing = _map_editing.button_pressed
	options.computer_lords = int(_computer_lords.value)
	options.three_lord_map = _three_lord_map.selected
	options.save_to(options_path)


func is_on_first_screen() -> bool: #there is only one, so the start menu always shows its Back button
	return true
