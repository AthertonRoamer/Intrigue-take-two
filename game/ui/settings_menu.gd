class_name SettingsMenu
extends Control

##The settings page of the start menu, which puts its Back button over it. Changes are saved at once.

var options_path : String = MatchOptions.PATH

@onready var _map_editing : CheckButton = %MapEditing


func _ready() -> void:
	_map_editing.button_pressed = MatchOptions.load_from(options_path).map_editing
	_map_editing.toggled.connect(func(_on : bool) -> void: _save())


func _save() -> void:
	var options : MatchOptions = MatchOptions.new()
	options.map_editing = _map_editing.button_pressed
	options.save_to(options_path)


func is_on_first_screen() -> bool: #there is only one, so the start menu always shows its Back button
	return true
