class_name StatLabel
extends RichTextLabel

##Text in which the names of stats are underlined, and explained when the mouse is over them.

##{Coffers} shows a stat's name, and {Coffers|coins} shows it as "coins". Braces around anything else are left as they are.
@export var markup : String = "":
	set(new_markup):
		markup = new_markup
		_show_markup()


func _init() -> void:
	fit_content = true
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_OFF


func _show_markup() -> void:
	clear()
	var end : int = 0
	for found in RegEx.create_from_string("\\{([^{}|]+)(?:\\|([^{}|]+))?\\}").search_all(markup):
		var explanation : String = StatHelp.explain(found.get_string(1))
		if explanation == "":
			continue
		add_text(markup.substr(end, found.get_start() - end))
		push_hint(explanation)
		add_text(found.get_string(2) if found.get_string(2) != "" else found.get_string(1))
		pop()
		end = found.get_end()
	add_text(markup.substr(end))
