class_name MapEditor
extends VBoxContainer

##Picks the kind of land to paint on the map before the game starts. The painted land is kept in the view until the game starts with it.

const KINDS : Array[int] = [Land.FIELD, Land.PASTURE, Land.FOREST, Land.MINE]

var kind : int = Land.MINE


func _ready() -> void:
	var group : ButtonGroup = ButtonGroup.new()
	for land_kind in KINDS:
		var button : Button = Button.new()
		button.text = Land.NAMES[land_kind].capitalize()
		button.icon = _color_swatch(MapView.LAND_COLORS[land_kind])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = land_kind == kind
		button.tooltip_text = StatHelp.explain(button.text)
		button.pressed.connect(func() -> void: kind = land_kind)
		add_child(button)


##Paints one location point, and returns whether that changed anything.
func paint(view : Dictionary, point : int) -> bool:
	var painted : Dictionary = view.regions[point / World.POINTS_PER_REGION].points[point % World.POINTS_PER_REGION]
	if painted.kind == Land.BUILT or painted.kind == kind:
		return false
	painted.kind = kind
	return true


##The kind of every location point, as the server wants it.
func land_of(view : Dictionary) -> PackedByteArray:
	var land : PackedByteArray = []
	for region : Dictionary in view.regions:
		for point : Dictionary in region.points:
			land.append(point.kind)
	return land


func _color_swatch(color : Color) -> Texture2D:
	var image : Image = Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
