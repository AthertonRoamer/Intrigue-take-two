class_name LawsTab
extends VBoxContainer

##The lord's laws: what land costs those who work it, which lords nobody may trade with, and which land is protected.

signal marking_changed(on : bool) #whether clicks on the map mark protected land now

@onready var _land_tax : HSlider = %LandTax
@onready var _land_tax_label : StatLabel = %LandTaxLabel
@onready var _bans_label : StatLabel = %BansLabel
@onready var _bans : VBoxContainer = %Bans
@onready var _banned_by : Label = %BannedBy
@onready var _mark : CheckButton = %MarkProtected

var _lord : Dictionary = {} #as the server last sent it
var _ban : Dictionary = {} #id of each other lord -> CheckButton
var _protection : Dictionary = {} #location point -> whether it is to be protected from now on


func _ready() -> void:
	_mark.toggled.connect(marking_changed.emit)
	visibility_changed.connect(func() -> void: _mark.button_pressed = _mark.button_pressed and is_visible_in_tree())


func show_view(view : Dictionary) -> void:
	_lord = view.lords[view.you]
	_land_tax.value = roundf(_lord.land_tax * 100.0)
	_show_land_tax()
	_protection.clear()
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


func _show_land_tax() -> void:
	_land_tax_label.markup = "{Property tax}: %d%%, %.1f coins a square" % [_land_tax.value, _land_tax.value / 100.0 * _lord.land_value]


func _on_land_tax_value_changed(_value : float) -> void:
	_show_land_tax()


func is_marking() -> bool:
	return _mark.button_pressed


##Protects the lord's own land among these points, or opens it again if all of it is protected already. The view shows it until the next one comes.
func mark(view : Dictionary, points : Array[int]) -> void:
	var own : Array = points.filter(func(point : int) -> bool:
		return view.regions[point / World.POINTS_PER_REGION].lord == view.you and not _land(view, point).kind in [Land.BUILT, Land.DESERT])
	var protects : bool = own.any(func(point : int) -> bool: return not _land(view, point).is_protected)
	for point : int in own:
		if _land(view, point).is_protected != protects:
			_land(view, point).is_protected = protects
			if not _protection.erase(point): #(a second change undoes the first)
				_protection[point] = protects


func _land(view : Dictionary, point : int) -> Dictionary:
	return view.regions[point / World.POINTS_PER_REGION].points[point % World.POINTS_PER_REGION]


##The orders for the plans made here.
func planned_orders() -> Array:
	var orders : Array = []
	if not is_equal_approx(_land_tax.value / 100.0, _lord.land_tax):
		orders.append(Orders.set_land_tax(_land_tax.value / 100.0))
	for id : int in _ban:
		if _ban[id].button_pressed != _lord.bans.has(id):
			orders.append(Orders.set_ban(id, _ban[id].button_pressed))
	for protects : bool in [true, false]:
		var points : Array = _protection.keys().filter(func(point : int) -> bool: return _protection[point] == protects)
		if not points.is_empty():
			orders.append(Orders.protect(points, protects))
	return orders
