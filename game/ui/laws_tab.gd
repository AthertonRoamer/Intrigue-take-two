class_name LawsTab
extends VBoxContainer

##What the lord forbids: trade with the lands of other lords.

@onready var _bans_label : StatLabel = %BansLabel
@onready var _bans : VBoxContainer = %Bans
@onready var _banned_by : Label = %BannedBy

var _lord : Dictionary = {} #as the server last sent it
var _ban : Dictionary = {} #id of each other lord -> CheckButton


func show_view(view : Dictionary) -> void:
	_lord = view.lords[view.you]
	var banned_by : Array = []
	for id : int in view.lords.size():
		if id == view.you:
			continue
		if not _ban.has(id):
			_ban[id] = CheckButton.new()
			_ban[id].text = view.lords[id].name
			_ban[id].tooltip_text = "Forbid trade between your land and that of %s. Switch it off to allow it again" % view.lords[id].name
			_bans.add_child(_ban[id])
		_ban[id].button_pressed = _lord.bans.has(id)
		if view.lords[id].bans.has(view.you):
			banned_by.append(view.lords[id].name)
	_bans_label.markup = "{Trade bans|Ban trade with}:" if not _ban.is_empty() else "There is nobody to {Trade bans|ban trade} with"
	_banned_by.text = "Trade with you is banned by %s" % ", ".join(banned_by)
	_banned_by.visible = not banned_by.is_empty()


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	for id : int in _ban:
		if _ban[id].button_pressed != _lord.bans.has(id):
			orders.append(Orders.set_ban(id, _ban[id].button_pressed))
	return orders
