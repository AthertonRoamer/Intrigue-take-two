class_name StatsTable
extends Tree

##A plain table. Its column titles are names of stats, explained when the mouse is over them.

const FONT_SIZE : int = 13
const COLUMN_WIDTH : int = 92 #at least
const TITLE_MARGIN : int = 16


func _ready() -> void:
	add_theme_font_size_override("font_size", FONT_SIZE)
	add_theme_font_size_override("title_button_font_size", FONT_SIZE)


func fill(headers : Array, rows : Array) -> void:
	clear()
	columns = headers.size()
	column_titles_visible = true
	hide_root = true
	for column in headers.size():
		set_column_title(column, headers[column])
		set_column_title_tooltip_text(column, StatHelp.explain(headers[column]))
		var title_width : float = get_theme_font("title_button_font").get_string_size(headers[column], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		set_column_custom_minimum_width(column, maxi(COLUMN_WIDTH, ceili(title_width) + TITLE_MARGIN))
	var root : TreeItem = create_item()
	if rows.is_empty():
		create_item(root).set_text(0, "None yet")
	for row : Array in rows:
		var item : TreeItem = create_item(root)
		for column in row.size():
			item.set_text(column, "%.1f" % row[column] if row[column] is float else str(row[column]))
			item.set_text_overrun_behavior(column, TextServer.OVERRUN_NO_TRIMMING) #so longer texts widen their column
