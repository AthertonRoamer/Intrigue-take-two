class_name MapView
extends Control

##Draws the regions with their location points, and tells which region is clicked, or with painting on, which points are. The mouse wheel zooms, and dragging with it held down pans.

signal region_selected(region : int)
signal point_painted(point : int)

const LAND_COLORS : Array[Color] = [Color("d9b650"), Color("8fb35f"), Color("3f6b3d"), Color("5d5a66"), Color("a5573f")] #by Land kind
const LORD_COLORS : Array[Color] = [Color("4f8fe8"), Color("e05252"), Color("b06be0"), Color("f08c2e"), Color("35c2b0"), Color("f2e14c"),
		Color("e86bb5"), Color("9aa6b8")]
const GAP : float = 3.0 #between regions, showing whose they are
const ZOOM_STEP : float = 1.15
const MAX_ZOOM : float = 8.0

var painting : bool = false #dragging with the left button goes over points one by one
var _view : Dictionary
var _selected : int = -1
var _zoom : float = 1.0 #1 fits the whole map
var _pan : Vector2 = Vector2.ZERO #how far the map's middle is from the middle of this control


func _ready() -> void:
	clip_contents = true
	resized.connect(func() -> void: _move_to(_pan))


func show_view(view : Dictionary) -> void:
	_view = view
	queue_redraw()


func _draw() -> void:
	if _view.is_empty():
		return
	for region in _view.regions.size():
		_draw_region(region)
	for town : Dictionary in _view.towns:
		_draw_town_name(town)
	if _selected >= 0:
		draw_rect(_region_rect(_selected), Color.WHITE, false, 2.0)


func _draw_region(region : int) -> void:
	var data : Dictionary = _view.regions[region]
	var rect : Rect2 = _region_rect(region)
	if data.lord != World.NOBODY:
		draw_rect(rect, LORD_COLORS[data.lord % LORD_COLORS.size()])
	var inner : Rect2 = rect.grow(-GAP)
	var point_size : Vector2 = inner.size / World.POINTS_PER_SIDE
	for point in data.points.size():
		var spot : Vector2 = inner.position + Vector2(point % World.POINTS_PER_SIDE, point / World.POINTS_PER_SIDE) * point_size
		draw_rect(Rect2(spot, point_size).grow(-0.5), LAND_COLORS[data.points[point].kind])


func _draw_town_name(town : Dictionary) -> void:
	var rect : Rect2 = _region_rect(town.region)
	var font : Font = get_theme_default_font()
	var font_size : int = 14 if town.is_city else 11
	var text : Vector2 = font.get_string_size(town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var spot : Vector2 = Vector2(rect.get_center().x - text.x / 2.0, rect.get_center().y + font_size / 3.0)
	draw_string_outline(font, spot, town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color.BLACK)
	draw_string(font, spot, town.name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


func _region_rect(region : int) -> Rect2:
	var side : float = _region_side()
	var corner : Vector2 = (size - Vector2(_view.size) * side) / 2.0 + _pan
	return Rect2(corner + Vector2(region % _view.size.x, region / _view.size.x) * side, Vector2.ONE * side)


func _region_side() -> float:
	return minf(size.x / _view.size.x, size.y / _view.size.y) * _zoom


func _gui_input(event : InputEvent) -> void:
	if _view.is_empty():
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_move_to(_pan + event.relative)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and painting:
		_paint(event.position - event.relative, event.position)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_select(_region_at(event.position))
				if painting:
					_paint(event.position, event.position)
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_at(event.position, ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_at(event.position, 1.0 / ZOOM_STEP)


##Paints everything on the way, because the mouse can jump several points at once.
func _paint(from : Vector2, to : Vector2) -> void:
	var steps : int = ceili(from.distance_to(to) / _region_side() * World.POINTS_PER_SIDE * 2.0)
	var last : int = -1
	for step in steps + 1:
		var point : int = _point_at(from.lerp(to, float(step) / maxi(steps, 1)))
		if point >= 0 and point != last:
			point_painted.emit(point)
			last = point


func _select(region : int) -> void:
	if region >= 0:
		_selected = region
		region_selected.emit(region)
		queue_redraw()


##Zooms so that whatever is under the mouse stays there.
func _zoom_at(spot : Vector2, factor : float) -> void:
	var old_zoom : float = _zoom
	_zoom = clampf(_zoom * factor, 1.0, MAX_ZOOM)
	var from_middle : Vector2 = spot - size / 2.0
	_move_to(from_middle - (from_middle - _pan) * _zoom / old_zoom)


##Pans, but never past the edge of the map.
func _move_to(pan : Vector2) -> void:
	if _view.is_empty():
		return
	var limit : Vector2 = ((Vector2(_view.size) * _region_side() - size) / 2.0).max(Vector2.ZERO)
	_pan = pan.clamp(-limit, limit)
	queue_redraw()


func _get_tooltip(at_position : Vector2) -> String:
	var index : int = -1 if _view.is_empty() else _point_at(at_position)
	if index < 0:
		return ""
	var point : Dictionary = _view.regions[index / World.POINTS_PER_REGION].points[index % World.POINTS_PER_REGION]
	return "%s, %d workers" % [Land.NAMES[point.kind].capitalize(), point.workers]


func _point_at(at_position : Vector2) -> int: #-1 outside the map
	var region : int = _region_at(at_position)
	if region < 0:
		return -1
	var spot : Vector2i = ((at_position - _region_rect(region).position) / _region_side() * World.POINTS_PER_SIDE).floor()
	return region * World.POINTS_PER_REGION + spot.y * World.POINTS_PER_SIDE + spot.x


func _region_at(at_position : Vector2) -> int: #-1 outside the map
	for region in _view.regions.size():
		if _region_rect(region).has_point(at_position):
			return region
	return -1
